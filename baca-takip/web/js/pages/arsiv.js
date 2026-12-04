// Rapor arşivi: arama, filtre, dışa aktarım.
import { esc, chip, fmtTarih, secenekler } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';

export const BASLIK = 'Raporlar ve arşiv';
export async function render({ kok, sorgu }) {
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Raporlar ve arşiv</h1><p>Sistemde üretilen ve geçmişten aktarılan tüm raporlar. Dönem ve talep kaynağı seçip Excel'e aktararak gaz dağıtım şirketine dönemsel liste hazırlanabilir (FR-58).</p></div>
    <span class="bosluk"></span><a class="btn" href="#/arsiv?talep_kaynagi=GAZ_DAGITIM&durum=ONAYLANDI">Esgaz dönemsel listesi</a></div><div id="l"></div>`;
  listeKur({ kok: kok.querySelector('#l'), kaynak: 'v_rapor_liste', aramaIpucu: 'Adres, müşteri, rapor no, tesisat, personel, firma…', sira: 'rapor_tarihi', artan: false, sorgu,
    tarih: { alan: 'rapor_tarihi', etiket: 'Dönem' },
    filtreler: [{ alan: 'rapor_tipi', etiket: 'Tür', secenekler: secenekler('rapor_tipi') }, { alan: 'durum', etiket: 'Durum', secenekler: secenekler('rapor_durumu') },
      { alan: 'sonuc', etiket: 'Sonuç', secenekler: secenekler('kontrol_sonucu') }, { alan: 'kaynak', etiket: 'Kaynak', secenekler: secenekler('rapor_kaynagi') },
      { alan: 'talep_kaynagi', etiket: 'Talep', secenekler: secenekler('talep_kaynagi') }],
    sutunlar: [
      { baslik: 'Rapor', hucre: s => `<a href="#/rapor/${s.rapor_id}"><b>${esc(s.rapor_no)}</b></a>${s.revizyon_no ? ` <span class="etiket mor">Rev.${s.revizyon_no}</span>` : ''}<div class="kucuk muted">${esc(({ RPR001: 'Proje', RPR002: 'Montaj', RPR003: 'Periyodik', RPR004: 'Sızdırmazlık' })[s.rapor_tipi])}</div>` },
      { baslik: 'Adres', hucre: s => `${esc(s.adres_ham)}<div class="kucuk muted">${esc(s.ilce_adi)} · ${esc(s.musteri_adi)}</div>` },
      { baslik: 'Tarih', hucre: s => fmtTarih(s.rapor_tarihi) },
      { baslik: 'Hazırlayan / Onaylayan', hucre: s => `${esc(s.yapan)}<div class="kucuk muted">${esc(s.onaylayan || '—')}</div>` },
      { baslik: 'Durum', hucre: s => `${chip('rapor_durumu', s.durum)} ${s.durum === 'ONAYLANDI' || s.sonuc ? chip('kontrol_sonucu', s.sonuc) : ''} ${s.kaynak === 'ARSIV' ? chip('rapor_kaynagi', 'ARSIV') : ''}` },
    ], git: s => '#/rapor/' + s.rapor_id,
    disaAktar: { ad: 'raporlar', satir: s => ({ 'Rapor No': s.rapor_no, 'Revizyon': s.revizyon_no, 'Tür': s.rapor_tipi, 'Tarih': s.rapor_tarihi, 'Durum': s.durum, 'Sonuç': s.sonuc, 'İl': s.il_adi, 'İlçe': s.ilce_adi, 'Adres': s.adres_ham, 'Müşteri': s.musteri_adi, 'Tesisat No': s.tesisat_no, 'Toplam Isıl Güç (kcal/h)': s.toplam_kcal_h, 'Talep Kaynağı': s.talep_kaynagi, 'Talep Eden Firma': s.talep_eden_firma,
      'Montajcı Firma': s.montajci_firma, 'Hazırlayan': s.yapan, 'Onaylayan': s.onaylayan, 'Kaynak': s.kaynak }) } });
}
