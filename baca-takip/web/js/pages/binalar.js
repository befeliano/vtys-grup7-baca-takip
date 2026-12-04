// Müşteri ve bina listeleri (iki sekme), yeni bina / müşteri ekleme.
import { esc, $, $$, chip, fmtTarih, IKON, yetkili } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';
import { binaFormAc, musteriFormAc } from '../lib/ortak.js';

export const BASLIK = 'Müşteri ve bina';

export async function render({ kok, sorgu, kullanici, git }) {
  const yazar = yetkili('kayit', kullanici.rol);
  let sekme = sorgu.get('sekme') === 'musteri' ? 'musteri' : 'bina';
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Müşteri ve bina</h1><p>Bina adresleri tekilleştirilir: benzer adres girilirse sistem uyarır.</p></div><span class="bosluk"></span>
      ${yazar ? `<button class="btn" id="musteri-ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Müşteri</button><button class="btn birincil" id="bina-ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Bina</button>` : ''}</div>
    <div class="sekmeler"><button class="sekme" data-s="bina">Binalar</button><button class="sekme" data-s="musteri">Müşteriler</button></div><div id="sekme-icerik"></div>`;
  const ciz = () => {
    $$('.sekme', kok).forEach(b => b.classList.toggle('aktif', b.dataset.s === sekme));
    const k = $('#sekme-icerik', kok);
    if (sekme === 'bina') listeKur({ kok: k, kaynak: 'v_bina_ozet', aramaIpucu: 'Adres, mahalle, bina adı veya ilçe ara…', sira: 'adres_ham', artan: true, sorgu,
      filtreler: [{ alan: 'aktif_mi', etiket: 'Durum', secenekler: [['true', 'Aktif'], ['false', 'Pasif']], varsayilan: 'true' }],
      sutunlar: [
        { baslik: 'Adres', hucre: s => `<a href="#/bina/${s.bina_id}"><b>${esc(s.adres_ham)}</b></a>${s.bina_adi ? `<div class="muted kucuk">${esc(s.bina_adi)}</div>` : ''}` },
        { baslik: 'İlçe / İl', hucre: s => `${esc(s.ilce_adi)} <span class="muted">/ ${esc(s.il_adi)}</span>` },
        { baslik: 'Baca', sinif: 'sag num', alan: 'baca_sayisi' },
        { baslik: 'Son rapor', sinif: 'sag', hucre: s => s.son_rapor_tarihi ? fmtTarih(s.son_rapor_tarihi) : '<span class="faint">—</span>' },
        { baslik: '', hucre: s => s.aktif_mi ? '' : chip('kullanici_durum', 'PASIF') },
      ], git: s => '#/bina/' + s.bina_id, bos: 'Eşleşen bina yok.',
      disaAktar: { ad: 'binalar', satir: s => ({ 'Bina No': s.bina_id, 'İl': s.il_adi, 'İlçe': s.ilce_adi, 'Mahalle': s.mahalle, 'Cadde/Sokak': s.cadde_sokak, 'Dış Kapı': s.dis_kapi_no, 'İç Kapı': s.ic_kapi_no, 'Bina Adı': s.bina_adi, 'Baca Sayısı': s.baca_sayisi, 'Son Rapor': s.son_rapor_tarihi }) } });
    else listeKur({ kok: k, kaynak: 'musteri', aramaAlani: 'ad_normalize', aramaIpucu: 'Müşteri adı ara…', sira: 'ad_unvan', artan: true, sorgu,
      filtreler: [{ alan: 'musteri_tipi', etiket: 'Tür', secenekler: [['SAHIS', 'Şahıs'], ['KURUM', 'Kurum']] }],
      sutunlar: [
        { baslik: 'Ad / Unvan', hucre: s => `<b>${esc(s.ad_unvan)}</b>` },
        { baslik: 'Tür', hucre: s => chip('musteri_tipi', s.musteri_tipi, 'mavi') },
        { baslik: 'Telefon', alan: 'telefon' }, { baslik: 'E-posta', alan: 'eposta' },
        { baslik: '', sinif: 'sag', hucre: s => yazar ? `<button class="btn kucuk" data-duzenle="${s.musteri_id}">Düzenle</button>` : '' },
      ], bos: 'Eşleşen müşteri yok.',
      yuklendi: (satirlar) => $$('[data-duzenle]', k).forEach(b => b.onclick = async () => { const r = await musteriFormAc(satirlar.find(x => x.musteri_id == b.dataset.duzenle)); if (r) ciz(); }),
      disaAktar: { ad: 'musteriler', satir: s => ({ 'Ad/Unvan': s.ad_unvan, 'Tür': s.musteri_tipi, 'Telefon': s.telefon, 'E-posta': s.eposta }) } });
  };
  $$('.sekme', kok).forEach(b => b.onclick = () => { sekme = b.dataset.s; ciz(); });
  $('#bina-ekle')?.addEventListener('click', async () => { const b = await binaFormAc(); if (b) git('/bina/' + b.bina_id); });
  $('#musteri-ekle')?.addEventListener('click', async () => { const m = await musteriFormAc(); if (m) { sekme = 'musteri'; ciz(); } });
  ciz();
}
