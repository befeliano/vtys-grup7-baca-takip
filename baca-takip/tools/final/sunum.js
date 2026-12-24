// Final sunumu (grp_A_7_sunumFinal.pptx) — lacivert / beyaz palet, 4 konuşmacı, ~8 dk.
// Çalıştırma: pptxgenjs kurulu bir klasörden: node sunum.js <repo kökü>
const path = require('path');
const pptxgen = require('pptxgenjs');
const KOK = process.argv[2] || path.join(__dirname, '..', '..', '..');
const BT = path.join(KOK, 'baca-takip');
const img = (...p) => path.join(BT, ...p);
const PUAN = JSON.parse(process.env.PUAN || '[10,98,95,98,95,90,95,85,90,98]');
// rapor sayfaları (grp_A_7_ReportFinal.pdf, gövde sayfa numarası); rapor yeniden üretilince denetlenir
const SAYFA = JSON.parse(process.env.SAYFA || '{"b1":"1–3","b2":"4–18","b3":"19–32","b4":"33–47","b5":"48–73","b6":"74–103","b64":"94–103","b7":"104–115","b9":"118–120"}');

const THEME = {
  name: 'Baca Takip Lacivert', headFontFace: 'Calibri', bodyFontFace: 'Calibri',
  colors: { dk1: '1B2430', lt1: 'FFFFFF', dk2: '1F2B45', lt2: 'EEF1F6', accent1: '1F2B45', accent2: '3B5A82', accent3: 'D5652B',
    accent4: '687A2B', accent5: '9AA1AB', accent6: 'F3EEE3', hlink: '3B5A82', folHlink: '374A73' },
};
const NAVY = '1F2B45', NAVY2 = '2A3959', BUZ = 'EEF1F6', KREM = 'F3EEE3', TURUNCU = 'D5652B', GRI = '5E6774';

const pres = new pptxgen();
pres.layout = 'LAYOUT_WIDE'; // 13.33 x 7.5
pres.title = 'Baca Takip ve Kontrol Sistemi — Final Sunumu';
pres.author = 'VTYS A Grup 7';
pres.theme = { headFontFace: THEME.headFontFace, bodyFontFace: THEME.bodyFontFace };
const C = pres.SchemeColor;

pres.defineSlideMaster({
  title: 'KOYU', background: { color: NAVY },
  objects: [{ image: { path: img('web/assets/adil-amblem.png'), x: 0.6, y: 0.55, w: 0.75, h: 0.75 } }],
  placeholders: [],
});
pres.defineSlideMaster({
  title: 'ICERIK', background: { color: 'FFFFFF' },
  objects: [
    { image: { path: img('web/assets/adil-amblem.png'), x: 12.35, y: 6.92, w: 0.38, h: 0.38 } },
    { text: { text: 'VTYS A · Grup 7 · Baca Takip ve Kontrol Sistemi', options: { x: 0.6, y: 6.95, w: 8, h: 0.35, fontSize: 10, color: GRI, margin: 0 } } },
  ],
  slideNumber: { x: 11.6, y: 6.95, w: 0.6, h: 0.35, fontSize: 10, color: GRI, align: 'right' },
  placeholders: [],
});

let no = 0;
function icerik(baslik, konusmaci, notlar, bolum) {
  const s = pres.addSlide({ masterName: 'ICERIK', sectionTitle: bolum });
  s.addText(baslik, { x: 0.6, y: 0.4, w: 10.2, h: 0.8, fontSize: 34, bold: true, color: C.text2, margin: 0, isTextBox: true, objectName: 'Başlık' });
  s.addText(konusmaci, { x: 10.6, y: 0.5, w: 2.15, h: 0.45, fontSize: 12, color: 'FFFFFF', fill: { color: NAVY2 }, align: 'center', valign: 'middle', isTextBox: true, objectName: 'Konuşmacı' });
  s.addNotes(notlar); no++;
  return s;
}
// hocanın 4.1 başlıklarındaki özdeğerlendirme yüzdesi ve raporda ayrıntının yeri
function rozet(s, metin) {
  s.addText(metin, { x: 10.6, y: 1.0, w: 2.15, h: 0.38, fontSize: 11, bold: true, color: TURUNCU, align: 'center', valign: 'middle',
    line: { color: TURUNCU, width: 1 }, margin: 0, isTextBox: true, objectName: 'Özdeğerlendirme' });
}
function kaynak(s, metin) {
  s.addText('Raporda: ' + metin, { x: 5.6, y: 6.95, w: 5.85, h: 0.35, fontSize: 10, color: GRI, align: 'right', margin: 0, isTextBox: true, objectName: 'Rapor atfı' });
}
const kart = (s, x, y, w, h, renk = BUZ) => s.addShape(pres.shapes.RECTANGLE, { x, y, w, h, fill: { color: renk }, line: { color: renk }, objectName: 'Kart' });
const resim = (s, p, x, y, w, h, kirp) => s.addImage({ path: p, x, y, w, h, sizing: kirp ? { type: 'cover', w, h } : { type: 'contain', w, h }, altText: path.basename(p) });

// 1 KAPAK
pres.addSection({ title: 'Giriş' });
{
  const s = pres.addSlide({ masterName: 'KOYU', sectionTitle: 'Giriş' });
  s.addText('Baca Takip ve Kontrol Sistemi', { x: 0.6, y: 2.0, w: 12, h: 1.1, fontSize: 48, bold: true, color: 'FFFFFF', margin: 0, isTextBox: true });
  s.addText('Final sunumu · Veri Tabanı Yönetim Sistemleri (A) · Grup 7', { x: 0.6, y: 3.1, w: 12, h: 0.5, fontSize: 20, color: KREM, margin: 0, isTextBox: true });
  s.addText('adilmuayeneyonetim.com', { x: 0.6, y: 3.75, w: 6, h: 0.45, fontSize: 18, color: TURUNCU, bold: true, margin: 0, isTextBox: true });
  const kisiler = [['Mustafa Erdem SOLMAZ', 'Koordinatör, iş analizi'], ['Eren KARAGÜL', 'Arka yüz, veri tabanı'], ['Burak Efe ŞAHİN', 'Ön yüz'], ['Kıvanç Erdem ARSLAN', 'Entegrasyonlar']];
  kisiler.forEach(([a, g], i) => {
    s.addText([{ text: a, options: { bold: true, color: 'FFFFFF', breakLine: true } }, { text: g, options: { color: KREM } }],
      { x: 0.6 + i * 3.05, y: 5.4, w: 2.9, h: 0.8, fontSize: 14, margin: 0, valign: 'top', isTextBox: true });
  });
  s.addText('Paydaş: Adil Muayene Kontrol ve Eğitim Hizmetleri · Ders: Prof. Dr. Ahmet YAZICI', { x: 0.6, y: 6.6, w: 12, h: 0.4, fontSize: 12, color: KREM, margin: 0, isTextBox: true });
  s.addNotes('MUSTAFA (0:20). Merhaba, biz Grup 7. Adil Muayene firması için baca kontrol süreçlerini tek bir veri tabanında toplayan Baca Takip ve Kontrol Sistemini geliştirdik. Uygulama şu an adilmuayeneyonetim.com adresinde canlı. Sırasıyla ben amaç ve süreci, Eren veri tabanını, Burak arayüzü ve canlı demoyu, Kıvanç entegrasyonları ve özdeğerlendirmeyi anlatacak.');
}

// 2 SORUN VE AMAÇ
{
  const s = icerik('Sorun: Word ve Excel ile yürüyen baca kontrolü', 'Mustafa', 'MUSTAFA (0:30). Firma iki iş yapıyor: mevcut bacaların periyodik kontrolü ve yeni bacaların proje, montaj, sızdırmazlık süreci. Önceden her şey Word ve Excel ile yürüyordu: aynı adres her raporda farklı yazıldığı için bir bacanın geçmişi bulunamıyordu, periyodik vadeler elle izleniyordu, rapor numaraları elle veriliyordu. Hedefimiz kuralları uygulamaya değil doğrudan veri tabanına emanet eden, rol tabanlı ve sahada internetsiz de çalışan bir sistem kurmaktı.', 'Giriş');
  kart(s, 0.6, 1.5, 5.9, 5.1, BUZ);
  s.addText('Önce', { x: 0.9, y: 1.7, w: 5.3, h: 0.5, fontSize: 22, bold: true, color: C.text2, margin: 0, isTextBox: true });
  s.addText([
    { text: 'Aynı adres her raporda farklı yazılıyor (Cad. / Cadde / Cd.)', options: { bullet: true, breakLine: true } },
    { text: 'Periyodik vade ve rapor numarası elle izleniyor', options: { bullet: true, breakLine: true } },
    { text: 'Onaydan sonra rapor değiştirilebiliyor, sahtesi ayırt edilemiyor', options: { bullet: true, breakLine: true } },
    { text: 'Sahada internet yokken veri kâğıda yazılıyor', options: { bullet: true } },
  ], { x: 0.9, y: 2.3, w: 5.3, h: 4.0, fontSize: 16, color: C.text1, paraSpaceAfter: 10, valign: 'top', isTextBox: true });
  kart(s, 6.85, 1.5, 5.9, 5.1, NAVY);
  s.addText('Şimdi', { x: 7.15, y: 1.7, w: 5.3, h: 0.5, fontSize: 22, bold: true, color: 'FFFFFF', margin: 0, isTextBox: true });
  s.addText([
    { text: 'Adres normalizasyonu ve benzer bina uyarısı (pg_trgm)', options: { bullet: true, breakLine: true } },
    { text: 'Vade takvimi, e-posta hatırlatması, otomatik rapor no', options: { bullet: true, breakLine: true } },
    { text: 'İkinci mühendis onayı, kilitli rapor, QR ile doğrulama', options: { bullet: true, breakLine: true } },
    { text: 'Çevrimdışı taslak, bağlantı gelince otomatik eşitleme', options: { bullet: true } },
  ], { x: 7.15, y: 2.3, w: 5.3, h: 4.0, fontSize: 16, color: 'FFFFFF', paraSpaceAfter: 10, valign: 'top', isTextBox: true });
}

// 3 RAKAMLARLA + SÜRÜMLER
{
  const s = icerik('Dört sürümde gereksinimden canlı sisteme', 'Mustafa', 'MUSTAFA (0:40). Projeyi dört ana raporla ilerlettik. Ekimde v1 ile gereksinim analizi, Kasım başında v2 ile ilk sunum, Aralık başında v3.1 ile veri tabanı tasarımı ve çalışan uygulama, şimdi de final v4 ile canlı yayın. Gereksinimler 58 fonksiyoneldan 72ye, veri tabanı gereksinimleri 114e çıktı. Bugün 205 gereksinimin 191i karşılanıyor; kalan 14ü kısmen karşılanıyor ya da canlıda henüz denenmedi.', 'Giriş');
  const stat = [['205', 'gereksinim'], ['32', 'tablo'], ['59', 'tetikleyici'], ['58', 'fonksiyon ve yordam'], ['23', 'ekran']];
  stat.forEach(([n, e], i) => {
    const x = 0.6 + i * 2.48;
    s.addText(n, { x, y: 1.5, w: 2.3, h: 1.0, fontSize: 54, bold: true, color: C.text2, margin: 0, isTextBox: true });
    s.addText(e, { x, y: 2.5, w: 2.3, h: 0.4, fontSize: 15, color: GRI, margin: 0, isTextBox: true });
  });
  const surum = [['v1', 'Ekim', 'Gereksinim analizi', '58 FR · 104 VG'], ['v2', 'Kasım', '1. sunum, kısıtlar', '26 kısıt'], ['v3.1', 'Aralık', 'Veri tabanı + uygulama', '31 tablo · 72 FR'], ['v4.0', '26 Aralık', 'Canlı yayın · final', 'adilmuayeneyonetim.com']];
  s.addShape(pres.shapes.LINE, { x: 1.2, y: 4.15, w: 10.9, h: 0, line: { color: '9AA1AB', width: 2 }, objectName: 'Zaman çizgisi' });
  surum.forEach(([v, t, a, d], i) => {
    const x = 0.6 + i * 3.1;
    s.addShape(pres.shapes.OVAL, { x: x + 0.35, y: 3.9, w: 0.5, h: 0.5, fill: { color: i === 3 ? TURUNCU : NAVY }, line: { color: 'FFFFFF', width: 2 } });
    s.addText(v, { x, y: 4.55, w: 2.9, h: 0.5, fontSize: 22, bold: true, color: C.text2, margin: 0, isTextBox: true });
    s.addText([{ text: t, options: { bold: true, breakLine: true } }, { text: a, options: { breakLine: true } }, { text: d, options: { color: GRI } }],
      { x, y: 5.05, w: 2.9, h: 1.2, fontSize: 14, color: C.text1, margin: 0, valign: 'top', isTextBox: true });
  });
  s.addText([{ text: 'Teknolojiler  ', options: { bold: true, color: C.text2 } }, { text: 'PostgreSQL 17 (Supabase) · PL/pgSQL · PGlite · JavaScript PWA · Supabase Auth, Edge Functions, Storage · Hostinger · GitHub' }],
    { x: 0.6, y: 6.3, w: 12.1, h: 0.4, fontSize: 14, color: C.text1, margin: 0, isTextBox: true, objectName: 'Teknolojiler' });
  rozet(s, 'Öz. 1 · değişme %' + PUAN[0]); kaynak(s, `Bölüm 1–2, s. ${SAYFA.b1} ve ${SAYFA.b2}`);
}

// 4 VERİ YAPISI
pres.addSection({ title: 'Veri tabanı' });
{
  const s = icerik('Veri yapısı: 32 tablo, kurallar veri tabanında', 'Eren', 'EREN (0:40). Şemamız Supabase üzerinde PostgreSQL 17. Merkezde bina, baca, kontrol ve rapor var; yeni baca için proje, montaj, sızdırmazlık zinciri onceki_kontrol_id ile bağlanıyor. 45 yabancı anahtar, 61 CHECK, 99 dizin, 64 satır düzeyi güvenlik politikası var. Kullanıcı rollerinin hiçbirinde silme yetkisi yok; onaylı kayıt değişmiyor, revizyon açılıyor. Birinci sunumdaki 29 tablodan 32ye çıktık; son eklenen hata_kaydi, reddedilen denemeleri tutuyor.', 'Veri tabanı');
  resim(s, img('docs/final_rapor/img/er_sekil_G.png'), 0.6, 1.45, 8.3, 5.2);
  const m = [['45', 'yabancı anahtar'], ['99', 'dizin (trigram, kısmi benzersiz)'], ['64', 'RLS politikası, 4 rol']];
  m.forEach(([n, e], i) => {
    kart(s, 9.2, 1.55 + i * 0.95, 3.55, 0.82, BUZ);
    s.addText(n, { x: 9.4, y: 1.55 + i * 0.95, w: 1.2, h: 0.82, fontSize: 28, bold: true, color: C.text2, valign: 'middle', margin: 0, isTextBox: true });
    s.addText(e, { x: 10.55, y: 1.55 + i * 0.95, w: 2.1, h: 0.82, fontSize: 14, color: C.text1, valign: 'middle', margin: 0, isTextBox: true });
  });
  kart(s, 9.2, 4.45, 3.55, 2.2, NAVY);
  s.addText([{ text: 'Birinci sunumdan sonra', options: { bold: true, breakLine: true } },
    { text: '29 → 32 tablo (aktarım, hata kaydı)', options: { bullet: true, breakLine: true } },
    { text: 'camelCase → snake_case, 32 ENUM', options: { bullet: true, breakLine: true } },
    { text: 'Parola alanı kaldırıldı (Google girişi)', options: { bullet: true, breakLine: true } },
    { text: 'Revizyon ve süreç zinciri alanları', options: { bullet: true } }],
    { x: 9.35, y: 4.55, w: 3.3, h: 2.0, fontSize: 13, color: 'FFFFFF', valign: 'top', paraSpaceAfter: 3, margin: 0, isTextBox: true, objectName: 'Revizyonlar' });
  rozet(s, 'Öz. 2 · %' + PUAN[1]); kaynak(s, `Bölüm 3, s. ${SAYFA.b3}`);
}

// 5 KARMAŞIK SORGULAR
{
  const s = icerik('Karmaşık sorgular: ekranların arkasındaki SQL', 'Eren', 'EREN (0:40). Üç karmaşık sorguyu örnek veriyorum. fn_benzer_bina_bul: yeni bina eklerken adresi normalize edip pg_trgm benzerliğiyle aynı binanın farklı yazımlarını bulur; kapı numarası farklıysa benzerliği 0,84te keser, No 5 ile No 15 aynı bina sayılmaz. fn_istatistik: CTEler, filtreli toplamalar ve rank pencere fonksiyonuyla istatistik ekranının tablolarını tek JSON olarak döndürür. fn_olasi_mukerrer: tabloyu kendisiyle birleştirip benzer adresli bina çiftlerini ve aynı telefonlu müşterileri listeler. Hepsi satır düzeyi güvenlik altında, kullanıcının rolüne göre çalışıyor.', 'Veri tabanı');
  const q = [
    ['fn_benzer_bina_bul', 'Yeni bina ekranı', "case when rakamlar farklı\n then least(similarity(\n  b2.adres_normalize,\n  v_anahtar), 0.84)\n else similarity(…) end\nwhere s.skor >= v_uyari"],
    ['fn_istatistik', 'İstatistik ekranı', "rank() over (\n partition by g.kontrol_turu,\n              g.yil\n order by g.uygun_degil desc)\ncount(*) filter (where\n s.sonuc = 'UD')"],
    ['fn_olasi_mukerrer', 'İstatistik → mükerrer', "from bina a join bina b\n  on b.ilce_id = a.ilce_id\n and b.bina_id > a.bina_id\n and a.adres_normalize\n   % b.adres_normalize"],
  ];
  q.forEach(([ad, ekran, kod], i) => {
    const x = 0.6 + i * 4.1;
    kart(s, x, 1.5, 3.9, 5.1, BUZ);
    s.addText(ad, { x: x + 0.25, y: 1.7, w: 3.4, h: 0.5, fontSize: 18, bold: true, color: C.text2, margin: 0, isTextBox: true });
    s.addText(ekran, { x: x + 0.25, y: 2.2, w: 3.4, h: 0.4, fontSize: 14, color: GRI, margin: 0, isTextBox: true });
    s.addText(kod, { x: x + 0.25, y: 2.8, w: 3.4, h: 2.3, fontSize: 13, fontFace: 'Courier New', color: 'FFFFFF', fill: { color: NAVY }, margin: 8, valign: 'top', isTextBox: true });
  });
  s.addText('Aynı adresin farklı yazımı', { x: 0.85, y: 5.3, w: 3.4, h: 1.1, fontSize: 14, color: C.text1, margin: 0, valign: 'top', isTextBox: true });
  s.addText('Kontrol türü ve yıla göre en sık uygunsuz çıkan maddeler', { x: 4.95, y: 5.3, w: 3.4, h: 1.1, fontSize: 14, color: C.text1, margin: 0, valign: 'top', isTextBox: true });
  s.addText('Olası mükerrer bina ve müşteri çiftleri', { x: 9.05, y: 5.3, w: 3.4, h: 1.1, fontSize: 14, color: C.text1, margin: 0, valign: 'top', isTextBox: true });
  rozet(s, 'Öz. 3 · %' + PUAN[2]); kaynak(s, `Bölüm 4, s. ${SAYFA.b4}`);
}

// 6 TETİKLEYİCİ / YORDAM / HATA
{
  const s = icerik('Tetikleyici, yordam ve hata yönetimi', 'Eren', 'EREN (0:40). Bir kontrolün hayatı boyunca hangi nesnelerin çalıştığını gösteriyorum. Kontrol açılırken tg_kontrol_denetim süreç sırasını denetler; yeni bacaya periyodik kontrol açmaya çalışırsanız VT001 hatası gelir ve arayüz bunu Türkçe gösterir, sağdaki ekran bu. Kaydederken sp_kontrol_kaydet sürüm denetimi yapar ve ayrıntı değişikliklerini günlüğe yazar. sp_rapor_olustur rapor numarasını üretir, sp_raporu_onayla ikinci mühendisi zorunlu kılar, onaydan sonra kilit tetikleyicisi raporu değiştirilemez yapar. Bütün nesneleri uygulamadaki Veri tabanı nesneleri ekranında kodlarıyla gösterebiliyoruz.', 'Veri tabanı');
  const adim = [['Kontrol aç', 'tg_kontrol_denetim'], ['Kaydet', 'sp_kontrol_kaydet'], ['Rapor', 'sp_rapor_olustur'], ['Onay', 'sp_raporu_onayla'], ['Kilit', 'tg_rapor_kilit']];
  adim.forEach(([a, n], i) => {
    const y = 1.5 + i * 1.02;
    s.addShape(pres.shapes.RECTANGLE, { x: 0.6, y, w: 1.9, h: 0.8, fill: { color: NAVY }, line: { color: NAVY } });
    s.addText(a, { x: 0.6, y, w: 1.9, h: 0.8, fontSize: 16, bold: true, color: 'FFFFFF', align: 'center', valign: 'middle', isTextBox: true });
    s.addText(n, { x: 2.65, y, w: 3.4, h: 0.8, fontSize: 15, fontFace: 'Courier New', color: C.text2, valign: 'middle', margin: 0, isTextBox: true });
  });
  kart(s, 6.3, 1.5, 6.45, 0.95, BUZ);
  s.addText([{ text: 'VT001–VT015', options: { bold: true, color: TURUNCU } }, { text: '  kullanıcı tanımlı hata kodları → arayüzde Türkçe ileti; aktarımda satır başına SAVEPOINT' }],
    { x: 6.5, y: 1.5, w: 6.1, h: 0.95, fontSize: 14, color: C.text1, valign: 'middle', margin: 0, isTextBox: true });
  resim(s, img('docs/final_rapor/img/ekran_hata.png'), 6.3, 2.65, 6.45, 4.0);
  rozet(s, 'Öz. 4 · %' + PUAN[3]); kaynak(s, `Bölüm 5, s. ${SAYFA.b5}`);
}

// 7 ARAYÜZ
pres.addSection({ title: 'Arayüz ve demo' });
{
  const s = icerik('Arayüz: dört rol, tek akış', 'Burak', 'BURAK (0:40). Arayüz çerçevesiz JavaScript ile yazılmış bir PWA; telefon ve masaüstünde çalışıyor. Dört rol var: yönetici, muayene mühendisi, onay mühendisi ve büro; menü role göre değişiyor. Muayene mühendisi 20 maddelik kontrol listesini U, U.D., N.U. olarak doldurur, çekiş hesabını girer, sistem sonucu kendisi hesaplar. Onay mühendisi raporu onaylayınca QR kodlu A4 rapor oluşur.', 'Arayüz ve demo');
  [['docs/rapor/ekran_panel.png', 'Panel'], ['docs/rapor/ekran_kontrol_listesi.png', 'Kontrol listesi'], ['docs/rapor/ekran_rapor_onayli.png', 'Onaylı rapor (QR)']].forEach(([p, e], i) => {
    const x = 0.6 + i * 4.1;
    s.addShape(pres.shapes.RECTANGLE, { x, y: 1.5, w: 3.9, h: 4.6, fill: { color: BUZ }, line: { color: 'D5DBE5' } });
    resim(s, img(p), x + 0.1, 1.6, 3.7, 4.4, true);
    s.addText(e, { x, y: 6.2, w: 3.9, h: 0.4, fontSize: 15, bold: true, color: C.text2, margin: 0, isTextBox: true });
  });
  rozet(s, 'Öz. 5 · %' + PUAN[4]); kaynak(s, `Bölüm 6, s. ${SAYFA.b6}`);
}

// 8 SAHADA
{
  const s = icerik('Sahada: internet yoksa da çalışır', 'Burak', 'BURAK (0:30). Bodrumda, çatıda internet olmayabiliyor. Bağlantı kopunca üstte uyarı şeridi çıkıyor, kayıt cihazda IndexedDB içinde taslak olarak saklanıyor; bağlantı gelince sp_taslak_esitle ile sunucuya yazılıyor. Aynı kaydı başkası değiştirdiyse çakışma olarak gösteriliyor, veri kaybolmuyor. Final döneminde aynı kontrolde ikinci çevrimdışı düzenlemenin kaybolduğu bir hatayı bulup düzelttik ve testini ekledik.', 'Arayüz ve demo');
  resim(s, img('docs/final_rapor/img/ekran_cevrimdisi.png'), 0.6, 1.5, 8.0, 5.0);
  resim(s, img('docs/final_rapor/img/ekran_mobil.png'), 8.9, 1.5, 2.3, 5.0);
  s.addText([{ text: 'Taslak', options: { bold: true, breakLine: true } }, { text: 'cihazda saklanır', options: { breakLine: true } }, { text: ' ', options: { breakLine: true } },
    { text: 'Eşitleme', options: { bold: true, breakLine: true } }, { text: 'bağlantı gelince otomatik', options: { breakLine: true } }, { text: ' ', options: { breakLine: true } },
    { text: '360 px', options: { bold: true, breakLine: true } }, { text: 'telefon düzeni' }],
    { x: 11.35, y: 1.5, w: 1.45, h: 5.0, fontSize: 13, color: C.text1, valign: 'top', margin: 0, isTextBox: true });
}

// 9 CANLI DEMO
{
  const s = pres.addSlide({ masterName: 'KOYU', sectionTitle: 'Arayüz ve demo' }); no++;
  s.addText('Canlı demo', { x: 0.6, y: 1.6, w: 12, h: 1.0, fontSize: 44, bold: true, color: 'FFFFFF', margin: 0, isTextBox: true });
  s.addText('adilmuayeneyonetim.com', { x: 0.6, y: 2.6, w: 12, h: 0.5, fontSize: 22, bold: true, color: TURUNCU, margin: 0, isTextBox: true });
  const d = ['Google ile giriş → yönetici onayı', 'Benzer adres uyarısı ile yeni bina', 'Kontrol listesi, çekiş hesabı, rapor ve ikinci göz onayı', 'QR kod ile herkese açık doğrulama'];
  d.forEach((t, i) => {
    s.addShape(pres.shapes.OVAL, { x: 0.6, y: 3.6 + i * 0.75, w: 0.5, h: 0.5, fill: { color: KREM }, line: { color: KREM } });
    s.addText(String(i + 1), { x: 0.6, y: 3.6 + i * 0.75, w: 0.5, h: 0.5, fontSize: 16, bold: true, color: NAVY, align: 'center', valign: 'middle', margin: 0, isTextBox: true });
    s.addText(t, { x: 1.3, y: 3.6 + i * 0.75, w: 10, h: 0.5, fontSize: 18, color: 'FFFFFF', valign: 'middle', margin: 0, isTextBox: true });
  });
  s.addNotes('BURAK (1:20). Ekranı uygulamaya geçiriyorum. 1) Google ile giriş; ilk kez giren kullanıcı onay bekler, yönetici Kullanıcılar ekranından onaylar. 2) Yeni bina eklerken Emek Mahallesi Lale Sokağı 14 yazınca sistem Lale Sk. No:14 kaydını benzer bina olarak gösteriyor. 3) Kontrol listesini dolduruyorum, Boş olanları U yap, kaydet; rapor oluştur, onay mühendisiyle onayla. Aynı kişi onaylamaya çalışırsa hata verir. 4) Raporun QR kodu herkese açık doğrulama sayfasını açıyor. Yedek plan: ?demo=selim.aydin ile giriş gerektirmeyen demo modu.');
}

// 10 ENTEGRASYONLAR
pres.addSection({ title: 'Entegrasyon ve sonuç' });
{
  const s = icerik('Entegrasyonlar', 'Kıvanç', 'KIVANÇ (0:40). Google ile giriş Supabase Auth üzerinden çalışıyor; parola saklamıyoruz, ilk girişte kullanıcı onay bekliyor. Vadesi yaklaşan bacalar için e-posta hatırlatması Edge Function ve Brevo ile canlıda gönderiliyor. Bütün listeler Excel ve CSV olarak, raporlar JSON ve XML olarak dışa aktarılıyor. Firmanın eski raporları Excel, CSV ve doğrudan Word dosyası olarak içe aktarılıyor. SMS entegrasyonunu uygulama tesliminden sonraki sürüme bıraktık.', 'Entegrasyon ve sonuç');
  const e = [['Google ile giriş', 'Supabase Auth · yönetici onayı', 'Canlıda çalışıyor'], ['E-posta hatırlatması', 'Edge Function · Brevo · pg_cron', 'Canlıda çalışıyor'], ['Dışa aktarım', 'XLSX · CSV · JSON · XML', 'Tüm listeler'],
    ['İçe aktarım', 'Excel · CSV · Word (.docx)', 'Geçmiş raporlar'], ['QR doğrulama', 'Anonim, kişisel veri yok', 'Herkese açık'], ['SMS bildirimi', 'Teslim sonrası sürüm', 'Planlandı']];
  e.forEach(([a, b, d], i) => {
    const x = 0.6 + (i % 3) * 4.1, y = 1.5 + Math.floor(i / 3) * 2.6;
    const son = i === 5;
    kart(s, x, y, 3.9, 2.35, son ? 'FFFFFF' : BUZ);
    if (son) s.addShape(pres.shapes.RECTANGLE, { x, y, w: 3.9, h: 2.35, fill: { color: 'FFFFFF' }, line: { color: '9AA1AB', dashType: 'dash' } });
    s.addText(a, { x: x + 0.25, y: y + 0.2, w: 3.4, h: 0.5, fontSize: 19, bold: true, color: C.text2, margin: 0, isTextBox: true });
    s.addText(b, { x: x + 0.25, y: y + 0.75, w: 3.4, h: 0.8, fontSize: 15, color: C.text1, margin: 0, valign: 'top', isTextBox: true });
    s.addText(d, { x: x + 0.25, y: y + 1.7, w: 3.4, h: 0.4, fontSize: 13, bold: true, color: son ? GRI : TURUNCU, margin: 0, isTextBox: true });
  });
  rozet(s, 'Öz. 6 · %' + PUAN[5]); kaynak(s, `Bölüm 7, s. ${SAYFA.b7}`);
}

// 11 DEVREYE ALMA
{
  const s = icerik('Devreye alma: alan adı, veri tabanı, yedek', 'Kıvanç', 'KIVANÇ (0:30). Uygulama dosyaları Hostinger üzerinde adilmuayeneyonetim.com alan adında; veri tabanı, kimlik doğrulama, dosya deposu ve e-posta fonksiyonu Supabase üzerinde. Kurulum tek bir SQL dosyasıyla, sonraki değişiklikler güncelleme yamalarıyla yapılıyor. Kod GitHubda; şifreli günlük yedek ve aylık geri yükleme iş akışları hazır, henüz çalıştırılmadı.', 'Entegrasyon ve sonuç');
  const k = [['Tarayıcı / telefon', 'PWA · çevrimdışı taslak'], ['Hostinger', 'adilmuayeneyonetim.com · .htaccess'], ['Supabase', 'PostgreSQL 17 · Auth · Storage · Edge Function'], ['GitHub', 'Kod · şifreli yedek iş akışı']];
  k.forEach(([a, b], i) => {
    const x = 0.6 + i * 3.1;
    s.addShape(pres.shapes.RECTANGLE, { x, y: 2.3, w: 2.7, h: 2.2, fill: { color: i === 2 ? NAVY : BUZ }, line: { color: i === 2 ? NAVY : BUZ } });
    s.addText(a, { x: x + 0.2, y: 2.5, w: 2.3, h: 0.5, fontSize: 18, bold: true, color: i === 2 ? 'FFFFFF' : NAVY, margin: 0, isTextBox: true });
    s.addText(b, { x: x + 0.2, y: 3.1, w: 2.3, h: 1.2, fontSize: 14, color: i === 2 ? 'FFFFFF' : '1B2430', margin: 0, valign: 'top', isTextBox: true });
    if (i < 3) s.addShape(pres.shapes.RIGHT_ARROW, { x: x + 2.75, y: 3.2, w: 0.3, h: 0.4, fill: { color: '9AA1AB' }, line: { color: '9AA1AB' } });
  });
  s.addText('Kurulum: tek SQL dosyası · Güncelleme: işlem içinde yama · Testler: 69 otomatik test + 29 adımlık uçtan uca senaryo',
    { x: 0.6, y: 5.2, w: 12.1, h: 0.8, fontSize: 16, color: C.text1, margin: 0, isTextBox: true });
  kaynak(s, `Bölüm 6.4, s. ${SAYFA.b64}`);
}

// 12 ÖZDEĞERLENDİRME
{
  const s = icerik('Özdeğerlendirme', 'Kıvanç', 'KIVANÇ (0:40). Her başlığın yüzdesini kendi slaytında gösterdik; burada hepsi bir arada. Birinci madde bir değişme oranı: başlangıç hedeflerimiz yüzde 10 oranında genişledi. Uygulamayı yüzde 95 tam entegre, alanda yüzde 85 kullanılabilir görüyoruz; veri yapısı, sorgular, tetikleyici ve yordamlar uygulamaya bağlı. Başarım ve eşzamanlılık canlıda ölçülmediği için bunlara 100 vermedik. Eksik bıraktığımız tek entegrasyon SMS, onu teslimden sonra ekleyeceğiz. Firmaya teslim öncesi gerçek saha verisiyle kabul testi ve sunum için koyduğumuz test verisi sıfırlama düğmesinin kaldırılması kalıyor. Dinlediğiniz için teşekkürler.', 'Entegrasyon ve sonuç');
  const et = ['1. Amaç-hedeflerde değişme', '2. Veri yapısı', '3. Karmaşık sorgular', '4. Yordam, tetikleyici, hata', '5. Arayüz', '6. Diğer entegrasyonlar', '7. Tam entegre tamamlanma', '8. Alanda kullanılabilirlik', '9. Sunum', '10. Rapor'];
  s.addChart(pres.charts.BAR, [{ name: 'Puan', labels: et, values: PUAN }], {
    x: 0.6, y: 1.4, w: 8.2, h: 5.3, barDir: 'bar', catAxisOrientation: 'maxMin', valAxisMaxVal: 100, valAxisMinVal: 0,
    chartColors: [NAVY], showValue: true, dataLabelPosition: 'outEnd', dataLabelColor: '1B2430', dataLabelFontSize: 12, dataLabelFontFace: '+mn-lt',
    catAxisLabelColor: '1B2430', catAxisLabelFontSize: 13, catAxisLabelFontFace: '+mn-lt', valAxisHidden: true, valGridLine: { style: 'none' }, catGridLine: { style: 'none' },
    showLegend: false, showTitle: false, barGapWidthPct: 40,
  });
  kart(s, 9.1, 1.4, 3.65, 5.3, NAVY);
  s.addText([{ text: 'Sonraki adımlar', options: { bold: true, fontSize: 20, breakLine: true } }, { text: ' ', options: { breakLine: true, fontSize: 8 } },
    { text: 'SMS bildirimi', options: { bullet: true, breakLine: true } }, { text: 'Gerçek saha verisiyle kabul testi', options: { bullet: true, breakLine: true } },
    { text: 'Test verisi sıfırlama düğmesinin kaldırılması', options: { bullet: true, breakLine: true } }, { text: 'Canlıda başarım ölçümü', options: { bullet: true } }],
    { x: 9.35, y: 1.6, w: 3.2, h: 4.9, fontSize: 15, color: 'FFFFFF', valign: 'top', paraSpaceAfter: 8, margin: 0, isTextBox: true });
  rozet(s, `Öz. 7 · %${PUAN[6]} / %${PUAN[7]}`); kaynak(s, `Bölüm 9, s. ${SAYFA.b9}`);
}

// 13 TEŞEKKÜR
{
  const s = pres.addSlide({ masterName: 'KOYU', sectionTitle: 'Entegrasyon ve sonuç' }); no++;
  s.addText('Teşekkürler', { x: 0.6, y: 2.4, w: 12, h: 1.1, fontSize: 48, bold: true, color: 'FFFFFF', margin: 0, isTextBox: true });
  s.addText('Sorularınızı uygulama üzerinden yanıtlayabiliriz · adilmuayeneyonetim.com', { x: 0.6, y: 3.6, w: 12, h: 0.5, fontSize: 20, color: KREM, margin: 0, isTextBox: true });
  s.addNotes('HEP BİRLİKTE (0:10). Teşekkür ederiz.');
}

const cikis = path.join(KOK, 'grp_A_7_sunumFinal.pptx');
pres.writeFile({ fileName: cikis }).then(async () => {
  const at = process.env.APPLY_THEME;
  if (at) { const { applyTheme } = require(at); await applyTheme(cikis, THEME); }
  console.log('yazıldı', cikis, no + 3, 'slayt');
});
