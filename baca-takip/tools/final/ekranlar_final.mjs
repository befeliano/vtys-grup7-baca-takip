// Final raporu için ek ekran görüntüleri (demo modu). Önce: npm start
// Kullanım: node tools/final/ekranlar_final.mjs → docs/final_rapor/img/ekran_*.png
import { mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tarayici } from '../cdp.mjs';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const cikti = join(kok, 'docs/final_rapor/img'); mkdirSync(cikti, { recursive: true });
const BASE = process.env.BASE || 'http://localhost:5173';
const bekle = ms => new Promise(r => setTimeout(r, ms));
const t = await tarayici({ genislik: 1440, yukseklik: 900, port: 9351 });
const { ev, cmd } = t;
const bul = async (js, ms = 60000) => { for (let i = 0; i < ms / 250; i++) { if (await ev(js)) return true; await bekle(250); } throw new Error('beklenen durum yok: ' + js); };
const tikla = sel => ev(`document.querySelector(${JSON.stringify(sel)})?.click()`);
const boyut = async (w, h) => cmd('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: w < 700 });
async function ac(kisi, hash) {
  await ev('window.__eski = 1');
  await cmd('Page.navigate', { url: `${BASE}/?demo=${kisi}&t=${Date.now()}#${hash}` });
  await bul(`!window.__eski && document.readyState === 'complete' && !document.getElementById('yukleme')`, 120000);
  await bul(`!document.querySelector('#icerik .iskelet')`, 30000).catch(() => {});
  await bekle(800);
}
async function cek(ad, { x = 0, y = 0, w = 1440, h = 900 } = {}) {
  await t.goruntu(join(cikti, `ekran_${ad}.png`), { x, y, w: w - x, h, scale: 1.25 });
  console.log('ok', ad);
}
try {
  await t.git('about:blank');
  await boyut(1440, 900);
  // Çekiş hesabı
  await ac('mehmet.yilmaz', '/kontrol/6'); await tikla('[data-sekme=cekis]'); await bekle(500);
  await cek('cekis', { h: Math.min(1400, await ev('document.documentElement.scrollHeight')) });
  // İstatistikte finalde eklenen bölümler
  await ac('selim.aydin', '/istatistik'); await bul(`[...document.querySelectorAll('h2')].some(h => h.textContent.includes('Mühendis bazında'))`);
  const y = await ev(`Math.max(0, [...document.querySelectorAll('h2')].find(h => h.textContent.includes('Mühendis bazında')).closest('section').getBoundingClientRect().top + scrollY - 16)`);
  const alt = await ev('document.documentElement.scrollHeight');
  await cek('istatistik_yeni', { x: 260, y, h: Math.min(1500, alt - y) });
  // Veri tabanı kuralının Türkçe hata iletisi (yeni bacaya periyodik kontrol → VT001)
  await ac('mehmet.yilmaz', '/baca/4');
  await ev(`(async () => { const api = await import('/js/data/api.js'); const ui = await import('/js/lib/ui.js');
    try { await api.ekle('kontrol', { baca_id: 4, kontrol_turu: 'PERIYODIK', muayene_tarihi: '2026-12-10' }); }
    catch (e) { ui.toast(e.message, 'hata', 20000); } })()`);
  await bekle(800); await cek('hata');
  // Çevrimdışı: şerit + bekleyen taslak
  await ac('mehmet.yilmaz', '/kontrol/6');
  await bul(`document.querySelector('textarea[data-yol="kontrol.sonuc_aciklamasi"]')`);
  await cmd('Network.enable'); await cmd('Network.emulateNetworkConditions', { offline: true, latency: 0, downloadThroughput: 0, uploadThroughput: 0 });
  await bul(`!document.querySelector('#cevrimdisi').hidden`, 5000);
  await ev(`(() => { const e = document.querySelector('textarea[data-yol="kontrol.sonuc_aciklamasi"]'); e.value = 'Sahada çevrimdışı yazıldı'; e.dispatchEvent(new Event('input', { bubbles: true })); })()`);
  await tikla('#kaydet'); await bekle(1500); await cek('cevrimdisi');
  await cmd('Network.emulateNetworkConditions', { offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1 }); await bekle(3000);
  // Telefon görünümü (360 px)
  await boyut(360, 780); await ac('mehmet.yilmaz', '/kontroller'); await bekle(500); await cek('mobil', { w: 360, h: 780 });
} finally { await t.kapat?.(); }
process.exit(0);
