// Final raporu: docs/final_rapor/NN_*.md (00_bilgiler.md hariç) + surum_tablosu.md → kökte grp_A_7_ReportFinal.docx
// Alanlar (içindekiler, Tablolar/Şekiller listesindeki sayfa numaraları) Word ile güncellenir: tools/final/final_rapor.ps1
// Biçim v3.1 ile aynıdır: Times New Roman 12, 1,5 satır aralığı, iki yana yaslı paragraf (ilk satır girintisi),
// Heading 1 "BİRİNCİ BÖLÜM" / Heading 2 "1. Başlık" / Heading 3 "1.1" / Heading 4 "1.1.1",
// "Tablo x.y" (kalın, yer imli) + italik başlık tablonun üstünde, şekilde de başlık görselin üstünde, üç çizgili tablolar.
// Kullanım: node tools/final/final_rapor.mjs [--kucuk <klasör>]   (--kucuk: aynı adlı küçültülmüş görseller önce orada aranır)
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  Document, Packer, Paragraph, TextRun, HeadingLevel, Table, TableRow, TableCell, WidthType, BorderStyle, AlignmentType,
  ImageRun, Bookmark, LevelFormat, ShadingType, TableLayoutType, TableOfContents, PageReference, Footer, PageNumber,
  NumberFormat, PageOrientation, TabStopType, LeaderType, SectionType, HeightRule, VerticalAlign,
} from 'docx';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const proje = join(kok, '..');
const MD = join(kok, 'docs/final_rapor');
const kucukIdx = process.argv.indexOf('--kucuk');
const KUCUK = kucukIdx > 0 ? process.argv[kucukIdx + 1] : null;
const GORSEL_KLASORLERI = [...(KUCUK ? [KUCUK] : []), join(MD, 'img'), join(kok, 'docs/rapor'), join(kok, 'docs/er')];
const CIKTI = join(proje, 'grp_A_7_ReportFinal.docx');

const BOLUM_ADI = ['', 'BİRİNCİ BÖLÜM', 'İKİNCİ BÖLÜM', 'ÜÇÜNCÜ BÖLÜM', 'DÖRDÜNCÜ BÖLÜM', 'BEŞİNCİ BÖLÜM', 'ALTINCI BÖLÜM',
  'YEDİNCİ BÖLÜM', 'SEKİZİNCİ BÖLÜM', 'DOKUZUNCU BÖLÜM', 'ONUNCU BÖLÜM'];
// md dosyası henüz yazılmamış bölümler için yer tutucu başlıklar (final rapor yönergesindeki sıra; 01_giris.md 1.4)
const VARSAYILAN_BASLIK = { 1: 'Giriş', 2: 'Gereksinimler ve Karşılanma Durumu', 3: 'Veri Yapısının Son Hâli', 4: 'Karmaşık Sorgular',
  5: 'Saklı Yordamlar, Tetikleyiciler ve Hata Ayıklama', 6: 'Kullanıcı Arayüzü ve Devreye Alma', 7: 'Diğer Entegrasyonlar',
  8: 'Çalışma Adam-Saat Değerleri', 9: 'Sonuç ve Değerlendirme' };

// sayfa düzeni (v3.1): A4 dikey; yatay sayfada v3.1'deki yatay şekil sayfalarının kenar boşlukları
const DIKEY = { size: { width: 11906, height: 16838 }, margin: { top: 1418, right: 1418, bottom: 1418, left: 1985, header: 708, footer: 708 } };
const YATAY = { size: { width: 11906, height: 16838, orientation: PageOrientation.LANDSCAPE }, margin: { top: 1134, right: 1080, bottom: 1134, left: 1080, header: 708, footer: 708 } };
const TW = 11906 - 1418 - 1985;            // dikey metin genişliği: 8503 dxa
const TW_YATAY = 16838 - 1080 - 1080;      // yatay metin genişliği: 14678 dxa
const CIZGI = { style: BorderStyle.SINGLE, size: 8, color: '000000' }, YOK = { style: BorderStyle.NONE, size: 0, color: 'FFFFFF' };
const INCE = { style: BorderStyle.SINGLE, size: 4, color: '808080' };

// ---------- yardımcılar ----------
function gorselBoyut(buf) {
  if (buf[0] === 0x89 && buf[1] === 0x50) return { tip: 'png', w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) };
  if (buf[0] === 0xff && buf[1] === 0xd8) {               // JPEG: SOFn işaretinden boyut
    let i = 2;
    while (i < buf.length) {
      if (buf[i] !== 0xff) { i++; continue; }
      const m = buf[i + 1], len = buf.readUInt16BE(i + 2);
      if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return { tip: 'jpg', h: buf.readUInt16BE(i + 5), w: buf.readUInt16BE(i + 7) };
      i += 2 + len;
    }
  }
  throw new Error('desteklenmeyen görsel biçimi');
}
function gorselBul(ad) {
  for (const k of GORSEL_KLASORLERI) { const y = join(k, ad); if (existsSync(y)) return y; }
  return null;
}
// satır içi biçim: **kalın**, `kod`
function satirIci(metin, ek = {}) {
  const runs = []; const re = /(\*\*[^*]+\*\*|`[^`]+`)/g; let son = 0, m;
  const kodEk = Object.fromEntries(Object.entries(ek).filter(([k]) => k !== 'size'));
  while ((m = re.exec(metin))) {
    if (m.index > son) runs.push(new TextRun({ text: metin.slice(son, m.index), ...ek }));
    const p = m[0];
    if (p.startsWith('**')) runs.push(new TextRun({ text: p.slice(2, -2), ...ek, bold: true }));
    else runs.push(new TextRun({ text: p.slice(1, -1), font: 'Consolas', size: ek.size ? ek.size - 2 : 20, ...kodEk }));
    son = re.lastIndex;
  }
  if (son < metin.length) runs.push(new TextRun({ text: metin.slice(son), ...ek }));
  return runs;
}
const govde = metin => new Paragraph({ children: satirIci(metin), alignment: AlignmentType.JUSTIFIED, indent: { firstLine: 709 } });
const hucreleriAyir = s => s.trim().replace(/^\||\|$/g, '').split(/(?<!\\)\|/).map(x => x.trim().replace(/\\\|/g, '|'));

// üç çizgili tablo (v3.1): başlık satırının üstünde ve altında, son satırın altında çizgi
function tabloYap(satirlar, genislik = TW, yaziBoyu = 19, hucreIcerik = null, sabitGen = null) {
  const hucreler = satirlar.map(hucreleriAyir);
  const bas = hucreler[0], govdeSat = hucreler.slice(2);
  const nk = bas.length;
  const satirlarH = hucreler.filter((_, j) => j !== 1);
  const uzun = Array.from({ length: nk }, (_, i) => Math.max(...satirlarH.map(r => Math.min(60, (r[i] || '').replace(/[`*]/g, '').length))));
  // en az genişlik: sütundaki en uzun bölünmez sözcük sığsın (büyük harf daha geniş sayılır)
  const sozGen = w => [...w].reduce((t, c) => t + (/[A-ZÇĞİÖŞÜ]/.test(c) ? 135 : 100), 0);
  const enAz = Array.from({ length: nk }, (_, i) => 200 + Math.max(...satirlarH.map(r => Math.max(0, ...(r[i] || '').replace(/[`*]/g, '').split(/\s+/).map(sozGen)))));
  const toplam = uzun.reduce((a, b) => a + Math.max(4, b), 0);
  let gen = uzun.map((u, i) => Math.max(enAz[i], Math.round(genislik * Math.max(4, u) / toplam)));
  const fazla = gen.reduce((a, b) => a + b, 0) - genislik;
  if (fazla > 0) {
    const pay = gen.map((g, i) => Math.max(0, g - enAz[i])); const pt = pay.reduce((a, b) => a + b, 0);
    if (pt >= fazla) gen = gen.map((g, i) => Math.round(g - fazla * pay[i] / pt)); else gen = gen.map(g => Math.round(g * genislik / (genislik + fazla)));
  }
  gen = gen.map(g => Math.max(500, g));
  gen[gen.indexOf(Math.max(...gen))] += genislik - gen.reduce((a, b) => a + b, 0);
  if (sabitGen) gen = sabitGen;
  const hucre = (metin, i, basMi, sonMu) => new TableCell({
    width: { size: gen[i], type: WidthType.DXA },
    borders: { top: basMi ? CIZGI : YOK, bottom: basMi || sonMu ? CIZGI : YOK, left: YOK, right: YOK },
    margins: { top: 40, bottom: 40, left: 80, right: 80 },
    children: hucreIcerik && !basMi ? hucreIcerik(metin, i)
      : [new Paragraph({ spacing: { line: 240 }, keepNext: basMi, children: satirIci(metin, { size: yaziBoyu, bold: basMi || undefined }) })],
  });
  return new Table({
    width: { size: genislik, type: WidthType.DXA }, layout: TableLayoutType.FIXED, columnWidths: gen,
    borders: { top: YOK, bottom: YOK, left: YOK, right: YOK, insideHorizontal: YOK, insideVertical: YOK },
    rows: [new TableRow({ tableHeader: true, cantSplit: true, children: bas.map((m, i) => hucre(m, i, true, false)) }),
      ...govdeSat.map((r, j) => new TableRow({ cantSplit: true, children: bas.map((_, i) => hucre(r[i] ?? '', i, false, j === govdeSat.length - 1)) }))],
  });
}

// tek hücreli kutu (değişiklik kutusu, görsel yer tutucusu)
function kutu(cocuklar, { dolgu = 'F2F2F2', kenar = INCE, yukseklik } = {}) {
  return new Table({
    width: { size: TW, type: WidthType.DXA }, layout: TableLayoutType.FIXED, columnWidths: [TW],
    borders: { top: kenar, bottom: kenar, left: kenar, right: kenar, insideHorizontal: YOK, insideVertical: YOK },
    rows: [new TableRow({
      cantSplit: true, ...(yukseklik ? { height: { value: yukseklik, rule: HeightRule.ATLEAST } } : {}),
      children: [new TableCell({
        width: { size: TW, type: WidthType.DXA }, verticalAlign: yukseklik ? VerticalAlign.CENTER : undefined,
        borders: { top: kenar, bottom: kenar, left: kenar, right: kenar },
        shading: { type: ShadingType.CLEAR, color: 'auto', fill: dolgu },
        margins: { top: 100, bottom: 100, left: 160, right: 160 }, children: cocuklar,
      })],
    })],
  });
}

// ---------- md → gövde öğeleri ----------
const tablolar = [], sekiller = [], eksikGorseller = [], uyarilar = [];
let listeNo = 0;

function bolumBasi(no, baslik) {
  return [
    new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: true, children: [new TextRun(BOLUM_ADI[no] || `${no}. BÖLÜM`)] }),
    new Paragraph({ heading: HeadingLevel.HEADING_2, spacing: { before: 414 }, children: [new TextRun(`${no}. ${baslik}`)] }),
  ];
}

function mdIsle(dosya, metin) {
  const cocuklar = [];
  const satirlar = metin.replace(/\r/g, '').split('\n');
  let bolum = 0, tNo = 0, sNo = 0, bekleyenBaslik = null;
  for (let i = 0; i < satirlar.length; i++) {
    const s = satirlar[i];
    if (!s.trim()) continue;
    let m;
    if ((m = s.match(/^# (\d+)\. (.*)$/))) { bolum = Number(m[1]); cocuklar.push(...bolumBasi(bolum, m[2].trim())); }
    else if ((m = s.match(/^# (.*)$/))) {           // numarasız bölüm (ör. Kaynakça, Ekler)
      cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: true, children: [new TextRun(m[1].trim().toLocaleUpperCase('tr-TR'))] }));
    }
    else if ((m = s.match(/^## (.*)$/))) cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_3, spacing: { before: 414 }, children: [new TextRun(m[1].trim())] }));
    else if ((m = s.match(/^### (.*)$/))) cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_4, spacing: { before: 300 }, children: [new TextRun(m[1].trim())] }));
    else if ((m = s.match(/^Tablo: (.*)$/))) bekleyenBaslik = m[1].trim();
    else if (s.trimStart().startsWith('|')) {
      const blok = []; while (i < satirlar.length && satirlar[i].trimStart().startsWith('|')) blok.push(satirlar[i++]); i--;
      tNo++;
      const ad = `tablo_${bolum}_${tNo}`, baslik = bekleyenBaslik || 'Tablo';
      if (!bekleyenBaslik) uyarilar.push(`başlıksız tablo: ${dosya} satır ${i + 1}`);
      tablolar.push({ ad, no: `Tablo ${bolum}.${tNo}`, baslik });
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { before: 300 }, children: [new Bookmark({ id: ad, children: [new TextRun({ text: `Tablo ${bolum}.${tNo}`, bold: true })] })] }));
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { after: 80 }, children: [new TextRun({ text: baslik, italics: true })] }));
      bekleyenBaslik = null;
      cocuklar.push(tabloYap(blok));
      cocuklar.push(new Paragraph({ spacing: { after: 120 }, children: [] }));
    } else if ((m = s.match(/^> Şekil [\d.]+ (.*) \(([^)]+)\)\s*$/))) {
      sNo++;
      const dosyaAdi = m[2].trim().split('/').pop();
      const ad = `sekil_${bolum}_${sNo}`;
      sekiller.push({ ad, no: `Şekil ${bolum}.${sNo}`, baslik: m[1].trim() });
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { before: 300 }, children: [new Bookmark({ id: ad, children: [new TextRun({ text: `Şekil ${bolum}.${sNo}`, bold: true })] })] }));
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { after: 80 }, children: [new TextRun({ text: m[1].trim(), italics: true })] }));
      const yol = gorselBul(dosyaAdi);
      if (yol) {
        const buf = readFileSync(yol); const b = gorselBoyut(buf);
        const maxW = 560, maxH = 760;                     // piksel (96 dpi): en çok 14,8 cm × 20,1 cm
        let w = Math.min(maxW, b.w), h = Math.round(w * b.h / b.w); if (h > maxH) { h = maxH; w = Math.round(maxH * b.w / b.h); }
        cocuklar.push(new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 200, line: 240 }, children: [new ImageRun({ type: b.tip, data: buf, transformation: { width: w, height: h } })] }));
      } else {
        eksikGorseller.push(`${sekiller.at(-1).no}: ${dosyaAdi}`);
        cocuklar.push(kutu([new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ text: `GÖRSEL EKLENECEK: ${dosyaAdi}`, color: '666666', bold: true })] })],
          { dolgu: 'F7F7F7', kenar: { style: BorderStyle.SINGLE, size: 8, color: '999999' }, yukseklik: 2600 }));
        cocuklar.push(new Paragraph({ spacing: { after: 200 }, children: [] }));
      }
    } else if (s.startsWith('```degisiklik')) {
      const ic = []; i++; while (i < satirlar.length && !satirlar[i].startsWith('```')) ic.push(satirlar[i++]);
      const paragraflar = [new Paragraph({ spacing: { line: 276, after: 60 }, keepNext: true, children: [new TextRun({ text: 'Önceki sürüme göre değişiklikler', bold: true })] })];
      for (const k of ic) {
        if (!k.trim()) continue;
        if (/^\* /.test(k)) paragraflar.push(new Paragraph({ numbering: { reference: 'kutu', level: 0 }, alignment: AlignmentType.JUSTIFIED, spacing: { line: 276, after: 40 }, children: satirIci(k.slice(2), { size: 22 }) }));
        else paragraflar.push(new Paragraph({ alignment: AlignmentType.JUSTIFIED, spacing: { line: 276, after: 40 }, children: satirIci(k, { size: 22 }) }));
      }
      cocuklar.push(new Paragraph({ spacing: { before: 120, line: 240 }, children: [] }));
      cocuklar.push(kutu(paragraflar));
      cocuklar.push(new Paragraph({ spacing: { after: 120, line: 240 }, children: [] }));
    } else if (s.startsWith('```')) {
      const kod = []; i++; while (i < satirlar.length && !satirlar[i].startsWith('```')) kod.push(satirlar[i++]);
      kod.forEach((k, j) => cocuklar.push(new Paragraph({
        keepLines: true, keepNext: j < kod.length - 1 && kod.length <= 25,
        spacing: { line: 240, before: j === 0 ? 80 : 0, after: j === kod.length - 1 ? 160 : 0 },
        shading: { type: ShadingType.CLEAR, color: 'auto', fill: 'F3F4F6' },
        children: [new TextRun({ text: k.replace(/\t/g, '    ') || ' ', font: 'Consolas', size: 18 })],
      })));
    } else if (/^\* /.test(s)) {
      while (i < satirlar.length && /^\* /.test(satirlar[i])) {
        cocuklar.push(new Paragraph({ style: 'ListParagraph', numbering: { reference: 'madde', level: 0 }, alignment: AlignmentType.JUSTIFIED, children: satirIci(satirlar[i].slice(2)) })); i++;
      }
      i--;
    } else if (/^\d+\. /.test(s)) {
      listeNo++;
      while (i < satirlar.length && /^\d+\. /.test(satirlar[i])) {
        cocuklar.push(new Paragraph({ style: 'ListParagraph', numbering: { reference: 'sira', level: 0, instance: listeNo }, alignment: AlignmentType.JUSTIFIED, children: satirIci(satirlar[i].replace(/^\d+\. /, '')) })); i++;
      }
      i--;
    } else if (s.startsWith('> ')) cocuklar.push(govde(s.slice(2)));
    else cocuklar.push(govde(s.trim()));
  }
  return { bolum, cocuklar };
}

// bölüm dosyaları: ^\d\d_.*\.md$ sırasıyla; 00_bilgiler.md atlanır; eksik bölümler (1–9) yer tutucuyla
const dosyalar = readdirSync(MD).filter(f => /^\d\d_.*\.md$/.test(f) && !f.startsWith('00_')).sort();
const govdeCocuklari = [];
const mevcut = new Map(dosyalar.map(f => [Number(f.slice(0, 2)), f]));
const sonNo = Math.max(9, ...mevcut.keys());
const yerTutucuBolumler = [];
for (let no = 1; no <= sonNo; no++) {
  const f = mevcut.get(no);
  if (f) govdeCocuklari.push(...mdIsle(f, readFileSync(join(MD, f), 'utf8')).cocuklar);
  else if (VARSAYILAN_BASLIK[no]) {
    yerTutucuBolumler.push(`${no}. ${VARSAYILAN_BASLIK[no]}`);
    govdeCocuklari.push(...bolumBasi(no, VARSAYILAN_BASLIK[no]));
    govdeCocuklari.push(kutu([new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ text: `BÖLÜM METNİ EKLENECEK (${String(no).padStart(2, '0')}_*.md)`, color: '666666', bold: true })] })],
      { dolgu: 'F7F7F7', kenar: { style: BorderStyle.SINGLE, size: 8, color: '999999' }, yukseklik: 1400 }));
  }
}

// ---------- kapak (v3.1 ile aynı düzen) ----------
const k14 = (text, ek = {}) => new Paragraph({ alignment: AlignmentType.CENTER, children: text ? [new TextRun({ text, size: 28, ...ek })] : [] });
const logoYol = join(proje, 'okulLogo.png');
const kapak = [
  k14('ESKİŞEHİR OSMANGAZİ ÜNİVERSİTESİ'), k14('MÜHENDİSLİK MİMARLIK FAKÜLTESİ'), k14('BİLGİSAYAR MÜHENDİSLİĞİ BÖLÜMÜ'), k14(''),
  ...(existsSync(logoYol) ? [new Paragraph({ alignment: AlignmentType.CENTER, children: [new ImageRun({ type: 'png', data: readFileSync(logoYol), transformation: { width: 112, height: 112 },
    altText: { name: 'logo', title: 'ESOGÜ logosu', description: 'Eskişehir Osmangazi Üniversitesi logosu' } })] })] : []),
  k14(''),
  k14('VERİ TABANI YÖNETİM SİSTEMLERİ DERSİ (A ŞUBESİ)'),
  k14('BACA TAKİP VE KONTROL SİSTEMİ', { bold: true }),
  k14('FİNAL RAPORU (v4.0)', { bold: true }),
  k14(''),
  k14('Grup 7'),
  k14('152120201122 – Mustafa Erdem SOLMAZ (Koordinatör)'),
  k14('152120231040 – Burak Efe ŞAHİN'),
  k14('152120231065 – Eren KARAGÜL'),
  k14('151220222122 – Kıvanç Erdem ARSLAN'),
  k14(''),
  k14('Paydaş Kuruluş: Adil Muayene Kontrol ve Eğitim Hizmetleri'),
  k14('(Adil Baca Kontrol)'),
  k14('Proje Yetkilisi: Ufuk TURAN'),
  k14('E-Posta: ufukturan@adilmuayene.com.tr'),
  k14('GSM: 05539874530'),
  k14(''),
  k14('Ders Öğretmeni: Prof. Dr. Ahmet YAZICI'),
  k14('Uygulama: https://adilmuayeneyonetim.com'),
  k14(''),
  k14('Eskişehir, Aralık 2026'),
];

// ---------- sürüm kontrol tablosu (yatay sayfa) ----------
const surumMd = readFileSync(join(MD, 'surum_tablosu.md'), 'utf8').replace(/\r/g, '').split('\n').filter(s => s.trimStart().startsWith('|'));
const SURUM_YAZI = 18;
const surumSayfasi = [
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 120 }, children: [new TextRun({ text: 'Sürüm Kontrol Tablosu', bold: true })] }),
  new Paragraph({ alignment: AlignmentType.JUSTIFIED, spacing: { line: 240, after: 160 }, children: [new TextRun({ text:
    'Raporun ders adımlarına göre teslim edilen sürümleri ve her sürümde eklenen, çıkarılan veya değiştirilen başlıca konular aşağıda verilmiştir. Ayrıntılı değişiklikler her bölümün başındaki kutuda yer almaktadır.', size: 20 })] }),
  tabloYap(surumMd, TW_YATAY, SURUM_YAZI, (metin, i) => {
    const maddeler = metin.split(/\s+;\s+/).map(x => x.trim()).filter(Boolean);
    if (i < 3 || maddeler.length === 0) return [new Paragraph({ spacing: { line: 240 }, children: satirIci(metin, { size: SURUM_YAZI, bold: i === 0 || undefined }) })];
    return maddeler.map(x => new Paragraph({ spacing: { line: 240, after: 20 }, indent: { left: 170, hanging: 170 }, children: satirIci('• ' + x, { size: SURUM_YAZI }) }));
  }, [1000, 1250, 1900, 5800, TW_YATAY - 1000 - 1250 - 1900 - 5800]),
];

// ---------- ön kısım: içindekiler, tablolar ve şekiller listesi ----------
const ortaBaslik = (text, sayfaBasi) => new Paragraph({ alignment: AlignmentType.CENTER, pageBreakBefore: sayfaBasi, children: [new TextRun({ text, bold: true })] });
const listeSatiri = g => new Paragraph({
  tabStops: [{ type: TabStopType.LEFT, position: 1134 }, { type: TabStopType.RIGHT, position: TW, leader: LeaderType.DOT }],
  indent: { left: 1134, hanging: 1134 },
  children: [new TextRun(g.no), new TextRun({ text: '\t' + g.baslik }), new TextRun('\t'), new PageReference(g.ad, { hyperlink: true })],
});
const onKisim = [
  ortaBaslik('İçindekiler', false), new Paragraph({ children: [] }),
  new TableOfContents('İçindekiler', { hyperlink: true, headingStyleRange: '1-4' }),
  ortaBaslik('Tablolar Listesi', true), new Paragraph({ children: [] }),
  ...(tablolar.length ? tablolar.map(listeSatiri) : [new Paragraph({ children: [new TextRun('Tablo bulunmamaktadır.')] })]),
  ortaBaslik('Şekiller Listesi', true), new Paragraph({ children: [] }),
  ...(sekiller.length ? sekiller.map(listeSatiri) : [new Paragraph({ children: [new TextRun('Şekil bulunmamaktadır.')] })]),
];

// ---------- belge ----------
const sayfaNo = () => ({ default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, spacing: { line: 240 }, children: [new TextRun({ children: [PageNumber.CURRENT] })] })] }) });
const bosAlt = () => ({ default: new Footer({ children: [new Paragraph({ children: [] })] }) });
const baslikStili = (ek = {}) => ({ run: { font: 'Times New Roman', size: 24, bold: true, color: '000000' }, paragraph: { keepNext: true, keepLines: true, spacing: { line: 360 }, ...ek } });

const doc = new Document({
  title: 'Baca Takip ve Kontrol Sistemi – Final Raporu (v4.0)',
  creator: 'VTYS A Grup 7',
  features: { updateFields: false },
  numbering: { config: [
    { reference: 'madde', levels: [{ level: 0, format: LevelFormat.BULLET, text: '•', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 709, hanging: 284 } } } }] },
    { reference: 'kutu', levels: [{ level: 0, format: LevelFormat.BULLET, text: '•', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 340, hanging: 227 } } } }] },
    { reference: 'sira', levels: [{ level: 0, format: LevelFormat.DECIMAL, text: '%1.', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 709, hanging: 357 } } } }] },
  ] },
  styles: {
    default: {
      document: { run: { font: 'Times New Roman', size: 24, color: '000000' }, paragraph: { spacing: { line: 360 } } },
      heading1: baslikStili({ alignment: AlignmentType.CENTER }),
      heading2: baslikStili({ alignment: AlignmentType.CENTER }),
      heading3: baslikStili(),
      heading4: baslikStili({ indent: { left: 709 } }),
    },
    paragraphStyles: [
      { id: 'ListParagraph', name: 'List Paragraph', basedOn: 'Normal', quickFormat: true },
      ...[1, 2, 3, 4].map(n => ({ id: `TOC${n}`, name: `toc ${n}`, basedOn: 'Normal', next: 'Normal',
        paragraph: { tabStops: [{ type: TabStopType.RIGHT, position: TW, leader: LeaderType.DOT }], indent: { left: [0, 0, 284, 567][n - 1] } } })),
    ],
  },
  sections: [
    { properties: { page: DIKEY }, footers: bosAlt(), children: kapak },
    { properties: { type: SectionType.NEXT_PAGE, page: { ...YATAY, pageNumbers: { start: 1, formatType: NumberFormat.LOWER_ROMAN } } }, footers: sayfaNo(), children: surumSayfasi },
    { properties: { type: SectionType.NEXT_PAGE, page: { ...DIKEY, pageNumbers: { formatType: NumberFormat.LOWER_ROMAN } } }, footers: sayfaNo(), children: onKisim },
    { properties: { type: SectionType.NEXT_PAGE, page: { ...DIKEY, pageNumbers: { start: 1, formatType: NumberFormat.DECIMAL } } }, footers: sayfaNo(), children: govdeCocuklari },
  ],
});
writeFileSync(CIKTI, await Packer.toBuffer(doc));
const ozet = { cikti: CIKTI, dosyalar, yerTutucuBolumler, tablo: tablolar.length, sekil: sekiller.length, eksikGorseller, uyarilar };
writeFileSync(join(dirname(fileURLToPath(import.meta.url)), 'son_uretim.json'), JSON.stringify(ozet, null, 2));
console.log(`yazıldı: ${CIKTI}`);
console.log(`bölüm dosyaları: ${dosyalar.join(', ')}`);
if (yerTutucuBolumler.length) console.log(`yer tutucu bölümler: ${yerTutucuBolumler.join('; ')}`);
console.log(`tablo: ${tablolar.length}, şekil: ${sekiller.length}`);
if (eksikGorseller.length) console.log(`EKSİK GÖRSELLER (${eksikGorseller.length}):\n  ${eksikGorseller.join('\n  ')}`);
for (const u of uyarilar) console.warn('uyarı:', u);
