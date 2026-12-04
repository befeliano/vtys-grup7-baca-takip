// Firma ve personel yönetimi (MYK bilgileri, onay yetkisi).
import { esc, $, $$, chip, chipMetin, fmtTarih, secenekler, etiket, IKON, toast, yetkili } from '../lib/ui.js';
import { listeKur } from '../lib/liste.js';
import { ekle, guncelle } from '../data/api.js';
import { formPenceresi, firmalar, onbellekTemizle } from '../lib/ortak.js';

export const BASLIK = 'Firma ve personel';

async function firmaFormAc(kayit = null) {
  const alanlar = [
    { ad: 'unvan', etiket: 'Unvan', tip: 'metin', zorunlu: true, s: 4, max: 200 }, { ad: 'firma_turu', etiket: 'Tür', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('firma_turu') },
    { ad: 'vergi_no', etiket: 'Vergi no', tip: 'metin', s: 2, max: 10, yardim: '10 hane' }, { ad: 'telefon', etiket: 'Telefon', tip: 'tel', s: 2 }, { ad: 'eposta', etiket: 'E-posta', tip: 'eposta', s: 2 },
    { ad: 'adres', etiket: 'Adres', tip: 'uzunmetin', s: 6 }, { ad: 'aktif_mi', etiket: 'Aktif', tip: 'onay', s: 6, varsayilan: true }];
  const r = await formPenceresi({ baslik: kayit ? 'Firmayı düzenle' : 'Yeni firma', alanlar, kayit: kayit || { aktif_mi: true }, genis: true,
    kaydet: v => kayit ? guncelle('firma', 'firma_id', kayit.firma_id, v) : ekle('firma', { ...v, unvan_normalize: '' }) });
  if (r) onbellekTemizle('firma'); return r;
}
async function personelFormAc(kayit = null) {
  const f = await firmalar();
  const alanlar = [
    { ad: 'firma_id', etiket: 'Firma', tip: 'secim', zorunlu: true, s: 6, secenekler: f.map(x => [x.firma_id, x.unvan]) },
    { ad: 'ad', etiket: 'Ad', tip: 'metin', zorunlu: true, s: 2, max: 50 }, { ad: 'soyad', etiket: 'Soyad', tip: 'metin', zorunlu: true, s: 2, max: 50 }, { ad: 'unvan', etiket: 'Unvan', tip: 'metin', s: 2, max: 80 },
    { ad: 'telefon', etiket: 'Telefon', tip: 'tel', s: 2 }, { ad: 'eposta', etiket: 'E-posta', tip: 'eposta', s: 4 },
    { ad: 'myk_seviye', etiket: 'MYK seviyesi', tip: 'secim', zorunlu: true, s: 2, secenekler: secenekler('myk_seviye'), varsayilan: 'YOK' },
    { ad: 'myk_belge_no', etiket: 'MYK belge no', tip: 'metin', s: 2, max: 30, yardim: 'Seviye seçiliyse zorunlu.' }, { ad: 'myk_belge_gecerlilik', etiket: 'Belge geçerlilik', tip: 'tarih', s: 2 },
    { ad: 'onay_yetkisi', etiket: 'Rapor onay yetkisi var', tip: 'onay', s: 3, yardim: 'Raporları onaylayabilecek mühendis.' }, { ad: 'aktif_mi', etiket: 'Aktif', tip: 'onay', s: 3, varsayilan: true }];
  const r = await formPenceresi({ baslik: kayit ? 'Personeli düzenle' : 'Yeni personel', alanlar, kayit: kayit || { aktif_mi: true, myk_seviye: 'YOK' }, genis: true,
    kaydet: v => kayit ? guncelle('personel', 'personel_id', kayit.personel_id, v) : ekle('personel', v) });
  if (r) onbellekTemizle('personel'); return r;
}

export async function render({ kok, sorgu, kullanici }) {
  const yazar = yetkili('firmaEkle', kullanici.rol), duzenler = yetkili('firmaGuncelle', kullanici.rol);
  let sekme = sorgu.get('sekme') === 'firma' ? 'firma' : 'personel';
  kok.innerHTML = `<div class="sayfa-baslik"><div><h1>Firma ve personel</h1><p>MYK belge geçerlilikleri ve onay yetkileri burada tutulur.</p></div><span class="bosluk"></span>
    ${yazar ? `<button class="btn" id="firma-ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Firma</button><button class="btn birincil" id="personel-ekle">${IKON.arti.replace('<svg', '<svg width="16" height="16"')} Personel</button>` : ''}</div>
    <div class="sekmeler"><button class="sekme" data-s="personel">Personel</button><button class="sekme" data-s="firma">Firmalar</button></div><div id="ic"></div>`;
  const ciz = () => {
    $$('.sekme', kok).forEach(b => b.classList.toggle('aktif', b.dataset.s === sekme));
    const k = $('#ic', kok);
    if (sekme === 'personel') listeKur({ kok: k, kaynak: 'v_personel_liste', aramaAlani: null, sira: 'ad', artan: true, limit: 50, sorgu, aramaIpucu: '',
      filtreler: [{ alan: 'aktif_mi', etiket: 'Kayıt', secenekler: [['true', 'Aktif'], ['false', 'Pasif']], varsayilan: 'true' }, { alan: 'myk_seviye', etiket: 'MYK', secenekler: secenekler('myk_seviye') }],
      sutunlar: [{ baslik: 'Personel', hucre: s => `<b>${esc(s.ad)} ${esc(s.soyad)}</b><div class="kucuk muted">${esc(s.unvan || '')}</div>` }, { baslik: 'Firma', alan: 'firma' },
        { baslik: 'MYK', hucre: s => s.myk_seviye === 'YOK' ? '<span class="faint">—</span>' : `${esc(etiket('myk_seviye', s.myk_seviye))}<div class="kucuk ${s.myk_suresi_dolmus ? '' : 'muted'}" style="${s.myk_suresi_dolmus ? 'color:var(--kirmizi);font-weight:600' : ''}">${esc(s.myk_belge_no || '')} · ${s.myk_belge_gecerlilik ? fmtTarih(s.myk_belge_gecerlilik) : ''}${s.myk_suresi_dolmus ? ' (süresi dolmuş)' : ''}</div>` },
        { baslik: 'Onay yetkisi', hucre: s => s.onay_yetkisi ? chipMetin('Var', 'yesil') : '<span class="faint">—</span>' }, { baslik: 'İletişim', hucre: s => `${esc(s.telefon || '')}<div class="kucuk muted">${esc(s.eposta || '')}</div>` },
        { baslik: '', sinif: 'sag', hucre: s => duzenler ? `<button class="btn kucuk" data-p="${s.personel_id}">Düzenle</button>` : '' }],
      yuklendi: (satirlar) => $$('[data-p]', k).forEach(b => b.onclick = async () => { const tam = satirlar.find(x => x.personel_id == b.dataset.p); if (await personelFormAc(tam)) ciz(); }),
      disaAktar: { ad: 'personel', satir: s => ({ 'Ad': s.ad, 'Soyad': s.soyad, 'Firma': s.firma, 'Unvan': s.unvan, 'MYK': s.myk_seviye, 'Belge No': s.myk_belge_no, 'Geçerlilik': s.myk_belge_gecerlilik, 'Onay Yetkisi': s.onay_yetkisi }) } });
    else listeKur({ kok: k, kaynak: 'firma', aramaAlani: 'unvan_normalize', aramaIpucu: 'Firma unvanı ara…', sira: 'unvan', artan: true, sorgu,
      filtreler: [{ alan: 'firma_turu', etiket: 'Tür', secenekler: secenekler('firma_turu') }],
      sutunlar: [{ baslik: 'Firma', hucre: s => `<b>${esc(s.unvan)}</b><div class="kucuk muted">${esc(s.adres || '')}</div>` }, { baslik: 'Tür', hucre: s => chip('firma_turu', s.firma_turu, 'mavi') },
        { baslik: 'Vergi no', alan: 'vergi_no' }, { baslik: 'İletişim', hucre: s => `${esc(s.telefon || '')}<div class="kucuk muted">${esc(s.eposta || '')}</div>` },
        { baslik: '', sinif: 'sag', hucre: s => duzenler ? `<button class="btn kucuk" data-f="${s.firma_id}">Düzenle</button>` : '' }],
      yuklendi: (satirlar) => $$('[data-f]', k).forEach(b => b.onclick = async () => { if (await firmaFormAc(satirlar.find(x => x.firma_id == b.dataset.f))) ciz(); }),
      disaAktar: { ad: 'firmalar', satir: s => ({ 'Unvan': s.unvan, 'Tür': s.firma_turu, 'Vergi No': s.vergi_no, 'Telefon': s.telefon, 'E-posta': s.eposta, 'Adres': s.adres }) } });
  };
  $$('.sekme', kok).forEach(b => b.onclick = () => { sekme = b.dataset.s; ciz(); });
  $('#firma-ekle')?.addEventListener('click', async () => { if (await firmaFormAc()) { sekme = 'firma'; ciz(); } });
  $('#personel-ekle')?.addEventListener('click', async () => { if (await personelFormAc()) { sekme = 'personel'; ciz(); } });
  ciz();
}
