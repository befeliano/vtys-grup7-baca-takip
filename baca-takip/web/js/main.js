// Uygulama girişi: istemci kurulumu, oturum durumu, kabuk ve yönlendirme.
import { istemciOlustur } from './data/client.js';
import { apiKur, rpc, ApiHata, sb } from './data/api.js';
import { $, $$, esc, toast, IKON, etiket, adSoyadBas, fmtTarih } from './lib/ui.js';
import { yonlendir, mevcutKonum, git } from './lib/router.js';
import * as offline from './lib/offline.js';
import { girisSayfasi, bekliyorSayfasi } from './pages/giris.js';

const cfg = window.APP_CONFIG || {};
export const durum = { istemci: null, kullanici: null, ozet: null, cevrimdisi: !navigator.onLine, mod: 'demo', cfg };
const kok = document.getElementById('uygulama');
const yuk = document.getElementById('yukleme');

function ilerleme(m, oran) {
  const t = document.getElementById('yukleme-metin'); if (t) t.textContent = m;
  const c = document.getElementById('yukleme-ilerleme'); if (c && oran != null) c.style.width = Math.round(oran * 100) + '%';
}
function yuklemeKapat() { yuk.classList.add('gizli'); setTimeout(() => yuk.remove(), 400); kok.hidden = false; }

const MENU = [
  { b: 'Genel' },
  { yol: '/panel', ad: 'Panel', ikon: 'panel' },
  { yol: '/hatirlatma', ad: 'Periyodik takvim', ikon: 'gunluk' },
  { yol: '/istatistik', ad: 'İstatistikler', ikon: 'grafik' },
  { b: 'Kayıtlar' },
  { yol: '/binalar', ad: 'Müşteri ve bina', ikon: 'bina' },
  { yol: '/bacalar', ad: 'Bacalar', ikon: 'baca' },
  { yol: '/kontroller', ad: 'Kontroller', ikon: 'kontrol' },
  { yol: '/arsiv', ad: 'Raporlar ve arşiv', ikon: 'arsiv' },
  { b: 'Yönetim' },
  { yol: '/taslaklar', ad: 'Çevrimdışı taslaklar', ikon: 'bulut', roller: ['MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'], rozet: 'taslak' },
  { yol: '/aktarim', ad: 'Geçmiş rapor aktarımı', ikon: 'aktar', roller: ['YONETICI', 'BURO'], rozet: 'elle' },
  { yol: '/firmalar', ad: 'Firma ve personel', ikon: 'firma', roller: ['YONETICI', 'BURO'] },
  { yol: '/eposta', ad: 'E-posta kayıtları', ikon: 'posta', roller: ['YONETICI', 'BURO'] },
  { yol: '/kullanicilar', ad: 'Kullanıcılar', ikon: 'kullanici', roller: ['YONETICI'], rozet: 'bekleyen' },
  { yol: '/tanimlar', ad: 'Tanımlar', ikon: 'ayar', roller: ['YONETICI'] },
  { yol: '/gunluk', ad: 'İşlem günlüğü', ikon: 'gunluk', roller: ['YONETICI'] },
  { yol: '/vt-nesneleri', ad: 'Veri tabanı nesneleri', ikon: 'veritabani', roller: ['YONETICI'] },
];

function kabukHtml() {
  const k = durum.kullanici;
  const gorunen = MENU.filter(m => !m.roller || m.roller.includes(k.rol));
  const menu = gorunen.map(m => m.b ? `<div class="menu-baslik">${esc(m.b)}</div>`
    : `<a href="#${m.yol}" data-yol="${m.yol}">${IKON[m.ikon]}<span>${esc(m.ad)}</span>${m.rozet ? `<span class="rozet" data-rozet="${m.rozet}" hidden></span>` : ''}</a>`).join('');
  return `<div class="kabuk">
    <aside class="yan" id="yan">
      <div class="marka"><img class="amblem " src="assets/adil-amblem.png" width="34" height="34" alt="Adil Muayene"><div><b>Baca Takip</b><small>${esc(cfg.firmaAdi || 'Adil Muayene')}</small></div></div>
      <nav class="menu">${menu}</nav>
      <div class="yan-alt">
        <div class="satir" style="gap:10px;flex-wrap:nowrap"><span class="etiket teal" style="width:34px;height:34px;border-radius:3px;justify-content:center;font-size:.8rem">${esc(adSoyadBas(k.ad_soyad))}</span>
          <div style="min-width:0"><div style="font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(k.ad_soyad)}</div><div class="muted kucuk">${esc(etiket('kullanici_rol', k.rol))}</div></div></div>
        <button class="btn kucuk duz" id="cikis" style="margin-top:10px;width:100%;justify-content:flex-start">${IKON.cikis.replace('<svg', '<svg width="16" height="16"')} Çıkış yap</button>
      </div>
    </aside>
    <div style="min-width:0">
      <div class="demo-serit" id="demo-serit" ${durum.mod === 'demo' ? '' : 'hidden'}><b>DEMO</b><span>Veriler bu tarayıcıda, gerçek PostgreSQL ile çalışır.</span><span class="bosluk"></span><button class="btn kucuk" id="demo-kullanici">Kullanıcı değiştir</button><button class="btn kucuk" id="demo-sifirla">Sıfırla</button></div>
      <div class="cevrimdisi-serit" id="cevrimdisi" hidden></div>
      <header class="ust"><button class="btn duz kucuk menu-dugme" id="menu-ac" aria-label="Menü">☰</button><h2 id="ust-baslik" style="font-size:1.02rem"></h2><span class="bosluk"></span>
        <span class="etiket" id="senk-durum" hidden></span></header>
      <main class="icerik" id="icerik" tabindex="-1"></main>
    </div></div>`;
}

async function rozetleriYenile() {
  try {
    const o = await rpc('fn_panel_ozeti'); durum.ozet = o;
    const set = (ad, n) => { const e = $(`[data-rozet="${ad}"]`); if (e) { e.textContent = n; e.hidden = !n; } };
    set('bekleyen', o.bekleyen_kullanici); set('elle', o.elle_esleme_bekleyen);
  } catch { /* çevrimdışı olabilir */ }
  try { const n = await offline.bekleyenSayisi(); const e = $('[data-rozet="taslak"]'); if (e) { e.textContent = n; e.hidden = !n; } } catch { /* yok say */ }
}

function cevrimdisiSerit() {
  const e = $('#cevrimdisi'); if (!e) return;
  offline.bekleyenSayisi().then(n => {
    e.hidden = !durum.cevrimdisi;
    e.innerHTML = `<b>Çevrimdışısınız.</b> Yapılan kontrol kayıtları bu cihazda saklanır ve bağlantı gelince otomatik gönderilir.${n ? ` Bekleyen taslak: <b>${n}</b>` : ''}`;
  });
}

let sayfaSurumu = 0;
async function sayfaCiz() {
  if (!durum.kullanici || durum.kullanici.durum !== 'AKTIF') return;
  const surum = ++sayfaSurumu;
  const icerik = $('#icerik'); if (!icerik) return;
  const sonuc = await yonlendir({ kullanici: durum.kullanici });
  if (surum !== sayfaSurumu) return;
  $$('.menu a').forEach(a => a.classList.toggle('aktif', mevcutKonum().yol === a.dataset.yol || mevcutKonum().yol.startsWith(a.dataset.yol + '/')));
  $('#yan')?.classList.remove('acik');
  if (sonuc.bulunamadi) { if (mevcutKonum().yol === '/' || mevcutKonum().yol === '') return git('/panel', true); icerik.innerHTML = '<div class="kart bos">Sayfa bulunamadı.</div>'; return; }
  if (sonuc.yetkisiz) { icerik.innerHTML = '<div class="kart"><h2>Yetkiniz yok</h2><p class="muted">Bu sayfa rolünüz için açık değil.</p></div>'; return; }
  icerik.innerHTML = '<div class="iskelet" style="height:28px;width:260px"></div><div class="iskelet" style="height:120px;margin-top:18px"></div>';
  try {
    const bas = await sonuc.mod.render({ kok: icerik, prm: sonuc.prm, sorgu: sonuc.sorgu, kullanici: durum.kullanici, durum, git, yenile: sayfaCiz });
    if (surum !== sayfaSurumu) return;
    $('#ust-baslik').textContent = (bas && bas.baslik) || sonuc.mod.BASLIK || '';
    document.title = ($('#ust-baslik').textContent ? $('#ust-baslik').textContent + ' · ' : '') + 'Baca Takip';
    window.scrollTo(0, 0);
  } catch (e) {
    console.error(e);
    if (surum === sayfaSurumu) icerik.innerHTML = `<div class="hata-kutu"><b>Sayfa yüklenemedi.</b><br>${esc(e instanceof ApiHata ? e.message : e.message || e)}</div>`;
  }
}

async function kabukKur() {
  kok.innerHTML = kabukHtml();
  $('#cikis').onclick = async () => { await durum.istemci.auth.signOut(); };
  $('#menu-ac').onclick = () => $('#yan').classList.toggle('acik');
  $('#demo-sifirla')?.addEventListener('click', () => durum.istemci.demoSifirla());
  $('#demo-kullanici')?.addEventListener('click', async () => { await durum.istemci.auth.signOut(); });
  cevrimdisiSerit(); rozetleriYenile();
  if (!mevcutKonum().yol || mevcutKonum().yol === '/' || mevcutKonum().yol === '/giris') git('/panel', true);
  await sayfaCiz();
}

let sonKullaniciId = null;
async function oturumDegerlendir(oturum) {
  const konum = mevcutKonum();
  if (konum.yol.startsWith('/dogrula')) { const m = await import('./pages/dogrula.js'); kok.innerHTML = ''; await m.render({ kok, kod: konum.yol.split('/')[2] || konum.sorgu.get('kod') || '', durum }); yuklemeKapat(); return; }
  if (!oturum) { sonKullaniciId = null; durum.kullanici = null; await girisSayfasi(kok, durum); yuklemeKapat(); return; }
  const profil = await rpc('sp_giris').catch(e => ({ durum: 'HATA', mesaj: e.message }));
  if (profil.durum !== 'AKTIF') { durum.kullanici = null; bekliyorSayfasi(kok, durum, profil); yuklemeKapat(); return; }
  durum.kullanici = profil; sonKullaniciId = profil.kullanici_id;
  await kabukKur(); yuklemeKapat();
  offline.senkronla(durum).then(rozetleriYenile).catch(() => {});
}

async function baslat() {
  try {
    ilerleme('Bağlantı kuruluyor…', 0.05);
    durum.istemci = await istemciOlustur(cfg, ilerleme);
    durum.mod = durum.istemci.mod; apiKur(durum.istemci);
    ilerleme('Oturum denetleniyor…', 0.97);
    const { data } = await durum.istemci.auth.getSession();
    await oturumDegerlendir(data.session);
    durum.istemci.auth.onAuthStateChange(async (olay, oturum) => {
      if (olay === 'INITIAL_SESSION' || olay === 'TOKEN_REFRESHED') return;
      const yeniId = oturum?.user?.id || null;
      if (olay === 'SIGNED_IN' && sonKullaniciId && yeniId && durum.kullanici) return;   // sekme odağı dönüşü
      await oturumDegerlendir(oturum);
    });
    window.addEventListener('hashchange', async () => {
      if (mevcutKonum().yol.startsWith('/dogrula')) return oturumDegerlendir(null);
      if (durum.kullanici) { if (!$('#icerik')) await kabukKur(); else sayfaCiz(); }
    });
    window.addEventListener('online', () => { durum.cevrimdisi = false; cevrimdisiSerit(); offline.senkronla(durum).then(rozetleriYenile); });
    window.addEventListener('offline', () => { durum.cevrimdisi = true; cevrimdisiSerit(); });
    if ('serviceWorker' in navigator && (location.protocol === 'https:' || location.hostname === 'localhost')) navigator.serviceWorker.register('sw.js').catch(() => {});
  } catch (e) {
    console.error(e);
    yuk.querySelector('.yukleme-kutu').innerHTML = `<div class="hata-kutu" style="text-align:left"><b>Uygulama başlatılamadı</b><br>${esc(e.message || e)}</div>`;
  }
}
window.__rozetleriYenile = rozetleriYenile;
baslat();
