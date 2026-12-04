// Baca listesi (arama: adres, tesisat/abone no).
import { esc, chip, fmtTarih, fmtSayi, etiket } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';

export const BASLIK = 'Bacalar';
export async function render({ kok, sorgu }) {
  kok.innerHTML = '<div class="sayfa-baslik"><div><h1>Bacalar</h1><p>Adres, tesisat veya abone numarasıyla arayın. Yeni baca eklemek için önce binayı açın.</p></div></div><div id="l"></div>';
  listeKur({ kok: kok.querySelector('#l'), kaynak: 'v_baca_ozet', aramaIpucu: 'Adres, tesisat no, abone no…', sira: 'baca_id', artan: false, sorgu,
    filtreler: [{ alan: 'baca_statusu', etiket: 'Durum', secenekler: [['YENI', 'Yeni'], ['MEVCUT', 'Mevcut']] }, { alan: 'yakma_tertibati', etiket: 'Tertibat', secenekler: [['B_TIPI', 'B tipi'], ['C_TIPI', 'C tipi']] },
      { alan: 'aktif_mi', etiket: 'Kayıt', secenekler: [['true', 'Aktif'], ['false', 'Pasif']], varsayilan: 'true' }],
    sutunlar: [
      { baslik: 'Baca', hucre: s => `<a href="#/baca/${s.baca_id}"><b>${esc(s.baca_tanimi || 'Baca #' + s.baca_id)}</b></a><div class="muted kucuk">${esc(s.adres_ham)}</div>` },
      { baslik: 'Tesisat', alan: 'tesisat_no' },
      { baslik: 'Tertibat', hucre: s => `${etiket('yakma_tertibati', s.yakma_tertibati)} · ${etiket('baca_konumu', s.baca_konumu)}` },
      { baslik: 'Güç (kcal/h)', sinif: 'sag num', hucre: s => s.toplam_kcal_h ? fmtSayi(s.toplam_kcal_h, 0) : '—' },
      { baslik: 'Son rapor', sinif: 'sag', hucre: s => s.son_rapor_tarihi ? fmtTarih(s.son_rapor_tarihi) : '—' },
      { baslik: 'Durum', hucre: s => chip('baca_statusu', s.baca_statusu) },
    ], git: s => '#/baca/' + s.baca_id,
    disaAktar: { ad: 'bacalar', satir: s => ({ 'Baca No': s.baca_id, 'Tanım': s.baca_tanimi, 'Adres': s.adres_ham, 'İlçe': s.ilce_adi, 'Tesisat No': s.tesisat_no, 'Abone No': s.abone_no, 'Tertibat': s.yakma_tertibati, 'Konum': s.baca_konumu, 'Durum': s.baca_statusu, 'Toplam kcal/h': s.toplam_kcal_h, 'Son Rapor': s.son_rapor_tarihi }) } });
}
