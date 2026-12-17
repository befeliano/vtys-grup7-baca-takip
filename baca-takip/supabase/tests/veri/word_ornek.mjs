// Uydurma Word raporları (firmanın RPR001–RPR004 şablonlarının yapısında) — testte programatik üretilir.
// Gerçek müşteri belgesi değildir; kişi, adres, telefon ve firma adları tamamen uydurmadır.
// Kapsanan yapılar: üst/alt bilgi tabloları, yatay (gridSpan) ve dikey (vMerge) birleştirilmiş hücreler,
// hücre içi satır sonu, çok bölümlü belge, köprü (hyperlink) içindeki metin.
import { createRequire } from 'node:module';
const D = createRequire(import.meta.url)('docx');
const { Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, Header, Footer, ExternalHyperlink, WidthType } = D;

// hücre: dize | { m: dize, span?: n, rowSpan?: n, satirlar?: [dize] }
function hucre(h) {
  const o = typeof h === 'string' ? { m: h } : h;
  const satirlar = o.satirlar ?? [o.m];
  return new TableCell({
    columnSpan: o.span, rowSpan: o.rowSpan,
    children: o.paragraflar ? o.paragraflar.map(p => new Paragraph(p)) : [new Paragraph({ children: satirlar.flatMap((s, i) => i ? [new TextRun({ text: s, break: 1 })] : [new TextRun(s)]) })],
  });
}
const tablo = satirlar => new Table({ width: { size: 100, type: WidthType.PERCENTAGE }, rows: satirlar.map(s => new TableRow({ children: s.map(hucre) })) });

function ustBilgi({ kod, no, raporTarihi, muayeneTarihi }) {
  const s = [[{ m: kod, rowSpan: 3 }, 'RAPOR NO', no ?? '-']];
  s.push(['RAPOR TARİHİ', raporTarihi ?? '']);
  s.push(['MUAYENE TARİHİ', muayeneTarihi ?? '']);
  return new Header({ children: [tablo(s)] });
}
const altBilgi = () => new Footer({ children: [tablo([[
  { paragraflar: ['MUAYENEYİ GERÇEKLEŞTİREN', 'Dijital olarak imzalayan', 'DENEME MÜHENDİS', 'Makine Mühendisi'] },
  { paragraflar: ['MUAYENEYİ ONAYLAYAN', 'DENEME ONAYCI', 'Tel: 0000 000 00 00'] },
]])] });

function musteriTablosu(m) {
  return tablo([
    [{ m: 'MÜŞTERİ BİLGİLERİ', span: 4 }],
    ['UYGULAMANIN YAPILDIĞI FİRMA/ŞAHIS ADI', { m: m.ad, span: 3 }],
    ['UYGULAMA ADRESİ', { m: m.adres, span: 3 }],
    ['TELEFON NUMARASI / ABONE NO / E-POSTA', m.tel ?? '-', m.tes ?? '-', m.eposta ?? '-'],
    ['İLGİLİ STANDARTLAR', { m: m.standartlar, span: 3 }],
  ]);
}
function yapiTablosu(y, myk = true) {
  const s = [
    [{ m: 'BACA BİLGİLERİ', span: 4 }],
    ['BACANIN UYGULANDIĞI YAKMA TERTİBATININ TÜRÜ', y.yakma, 'BACA KONUMU', y.konum],
    ['BACA İMALATINI YAPAN FİRMA', y.imalatci, 'BACA MONTAJINI YAPAN FİRMA', y.montajci],
    ['EK BİLGİLER', { m: '-', span: 3 }],
  ];
  if (myk) s.push(['MYK SEVİYE-3 PERSONELİ/BELGE NO', 'DENEME USTA / YB0000/10UY0003-3/00/001', 'MYK SEVİYE-4 PERSONELİ/BELGE NO', '-']);
  return tablo(s);
}
function cihazHatTablosu(c, seriNo = true) {
  return tablo([
    [{ m: 'YAKICI CİHAZ VE BACA HATTI', span: 4 }],
    ['Cihazın Markası/Modeli/Yakıt Türü', c.marka, c.model, c.yakit],
    ['Cihazın Isıl Gücü/Atık Gaz Sıcaklığı/Cihaz Çıkış Çapı', c.guc, c.atik, c.cikis],
    seriNo ? ['Cihaz Sayısı/ Cihazın Brülör Tipi /Cihaz Seri Numarası', '1', c.brulor, c.seri ?? '-']
           : ['Cihaz Sayısı/ Cihazın Brülör Tipi', '1', { m: c.brulor, span: 2 }],
    ['Yakıcı Cihaz İlave Bilgileri / Şaft Ölçüleri', { m: '-', span: 2 }, '-'],
    ['Bacanın Bulunduğu Şehir / Rakım', { m: 'ESKİŞEHİR', span: 2 }, c.rakim],
    ['Yatay Hat Üreticisi / Modeli/ Bölüm Sayısı', c.yatay[0], c.yatay[1], c.yatay[2]],
    ['Yatay Hat Çapı/ Etkili Yükseklik/ Toplam Uzunluk', c.yatay[3], c.yatay[4], c.yatay[5]],
    ['Yatay Hat Direnç Unsurları/ Sistem Tanımı', { m: '1 adet 90° dirsek', span: 2 }, 'T200 N1 D Vm L50040 O00'],
    ['Dikey Hat Üreticisi / Modeli/ Bölüm Sayısı', c.dikey[0], c.dikey[1], c.dikey[2]],
    ['Dikey Hat Çapı/ Etkili Yükseklik/ Toplam Uzunluk', c.dikey[3], c.dikey[4], c.dikey[5]],
    ['Dikey Hat Direnç Unsurları/ Sistem Tanımı', { m: '-', span: 2 }, 'T200 N1 D Vm L50040 O00'],
    ['İlave Bilgiler', { m: '-', span: 3 }],
  ]);
}
function kontrolListesi(sonuclar, m20) {
  return tablo([
    [{ m: 'BACA MONTAJ UYGUNLUK KONTROLÜ', span: 2 }],
    ...sonuclar.map((s, i) => [i === 4 ? { satirlar: [`Madde ${i + 1}: bağlantı elemanları`, '(ilave açıklama satırı)'] } : `Madde ${i + 1}`, s]),
    [{ m: 'YAPILAN TESTLER VE ÖLÇÜMLER', span: 2 }],
    ['SIZDIRMAZLIK TESTİ', m20],
  ]);
}
const sonucTablosu = (sonuc, notlar) => tablo([
  [{ m: 'SONUÇ', span: 2 }], [{ m: sonuc, span: 2 }],
  [{ m: 'NOTLAR', span: 2 }], [{ m: notlar ?? '-', span: 2 }],
]);

const U19 = Array(19).fill('U');

export async function ornekDocxler() {
  const belgeler = [];
  const ekle = (ad, bolumler) => belgeler.push({ ad, doc: new Document({ sections: bolumler }) });

  // 1) Periyodik (RPR003): tam rapor, birleştirilmiş hücreler, standart yazım farkı uyarısı
  ekle('ornek_periyodik.docx', [{
    headers: { default: ustBilgi({ kod: 'RPR003', no: 'B-PE-202500201', raporTarihi: '12.03.2025', muayeneTarihi: '10.03.2025' }) },
    footers: { default: altBilgi() },
    children: [
      musteriTablosu({ ad: 'ÖRNEK KİŞİ ALTI', adres: 'ÇAMLICA MH. ÇINAR SK. NO:8 TEPEBAŞI/ESKİŞEHİR', tel: '0500 000 00 06', tes: 'T.N: 1000000006',
        eposta: 'ornek6@example.com', standartlar: 'TS EN 1443, TS EN 15287-1+A1, TS 7363' }),
      new Paragraph(''),
      yapiTablosu({ yakma: 'C TİPİ', konum: 'BİNA DIŞI', imalatci: 'ÖRNEK BACA İMALAT A.Ş.', montajci: 'ÖRNEK TESİSAT LTD.' }),
      cihazHatTablosu({ marka: 'ÖRNEKMARKA', model: 'KOMBİ 24', yakit: 'DOĞALGAZ', guc: '24 kW', atik: '65°C', cikis: '60 mm', brulor: 'YOĞUŞMALI', seri: 'SN-0006',
        rakim: '792 m', yatay: ['ÖRNEK BACA İMALAT A.Ş.', 'YH-60', '2', '60 mm', '0,5 m', '1,5 m'], dikey: ['ÖRNEK BACA İMALAT A.Ş.', 'DH-80', '6', '80 mm', '12 m', '12,5 m'] }),
      kontrolListesi(U19, 'U'),
      sonucTablosu('Bacanın TS EN 1443 ve TS EN 15287-1 standartlarına uygun olduğu görülmüştür.', 'Bir sonraki periyodik kontrol bir yıl sonradır.'),
    ],
  }]);

  // 2) Montaj (RPR002): uygun değil maddeler, çok parçalı dikey hat, iki bölümlü belge (ikinci bölüm üst bilgiyi devralır)
  ekle('ornek_montaj.docx', [{
    headers: { default: ustBilgi({ kod: 'RPR002', no: 'B-M-202500031', raporTarihi: '02.05.2025', muayeneTarihi: '30.04.2025' }) },
    footers: { default: altBilgi() },
    children: [
      musteriTablosu({ ad: 'ÖRNEK SİTE YÖNETİMİ YEDİ', adres: 'HOŞNUDİYE MAH. 3. CAD. ÖRNEK APT. NO:17 TEPEBAŞI/ESKİŞEHİR', tel: '0222 000 00 07',
        standartlar: 'TS EN 1443, TS 7363' }),
      yapiTablosu({ yakma: 'B TİPİ', konum: 'ŞAFT İÇİ', imalatci: 'ÖRNEK BACA İMALAT A.Ş.', montajci: 'ÖRNEK BACA İMALAT A.Ş.' }),
    ],
  }, {
    children: [
      cihazHatTablosu({ marka: 'ÖRNEKKAZAN', model: 'K-90', yakit: 'DOĞALGAZ', guc: '90.000 kcal/h', atik: '-', cikis: '130 mm', brulor: 'ÜFLEMELİ',
        rakim: '-', yatay: ['-', '-', '-', '130 mm', '0 m', '2 m'], dikey: ['ÖRNEK BACA İMALAT A.Ş.', 'DH-130', '9', '130 mm', '17 m (1) - 1 m (2)', '18 m'] }),
      kontrolListesi(['U', 'U', 'U.D.', ...Array(16).fill('U')], 'U.D'),
      sonucTablosu('Baca birleşim yerlerinin uygun olmadığı görülmüştür.', 'Uygunsuzluk giderildikten sonra yeniden kontrol yapılmalıdır.'),
    ],
  }]);

  // 3) Proje (RPR001): çekiş ve proje uygunluk maddeleri, seri numarası etiketi yok, köprü içindeki e-posta
  ekle('ornek_proje.docx', [{
    headers: { default: ustBilgi({ kod: 'RPR001', no: 'B-PR-202500012', raporTarihi: '05.02.2025', muayeneTarihi: '05.02.2025' }) },
    footers: { default: altBilgi() },
    children: [
      new Table({ rows: [
        new TableRow({ children: [hucre('UYGULAMANIN YAPILDIĞI FİRMA/ŞAHIS ADI'), hucre({ m: 'ÖRNEK İNŞAAT SEKİZ', span: 3 })] }),
        new TableRow({ children: [hucre('UYGULAMA ADRESİ'), hucre({ m: 'VİŞNELİK MAHALLESİ IHLAMUR SOKAK NO: 40 ODUNPAZARI/ESKİŞEHİR', span: 3 })] }),
        new TableRow({ children: [hucre('TELEFON NUMARASI/ABONE NO/E-POSTA'), hucre('0500 000 00 08'), hucre('-'),
          new TableCell({ children: [new Paragraph({ children: [new ExternalHyperlink({ link: 'mailto:ornek8@example.com', children: [new TextRun('ornek8@example.com')] })] })] })] }),
        new TableRow({ children: [hucre('İLGİLİ STANDARTLAR'), hucre({ m: 'TS EN 13384-1, TS EN 1443', span: 3 })] }),
      ] }),
      yapiTablosu({ yakma: 'B TİPİ', konum: 'BİNA İÇİ', imalatci: '-', montajci: '-' }, false),
      cihazHatTablosu({ marka: 'ÖRNEKMARKA', model: 'KAZAN 150', yakit: 'DOĞALGAZ', guc: '154.4 kw', atik: '120 °C', cikis: '200 mm', brulor: 'ATMOSFERİK',
        rakim: '792', yatay: ['-', '-', '-', '200 mm', '1 m', '3 m'], dikey: ['-', '-', '-', '200 mm', '15 m', '16 m'] }, false),
      tablo([
        [{ m: 'BACA ÇEKİŞİ', span: 2 }], ['Basınç şartı (PZ-PZe)', 'U'], ['Kurulum odasına verilen geri basınç', 'U'], ['Sıcaklık şartı (tiob-tg)', 'U'],
        [{ m: 'BACA PROJE UYGUNLUK KONTROLÜ', span: 2 }], ['Ürünlerin performans beyanı', 'U'], ['FÜK belgesi', 'N.U.'], ['Montaj kılavuzu', 'U'], ['Cihaz doğrulama', 'U'],
      ]),
      sonucTablosu('Baca projesinin TS EN 13384-1 hesabına göre yeterli olduğu görülmüştür.'),
    ],
  }]);

  // 4) Sızdırmazlık (RPR004): ölçümden hesaplanan sonuç rapordaki cümleyle çelişir
  ekle('ornek_sizdirmazlik.docx', [{
    headers: { default: ustBilgi({ kod: 'RPR004', no: 'B-S-202500077', raporTarihi: '20.04.2025', muayeneTarihi: '19.04.2025' }) },
    footers: { default: altBilgi() },
    children: [
      musteriTablosu({ ad: 'ÖRNEK KİŞİ DOKUZ', adres: 'EMEK MAH. KAVAK SK. NO:9 D:4 TEPEBAŞI/ESKİŞEHİR', tel: '0500 000 00 09', tes: '1000000009', standartlar: 'TS EN 1443' }),
      tablo([
        [{ m: 'TEST CİHAZI', span: 2 }], ['MARKA', 'ÖRNEKÖLÇER'], ['MODEL', 'T-1'], ['SERİ NUMARASI', 'TC-0001'], ['KULLANILAN APARAT', 'Balon'],
        [{ m: 'TEST BİLGİLERİ', span: 2 }], ['BACANIN KESİT ŞEKLİ VE ÖLÇÜLERİ', 'DAİRESEL 180 mm'], ['UYGULANAN TEST TÜRÜ', 'Basınç düşümü'], ['BACA UZUNLUĞU', '12 m'],
        ['İZİN VERİLEN SIZDIRMAZLIK DEĞERİ', '0,006 l/s.m2'], ['TEST SONUCU', '0,009 l/s.m2'],
        [{ m: 'İLAVE BİLGİLER', span: 2 }], [{ m: 'Test 40 Pa basınçta yapılmıştır.', span: 2 }],
      ]),
      sonucTablosu('Bacanın sızdırmazlık değerinin TS EN 1443 sınırlarını sağladığı görülmüştür.'),
    ],
  }]);

  // 5) Tanınmayan rapor: şablon kodu ve rapor no yok; tarih ve sonuç okunamaz
  ekle('ornek_taninmayan.docx', [{
    headers: { default: new Header({ children: [tablo([['ÖRNEK FİRMA', 'RAPOR NO', '-']])] }) },
    children: [musteriTablosu({ ad: 'ÖRNEK KİŞİ ON', adres: 'ESKİŞEHİR', standartlar: '-' }), sonucTablosu('Değerlendirme yapılmıştır.')],
  }]);

  const sonuc = [];
  for (const b of belgeler) sonuc.push({ ad: b.ad, veri: new Uint8Array(await Packer.toBuffer(b.doc)) });
  return sonuc;
}
