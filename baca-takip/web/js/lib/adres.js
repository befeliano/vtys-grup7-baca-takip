// Tek sütunlu adres metnini bina alanlarına ayıran saf fonksiyon (DOM'a dokunmaz; node:test ile sınanır).
// Örnek: "YENİBAĞLAR MH. ZEYTİN SK. NO:35/4 TEPEBAŞI/ESKİŞEHİR"
//   → { mahalle: 'YENİBAĞLAR', cadde_sokak: 'ZEYTİN SK.', dis_kapi_no: '35', ic_kapi_no: '4', ilce: 'TEPEBAŞI', il: 'ESKİŞEHİR' }
// İlke: tahmin yapılmaz. Mahalle bulunamazsa, birden fazla "NO:" varsa ya da mahalleden başka hiçbir parça (cadde/sokak, kapı no) yoksa
// `hata` dolar ve çağıran satırı aktarmaz; emin olunamayan kısımlar `uyarilar` listesine yazılır.

// Türkçe harfleri büyük ASCII karşılığına çevirir. Uzunluk korunur (her karakter tek karaktere eşlenir),
// böylece katlanmış metinde bulunan konumlar özgün metinde de aynı yeri gösterir.
const KATLA = { 'ı': 'I', 'i': 'I', 'İ': 'I', 'ş': 'S', 'Ş': 'S', 'ğ': 'G', 'Ğ': 'G', 'ü': 'U', 'Ü': 'U', 'ö': 'O', 'Ö': 'O',
  'ç': 'C', 'Ç': 'C', 'â': 'A', 'Â': 'A', 'î': 'I', 'Î': 'I', 'û': 'U', 'Û': 'U' };
const katla = s => Array.from(s, c => { const k = KATLA[c] ?? c.toUpperCase(); return k.length === 1 ? k : c; }).join('');

// Anahtar sözcükler (katlanmış biçimde). Sözcük sınırı: önünde harf/rakam olmamalı; ardından nokta, boşluk, virgül ya da metin sonu.
const SON = '(?:\\.|(?=[\\s,;]|$))';
const DESEN = {
  mahalle: new RegExp(`(?<![A-Z0-9])(?:MAHALLESI|MAHALLE|MAH|MH)${SON}`, 'g'),
  yol: new RegExp(`(?<![A-Z0-9])(?:CADDESI|CADDE|CAD|CD|SOKAGI|SOKAK|SOK|SK|BULVARI|BULVAR|BULV|BLV|CIKMAZI|CIKMAZ|MEYDANI|YOLU)${SON}`, 'g'),
  bina: new RegExp(`(?<![A-Z0-9])(?:APARTMANI|APARTMAN|APT|SITESI|SITE|SIT|BLOK|BL|PLAZA|IS MERKEZI|ISHANI|RESIDENCE|KONUTLARI|EVLERI)${SON}`, 'g'),
  // NO:35, NO 35, NO:35/4, NO: 35 / 4, NUMARA 7, KAPI NO:12A, DIŞ KAPI NO:12 (UAVT biçimi)
  no: /(?<![A-Z0-9])(?:DIS\s*KAPI(?:\s*NO)?|KAPI\s*NO|NUMARA|NO)\s*[:.]?\s*(\d+(?:-?[A-Z](?![A-Z]))?)(?:\s*\/\s*(\d+[A-Z]?)(?![0-9]))?(?![0-9])/g,
  // D:4, D.4, DAİRE 4, DAİRE NO:4, DAİRESİ 4, İÇ KAPI NO:4 (UAVT biçimi)
  daire: /(?<![A-Z0-9])(?:IC\s*KAPI|DAIRESI|DAIRE|D)(?:\s*NO)?\s*[:.]?\s*(\d+[A-Z]?)(?![0-9])/g,
  kat: /(?<![A-Z0-9])(?:KAT|K)\s*[:.]?\s*(-?\d+)(?![0-9])/g,
};
// Sondaki "İLÇE/İL" ya da "İLÇE - İL" (yalnız harflerden oluşan iki sözcük; "NO:35/4" ile karışmaz;
// tire yalnız iki yanında boşluk varsa ayraçtır, "D-BLOK" gibi yazımlar ilçe/il sanılmaz)
const ILCE_IL = /(?:^|[\s,])([\p{L}]+)(?:\s*\/\s*|\s+[-–]\s+)([\p{L}]+)\s*$/u;

const temizle = s => s.replace(/^[\s,;:\-–/]+|[\s,;:\-–/]+$/g, '').replace(/\s+/g, ' ');

/**
 * @param {string} metin  tek satırlık adres
 * @returns {{mahalle:?string, cadde_sokak:?string, dis_kapi_no:?string, ic_kapi_no:?string, bina_adi:?string,
 *           ilce:?string, il:?string, uyarilar:string[], hata:?string}}
 */
export function adresAyristir(metin) {
  const s0 = String(metin ?? '').replace(/\s+/g, ' ').trim();
  const sonuc = { mahalle: null, cadde_sokak: null, dis_kapi_no: null, ic_kapi_no: null, bina_adi: null, ilce: null, il: null, uyarilar: [], hata: null };
  if (!s0) { sonuc.hata = 'Adres boş'; return sonuc; }

  // 1) Sondaki İLÇE/İL
  let s = s0;
  const ii = s.match(ILCE_IL);
  if (ii) { sonuc.ilce = ii[1]; sonuc.il = ii[2]; s = s.slice(0, ii.index).trimEnd(); }
  const k = katla(s);

  // 2) Bütün anahtar eşleşmelerini konumlarıyla topla
  const parca = [];
  for (const [tur, re] of Object.entries(DESEN)) {
    re.lastIndex = 0;
    for (const m of k.matchAll(re)) parca.push({ tur, bas: m.index, son: m.index + m[0].length, g1: m[1], g2: m[2] });
  }
  parca.sort((a, b) => a.bas - b.bas || b.son - a.son);
  // çakışanları at (önce başlayan / daha uzun olan kalır)
  const secilen = [];
  for (const p of parca) if (!secilen.length || p.bas >= secilen[secilen.length - 1].son) secilen.push(p);

  // 3) Ad taşıyan parçalar (mahalle, yol, bina) adlarını önceki parçanın bitişinden alır
  const yollar = [], binalar = [], artik = [], ekNo = [];
  let onceki = 0;
  for (const [i, p] of secilen.entries()) {
    // "GÜLLÜK SİTE SK." gibi: bina sözcüğünü hemen yol sözcüğü izliyorsa ikisi birlikte sokak adıdır
    const sonraki = secilen[i + 1];
    if (p.tur === 'bina' && sonraki?.tur === 'yol' && !s.slice(p.son, sonraki.bas).trim()) continue;
    const once = temizle(s.slice(onceki, p.bas));
    const anahtar = temizle(s.slice(p.bas, p.son));
    if (p.tur === 'mahalle') {
      if (sonuc.mahalle == null && once) sonuc.mahalle = once;
      else if (once) artik.push(once);
      else if (sonuc.mahalle == null) sonuc.uyarilar.push(`"${anahtar}" sözcüğünden önce mahalle adı yok`);
    } else if (p.tur === 'yol') {
      if (once) yollar.push(`${once} ${anahtar}`);
      else if (yollar.length) yollar[yollar.length - 1] += ` ${anahtar}`;
      else artik.push(anahtar);
    } else if (p.tur === 'bina') {
      binalar.push(once ? `${once} ${anahtar}` : anahtar);
    } else {
      if (once) artik.push(once);
      if (p.tur === 'no') {
        if (sonuc.dis_kapi_no == null) { sonuc.dis_kapi_no = p.g1.replace('-', ''); if (p.g2) sonuc.ic_kapi_no = p.g2; }
        else ekNo.push(anahtar);
      } else if (p.tur === 'daire') {
        if (sonuc.ic_kapi_no == null) sonuc.ic_kapi_no = p.g1;
        else if (sonuc.ic_kapi_no !== p.g1) sonuc.uyarilar.push(`İç kapı numarası çelişiyor: "${anahtar}"`);
      }
      // kat bilgisi bina kaydında tutulmaz; yalnız tüketilir
    }
    onceki = p.son;
  }
  const kuyruk = temizle(s.slice(onceki));
  if (kuyruk) artik.push(kuyruk);

  if (yollar.length) sonuc.cadde_sokak = yollar.join(' ');
  if (binalar.length) sonuc.bina_adi = binalar.join(' ');

  // Cadde/sokak anahtar sözcüğü yoksa mahalle ile kapı no arasındaki metin sokak adı sayılır (uyarıyla)
  if (!sonuc.cadde_sokak && sonuc.mahalle && artik.length) {
    sonuc.cadde_sokak = artik.shift();
    sonuc.uyarilar.push(`Cadde/sokak türü (Cad./Sk./Blv.) yazılmamış, "${sonuc.cadde_sokak}" sokak adı kabul edildi`);
  }
  for (const a of artik) sonuc.uyarilar.push(`Adreste ayrıştırılamayan kısım: "${a}"`);

  if (!sonuc.mahalle) sonuc.hata = 'Adreste mahalle bulunamadı (MAH./MH./MAHALLESİ bekleniyor)';
  else if (ekNo.length) sonuc.hata = `Adreste birden fazla kapı numarası var (NO:${sonuc.dis_kapi_no}${sonuc.ic_kapi_no ? '/' + sonuc.ic_kapi_no : ''} ve ${ekNo.join(', ')}); hangisinin dış kapı no olduğu elle belirlenmeli`;
  else if (!sonuc.cadde_sokak && !sonuc.dis_kapi_no) sonuc.hata = 'Adreste cadde/sokak ve kapı numarası bulunamadı';
  else {
    if (!sonuc.dis_kapi_no) sonuc.uyarilar.push('Dış kapı numarası bulunamadı');
    if (!sonuc.cadde_sokak) sonuc.uyarilar.push('Cadde/sokak bulunamadı');
  }
  return sonuc;
}
