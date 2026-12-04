// Sık kullanılan referans listeleri (önbellekli) ve ortak form pencereleri.
import { liste, rpc, ekle, guncelle, tablo, ac } from '../data/api.js';
import { esc, modal, formHtml, formOku, formDogrula, toast, secenekler, etiket, $ } from './ui.js';

const onb = new Map();
const al = (ad, getir) => { if (!onb.has(ad)) onb.set(ad, getir().catch(e => { onb.delete(ad); throw e; })); return onb.get(ad); };
export const onbellekTemizle = (...adlar) => (adlar.length ? adlar : [...onb.keys()]).forEach(a => onb.delete(a));
const hepsi = (t, sira, sec = '*', filtre) => liste(t, { sec, sira, limit: 1000, say: false, filtre }).then(r => r.satirlar);

export const iller = () => al('il', () => hepsi('il', 'il_id'));
export const ilceler = () => al('ilce', () => hepsi('ilce', 'ilce_adi'));
export const firmalar = () => al('firma', () => hepsi('firma', 'unvan', '*', q => q.eq('aktif_mi', true)));
export const personeller = () => al('personel', () => hepsi('v_personel_liste', 'ad', '*', q => q.eq('aktif_mi', true)));
export const standartlar = () => al('standart', () => hepsi('standart', 'standart_id', '*', q => q.eq('aktif_mi', true)));
export const maddeler = () => al('madde', () => hepsi('kontrol_maddesi', 'sira_no', '*', q => q.eq('aktif_mi', true)));
export const notSablonlari = () => al('not', () => hepsi('not_sablonu', 'not_id', '*', q => q.eq('aktif_mi', true)));
export const parametreler = () => al('param', () => hepsi('sistem_parametresi', 'parametre_adi'));

// ---------- müşteri formu ----------
export const MUSTERI_ALANLARI = [
  { ad: 'musteri_tipi', etiket: 'Tür', tip: 'secim', secenekler: secenekler('musteri_tipi'), zorunlu: true, s: 2, varsayilan: 'SAHIS' },
  { ad: 'ad_unvan', etiket: 'Ad soyad / Unvan', tip: 'metin', zorunlu: true, s: 4, max: 200 },
  { ad: 'telefon', etiket: 'Telefon', tip: 'tel', s: 3, placeholder: '05xx xxx xx xx', yardim: 'Boşluk ve +90 yazabilirsiniz, otomatik düzeltilir.' },
  { ad: 'eposta', etiket: 'E-posta', tip: 'eposta', s: 3, yardim: 'Periyodik kontrol hatırlatmaları bu adrese gider.' },
];
export function musteriFormAc(kayit = null) {
  return new Promise(res => {
    const m = modal({ baslik: kayit ? 'Müşteriyi düzenle' : 'Yeni müşteri', govde: formHtml(MUSTERI_ALANLARI, kayit || {}),
      butonlar: [{ etiket: 'Vazgeç', tikla: () => { res(null); } }, { etiket: 'Kaydet', sinif: 'birincil', tikla: async (mm) => {
        if (!formDogrula(mm.govde)) return false;
        const v = formOku(mm.govde, MUSTERI_ALANLARI);
        const s = kayit ? await guncelle('musteri', 'musteri_id', kayit.musteri_id, v) : await ekle('musteri', { ...v, ad_normalize: '' });
        toast('Müşteri kaydedildi.', 'basari'); res(s);
      } }] });
    m.el.addEventListener('mousedown', e => { if (e.target === m.el) res(null); });
  });
}

// ---------- bina formu (benzer bina uyarısıyla) ----------
export async function binaFormAc(kayit = null) {
  const [il_, ilce_] = await Promise.all([iller(), ilceler()]);
  const varsIlce = kayit ? ilce_.find(x => x.ilce_id === kayit.ilce_id) : null;
  const varsIl = varsIlce ? varsIlce.il_id : 26;
  const alanlar = [
    { ad: 'il_id', etiket: 'İl', tip: 'secim', zorunlu: true, s: 2, secenekler: il_.map(x => [x.il_id, x.il_adi]), varsayilan: varsIl },
    { ad: 'ilce_id', etiket: 'İlçe', tip: 'secim', zorunlu: true, s: 2, secenekler: [] },
    { ad: 'mahalle', etiket: 'Mahalle', tip: 'metin', zorunlu: true, s: 2, max: 100 },
    { ad: 'cadde_sokak', etiket: 'Cadde / sokak', tip: 'metin', s: 3, max: 150 },
    { ad: 'dis_kapi_no', etiket: 'Dış kapı no', tip: 'metin', s: 1, max: 10 },
    { ad: 'ic_kapi_no', etiket: 'İç kapı / daire', tip: 'metin', s: 2, max: 10 },
    { ad: 'bina_adi', etiket: 'Bina / site adı', tip: 'metin', s: 4, max: 150 },
    { ad: 'rakim', etiket: 'Rakım (m)', tip: 'sayi', s: 2, min: 0, max: 5200, step: 1, yardim: 'Çekiş hesabında kullanılır.' },
  ];
  return new Promise(res => {
    const govde = document.createElement('div');
    govde.innerHTML = formHtml(alanlar, kayit || {}) + '<div id="benzer" style="margin-top:12px"></div>';
    const m = modal({ baslik: kayit ? 'Binayı düzenle' : 'Yeni bina', govde, genis: true, butonlar: [
      { etiket: 'Vazgeç', tikla: () => { res(null); } },
      { etiket: 'Kaydet', sinif: 'birincil', tikla: async (mm) => {
        if (!formDogrula(govde)) return false;
        const v = formOku(govde, alanlar); delete v.il_id;
        if (!kayit && govde.querySelector('#benzer-onay') && !govde.querySelector('#benzer-onay').checked) { toast('Benzer bina olduğunu onaylayın veya listedeki binayı seçin.', 'uyari'); return false; }
        const s = kayit ? await guncelle('bina', 'bina_id', kayit.bina_id, v) : await ekle('bina', v);
        toast('Bina kaydedildi.', 'basari'); res(s);
      } }] });
    m.el.addEventListener('mousedown', e => { if (e.target === m.el) res(null); });
    const ilSel = $('[name=il_id]', govde), ilceSel = $('[name=ilce_id]', govde);
    const ilceDoldur = () => {
      const sec = ilceSel.value || kayit?.ilce_id;
      const liste_ = ilce_.filter(x => String(x.il_id) === ilSel.value);
      ilceSel.innerHTML = liste_.length ? `<option value="">Seçin…</option>` + liste_.map(x => `<option value="${x.ilce_id}" ${String(x.ilce_id) === String(sec) ? 'selected' : ''}>${esc(x.ilce_adi)}</option>`).join('')
        : '<option value="">(bu ile ilçe eklenmemiş; Tanımlar > İlçeler)</option>';
    };
    ilceDoldur(); ilSel.onchange = () => { ilceSel.value = ''; ilceDoldur(); denetle(); };
    let sayac = 0;
    const denetle = async () => {
      const v = formOku(govde, alanlar); const kutu = $('#benzer', govde); const s = ++sayac;
      if (!v.ilce_id || !v.mahalle) { kutu.innerHTML = ''; return; }
      try {
        const r = (await rpc('fn_benzer_bina_bul', { p_ilce_id: Number(v.ilce_id), p_mahalle: v.mahalle, p_cadde: v.cadde_sokak, p_dis: v.dis_kapi_no, p_ic: v.ic_kapi_no }))
          .filter(x => !kayit || x.bina_id !== kayit.bina_id);
        if (s !== sayac) return;
        kutu.innerHTML = r.length ? `<div class="kopya-uyari"><b>Benzer ${r.length} bina kayıtlı.</b> Aynı bina ise tekrar eklemeyin:
          <ul>${r.map(x => `<li><a href="#/bina/${x.bina_id}" target="_blank">${esc(x.adres_ham)}</a>${x.bina_adi ? ' · ' + esc(x.bina_adi) : ''} — benzerlik %${Math.round(x.skor * 100)}</li>`).join('')}</ul>
          ${kayit ? '' : '<label class="onay-kutu" style="margin-top:8px"><input type="checkbox" id="benzer-onay"> Bunlardan farklı, yeni bir bina olduğunu onaylıyorum</label>'}</div>` : '';
      } catch { /* sessiz */ }
    };
    const dby = (() => { let t; return () => { clearTimeout(t); t = setTimeout(denetle, 350); }; })();
    ['mahalle', 'cadde_sokak', 'dis_kapi_no', 'ic_kapi_no', 'ilce_id'].forEach(n => $(`[name=${n}]`, govde).addEventListener('input', dby));
    $('[name=ilce_id]', govde).addEventListener('change', dby);
    if (kayit) denetle();
  });
}

/** Genel amaçlı kayıt formu penceresi. kaydet(değerler) → kaydedilen kayıt; vazgeçilirse null döner. */
export function formPenceresi({ baslik, alanlar, kayit = {}, kaydet, genis = false, ek = '', kur }) {
  return new Promise(res => {
    const govde = document.createElement('div');
    govde.innerHTML = formHtml(alanlar, kayit) + ek;
    const m = modal({ baslik, govde, genis, butonlar: [
      { etiket: 'Vazgeç', tikla: () => { res(null); } },
      { etiket: 'Kaydet', sinif: 'birincil', tikla: async () => {
        if (!formDogrula(govde)) return false;
        const s = await kaydet(formOku(govde, alanlar), govde); toast('Kaydedildi.', 'basari'); res(s ?? true);
      } }] });
    m.el.addEventListener('mousedown', e => { if (e.target === m.el) res(null); });
    kur?.(govde);
  });
}

export const adSoyad = p => p ? `${p.ad} ${p.soyad}` : '';
export { etiket };
