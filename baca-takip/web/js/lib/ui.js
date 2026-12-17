// Ortak arayüz yardımcıları: kaçış, biçimlendirme, form, tablo, modal, bildirim.
export const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
export const $ = (s, k = document) => k.querySelector(s);
export const $$ = (s, k = document) => [...k.querySelectorAll(s)];
export const bekle = ms => new Promise(r => setTimeout(r, ms));
// SQL'deki fn_tr_sade ile aynı: aksan/büyük-küçük harf duyarsız arama anahtarı
export const trSade = s => String(s ?? '').replace(/[İIıÇçĞğÖöŞşÜüÂâÎîÛû]/g, c => 'iiiccggoossuuaaiiuu'['İIıÇçĞğÖöŞşÜüÂâÎîÛû'.indexOf(c)])
  .toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();
export function debounce(fn, ms = 250) { let t; return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); }; }

// ---------- etiketler (ENUM → Türkçe) ----------
export const ETIKET = {
  kontrol_turu: { PROJE: 'Proje kontrolü', MONTAJ: 'Montaj kontrolü', PERIYODIK: 'Periyodik kontrol', SIZDIRMAZLIK: 'Sızdırmazlık testi' },
  rapor_tipi: { RPR001: 'Proje raporu', RPR002: 'Montaj raporu', RPR003: 'Periyodik rapor', RPR004: 'Sızdırmazlık raporu' },
  kontrol_sonucu: { UYGUN: 'Uygun', UYGUN_DEGIL: 'Uygun değil' },
  kontrol_durumu: { ACIK: 'Açık', TAMAMLANDI: 'Tamamlandı', IPTAL: 'İptal' },
  rapor_durumu: { TASLAK: 'Taslak', ONAYLANDI: 'Onaylandı', GECERSIZ: 'Geçersiz' },
  rapor_kaynagi: { SISTEM: 'Sistem', ARSIV: 'Arşiv aktarımı' },
  talep_kaynagi: { GAZ_DAGITIM: 'Gaz dağıtım şirketi', SAHSI: 'Şahsi', MONTAJ_FIRMASI: 'Montaj firması' },
  musteri_tipi: { SAHIS: 'Şahıs', KURUM: 'Kurum' },
  firma_turu: { MUAYENE: 'Muayene kuruluşu', IMALAT: 'İmalatçı', MONTAJ: 'Montajcı', IMALAT_MONTAJ: 'İmalatçı + montajcı', GAZ_DAGITIM: 'Gaz dağıtım', DIGER: 'Diğer' },
  myk_seviye: { YOK: 'Yok', SEVIYE_3: 'Seviye 3', SEVIYE_4: 'Seviye 4' },
  kullanici_rol: { YONETICI: 'Yönetici', MUAYENE_MUHENDISI: 'Muayene mühendisi', ONAY_MUHENDISI: 'Onay mühendisi', BURO: 'Büro' },
  kullanici_durum: { BEKLIYOR: 'Onay bekliyor', AKTIF: 'Aktif', RED: 'Reddedildi', PASIF: 'Pasif' },
  yakma_tertibati: { B_TIPI: 'B tipi', C_TIPI: 'C tipi' },
  baca_konumu: { BINA_ICI: 'Bina içi', BINA_DISI: 'Bina dışı', SAFT_ICI: 'Şaft içi' },
  baca_statusu: { YENI: 'Yeni', MEVCUT: 'Mevcut' },
  yakit_turu: { DOGALGAZ: 'Doğal gaz', LPG: 'LPG', SIVI_YAKIT: 'Sıvı yakıt', KATI_YAKIT: 'Katı yakıt' },
  isil_guc_birim: { KW: 'kW', KCAL_H: 'kcal/h' },
  brulor_tipi: { YOGUSMALI: 'Yoğuşmalı', ATMOSFERIK: 'Atmosferik', UFLEMELI: 'Üflemeli', DIGER: 'Diğer' },
  hat_tipi: { YATAY: 'Yatay', DIKEY: 'Dikey' },
  direnc_tipi: { DIRSEK_90: '90° dirsek', DIRSEK_45: '45° dirsek', DIRSEK_30: '30° dirsek', DIRSEK_15: '15° dirsek', T_PARCASI_87: '87° T parçası', T_PARCASI_90: '90° T parçası', REDUKSIYON: 'Redüksiyon', DIGER: 'Diğer' },
  madde_sonucu: { U: 'U', UD: 'U.D.', NU: 'N.U.' },
  hesap_standardi: { EN_13384_1: 'EN 13384-1', EN_13384_2: 'EN 13384-2' },
  guzergah: { BINA_ICINDE: 'Bina içinde', BINA_DISINDA: 'Bina dışında' },
  yuk_durumu: { TAM_YUK: 'Tam yük', KISMI_YUK: 'Kısmi yük' },
  madde_grubu: { MONTAJ_UYGUNLUK: 'Montaj uygunluğu', TEST_OLCUM: 'Test ve ölçüm' },
  kacak_birimi: { M3_H: 'm³/h', L_S_M2: 'l/(s·m²)' },
  aktarim_durumu: { BASARILI: 'Başarılı', HATALI: 'Hatalı', ELLE_ESLESTIRME_BEKLIYOR: 'Elle eşleştirme bekliyor' },
  eposta_durumu: { BEKLIYOR: 'Bekliyor', GONDERILDI: 'Gönderildi', HATA: 'Hata' },
  islem_turu: { INSERT: 'Ekleme', UPDATE: 'Güncelleme', DELETE: 'Silme' },
  dosya_turu: { HESAP_DOKUMU: 'Hesap dökümü', IMZALI_RAPOR: 'İmzalı rapor', FOTOGRAF: 'Fotoğraf', PROJE_CIZIMI: 'Proje çizimi', DIGER: 'Diğer' },
};
// Rol–erişim matrisi (Rapor Tablo 5.17, VG-99). Asıl engel veri tabanındaki RLS ve yordam denetimidir; bu yalnız arayüzde gösterim içindir.
export const YETKI = {
  kayit: ['YONETICI', 'MUAYENE_MUHENDISI', 'ONAY_MUHENDISI', 'BURO'],   // müşteri, bina, baca, cihaz, hat
  firmaEkle: ['YONETICI', 'BURO'], firmaGuncelle: ['YONETICI'],
  kontrol: ['MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'],                   // kontrol verisi, rapor oluşturma, revizyon
  onay: ['ONAY_MUHENDISI'],
  aktarim: ['BURO'],
};
export const yetkili = (is, rol) => YETKI[is].includes(rol);
export const etiket = (grup, d) => (d == null ? '' : ETIKET[grup]?.[d] ?? d);
export const secenekler = grup => Object.entries(ETIKET[grup]);
const TON = { UYGUN: 'yesil', UYGUN_DEGIL: 'turuncu', ACIK: 'mavi', TAMAMLANDI: 'yesil', IPTAL: 'etiket', TASLAK: 'mavi', ONAYLANDI: 'yesil', GECERSIZ: 'kirmizi',
  BEKLIYOR: 'turuncu', AKTIF: 'yesil', RED: 'kirmizi', PASIF: '', BASARILI: 'yesil', HATALI: 'kirmizi', ELLE_ESLESTIRME_BEKLIYOR: 'turuncu', GONDERILDI: 'yesil', HATA: 'kirmizi',
  YENI: 'mavi', MEVCUT: 'teal', ARSIV: 'mor', SISTEM: '' };
export const chip = (grup, d, ton) => d == null || d === '' ? '' : `<span class="etiket ${ton ?? TON[d] ?? ''}">${esc(etiket(grup, d))}</span>`;
export const chipMetin = (m, ton = '') => `<span class="etiket ${ton}">${esc(m)}</span>`;

// ---------- biçimlendirme ----------
const tarihFmt = new Intl.DateTimeFormat('tr-TR', { day: '2-digit', month: '2-digit', year: 'numeric' });
const zamanFmt = new Intl.DateTimeFormat('tr-TR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' });
export const fmtTarih = v => { if (!v) return ''; const d = new Date(String(v).length === 10 ? v + 'T00:00:00' : v); return isNaN(d) ? esc(v) : tarihFmt.format(d); };
export const fmtZaman = v => { if (!v) return ''; const d = new Date(v); return isNaN(d) ? esc(v) : zamanFmt.format(d); };
export const fmtSayi = (v, o = 2) => v == null || v === '' ? '' : Number(v).toLocaleString('tr-TR', { maximumFractionDigits: o });
export const bugun = () => new Date(new Date().getTime() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10);
export const adSoyadBas = s => (s || '?').split(/\s+/).map(x => x[0]).slice(0, 2).join('').toLocaleUpperCase('tr-TR');
export const uuid = () => (crypto.randomUUID ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, c => { const r = Math.random() * 16 | 0; return (c === 'x' ? r : (r & 0x3 | 0x8)).toString(16); }));

// ---------- bildirim ----------
export function toast(mesaj, tip = '', sure = 4200) {
  const k = document.getElementById('bildirimler'); if (!k) return;
  const e = document.createElement('div'); e.className = 'bildirim ' + tip; e.textContent = mesaj; k.appendChild(e);
  setTimeout(() => e.remove(), tip === 'hata' ? Math.max(sure, 6500) : sure);
}

// ---------- modal ----------
export function modal({ baslik, govde, butonlar = [], genis = false, kapatilabilir = true }) {
  const ortu = document.createElement('div'); ortu.className = 'modal-ortu';
  ortu.innerHTML = `<div class="modal ${genis ? 'genis' : ''}" role="dialog" aria-modal="true" aria-label="${esc(baslik)}">
    <div class="modal-ust"><h2>${esc(baslik)}</h2>${kapatilabilir ? '<button class="btn duz kucuk" data-kapat aria-label="Kapat">✕</button>' : ''}</div>
    <div class="modal-govde">${typeof govde === 'string' ? govde : ''}</div>
    <div class="modal-alt"></div></div>`;
  if (typeof govde !== 'string') $('.modal-govde', ortu).appendChild(govde);
  const alt = $('.modal-alt', ortu);
  const kapat = (sonuc) => { ortu.remove(); document.removeEventListener('keydown', esc_); return sonuc; };
  const esc_ = e => { if (e.key === 'Escape' && kapatilabilir) kapat(); };
  document.addEventListener('keydown', esc_);
  const nesne = { el: ortu, kapat, govde: $('.modal-govde', ortu) };
  butonlar.forEach(b => {
    const bt = document.createElement('button'); bt.className = 'btn ' + (b.sinif || ''); bt.textContent = b.etiket;
    bt.onclick = async () => {
      if (!b.tikla) return kapat();
      bt.disabled = true;
      try { const s = await b.tikla(nesne); if (s !== false) kapat(); } catch (e) { toast(e.message, 'hata'); } finally { bt.disabled = false; }
    };
    alt.appendChild(bt);
  });
  if (!butonlar.length) alt.remove();
  ortu.addEventListener('mousedown', e => { if (e.target === ortu && kapatilabilir) kapat(); });
  $('[data-kapat]', ortu)?.addEventListener('click', () => kapat());
  document.body.appendChild(ortu);
  const ilk = $('input:not([type=hidden]),select,textarea', ortu); if (ilk) setTimeout(() => ilk.focus(), 30);
  return nesne;
}
export function onayla(mesaj, { evet = 'Onayla', hayir = 'Vazgeç', tehlike = false, baslik = 'Emin misiniz?' } = {}) {
  return new Promise(res => {
    const m = modal({ baslik, govde: `<p style="margin:4px 0 8px">${esc(mesaj)}</p>`, kapatilabilir: true,
      butonlar: [{ etiket: hayir, tikla: () => { res(false); } }, { etiket: evet, sinif: tehlike ? 'tehlike' : 'birincil', tikla: () => { res(true); } }] });
    m.el.addEventListener('mousedown', e => { if (e.target === m.el) res(false); });
  });
}

// ---------- form ----------
/** spec: {ad, etiket, tip, secenekler, zorunlu, yardim, s (1-6), min, max, step, placeholder, salt} */
export function alanHtml(a, deger) {
  const id = 'f_' + a.ad, v = deger ?? a.varsayilan ?? '';
  const ortak = `name="${esc(a.ad)}" id="${id}" ${a.zorunlu ? 'required' : ''} ${a.salt ? 'readonly' : ''}`;
  let girdi;
  switch (a.tip) {
    case 'secim':
      girdi = `<select ${ortak} ${a.salt ? 'disabled' : ''}>${a.zorunlu ? '' : '<option value="">—</option>'}${(a.secenekler || []).map(([k, l]) => `<option value="${esc(k)}" ${String(k) === String(v) ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select>`; break;
    case 'uzunmetin': girdi = `<textarea ${ortak} rows="${a.satir || 3}" placeholder="${esc(a.placeholder || '')}">${esc(v)}</textarea>`; break;
    case 'onay': return `<div class="alan ${a.s ? 's' + a.s : ''}"><label class="onay-kutu"><input type="checkbox" name="${esc(a.ad)}" ${v === true || v === 'true' ? 'checked' : ''} ${a.salt ? 'disabled' : ''}> <span>${esc(a.etiket)}</span></label>${a.yardim ? `<div class="yardim">${esc(a.yardim)}</div>` : ''}</div>`;
    case 'sayi': girdi = `<input type="number" ${ortak} value="${esc(v)}" ${a.min != null ? `min="${a.min}"` : ''} ${a.max != null ? `max="${a.max}"` : ''} step="${a.step ?? 'any'}" inputmode="decimal" placeholder="${esc(a.placeholder || '')}">`; break;
    case 'tarih': girdi = `<input type="date" ${ortak} value="${esc(v ? String(v).slice(0, 10) : '')}" ${a.min ? `min="${a.min}"` : ''} ${a.max ? `max="${a.max}"` : ''}>`; break;
    default: girdi = `<input type="${a.tip === 'eposta' ? 'email' : a.tip === 'tel' ? 'tel' : 'text'}" ${ortak} value="${esc(v)}" ${a.max ? `maxlength="${a.max}"` : ''} placeholder="${esc(a.placeholder || '')}" autocomplete="off">`;
  }
  return `<div class="alan ${a.s ? 's' + a.s : ''}"><label for="${id}">${esc(a.etiket)}${a.zorunlu ? ' <span class="zorunlu">*</span>' : ''}</label>${girdi}${a.yardim ? `<div class="yardim">${esc(a.yardim)}</div>` : ''}</div>`;
}
export function formHtml(alanlar, degerler = {}) {
  return `<div class="form-izgara">${alanlar.map(a => alanHtml({ s: 3, ...a }, degerler[a.ad])).join('')}</div>`;
}
export function formOku(kok, alanlar) {
  const o = {};
  (alanlar ? alanlar.map(a => a.ad) : $$('[name]', kok).map(e => e.name)).forEach(ad => {
    const e = kok.querySelector(`[name="${ad}"]`); if (!e) return;
    if (e.type === 'checkbox') o[ad] = e.checked;
    else if (e.type === 'number') o[ad] = e.value === '' ? null : Number(e.value);
    else { const t = typeof e.value === 'string' ? e.value.trim() : e.value; o[ad] = t === '' ? null : t; }
  });
  return o;
}
export function formDogrula(kok) {
  let ilk = null;
  $$('input,select,textarea', kok).forEach(e => { e.classList.remove('hatali'); if (!e.checkValidity()) { e.classList.add('hatali'); ilk = ilk || e; } });
  if (ilk) { ilk.reportValidity(); ilk.focus(); return false; }
  return true;
}

// ---------- tablo ----------
export function tabloHtml({ kolonlar, satirlar, bos = 'Kayıt bulunamadı.', git }) {
  if (!satirlar.length) return `<div class="tablo-kap"><div class="bos">${esc(bos)}</div></div>`;
  return `<div class="tablo-kap"><table class="tablo"><thead><tr>${kolonlar.map(k => `<th class="${k.sinif || ''}">${esc(k.baslik)}</th>`).join('')}</tr></thead>
    <tbody>${satirlar.map(s => `<tr ${git ? `data-git="${esc(git(s))}"` : ''}>${kolonlar.map(k => `<td class="${k.sinif || ''}">${k.hucre ? k.hucre(s) : esc(s[k.alan] ?? '')}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
}
export function sayfalamaHtml(toplam, sayfa, limit) {
  const son = Math.max(0, Math.ceil(toplam / limit) - 1);
  if (toplam <= limit) return `<div class="sayfalama">${toplam} kayıt</div>`;
  return `<div class="sayfalama"><span>${sayfa * limit + 1}–${Math.min(toplam, (sayfa + 1) * limit)} / ${toplam}</span>
    <button class="btn kucuk" data-sayfa="${sayfa - 1}" ${sayfa <= 0 ? 'disabled' : ''}>‹ Önceki</button>
    <button class="btn kucuk" data-sayfa="${sayfa + 1}" ${sayfa >= son ? 'disabled' : ''}>Sonraki ›</button></div>`;
}
export function iskelet(n = 4) { return Array.from({ length: n }, () => '<div class="iskelet" style="margin:12px 0"></div>').join(''); }

// ---------- simgeler (satır içi, 24 px çizgi) ----------
const S = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
export const IKON = {
  panel: S('<rect x="3" y="3" width="7" height="9" rx="1.5"/><rect x="14" y="3" width="7" height="5" rx="1.5"/><rect x="14" y="12" width="7" height="9" rx="1.5"/><rect x="3" y="16" width="7" height="5" rx="1.5"/>'),
  bina: S('<path d="M4 21V7l8-4 8 4v14"/><path d="M9 21v-6h6v6M9 10h.01M15 10h.01M9 13h.01M15 13h.01"/>'),
  baca: S('<path d="M8 21V9h8v12M6 9h12M10 5c-1-1.5 1-2 0-3.5M14 5c-1-1.5 1-2 0-3.5"/>'),
  kontrol: S('<path d="M9 11l3 3 8-8"/><path d="M20 12v7a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h9"/>'),
  rapor: S('<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5M9 13h6M9 17h6"/>'),
  arsiv: S('<rect x="3" y="4" width="18" height="5" rx="1"/><path d="M5 9v10a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1V9M10 13h4"/>'),
  aktar: S('<path d="M12 3v12M7 10l5 5 5-5M4 19h16"/>'),
  firma: S('<path d="M3 21h18M5 21V8l7-4 7 4v13M9 12h6M9 16h6"/>'),
  kullanici: S('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0M17 4.5a3.5 3.5 0 0 1 0 7M18.5 14a6.5 6.5 0 0 1 3 6"/>'),
  ayar: S('<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>'),
  grafik: S('<path d="M4 20V10M10 20V4M16 20v-7M21 20H3"/>'),
  gunluk: S('<path d="M12 8v4l3 2"/><circle cx="12" cy="12" r="9"/>'),
  posta: S('<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>'),
  bulut: S('<path d="M7 18a4 4 0 0 1-.5-7.97A6 6 0 0 1 18 9.5a4.5 4.5 0 0 1-.5 8.5z"/><path d="M12 12v5m-2-2 2 2 2-2"/>'),
  cikis: S('<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>'),
  arti: S('<path d="M12 5v14M5 12h14"/>'),
  uyari: S('<path d="M12 3 2 20h20z"/><path d="M12 10v4M12 17h.01"/>'),
  veritabani: S('<ellipse cx="12" cy="5.5" rx="7.5" ry="2.8"/><path d="M4.5 5.5v13c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8v-13M4.5 12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8"/>'),
};
