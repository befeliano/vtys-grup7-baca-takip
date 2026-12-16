// Uçtan uca senaryo (gerçek tarayıcı, demo modu). Kullanım: npm start (ayrı terminalde) → node tools/e2e.mjs
import { spawn } from 'node:child_process';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { rmSync } from 'node:fs';

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe', PORT = Number(process.env.E2E_PORT || 9334), BASE = 'http://localhost:5173';
const bekle = ms => new Promise(r => setTimeout(r, ms));
const prof = join(tmpdir(), `baca-e2e-prof-${process.pid}`); rmSync(prof, { recursive: true, force: true });   // her çalıştırmaya ayrı profil (paralel çalıştırmalar çakışmasın)
const proc = spawn(EDGE, ['--headless=new', '--disable-gpu', `--remote-debugging-port=${PORT}`, `--user-data-dir=${prof}`, '--window-size=1440,1000', 'about:blank'], { stdio: 'ignore' });
let gecen = 0, kalan = 0; const hatalar = [];
const kontrol = (ad, kosul, ayrinti = '') => { if (kosul) { gecen++; console.log('  ✔', ad); } else { kalan++; console.log('  ✖', ad, ayrinti); } };

try {
  let v; for (let i = 0; i < 40; i++) { try { v = await (await fetch(`http://127.0.0.1:${PORT}/json/version`)).json(); break; } catch { await bekle(250); } }
  const hedef = await (await fetch(`http://127.0.0.1:${PORT}/json/new?about:blank`, { method: 'PUT' })).json();
  const ws = new WebSocket(hedef.webSocketDebuggerUrl); await new Promise(r => ws.addEventListener('open', r));
  let n = 0; const bek = new Map();
  ws.addEventListener('message', e => { const m = JSON.parse(e.data); if (m.id && bek.has(m.id)) { bek.get(m.id)(m); bek.delete(m.id); }
    if (m.method === 'Runtime.exceptionThrown') { const d = m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text; if (!/Receiving end/.test(d)) hatalar.push(d); } });
  const cmd = (method, params = {}) => new Promise(r => { const id = ++n; bek.set(id, r); ws.send(JSON.stringify({ id, method, params })); });
  const ev = async js => (await cmd('Runtime.evaluate', { expression: js, awaitPromise: true, returnByValue: true })).result?.result?.value;
  const bul = async (js, ms = 30000) => { for (let t = 0; t < ms / 250; t++) { const r = await ev(js); if (r) return r; await bekle(250); } return false; };
  const tikla = sel => ev(`(()=>{const e=document.querySelector(${JSON.stringify(sel)}); if(!e) return false; e.click(); return true;})()`);
  const yaz = (sel, deger) => ev(`(()=>{const e=document.querySelector(${JSON.stringify(sel)}); if(!e) return false; e.value=${JSON.stringify(deger)}; e.dispatchEvent(new Event('input',{bubbles:true})); e.dispatchEvent(new Event('change',{bubbles:true})); return true;})()`);
  const metin = sel => ev(`document.querySelector(${JSON.stringify(sel)})?.innerText || ''`);
  await cmd('Page.enable'); await cmd('Runtime.enable');
  const gir = async (kisi, hash) => {
    await ev(`window.__eski = 1`);                                  // eski belgeyi işaretle: yeni belge yüklenince kaybolur
    await cmd('Page.navigate', { url: `${BASE}/?demo=${kisi}&t=${Date.now()}#${hash.replace(/^#/, ``)}` });
    await bul(`!window.__eski && (document.querySelector('#icerik')?.innerText||'').length > 40 && !document.querySelector('#icerik .iskelet')`, 120000); };

  console.log('1) Muayene mühendisi: kontrol listesini doldurup rapor taslağı üretir');
  await gir('mehmet.yilmaz', '/kontrol/7');
  kontrol('kontrol formu açıldı', (await metin('h1')).includes('Periyodik kontrol'));
  await tikla('[data-sekme=liste]'); await bul(`document.querySelector('#hepsi-u')`);
  await tikla('#hepsi-u');
  kontrol('20/20 madde işaretlendi', (await metin('#liste-ozet')).includes('20/20'), await metin('#liste-ozet'));
  const cekisSekme = await metin('[data-sekme=cekis]');
  kontrol('periyodikte çekiş hesabı sekmesi zorunlu ("isteğe bağlı" yazmıyor, FR-29)', cekisSekme.includes('Çekiş hesabı') && !/isteğe bağlı/i.test(cekisSekme), cekisSekme);
  await tikla('[data-sekme=ozet]'); await bul(`document.querySelector('#rapor-uret')`);
  kontrol('eksik yok, rapor düğmesi etkin', await ev(`!document.querySelector('#rapor-uret').disabled`));
  await tikla('#rapor-uret');
  const hedefHash = await bul(`location.hash.startsWith('#/rapor/') && location.hash`, 20000);
  kontrol('rapor taslağına yönlendirildi', !!hedefHash, hedefHash);
  await bul(`document.querySelector('.rapor')`);
  const raporNo = (await metin('h1')).trim();
  kontrol('rapor numarası B-PE- ile başlıyor', /^B-PE-\d{9}/.test(raporNo), raporNo);
  kontrol('taslak etiketi var, onay düğmesi yok (mühendis onaylayamaz)', (await metin('.sayfa-baslik')).includes('Taslak') && !(await ev(`!!document.querySelector('#onayla')`)));

  console.log('2) Onay mühendisi raporu onaylar');
  await gir('ayse.demir', hedefHash);
  await bul(`document.querySelector('.rapor')`);
  kontrol('onay düğmesi görünür', await ev(`!!document.querySelector('#onayla')`));
  await tikla('#onayla'); await bul(`document.querySelector('.modal-alt .btn.birincil')`);
  await tikla('.modal-alt .btn.birincil');
  kontrol('rapor "Onaylandı" oldu', await bul(`document.querySelector('.sayfa-baslik')?.innerText.includes('Onaylandı')`, 15000));
  kontrol('onaylayan imza alanında', (await metin('.rapor .imzalar')).includes('Ayşe Demir'));
  kontrol('onay mühendisi revizyon açabilir (VG-99: rapor oluşturma yetkisi)', await ev(`!!document.querySelector('#revizyon')`));

  console.log('3) Muayene mühendisi revizyon açar; yönetici onaylayamaz/kontrol yazamaz, benzer bina uyarısı alır');
  await gir('selim.aydin', hedefHash);
  kontrol('yönetici raporda revizyon ve onay düğmesi görmez (VG-99)', !(await ev(`!!document.querySelector('#revizyon') || !!document.querySelector('#onayla')`)));
  await gir('mehmet.yilmaz', hedefHash);
  await bul(`document.querySelector('#revizyon')`);
  await tikla('#revizyon'); await bul(`document.querySelector('#gerekce')`);
  await yaz('#gerekce', 'Cihaz bilgisi düzeltildi'); await tikla('.modal-alt .btn.birincil');
  kontrol('revizyon kontrol formuna yönlendirdi', !!(await bul(`location.hash.startsWith('#/kontrol/')`, 15000)));
  await gir('selim.aydin', '/binalar');
  await tikla('#bina-ekle'); await bul(`document.querySelector('.modal [name=mahalle]')`);
  await ev(`(()=>{const s=document.querySelector('.modal [name=ilce_id]'); const o=[...s.options].find(x=>x.text==='Tepebaşı'); s.value=o.value; s.dispatchEvent(new Event('change',{bubbles:true}));})()`); await yaz('.modal [name=mahalle]', 'Yenibağlar'); await yaz('.modal [name=cadde_sokak]', 'Zeytin Sokağı'); await yaz('.modal [name=dis_kapi_no]', '12');
  kontrol('aynı adrese benzer bina uyarısı çıktı', !!(await bul(`document.querySelector('.modal .kopya-uyari')`, 8000)));
  await yaz('.modal [name=dis_kapi_no]', '120'); await bekle(1200);

  console.log('4) Büro: yetki sınırları');
  await gir('can.kaya', '/panel');
  kontrol('büro menüsünde Kullanıcılar yok', !(await ev(`!!document.querySelector('a[data-yol="/kullanicilar"]')`)));
  kontrol('büro menüsünde Geçmiş rapor aktarımı var', await ev(`!!document.querySelector('a[data-yol="/aktarim"]')`));
  await ev(`location.hash = '#/kullanicilar'`); await bekle(1200);
  kontrol('büro /kullanicilar sayfasına giremez', (await metin('#icerik')).includes('Yetkiniz yok'));

  console.log('5) Onay bekleyen kullanıcı veri göremez');
  await gir('yeni.kullanici', '/panel');
  await bul(`document.querySelector('.bekliyor-kutu')`, 60000);
  kontrol('"Onay bekleniyor" ekranı', (await metin('.bekliyor-kutu h1')).includes('Onay bekleniyor'));
  kontrol('menü / kabuk yok', !(await ev(`!!document.querySelector('.kabuk')`)));

  console.log('6) Herkese açık doğrulama sayfası');
  await ev('window.__eski = 1'); await cmd('Page.navigate', { url: `${BASE}/?t=${Date.now()}#/dogrula/YOKTUR` });
  await bul(`document.querySelector('#sonuc .hata-kutu')`, 90000);
  kontrol('geçersiz kod "bulunamadı" der', (await metin('#sonuc')).includes('bulunamadı'));

  console.log('8) İstatistik, JSON/XML dışa aktarım ve arşiv raporu');
  await gir('selim.aydin', '/istatistik');
  kontrol('istatistik ekranı tablolarla açıldı', (await metin('#icerik')).includes('Aylara göre raporlar') && await ev(`document.querySelectorAll('#icerik .veri-cubuk').length > 0`));
  await gir('selim.aydin', '/rapor/1');
  kontrol('raporda JSON ve XML düğmeleri var', await ev(`!!document.querySelector('[data-indir=json]') && !!document.querySelector('[data-indir=xml]')`));
  await gir('selim.aydin', '/arsiv?kaynak=ARSIV');
  await bul(`document.querySelectorAll('#icerik tbody tr').length > 0`, 10000);
  kontrol('arşiv kaynaklı raporlar listelendi, eski numara korunmuş', (await metin('#icerik')).includes('B-PE-202499001'));
  const arsivId = await ev(`(document.querySelector('#icerik tbody tr[data-git]')?.dataset.git || '').replace('#/rapor/', '')`);
  await gir('selim.aydin', '/rapor/' + arsivId);
  kontrol('arşiv raporu sayfası açılıyor', (await metin('.rapor')).includes('Geçmişte düzenlenmiş raporun') && !(await ev(`!!document.querySelector('#revizyon')`)));

  console.log('7) Çevrimdışı: ağ kesilir, kontrol yerel kaydedilir, ağ gelince otomatik eşitlenir');
  const kuyruk = () => ev(`new Promise(r => { const q = indexedDB.open('baca-takip-offline', 1); q.onsuccess = () => { const t = q.result.transaction('taslaklar'); const c = t.objectStore('taslaklar').count(); c.onsuccess = () => r(c.result); }; q.onupgradeneeded = () => r(0); })`);
  await gir('mehmet.yilmaz', '/kontrol/6');
  await bul(`document.querySelector('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]')`);
  await cmd('Network.enable'); await cmd('Network.emulateNetworkConditions', { offline: true, latency: 0, downloadThroughput: 0, uploadThroughput: 0 });
  await bekle(500);
  kontrol('çevrimdışı şeridi görünür', await bul(`!document.querySelector('#cevrimdisi').hidden`, 5000));
  await yaz('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]', 'Sahada ilk yazılan');
  await tikla('#kaydet'); await bekle(1200);
  await yaz('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]', 'Sahada çevrimdışı yazıldı');
  await tikla('#kaydet'); await bekle(1500);
  kontrol('aynı kontrolde iki çevrimdışı kayıt tek taslakta birleşti (1)', (await kuyruk()) === 1, String(await kuyruk()));
  await cmd('Network.emulateNetworkConditions', { offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1 });
  kontrol('ağ gelince kuyruk boşaldı (0)', !!(await bul(`new Promise(r => { const q = indexedDB.open('baca-takip-offline', 1); q.onsuccess = () => { const c = q.result.transaction('taslaklar').objectStore('taslaklar').count(); c.onsuccess = () => r(c.result === 0); }; })`, 20000)));
  await gir('mehmet.yilmaz', '/kontrol/6');
  await bul(`document.querySelector('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]')`);
  kontrol('sunucuda açıklama güncellendi', (await ev(`document.querySelector('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]').value`)) === 'Sahada çevrimdışı yazıldı');
  // aynı kontrolde ikinci çevrimdışı oturum (eskiden "zaten gönderildi" sayılıp kayboluyordu)
  await cmd('Network.emulateNetworkConditions', { offline: true, latency: 0, downloadThroughput: 0, uploadThroughput: 0 }); await bekle(500);
  await yaz('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]', 'İkinci çevrimdışı oturum');
  await tikla('#kaydet'); await bekle(1500);
  await cmd('Network.emulateNetworkConditions', { offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1 });
  await bul(`new Promise(r => { const q = indexedDB.open('baca-takip-offline', 1); q.onsuccess = () => { const c = q.result.transaction('taslaklar').objectStore('taslaklar').count(); c.onsuccess = () => r(c.result === 0); }; })`, 20000);
  await gir('mehmet.yilmaz', '/kontrol/6');
  await bul(`document.querySelector('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]')`);
  kontrol('ikinci çevrimdışı oturum da sunucuya yazıldı', (await ev(`document.querySelector('textarea[data-yol=\"kontrol.sonuc_aciklamasi\"]').value`)) === 'İkinci çevrimdışı oturum');
  ws.close();
} catch (e) { kalan++; console.log('  ✖ senaryo kesildi:', e.message); } finally { proc.kill(); }
if (hatalar.length) console.log('Tarayıcı hataları:\n' + hatalar.join('\n'));
console.log(`\n${gecen} geçti, ${kalan} kaldı`);
process.exit(kalan ? 1 : 0);
