// CSV / XLSX okuma-yazma (SheetJS) ve geçmiş rapor aktarım şablonu.
import { trSade } from './ui.js';
import { adresAyristir } from './adres.js';
import { sayiAyir } from './word-oku.js';

const XL = () => { if (!window.XLSX) throw new Error('SheetJS yüklenemedi.'); return window.XLSX; };

// Tek rapor JSON / XML (FR-56, VG-98). Isıl güç değerleri kaynak veride hem girilen birimle hem kcal/h olarak bulunur.
const xmlKac = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
function xmlDugum(ad, v, girinti) {
  const g = '  '.repeat(girinti);
  if (v == null) return `${g}<${ad}/>`;
  if (Array.isArray(v)) return `${g}<${ad}>\n${v.map(x => xmlDugum('oge', x, girinti + 1)).join('\n')}\n${g}</${ad}>`;
  if (typeof v === 'object') return `${g}<${ad}>\n${Object.entries(v).map(([k, x]) => xmlDugum(k.replace(/[^A-Za-z0-9_]/g, '_'), x, girinti + 1)).join('\n')}\n${g}</${ad}>`;
  return `${g}<${ad}>${xmlKac(v)}</${ad}>`;
}
export function raporIndir(rapor, veri, bicim) {
  const ust = { rapor_no: rapor.rapor_no, revizyon_no: rapor.revizyon_no, rapor_tipi: rapor.rapor_tipi, rapor_tarihi: rapor.rapor_tarihi,
    durum: rapor.durum, kaynak: rapor.kaynak, onay_zamani: rapor.onay_zamani, dogrulama_kodu: rapor.dogrulama_kodu };
  const ad = `${rapor.rapor_no}${rapor.revizyon_no ? '-rev' + rapor.revizyon_no : ''}`;
  if (bicim === 'json') return indir(new Blob([JSON.stringify({ rapor: ust, icerik: veri }, null, 2)], { type: 'application/json' }), ad + '.json');
  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<rapor ${Object.entries(ust).map(([k, v]) => `${k}="${xmlKac(v ?? '')}"`).join(' ')}>\n${xmlDugum('icerik', veri, 1)}\n</rapor>\n`;
  indir(new Blob([xml], { type: 'application/xml' }), ad + '.xml');
}

function indir(blob, ad) {
  const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = ad;
  document.body.appendChild(a); a.click(); setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 500);
}

/** satirlar: [{başlık: değer}] → .xlsx veya .csv (Türkçe Excel için ; ayraçlı, BOM'lu) indirir */
export function dosyayaYaz(satirlar, ad, bicim = 'xlsx', sayfa = 'Veri') {
  const X = XL();
  const ws = X.utils.json_to_sheet(satirlar);
  if (bicim === 'csv') {
    const csv = '﻿' + X.utils.sheet_to_csv(ws, { FS: ';' });
    return indir(new Blob([csv], { type: 'text/csv;charset=utf-8' }), `${ad}.csv`);
  }
  const wb = X.utils.book_new(); X.utils.book_append_sheet(wb, ws, sayfa.slice(0, 31));
  const out = X.write(wb, { bookType: 'xlsx', type: 'array' });
  indir(new Blob([out], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' }), `${ad}.xlsx`);
}

/** { sayfaAdı: satırlar[] } → çok sayfalı .xlsx */
export function dosyayaYazCoklu(sayfalar, ad) {
  const X = XL(); const wb = X.utils.book_new();
  for (const [s, satirlar] of Object.entries(sayfalar)) X.utils.book_append_sheet(wb, X.utils.json_to_sheet(satirlar.length ? satirlar : [{ '': 'Veri yok' }]), s.slice(0, 31));
  indir(new Blob([X.write(wb, { bookType: 'xlsx', type: 'array' })], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' }), `${ad}.xlsx`);
}

/** Dosyayı satır nesnelerine çevirir. CSV yalnız UTF-8 okunur (VG-111): bozuk karakterli satırlar sunucuda HATALI olarak kaydedilir. */
export async function dosyaOku(dosya) {
  const X = XL();
  const buf = await dosya.arrayBuffer();
  let wb;
  if (/\.csv$/i.test(dosya.name) || dosya.type === 'text/csv') {
    // VG-111: önce UTF-8 denenir; geçersizse Türkçe Excel'in "CSV" kaydı (Windows-1254) olarak okunur.
    let metin;
    try { metin = new TextDecoder('utf-8', { fatal: true }).decode(buf); }
    catch { metin = new TextDecoder('windows-1254').decode(buf); }
    wb = X.read(metin, { type: 'string', cellDates: true, raw: true });
  } else wb = X.read(buf, { type: 'array', cellDates: true });
  const ws = wb.Sheets[wb.SheetNames[0]];
  return X.utils.sheet_to_json(ws, { defval: null, raw: true });
}

// ---------- aktarım sütun eşleme ----------
// Eş anlamlılar öncelik sırasıyla yazılır (önde olan daha güçlü eşleşme). Bir alana birden çok sütun uyarsa
// en öncelikli eş anlamlıyla eşleşen sütun kazanır; sütunların dosyadaki sırası sonucu değiştirmez.
// tools/word_xlsx (Word → Excel dönüştürücü) çıktısının başlıkları da burada karşılanır.
const ALAN_ESANLAMLI = {
  il: ['il', 'il adi', 'sehir'],
  ilce: ['ilce', 'ilce adi'],
  mahalle: ['mahalle', 'mahalle adi', 'mah'],
  cadde_sokak: ['cadde sokak', 'sokak cadde', 'cadde', 'sokak', 'cadde sk'],
  dis_kapi_no: ['dis kapi no', 'dis kapi', 'bina no', 'kapi no', 'no'],
  ic_kapi_no: ['ic kapi no', 'ic kapi', 'daire no', 'daire'],
  bina_adi: ['bina adi', 'apartman', 'site', 'bina'],
  adres: ['adres', 'uygulama adresi', 'acik adres', 'tam adres', 'bina adresi', 'musteri adresi'],
  musteri_adi: ['musteri adi', 'musteri', 'ad soyad', 'adi soyadi', 'ad unvan', 'unvan', 'uygulamanin yapildigi firma sahis adi', 'ad'],
  telefon: ['telefon', 'musteri telefon', 'musteri telefonu', 'telefon numarasi', 'tel', 'gsm', 'cep', 'cep telefonu'],
  eposta: ['eposta', 'e posta', 'musteri e posta', 'musteri eposta', 'email', 'e mail', 'musteri email', 'mail'],
  rapor_tipi: ['rapor tipi', 'rapor turu', 'kontrol turu', 'tur', 'tip'],
  rapor_tarihi: ['rapor tarihi', 'duzenleme tarihi', 'tarih'],
  muayene_tarihi: ['muayene tarihi', 'kontrol tarihi'],
  sonuc: ['sonuc', 'kontrol sonucu', 'genel sonuc', 'durum'],
  aciklama: ['sonuc aciklamasi', 'sonuc metni', 'aciklama'],
  eski_rapor_no: ['eski rapor no', 'rapor no', 'rapor numarasi', 'eski no'],
  tesisat_no: ['tesisat no', 'tesisat numarasi', 'tesisat'],
  abone_no: ['abone no', 'abone numarasi', 'abone'],
  yakma_tertibati: ['yakma tertibati', 'yakma tertibatinin turu', 'tertibat', 'baca tipi'],
  baca_konumu: ['baca konumu', 'konum'],
  talep_kaynagi: ['talep kaynagi', 'talep turu', 'talep eden kurum', 'talep sekli'],
  talep_eden_firma: ['talep eden firma', 'dagitim firmasi', 'gaz dagitim firmasi', 'talep eden'],
  muayeneyi_yapan: ['muayeneyi yapan', 'muayeneyi gerceklestiren', 'muayene personeli'],
  onaylayan: ['onaylayan', 'muayeneyi onaylayan'],
  standartlar: ['standartlar', 'ilgili standartlar'],
  notlar: ['notlar'],
  // VG-93: cihaz, hat ölçüsü, rakım, firma (isteğe bağlı). Word dönüştürücüsünün "_ham" sütunları (birimli özgün metin)
  // sayı sütunlarından önce gelir: birim (kW/kcal/h, mm/cm/m) oradan okunur.
  cihaz_marka: ['cihaz markasi', 'cihaz marka', 'yakici cihaz markasi'],
  cihaz_model: ['cihaz modeli', 'cihaz model', 'yakici cihaz modeli'],
  yakit_turu: ['yakit turu', 'yakit tipi', 'yakit'],
  isil_guc: ['isil guc ham', 'isil guc', 'cihaz isil gucu', 'isil gucu'],
  isil_guc_birim: ['isil guc birimi', 'isil guc birim'],
  atik_gaz_sicakligi: ['atik gaz sicakligi ham', 'atik gaz sicakligi c', 'atik gaz sicakligi'],
  cikis_capi: ['cikis capi ham', 'cihaz cikis capi mm', 'cihaz cikis capi', 'cikis capi'],
  cihaz_sayisi: ['cihaz sayisi'],
  brulor_tipi: ['brulor tipi', 'cihazin brulor tipi', 'brulor'],
  seri_no: ['cihaz seri no', 'cihaz seri numarasi', 'seri no', 'seri numarasi'],
  rakim: ['rakim ham', 'rakim m', 'rakim'],
  ...Object.fromEntries(['yatay', 'dikey'].flatMap(h => [
    [`${h}_cap`, [`${h} cap ham`, `${h} hat capi mm`, `${h} hat capi`, `${h} cap`]],
    [`${h}_etkili_yukseklik`, [`${h} etkili yukseklik ham`, `${h} hat etkili yukseklik m`, `${h} hat etkili yukseklik`, `${h} etkili yukseklik`]],
    [`${h}_toplam_uzunluk`, [`${h} toplam uzunluk ham`, `${h} hat toplam uzunluk m`, `${h} hat toplam uzunluk`, `${h} toplam uzunluk`]],
    [`${h}_model`, [`${h} hat modeli`, `${h} model`]],
    [`${h}_bolum_sayisi`, [`${h} hat bolum sayisi`, `${h} bolum sayisi`]],
    [`${h}_uretici`, [`${h} hat ureticisi`, `${h} uretici`]],
    [`${h}_sistem_tanimi`, [`${h} hat sistem tanimi`, `${h} sistem tanimi`]],
  ])),
  imalatci_firma: ['imalatci firma', 'baca imalatini yapan firma', 'imalatci'],
  montajci_firma: ['montajci firma', 'baca montajini yapan firma', 'montajci'],
};
const ESANLAMLI_SADE = Object.fromEntries(Object.entries(ALAN_ESANLAMLI).map(([a, t]) => [a, t.map(trSade)]));
export const ZORUNLU_ALANLAR = ['il', 'ilce', 'mahalle', 'musteri_adi', 'rapor_tipi', 'rapor_tarihi'];
export const ALAN_ADLARI = {
  il: 'İl', ilce: 'İlçe', mahalle: 'Mahalle', cadde_sokak: 'Cadde/Sokak', dis_kapi_no: 'Dış kapı no', ic_kapi_no: 'İç kapı no', bina_adi: 'Bina adı',
  adres: 'Adres (ayrıştırılır)', musteri_adi: 'Müşteri adı', telefon: 'Telefon', eposta: 'E-posta', rapor_tipi: 'Rapor türü', rapor_tarihi: 'Rapor tarihi',
  muayene_tarihi: 'Muayene tarihi', sonuc: 'Sonuç', aciklama: 'Sonuç açıklaması', eski_rapor_no: 'Eski rapor no', tesisat_no: 'Tesisat no',
  abone_no: 'Abone no', yakma_tertibati: 'Yakma tertibatı', baca_konumu: 'Baca konumu', talep_kaynagi: 'Talep kaynağı', talep_eden_firma: 'Talep eden firma', muayeneyi_yapan: 'Muayeneyi yapan', onaylayan: 'Onaylayan',
  standartlar: 'Standartlar', notlar: 'Notlar', kontrol_listesi: 'Kontrol listesi',
  cihaz_marka: 'Cihaz markası', cihaz_model: 'Cihaz modeli', yakit_turu: 'Yakıt türü', isil_guc: 'Isıl güç', isil_guc_birim: 'Isıl güç birimi',
  atik_gaz_sicakligi: 'Atık gaz sıcaklığı (°C)', cikis_capi: 'Cihaz çıkış çapı (mm)', cihaz_sayisi: 'Cihaz sayısı', brulor_tipi: 'Brülör tipi',
  seri_no: 'Cihaz seri no', rakim: 'Rakım (m)',
  yatay_cap: 'Yatay hat çapı (mm)', yatay_etkili_yukseklik: 'Yatay hat etkili yükseklik (m)', yatay_toplam_uzunluk: 'Yatay hat toplam uzunluk (m)',
  yatay_model: 'Yatay hat modeli', yatay_bolum_sayisi: 'Yatay hat bölüm sayısı', yatay_uretici: 'Yatay hat üreticisi', yatay_sistem_tanimi: 'Yatay hat sistem tanımı',
  dikey_cap: 'Dikey hat çapı (mm)', dikey_etkili_yukseklik: 'Dikey hat etkili yükseklik (m)', dikey_toplam_uzunluk: 'Dikey hat toplam uzunluk (m)',
  dikey_model: 'Dikey hat modeli', dikey_bolum_sayisi: 'Dikey hat bölüm sayısı', dikey_uretici: 'Dikey hat üreticisi', dikey_sistem_tanimi: 'Dikey hat sistem tanımı',
  imalatci_firma: 'İmalatçı firma', montajci_firma: 'Montajcı firma',
};
const MADDE_SUTUNU = /^m(\d{2})$/;            // Word dönüştürücüsünün M01…M20 kontrol listesi sütunları

/** Başlıkları sistem alanlarına eşler. Dönüş: { harita: {başlık: alan}, tanimsiz: [başlık], eksik: [zorunlu alan] } */
export function sutunEsle(basliklar) {
  const harita = {}, tanimsiz = [], adaylar = [];
  basliklar.forEach((b, sira) => {
    const n = trSade(b);
    const m = n.match(MADDE_SUTUNU);
    if (m) { harita[b] = `madde:M${m[1]}`; return; }
    for (const [alan, takma] of Object.entries(ESANLAMLI_SADE)) { const i = takma.indexOf(n); if (i >= 0) adaylar.push({ b, alan, i, sira }); }
  });
  // önce en güçlü eş anlamlı, eşitse soldaki sütun
  adaylar.sort((x, y) => x.i - y.i || x.sira - y.sira);
  const kullanilan = new Set();
  for (const a of adaylar) if (!(a.b in harita) && !kullanilan.has(a.alan)) { harita[a.b] = a.alan; kullanilan.add(a.alan); }
  for (const b of basliklar) if (!(b in harita)) tanimsiz.push(b);
  const eksik = ZORUNLU_ALANLAR.filter(a => !kullanilan.has(a)
    && !(a === 'rapor_tarihi' && kullanilan.has('muayene_tarihi'))                       // rapor tarihi yoksa muayene tarihi yedek
    && !(['il', 'ilce', 'mahalle'].includes(a) && kullanilan.has('adres')));              // tek "Adres" sütunu satır satır ayrıştırılır
  return { harita, tanimsiz, eksik };
}

const TIP = { proje: 'PROJE', montaj: 'MONTAJ', periyodik: 'PERIYODIK', sizdirmazlik: 'SIZDIRMAZLIK', rpr001: 'RPR001', rpr002: 'RPR002', rpr003: 'RPR003', rpr004: 'RPR004',
  'proje kontrolu': 'PROJE', 'montaj kontrolu': 'MONTAJ', 'periyodik kontrol': 'PERIYODIK', 'sizdirmazlik testi': 'SIZDIRMAZLIK', 'sizdirmazlik kontrolu': 'SIZDIRMAZLIK' };
export function tarihCoz(v) {
  if (v == null || v === '') return null;
  if (v instanceof Date) return new Date(v.getTime() - v.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
  const s = String(v).trim(); let m;
  if ((m = s.match(/^(\d{4})-(\d{2})-(\d{2})/))) return `${m[1]}-${m[2]}-${m[3]}`;
  if ((m = s.match(/^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$/))) return `${m[3]}-${m[2].padStart(2, '0')}-${m[1].padStart(2, '0')}`;
  return s;
}
/** "UYGUN" / "Uygun Değil" / "UYGUN DEĞİL" / "U.D." … → UYGUN | UYGUN_DEGIL; tanınmayan değer olduğu gibi döner (sunucu reddeder). */
export function sonucCoz(v) {
  if (v == null || v === '') return null;
  const n = trSade(v);                        // Türkçe İ/ı/Ğ… sadeleşir: "UYGUN DEĞİL" → "uygun degil"
  if (/^(uygun|uygundur|u|olumlu)$/.test(n)) return 'UYGUN';
  if (/^(uygun degil|uygun degildir|ud|u d|uygunsuz|olumsuz|red)$/.test(n)) return 'UYGUN_DEGIL';
  return String(v).trim();
}
// ---------- VG-93: cihaz / hat / rakım alanlarının hazırlanması ----------
const YAKIT = [[/^(dogal ?gaz|dg)$|dogalgaz|dogal gaz/, 'DOGALGAZ'], [/lpg|tup ?gaz/, 'LPG'], [/sivi|fuel|motorin|mazot/, 'SIVI_YAKIT'], [/kati|komur|odun|pelet/, 'KATI_YAKIT']];
const BRULOR = [[/yogusma/, 'YOGUSMALI'], [/atmosfer/, 'ATMOSFERIK'], [/uflem/, 'UFLEMELI']];
const bosOlcu = v => v == null || (typeof v === 'string' && /^\s*-?\s*$/.test(v));
/** Değer (sayı ya da "24 kW", "0,5 m" gibi metin) → [sayı, birim]. Okunamazsa sayı null. */
function olcuCoz(v) {
  if (bosOlcu(v)) return [null, null, false];
  if (typeof v === 'number') return [v, null, false];
  const [n, b] = sayiAyir(String(v));
  return [n, b, n == null];
}
const BIRIM_MM = { mm: 1, cm: 10, m: 1000 }, BIRIM_M = { m: 1, cm: 0.01, mm: 0.001 };
function olcuAlani(o, alan, carpanlar, uyarilar, { min, max, tam } = {}) {
  if (!(alan in o)) return;
  const ham = o[alan]; const [n, b, hata] = olcuCoz(ham);
  o[alan] = null;
  if (hata) { uyarilar.push(`${ALAN_ADLARI[alan]} okunamadı (${ham}); kaydedilmeyecek`); return; }
  if (n == null) return;
  const c = b == null ? 1 : carpanlar[trSade(b)];
  if (c == null) { uyarilar.push(`${ALAN_ADLARI[alan]} birimi tanınmadı (${ham}); kaydedilmeyecek`); return; }
  let d = Math.round(n * c * 1000) / 1000; if (tam) d = Math.round(d);
  if ((min != null && d < min) || (max != null && d > max)) { uyarilar.push(`${ALAN_ADLARI[alan]} aralık dışında (${ham}); kaydedilmeyecek`); return; }
  o[alan] = d;
}
function cihazHatHazirla(o, uyarilar) {
  for (const k of ['cihaz_marka', 'cihaz_model', 'seri_no', 'yakit_turu', 'brulor_tipi', 'isil_guc_birim', 'imalatci_firma', 'montajci_firma',
    'yatay_model', 'yatay_uretici', 'yatay_sistem_tanimi', 'dikey_model', 'dikey_uretici', 'dikey_sistem_tanimi'])
    if (k in o) o[k] = bosOlcu(o[k]) ? null : String(o[k]).trim();
  if (o.yakit_turu) { const n = trSade(o.yakit_turu); const y = YAKIT.find(([r]) => r.test(n)); if (!y) uyarilar.push(`Yakıt türü tanınmadı (${o.yakit_turu})`); o.yakit_turu = y ? y[1] : null; }
  if (o.brulor_tipi) { const n = trSade(o.brulor_tipi); o.brulor_tipi = (BRULOR.find(([r]) => r.test(n)) || [, 'DIGER'])[1]; }
  // ısıl güç: birim ayrı sütunda ya da değerin içinde ("24 kW", "90.000 kcal/h")
  if ('isil_guc' in o) {
    const ham = o.isil_guc; const [n, b, hata] = olcuCoz(ham);
    const birim = trSade(o.isil_guc_birim || b || '');
    o.isil_guc = null; o.isil_guc_birim = null;
    if (hata) uyarilar.push(`Isıl güç okunamadı (${ham})`);
    else if (n != null) {
      if (!(n > 0)) uyarilar.push(`Isıl güç sıfırdan büyük olmalı (${ham})`);
      else { o.isil_guc = n; o.isil_guc_birim = birim === 'kw' ? 'KW' : /^kcal( h| saat)?$/.test(birim) ? 'KCAL_H' : null;
        if (!o.isil_guc_birim) uyarilar.push(`Isıl güç birimi ${birim ? `tanınmadı (${birim})` : 'yok'} (VG-75)`); }
    }
  } else if ('isil_guc_birim' in o) o.isil_guc_birim = null;
  olcuAlani(o, 'atik_gaz_sicakligi', { c: 1 }, uyarilar, { min: 0, max: 600 });
  olcuAlani(o, 'cikis_capi', BIRIM_MM, uyarilar, { min: 50, max: 1000, tam: true });
  olcuAlani(o, 'rakim', BIRIM_M, uyarilar, { min: 0, max: 5200 });
  for (const k of ['cihaz_sayisi', 'yatay_bolum_sayisi', 'dikey_bolum_sayisi']) if (k in o) {
    const [n] = olcuCoz(o[k]); o[k] = n != null && Number.isInteger(n) && n >= 1 ? n : null;
  }
  if (['cihaz_marka', 'cihaz_model', 'isil_guc'].some(k => o[k] != null)) {
    const eksik = [['cihaz_marka', 'marka'], ['cihaz_model', 'model'], ['yakit_turu', 'yakıt türü'], ['isil_guc', 'ısıl güç'], ['isil_guc_birim', 'ısıl güç birimi']]
      .filter(([k]) => o[k] == null).map(([, a]) => a);
    if (eksik.length) uyarilar.push(`Cihaz bilgisi eksik (${eksik.join(', ')}); cihaz kaydedilmeyecek`);
  }
  for (const h of ['yatay', 'dikey']) {
    const ad = h === 'yatay' ? 'Yatay hat' : 'Dikey hat';
    olcuAlani(o, `${h}_cap`, BIRIM_MM, uyarilar, { min: 50, max: 2000, tam: true });
    olcuAlani(o, `${h}_etkili_yukseklik`, BIRIM_M, uyarilar, { min: 0, max: 9999 });
    olcuAlani(o, `${h}_toplam_uzunluk`, BIRIM_M, uyarilar, { min: 0.001, max: 9999 });
    const olc = [`${h}_cap`, `${h}_etkili_yukseklik`, `${h}_toplam_uzunluk`];
    if (olc.some(k => o[k] != null) && olc.some(k => o[k] == null)) uyarilar.push(`${ad} ölçüleri eksik (çap, etkili yükseklik, toplam uzunluk gerekir); hat kaydedilmeyecek`);
    else if (o[olc[2]] != null && o[olc[2]] < o[olc[1]]) uyarilar.push(`${ad}: toplam uzunluk etkili yükseklikten kısa (VG-64); hat kaydedilmeyecek`);
  }
}

const KONUM = { 'bina disi': 'BINA_DISI', 'bina disinda': 'BINA_DISI', 'bina ici': 'BINA_ICI', 'bina icinde': 'BINA_ICI', 'saft ici': 'SAFT_ICI', 'saft': 'SAFT_ICI' };

/** Ham satırı sunucuya gidecek biçime çevirir (tür/sonuç/tarih normalizasyonu, tek sütunlu adresin ayrıştırılması). */
export function satiriHazirla(ham, harita) {
  const o = {}, uyarilar = [];
  for (const [kol, alan] of Object.entries(harita)) {
    const v = ham[kol]; const d = v == null || (typeof v === 'string' && v.trim() === '') ? null : (typeof v === 'string' ? v.trim() : v);
    if (alan.startsWith('madde:')) { if (d != null) (o.kontrol_listesi ??= {})[alan.slice(6)] = String(d); continue; }
    o[alan] = d;
  }
  if (o.rapor_tipi) o.rapor_tipi = TIP[trSade(o.rapor_tipi)] || o.rapor_tipi;
  o.rapor_tarihi = tarihCoz(o.rapor_tarihi);
  if ('muayene_tarihi' in o) o.muayene_tarihi = tarihCoz(o.muayene_tarihi);
  if (!o.rapor_tarihi && o.muayene_tarihi) { o.rapor_tarihi = o.muayene_tarihi; uyarilar.push('Rapor tarihi yok, muayene tarihi kullanıldı'); }
  if ('sonuc' in o) o.sonuc = sonucCoz(o.sonuc);
  if ('sonuc' in o && o.sonuc == null) uyarilar.push('Sonuç boş, "Uygun" kabul edilecek');
  if (o.yakma_tertibati) { const n = trSade(o.yakma_tertibati); o.yakma_tertibati = /^c( |$|tipi)/.test(n) ? 'C_TIPI' : /^b( |$|tipi)/.test(n) ? 'B_TIPI' : (uyarilar.push(`Yakma tertibatı tanınmadı (${o.yakma_tertibati}), B tipi kabul edilecek`), null); }
  if (o.baca_konumu) { const k = KONUM[trSade(o.baca_konumu)]; if (!k) uyarilar.push(`Baca konumu tanınmadı (${o.baca_konumu}), "bina dışı" kabul edilecek`); o.baca_konumu = k ?? null; }

  // Tek "Adres" sütunu: Mahalle sütunu yoksa adres parçalanır. Sütunlarda gelen değerler ezilmez.
  if (o.adres != null && !Object.values(harita).includes('mahalle')) {
    const a = adresAyristir(String(o.adres));
    for (const k of ['mahalle', 'cadde_sokak', 'dis_kapi_no', 'ic_kapi_no', 'bina_adi', 'ilce', 'il']) {
      if (a[k] == null) continue;
      if (o[k] == null) o[k] = a[k];
      else if (trSade(o[k]) !== trSade(a[k])) uyarilar.push(`${ALAN_ADLARI[k]} sütunu (${o[k]}) adresteki değerle (${a[k]}) uyuşmuyor; sütundaki kullanıldı`);
    }
    uyarilar.push(...a.uyarilar.map(u => 'Adres: ' + u));
    if (a.hata) o.adres_hatasi = a.hata;     // sunucu bu satırı HATALI kaydeder (yanlış binaya yazılmaz)
  }
  cihazHatHazirla(o, uyarilar);
  for (const k of ['telefon', 'dis_kapi_no', 'ic_kapi_no', 'tesisat_no', 'abone_no', 'eski_rapor_no']) if (o[k] != null) o[k] = String(o[k]);
  if (uyarilar.length) o.aktarim_uyarilari = uyarilar;
  return o;
}

/** Hazırlanmış satırın önizleme denetimi. hatalar: sunucunun da reddedeceği durumlar; uyarilar: aktarılır ama kontrol edilmeli. */
export function satirDenetle(o) {
  const hatalar = [];
  for (const a of ZORUNLU_ALANLAR) if (o[a] == null || o[a] === '') hatalar.push(`${ALAN_ADLARI[a]} boş`);
  if (o.adres_hatasi) hatalar.push(o.adres_hatasi);
  if (o.rapor_tipi && !/^(PROJE|MONTAJ|PERIYODIK|SIZDIRMAZLIK|RPR00[1-4])$/.test(o.rapor_tipi)) hatalar.push(`Rapor türü tanınmadı: ${o.rapor_tipi}`);
  for (const k of ['rapor_tarihi', 'muayene_tarihi']) if (o[k] && !/^\d{4}-\d{2}-\d{2}$/.test(o[k])) hatalar.push(`${ALAN_ADLARI[k]} okunamadı: ${o[k]}`);
  if (o.muayene_tarihi && o.rapor_tarihi && o.muayene_tarihi > o.rapor_tarihi) hatalar.push('Muayene tarihi rapor tarihinden sonra');
  if (o.sonuc && !['UYGUN', 'UYGUN_DEGIL'].includes(o.sonuc)) hatalar.push(`Sonuç tanınmadı: ${o.sonuc}`);
  if (o.telefon) { let t = o.telefon.replace(/\D/g, ''); if (t.length === 12 && t.startsWith('90')) t = '0' + t.slice(2); if (t.length === 10 && t[0] !== '0') t = '0' + t; if (!/^0\d{10}$/.test(t)) hatalar.push(`Telefon geçersiz: ${o.telefon}`); }
  return { hatalar, uyarilar: o.aktarim_uyarilari || [] };
}
export function sablonIndir() {
  const ornek = [{ 'İl': 'Eskişehir', 'İlçe': 'Tepebaşı', 'Mahalle': 'Yenibağlar', 'Cadde/Sokak': 'Zeytin Sk.', 'Dış kapı no': '12', 'İç kapı no': '3',
    'Bina adı': 'Zeytin Apt.', 'Müşteri adı': 'Ali Veli', 'Telefon': '05321234567', 'E-posta': 'ali@example.com', 'Rapor türü': 'Periyodik', 'Muayene tarihi': '2024-03-08', 'Rapor tarihi': '2024-03-10',
    'Sonuç': 'Uygun', 'Sonuç açıklaması': '', 'Eski rapor no': 'ESK-2024-0117', 'Tesisat no': '100234', 'Abone no': '', 'Yakma tertibatı': 'B tipi',
    'Baca konumu': 'Bina dışı', 'Talep kaynağı': 'Şahsi', 'Talep eden firma': '', 'Muayeneyi yapan': 'Mehmet Yılmaz',
    // VG-93: isteğe bağlı cihaz, hat, rakım ve firma sütunları (boş bırakılabilir; bacada kayıtlı bilgi ezilmez)
    'Cihaz markası': 'Örnekmarka', 'Cihaz modeli': 'Kombi 24', 'Yakıt türü': 'Doğalgaz', 'Isıl güç': 24, 'Isıl güç birimi': 'kW',
    'Atık gaz sıcaklığı (°C)': 65, 'Cihaz çıkış çapı (mm)': 60, 'Cihaz sayısı': 1, 'Brülör tipi': 'Yoğuşmalı', 'Cihaz seri no': '',
    'Rakım (m)': 792, 'Yatay hat çapı (mm)': 60, 'Yatay hat etkili yükseklik (m)': 0.5, 'Yatay hat toplam uzunluk (m)': 1.5,
    'Dikey hat çapı (mm)': 80, 'Dikey hat etkili yükseklik (m)': 12, 'Dikey hat toplam uzunluk (m)': 12.5, 'Dikey hat üreticisi': '',
    'İmalatçı firma': '', 'Montajcı firma': '' }];
  dosyayaYaz(ornek, 'gecmis-rapor-aktarim-sablonu', 'xlsx', 'Şablon');
}
