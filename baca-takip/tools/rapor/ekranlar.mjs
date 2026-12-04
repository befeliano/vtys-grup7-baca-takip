// Rapor için ekran görüntüleri (demo modu, temiz tohum verisi). Önce: npm start
// Kullanım: node tools/rapor/ekranlar.mjs → docs/rapor/ekran_*.png
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tmpdir } from 'node:os';
import XLSX from 'xlsx';
import { tarayici } from '../cdp.mjs';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const cikti = join(kok, 'docs/rapor'); mkdirSync(cikti, { recursive: true });
const BASE = 'http://localhost:5173';
const bekle = ms => new Promise(r => setTimeout(r, ms));
rmSync(join(tmpdir(), 'baca-cdp-9342'), { recursive: true, force: true });       // temiz profil = temiz demo verisi

// içe aktarım önizlemesi için örnek dosya
const ornek = join(tmpdir(), 'eski_raporlar_2024.xlsx');
const satirlar = [
  ['İl', 'İlçe', 'Mahalle', 'Cadde/Sokak', 'Dış kapı no', 'Müşteri adı', 'Telefon', 'Rapor türü', 'Rapor tarihi', 'Sonuç', 'Eski rapor no'],
  ['Eskişehir', 'Tepebaşı', 'Yenibağlar Mah.', 'Zeytin Sokağı', '12', 'Ali Veli', '0532 123 45 67', 'Periyodik', '10.03.2024', 'Uygun', 'ESK-2024-117'],
  ['Eskişehir', 'Odunpazarı', 'Büyükdere', 'Atatürk Cad.', '45', 'Park Sitesi Yönetimi', '02225551122', 'Periyodik', '2024-05-02', 'Uygun değil', 'ESK-2024-163'],
  ['Eskişehir', 'Tepebaşı', 'Hoşnudiye', 'Gül Sk.', '7', 'Zeynep Arslan', '', 'Periyodik', '2024-06-15', 'Uygun', 'ESK-2024-201'],
  ['Eskişehir', 'Tepebaşı', 'Şirintepe', 'Lale Sk.', '3', 'Mert Can', '05050000000', 'Bilinmiyor', '2024-07-01', 'Uygun', 'ESK-2024-222'],
];
const wb = XLSX.utils.book_new(); XLSX.utils.book_append_sheet(wb, XLSX.utils.aoa_to_sheet(satirlar), 'Raporlar'); XLSX.writeFile(wb, ornek);

const t = await tarayici({ genislik: 1440, yukseklik: 900, port: 9342 });
const { ev, cmd } = t;
const bul = async (js, ms = 60000) => { for (let i = 0; i < ms / 250; i++) { if (await ev(js)) return true; await bekle(250); } throw new Error('beklenen durum yok: ' + js); };
const tikla = sel => ev(`document.querySelector(${JSON.stringify(sel)})?.click()`);
const yaz = (sel, v) => ev(`(()=>{const e=document.querySelector(${JSON.stringify(sel)});e.value=${JSON.stringify(v)};e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))})()`);
const boyut = async (w, h) => cmd('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: w < 700 });
async function ac(kisi, hash) {
  await ev('window.__eski = 1');
  await cmd('Page.navigate', { url: `${BASE}/${kisi ? `?demo=${kisi}&` : '?'}t=${Date.now()}#${hash}` });
  await bul(`!window.__eski && document.readyState === 'complete' && !document.getElementById('yukleme')`, 120000);
  await bul(`!document.querySelector('#icerik .iskelet')`, 30000).catch(() => {});
  await bekle(700);
}
async function cek(ad, { tamSayfa = false, w = 1440, h = 900 } = {}) {
  await boyut(w, h); await bekle(300);
  const yuk = tamSayfa ? await ev(`Math.min(2600, document.documentElement.scrollHeight)`) : h;
  await t.goruntu(join(cikti, `ekran_${ad}.png`), { x: 0, y: 0, w, h: yuk, scale: 1.5 });
  console.log('ok', ad);
}
try {
  await t.git('about:blank');
  // 1-2: giriş ve onay bekleniyor
  await ac(null, '/'); await bul(`document.querySelector('.demo-kisi')`); await cek('giris');
  await ac('yeni.kullanici', '/panel'); await bul(`document.querySelector('.bekliyor-kutu')`); await cek('bekliyor');
  // 3-5: yönetici
  await ac('selim.aydin', '/panel'); await cek('panel');
  await ac('selim.aydin', '/binalar'); await tikla('#bina-ekle'); await bul(`document.querySelector('.modal [name=mahalle]')`);
  await ev(`(()=>{const s=document.querySelector('.modal [name=ilce_id]');s.value=[...s.options].find(o=>o.text==='Tepebaşı').value;s.dispatchEvent(new Event('change',{bubbles:true}))})()`);
  await yaz('.modal [name=mahalle]', 'Yenibağlar Mahallesi'); await yaz('.modal [name=cadde_sokak]', 'Zeytin Sokağı'); await yaz('.modal [name=dis_kapi_no]', '12');
  await bul(`document.querySelector('.modal .kopya-uyari')`); await cek('benzer_bina');
  await ac('selim.aydin', '/baca/4'); await cek('baca', { tamSayfa: true });
  // 6-8: muayene mühendisi, kontrol formu
  await ac('mehmet.yilmaz', '/kontrol/7'); await tikla('[data-sekme=liste]'); await bul(`document.querySelector('#hepsi-u')`); await tikla('#hepsi-u'); await bekle(300);
  await ev(`(()=>{const r=document.querySelector('input[data-madde="7"][value="UD"]');r.checked=true;r.dispatchEvent(new Event('change',{bubbles:true}))})()`);
  await yaz('[data-md-aciklama="7"]', 'Birleşim yerinde is izi var; kelepçe gevşek.'); await cek('kontrol_listesi');
  await ac('mehmet.yilmaz', '/kontrol/6'); await tikla('[data-sekme=cekis]'); await bekle(400); await cek('cekis_hesabi', { tamSayfa: true });
  await tikla('[data-sekme=ozet]'); await bekle(300); await cek('kontrol_ozet');
  // 9-10: onay mühendisi, taslak rapor ve onaylı rapor
  await ac('ayse.demir', '/rapor/6'); await cek('rapor_taslak');
  await ac('ayse.demir', '/rapor/1'); await cek('rapor_onayli', { tamSayfa: true });
  // 11-14: yönetim ekranları
  await ac('selim.aydin', '/kullanicilar'); await cek('kullanicilar');
  await ac('can.kaya', '/aktarim');
  const dom = await cmd('DOM.getDocument', {}); const nd = await cmd('DOM.querySelector', { nodeId: dom.result.root.nodeId, selector: '#dosya' });
  await cmd('DOM.setFileInputFiles', { nodeId: nd.result.nodeId, files: [ornek] }); await bul(`document.querySelector('#aktar') || document.querySelector('#onizleme .hata-kutu')`); await cek('aktarim', { tamSayfa: true });
  await ac('selim.aydin', '/arsiv'); await cek('arsiv');
  await ac('selim.aydin', '/hatirlatma'); await cek('hatirlatma');
  await ac('selim.aydin', '/istatistik?bas=2023-01-01'); await cek('istatistik', { tamSayfa: true });
  await ac('selim.aydin', '/rapor/7'); await cek('rapor_arsiv');
  await ac('selim.aydin', '/gunluk'); await cek('gunluk');
  const kod = await ev(`(async()=>{const {sb}=await import('/js/data/api.js');const r=await sb().from('rapor').select('dogrulama_kodu').eq('rapor_id',1).single();return r.data.dogrulama_kodu})()`);
  await ac(null, '/dogrula/' + kod); await bul(`document.querySelector('#sonuc .basari-kutu')`); await cek('dogrulama');
  // 15: mobil
  await boyut(390, 844); await ac('mehmet.yilmaz', '/kontrol/7'); await tikla('[data-sekme=liste]'); await bekle(500); await cek('mobil_liste', { w: 390, h: 844 });
} finally { await t.kapat(); }
