// Çevrimdışı kaydedilmiş kontrol taslakları (IndexedDB kuyruğu).
import { esc, $, $$, chip, fmtZaman, etiket, toast, onayla, tabloHtml } from '../lib/ui.js';
import * as offline from '../lib/offline.js';

export const BASLIK = 'Çevrimdışı taslaklar';
export async function render({ kok, durum, yenile }) {
  const l = await offline.liste();
  const ETK = { BEKLIYOR: 'Gönderilmeyi bekliyor', HATA: 'Hata', CAKISMA: 'Çakışma' };
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Çevrimdışı taslaklar</h1><p>İnternet yokken kaydedilen kontroller bu cihazda saklanır; bağlantı gelince otomatik gönderilir.</p></div><span class="bosluk"></span>
    <button class="btn birincil" id="gonder" ${l.length ? '' : 'disabled'}>Şimdi gönder</button></div>
    ${tabloHtml({ kolonlar: [
      { baslik: 'Kontrol', hucre: s => `<b>${esc(s.baslik || 'Kontrol')}</b><div class="kucuk muted">${fmtZaman(s.olusturma)}</div>` },
      { baslik: 'Durum', hucre: s => `<span class="etiket ${s.durum === 'BEKLIYOR' ? 'mavi' : s.durum === 'CAKISMA' ? 'turuncu' : 'kirmizi'}">${ETK[s.durum] || s.durum}</span>${s.mesaj ? `<div class="kucuk muted">${esc(s.mesaj)}</div>` : ''}` },
      { baslik: '', sinif: 'sag', hucre: s => `${s.kontrol_id ? `<a class="btn kucuk" href="#/kontrol/${s.kontrol_id}">Kontrolü aç</a> ` : ''}<button class="btn kucuk tehlike" data-sil="${esc(s.istemci_kimligi)}">Sil</button>` },
    ], satirlar: l, bos: 'Bekleyen çevrimdışı taslak yok.' })}
    <div class="bilgi-kutu" style="margin-top:16px"><b>Çakışma ne demek?</b> Aynı kontrol sizin çevrimdışı çalıştığınız sırada başka biri tarafından değiştirilmişse üzerine yazılmaz; taslağınız burada kalır, kontrolü açıp farkları elle aktarabilirsiniz.</div>`;
  $('#gonder')?.addEventListener('click', async () => { if (!navigator.onLine) return toast('Şu anda çevrimdışısınız.', 'uyari'); await offline.senkronla(durum); yenile(); });
  $$('[data-sil]', kok).forEach(b => b.onclick = async () => { if (await onayla('Bu taslak kalıcı olarak silinecek.', { tehlike: true, evet: 'Sil' })) { await offline.sil(b.dataset.sil); window.__rozetleriYenile?.(); yenile(); } });
}
