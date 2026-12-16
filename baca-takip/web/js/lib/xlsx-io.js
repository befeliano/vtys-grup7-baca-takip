// CSV / XLSX okuma-yazma (SheetJS) ve geçmiş rapor aktarım şablonu.
import { trSade } from './ui.js';
import { adresAyristir } from './adres.js';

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
};
const ESANLAMLI_SADE = Object.fromEntries(Object.entries(ALAN_ESANLAMLI).map(([a, t]) => [a, t.map(trSade)]));
export const ZORUNLU_ALANLAR = ['il', 'ilce', 'mahalle', 'musteri_adi', 'rapor_tipi', 'rapor_tarihi'];
export const ALAN_ADLARI = {
  il: 'İl', ilce: 'İlçe', mahalle: 'Mahalle', cadde_sokak: 'Cadde/Sokak', dis_kapi_no: 'Dış kapı no', ic_kapi_no: 'İç kapı no', bina_adi: 'Bina adı',
  adres: 'Adres (ayrıştırılır)', musteri_adi: 'Müşteri adı', telefon: 'Telefon', eposta: 'E-posta', rapor_tipi: 'Rapor türü', rapor_tarihi: 'Rapor tarihi',
  muayene_tarihi: 'Muayene tarihi', sonuc: 'Sonuç', aciklama: 'Sonuç açıklaması', eski_rapor_no: 'Eski rapor no', tesisat_no: 'Tesisat no',
  abone_no: 'Abone no', yakma_tertibati: 'Yakma tertibatı', baca_konumu: 'Baca konumu', talep_kaynagi: 'Talep kaynağı', talep_eden_firma: 'Talep eden firma', muayeneyi_yapan: 'Muayeneyi yapan', onaylayan: 'Onaylayan',
  standartlar: 'Standartlar', notlar: 'Notlar', kontrol_listesi: 'Kontrol listesi',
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
    'Baca konumu': 'Bina dışı', 'Talep kaynağı': 'Şahsi', 'Talep eden firma': '', 'Muayeneyi yapan': 'Mehmet Yılmaz' }];
  dosyayaYaz(ornek, 'gecmis-rapor-aktarim-sablonu', 'xlsx', 'Şablon');
}
