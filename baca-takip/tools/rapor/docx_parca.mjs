// docs/rapor/06..10 *.md → docs/rapor/yeni_bolumler.docx (rapora Word ile eklenecek parça)
// Biçim, mevcut raporla aynıdır: Heading 1/2/3, iki yana yaslı paragraf (ilk satır girintisi), "Tablo x.y" (kalın, yer imli) + italik başlık,
// şekilde başlık görselin üstünde, üç çizgili tablolar (başlık üst/alt çizgi, son satır alt çizgi).
import { readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Document, Packer, Paragraph, TextRun, HeadingLevel, Table, TableRow, TableCell, WidthType, BorderStyle, AlignmentType, ImageRun, Bookmark, LevelFormat, ShadingType, TableLayoutType } from 'docx';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const RAPOR = join(kok, 'docs/rapor'), ER = join(kok, 'docs/er');
const BOLUM_ADI = { 6: 'ALTINCI BÖLÜM', 7: 'YEDİNCİ BÖLÜM', 8: 'SEKİZİNCİ BÖLÜM', 9: 'DOKUZUNCU BÖLÜM', 10: 'ONUNCU BÖLÜM' };
const YATAY = new Set(['sekil_G.png', 'sekil_A.png', 'sekil_B.png', 'sekil_C.png', 'sekil_D.png', 'sekil_E.png', 'sekil_mimari.png', 'sekil_yasam.png']);
const yataySekiller = [];
const TW = 8503;                    // dikey sayfa metin genişliği (dxa)
const CIZGI = { style: BorderStyle.SINGLE, size: 8, color: '000000' }, YOK = { style: BorderStyle.NONE, size: 0, color: 'FFFFFF' };

function pngBoyut(buf) { return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) }; }
// satır içi biçim: **kalın**, `kod`
function satirIci(metin, ek = {}) {
  const runs = []; const re = /(\*\*[^*]+\*\*|`[^`]+`)/g; let son = 0, m;
  while ((m = re.exec(metin))) {
    if (m.index > son) runs.push(new TextRun({ text: metin.slice(son, m.index), ...ek }));
    const p = m[0];
    if (p.startsWith('**')) runs.push(new TextRun({ text: p.slice(2, -2), bold: true, ...ek }));
    else runs.push(new TextRun({ text: p.slice(1, -1), font: 'Consolas', size: ek.size ? ek.size - 2 : 20, ...Object.fromEntries(Object.entries(ek).filter(([k]) => k !== 'size')) }));
    son = re.lastIndex;
  }
  if (son < metin.length) runs.push(new TextRun({ text: metin.slice(son), ...ek }));
  return runs;
}
const govde = metin => new Paragraph({ children: satirIci(metin), alignment: AlignmentType.JUSTIFIED, indent: { firstLine: 709 } });

function tabloYap(satirlar) {
  const hucreler = satirlar.map(s => s.replace(/^\||\|$/g, '').split(/(?<!\\)\|/).map(x => x.trim()));
  const bas = hucreler[0], govdeSat = hucreler.slice(2);
  const nk = bas.length;
  const satirlarH = hucreler.filter((_, j) => j !== 1);
  const uzun = Array.from({ length: nk }, (_, i) => Math.max(...satirlarH.map(r => Math.min(60, (r[i] || '').replace(/[`*]/g, '').length))));
  // en az genişlik: sütundaki en uzun bölünmez sözcük sığsın (9,5 pt ≈ 100 dxa/karakter + hücre iç boşluğu)
  // büyük harfler (ör. RESTRICT) daha geniştir: karakter başına 135 dxa sayılır
  const sozGen = w => [...w].reduce((t, c) => t + (/[A-ZÇĞİÖŞÜ]/.test(c) ? 135 : 100), 0);
  const enAz = Array.from({ length: nk }, (_, i) => 200 + Math.max(...satirlarH.map(r => Math.max(0, ...(r[i] || '').replace(/[`*]/g, '').split(/\s+/).map(sozGen)))));
  const toplam = uzun.reduce((a, b) => a + Math.max(4, b), 0);
  let gen = uzun.map((u, i) => Math.max(enAz[i], Math.round(TW * Math.max(4, u) / toplam)));
  let fazla = gen.reduce((a, b) => a + b, 0) - TW;
  if (fazla > 0) { const pay = gen.map((g, i) => Math.max(0, g - enAz[i])); const pt = pay.reduce((a, b) => a + b, 0);
    if (pt >= fazla) gen = gen.map((g, i) => Math.round(g - fazla * pay[i] / pt)); else gen = gen.map(g => Math.round(g * TW / (TW + fazla))); }
  gen = gen.map(g => Math.max(500, g));
  gen[gen.indexOf(Math.max(...gen))] += TW - gen.reduce((a, b) => a + b, 0);
  const hucre = (metin, i, basMi, sonMu) => new TableCell({
    width: { size: gen[i], type: WidthType.DXA },
    borders: { top: basMi ? CIZGI : YOK, bottom: basMi || sonMu ? CIZGI : YOK, left: YOK, right: YOK },
    margins: { top: 40, bottom: 40, left: 80, right: 80 },
    children: [new Paragraph({ spacing: { line: 240 }, keepNext: basMi, children: satirIci(metin, { size: 19, bold: basMi || undefined }) })],
  });
  return new Table({
    width: { size: TW, type: WidthType.DXA }, layout: TableLayoutType.FIXED, columnWidths: gen,
    borders: { top: YOK, bottom: YOK, left: YOK, right: YOK, insideHorizontal: YOK, insideVertical: YOK },
    rows: [new TableRow({ tableHeader: true, cantSplit: true, children: bas.map((m, i) => hucre(m, i, true, false)) }),
      ...govdeSat.map((r, j) => new TableRow({ cantSplit: true, children: bas.map((_, i) => hucre(r[i] ?? '', i, false, j === govdeSat.length - 1)) }))],
  });
}

const cocuklar = [];
let listeNo = 0;
for (const dosya of readdirSync(RAPOR).filter(f => /^(0[6-9]|10)_.*\.md$/.test(f)).sort()) {
  const satirlar = readFileSync(join(RAPOR, dosya), 'utf8').replace(/\r/g, '').split('\n');
  let bolum = 0, tNo = 0, sNo = 0, bekleyenBaslik = null;
  for (let i = 0; i < satirlar.length; i++) {
    const s = satirlar[i];
    if (!s.trim()) continue;
    let m;
    if ((m = s.match(/^# (\d+)\. (.*)$/))) {
      bolum = Number(m[1]);
      cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: true, children: [new TextRun(BOLUM_ADI[bolum])] }));
      cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_2, spacing: { before: 414 }, children: [new TextRun(`${bolum}. ${m[2]}`)] }));
    } else if ((m = s.match(/^## (.*)$/))) cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_3, spacing: { before: 414 }, children: [new TextRun(m[1])] }));
    else if ((m = s.match(/^### (.*)$/))) cocuklar.push(new Paragraph({ heading: HeadingLevel.HEADING_4, spacing: { before: 300 }, children: [new TextRun(m[1])] }));
    else if ((m = s.match(/^Tablo: (.*)$/))) bekleyenBaslik = m[1];
    else if (s.startsWith('|')) {
      const blok = []; while (i < satirlar.length && satirlar[i].startsWith('|')) blok.push(satirlar[i++]); i--;
      tNo++;
      const ad = `tablo_${bolum}_${tNo}`;
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { before: 300 }, children: [new Bookmark({ id: ad, children: [new TextRun({ text: `Tablo ${bolum}.${tNo}`, bold: true })] })] }));
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { after: 80 }, children: [new TextRun({ text: bekleyenBaslik || 'Tablo', italics: true })] }));
      if (!bekleyenBaslik) console.warn('başlıksız tablo:', dosya, i);
      bekleyenBaslik = null;
      cocuklar.push(tabloYap(blok));
      cocuklar.push(new Paragraph({ spacing: { after: 120 }, children: [] }));
    } else if ((m = s.match(/^> Şekil [\d.]+ (.*) \(([^)]+)\)\s*$/))) {
      sNo++;
      const dosyaAdi = m[2].split('/').pop();
      const yol = dosyaAdi.startsWith('sekil_') && !['sekil_mimari.png', 'sekil_yasam.png'].includes(dosyaAdi) ? join(ER, dosyaAdi) : join(RAPOR, dosyaAdi);
      const buf = readFileSync(yol); const b = pngBoyut(buf);
      const yatay = YATAY.has(dosyaAdi);
      const maxW = yatay ? 920 : 560, maxH = yatay ? 520 : 760;       // piksel (96 dpi): yatay 24,3 cm, dikey 14,8 cm
      let w = maxW, h = Math.round(maxW * b.h / b.w); if (h > maxH) { h = maxH; w = Math.round(maxH * b.w / b.h); }
      const ad = `sekil_${bolum}_${sNo}`;
      if (yatay) yataySekiller.push(ad);
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { before: 300 }, children: [new Bookmark({ id: ad, children: [new TextRun({ text: `Şekil ${bolum}.${sNo}`, bold: true })] })] }));
      cocuklar.push(new Paragraph({ keepNext: true, spacing: { after: 80 }, children: [new TextRun({ text: m[1], italics: true })] }));
      cocuklar.push(new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 200 }, children: [new ImageRun({ type: 'png', data: buf, transformation: { width: w, height: h } })] }));
    } else if (s.startsWith('```')) {
      const kod = []; i++; while (i < satirlar.length && !satirlar[i].startsWith('```')) kod.push(satirlar[i++]);
      kod.forEach((k, j) => cocuklar.push(new Paragraph({ keepLines: true, keepNext: j < kod.length - 1, spacing: { line: 240, before: j === 0 ? 80 : 0, after: j === kod.length - 1 ? 160 : 0 },
        shading: { type: ShadingType.CLEAR, color: 'auto', fill: 'F3F4F6' }, children: [new TextRun({ text: k || ' ', font: 'Consolas', size: 16 })] })));
    } else if (/^\* /.test(s)) {
      while (i < satirlar.length && /^\* /.test(satirlar[i])) { cocuklar.push(new Paragraph({ style: 'ListParagraph', numbering: { reference: 'madde', level: 0 }, alignment: AlignmentType.JUSTIFIED, children: satirIci(satirlar[i].slice(2)) })); i++; }
      i--;
    } else if (/^\d+\. /.test(s)) {
      listeNo++;
      while (i < satirlar.length && /^\d+\. /.test(satirlar[i])) { cocuklar.push(new Paragraph({ style: 'ListParagraph', numbering: { reference: 'sira', level: 0, instance: listeNo }, alignment: AlignmentType.JUSTIFIED, children: satirIci(satirlar[i].replace(/^\d+\. /, '')) })); i++; }
      i--;
    } else if (s.startsWith('> ')) cocuklar.push(govde(s.slice(2)));
    else cocuklar.push(govde(s));
  }
}

const doc = new Document({
  numbering: { config: [
    { reference: 'madde', levels: [{ level: 0, format: LevelFormat.BULLET, text: '•', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 709, hanging: 284 } } } }] },
    { reference: 'sira', levels: [{ level: 0, format: LevelFormat.DECIMAL, text: '%1.', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 709, hanging: 357 } } } }] },
  ] },
  styles: { paragraphStyles: [{ id: 'ListParagraph', name: 'List Paragraph', basedOn: 'Normal', quickFormat: true }] },
  sections: [{ properties: { page: { size: { width: 11906, height: 16838 }, margin: { top: 1418, right: 1418, bottom: 1418, left: 1985 } } }, children: cocuklar }],
});
writeFileSync(join(RAPOR, 'yeni_bolumler.docx'), await Packer.toBuffer(doc));
writeFileSync(join(RAPOR, 'yatay_sekiller.json'), JSON.stringify(yataySekiller));
console.log('yeni_bolumler.docx yazıldı; yatay şekiller:', yataySekiller.join(', '));
