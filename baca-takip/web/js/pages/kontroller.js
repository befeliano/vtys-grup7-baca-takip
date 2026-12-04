// Kontrol listesi.
import { esc, chip, fmtTarih, IKON, secenekler, yetkili } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';

export const BASLIK = 'Kontroller';
export async function render({ kok, sorgu, kullanici }) {
  const yazar = yetkili('kontrol', kullanici.rol);
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Kontroller</h1><p>Proje, montaj, periyodik ve sızdırmazlık kontrolleri.</p></div><span class="bosluk"></span>
    ${yazar ? `<a class="btn birincil" href="#/kontrol/yeni">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Yeni kontrol</a>` : ''}</div><div id="l"></div>`;
  listeKur({ kok: kok.querySelector('#l'), kaynak: 'v_kontrol_liste', aramaIpucu: 'Adres, müşteri veya rapor no…', sira: 'muayene_tarihi', artan: false, sorgu,
    tarih: { alan: 'muayene_tarihi', etiket: 'Muayene' },
    filtreler: [{ alan: 'durum', etiket: 'Durum', secenekler: secenekler('kontrol_durumu') }, { alan: 'kontrol_turu', etiket: 'Tür', secenekler: secenekler('kontrol_turu') },
      { alan: 'sonuc', etiket: 'Sonuç', secenekler: secenekler('kontrol_sonucu') }],
    sutunlar: [
      { baslik: 'Kontrol', hucre: s => `${chip('kontrol_turu', s.kontrol_turu, 'mavi')}${s.revizyon_mu ? ' <span class="etiket mor">Revizyon</span>' : ''}<div style="margin-top:3px"><b>${esc(s.adres_ham)}</b></div><div class="muted kucuk">${esc(s.ilce_adi)}</div>` },
      { baslik: 'Müşteri', alan: 'musteri_adi' },
      { baslik: 'Tarih', hucre: s => fmtTarih(s.muayene_tarihi) },
      { baslik: 'Yapan / Onaylayan', hucre: s => `${esc(s.yapan)}<div class="muted kucuk">${esc(s.onaylayan || '—')}</div>` },
      { baslik: 'Rapor', hucre: s => s.rapor_no ? `<a href="#/rapor/${s.rapor_id}">${esc(s.rapor_no)}</a>${s.rapor_durumu === 'TASLAK' ? ' ' + chip('rapor_durumu', 'TASLAK') : ''}` : '<span class="faint">—</span>' },
      { baslik: 'Durum', hucre: s => s.durum === 'TAMAMLANDI' ? chip('kontrol_sonucu', s.sonuc) : chip('kontrol_durumu', s.durum) },
    ], git: s => '#/kontrol/' + s.kontrol_id,
    disaAktar: { ad: 'kontroller', satir: s => ({ 'Kontrol No': s.kontrol_id, 'Tür': s.kontrol_turu, 'Adres': s.adres_ham, 'İlçe': s.ilce_adi, 'Müşteri': s.musteri_adi, 'Tarih': s.muayene_tarihi, 'Yapan': s.yapan, 'Onaylayan': s.onaylayan, 'Rapor No': s.rapor_no, 'Durum': s.durum, 'Sonuç': s.sonuc }) } });
}
