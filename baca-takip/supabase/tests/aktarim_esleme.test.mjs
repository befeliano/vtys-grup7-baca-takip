// Geçmiş rapor aktarımı: adres ayrıştırıcı ve sütun eşleme birim testleri (veritabanı gerekmez).
// Çalıştırma: npm test
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { adresAyristir } from '../../web/js/lib/adres.js';
import { sutunEsle, satiriHazirla, satirDenetle, sonucCoz } from '../../web/js/lib/xlsx-io.js';

// ---------- adres ayrıştırıcı ----------
const parca = a => { const r = adresAyristir(a); return { mahalle: r.mahalle, cadde_sokak: r.cadde_sokak, dis_kapi_no: r.dis_kapi_no, ic_kapi_no: r.ic_kapi_no, ilce: r.ilce, il: r.il }; };

test('Adres: Word raporundaki biçim (MH. / SK. / NO: / İLÇE/İL)', () => {
  const r = adresAyristir('YENİBAĞLAR MH. ZEYTİN SK. NO:35 TEPEBAŞI/ESKİŞEHİR');
  assert.deepEqual(parca('YENİBAĞLAR MH. ZEYTİN SK. NO:35 TEPEBAŞI/ESKİŞEHİR'),
    { mahalle: 'YENİBAĞLAR', cadde_sokak: 'ZEYTİN SK.', dis_kapi_no: '35', ic_kapi_no: null, ilce: 'TEPEBAŞI', il: 'ESKİŞEHİR' });
  assert.equal(r.hata, null);
  assert.deepEqual(r.uyarilar, []);
});

test('Adres: "NO:5" ile "NO:15" farklı kapı numarası olarak ayrılır', () => {
  assert.equal(adresAyristir('Atatürk Mah. Gül Sk. No:5').dis_kapi_no, '5');
  assert.equal(adresAyristir('Atatürk Mah. Gül Sk. No:15').dis_kapi_no, '15');
  assert.equal(adresAyristir('Atatürk Mah. Gül Sk. NO: 15').dis_kapi_no, '15');
});

test('Adres: NO:35/4 dış ve iç kapı numarasına bölünür (İLÇE/İL ile karışmaz)', () => {
  assert.deepEqual(parca('Atatürk Mah. Gül Sk. No:35/4'),
    { mahalle: 'Atatürk', cadde_sokak: 'Gül Sk.', dis_kapi_no: '35', ic_kapi_no: '4', ilce: null, il: null });
});

test('Adres: D:4 ve DAİRE 4 iç kapı numarasıdır', () => {
  assert.equal(adresAyristir('Emek Mah. Kavak Sk. No:9 D:4').ic_kapi_no, '4');
  assert.equal(adresAyristir('Emek Mah. Kavak Sk. No:9 DAİRE 4').ic_kapi_no, '4');
  assert.equal(adresAyristir('Emek Mah. Kavak Sk. No:9 Daire No: 12').ic_kapi_no, '12');
});

test('Adres: uzun yazımlar (MAHALLESİ / SOKAK / CADDESİ) ve küçük harf', () => {
  assert.deepEqual(parca('vişnelik mahallesi ıhlamur sokak no 4'),
    { mahalle: 'vişnelik', cadde_sokak: 'ıhlamur sokak', dis_kapi_no: '4', ic_kapi_no: null, ilce: null, il: null });
  assert.equal(adresAyristir('Büyükdere Mahallesi Atatürk Caddesi No:45').cadde_sokak, 'Atatürk Caddesi');
});

test('Adres: cadde + sokak birlikte, BLV. ve CAD. kısaltmaları', () => {
  assert.equal(adresAyristir('Vişnelik Mah. İsmet İnönü Cad. Ihlamur Sk. No:4').cadde_sokak, 'İsmet İnönü Cad. Ihlamur Sk.');
  assert.equal(adresAyristir('Çamlıca MH. Kızılcıklı Mahmut Pehlivan BLV. NO:3').cadde_sokak, 'Kızılcıklı Mahmut Pehlivan BLV.');
});

test('Adres: rakamlı sokak, harfli kapı no ve kat bilgisi', () => {
  const r = adresAyristir('Hoşnudiye MAH. 123. SOKAK NO:7-A KAT:2 DAİRE NO:5');
  assert.equal(r.cadde_sokak, '123. SOKAK');
  assert.equal(r.dis_kapi_no, '7A');
  assert.equal(r.ic_kapi_no, '5');
  assert.deepEqual(r.uyarilar, []);
});

test('Adres: bina adı (APT.) ayrı alana alınır; "İLÇE / İL" boşluklu da tanınır', () => {
  const r = adresAyristir('Yenibağlar Mah. Zeytin Sk. Zeytin Apt. No:12 D:3 Tepebaşı / Eskişehir');
  assert.equal(r.bina_adi, 'Zeytin Apt.');
  assert.equal(r.dis_kapi_no, '12');
  assert.equal(r.ic_kapi_no, '3');
  assert.equal(r.ilce, 'Tepebaşı');
  assert.equal(r.il, 'Eskişehir');
});

test('Adres: mahalle yoksa hata verir (tahmin yapılmaz)', () => {
  assert.match(adresAyristir('Gül Sk. No:5 TEPEBAŞI/ESKİŞEHİR').hata, /mahalle bulunamadı/);
  assert.match(adresAyristir('').hata, /boş/);
  assert.match(adresAyristir('ESKİŞEHİR').hata, /mahalle/);
});

test('Adres: yalnız mahalle varsa hata; sokak türü yazılmamışsa uyarı', () => {
  assert.match(adresAyristir('Emek Mah. TEPEBAŞI/ESKİŞEHİR').hata, /cadde\/sokak ve kapı numarası/);
  const r = adresAyristir('Emek Mah. Kavak No:9');
  assert.equal(r.hata, null);
  assert.equal(r.cadde_sokak, 'Kavak');
  assert.ok(r.uyarilar.some(u => /türü/.test(u)), r.uyarilar.join());
});

test('Adres: birden fazla "NO:" varsa hangisinin kapı no olduğu tahmin edilmez (hata)', () => {
  const r = adresAyristir('Emek Mah. Kavak Cad. NO:57 NO:122/4 Tepebaşı / Eskişehir');
  assert.match(r.hata, /birden fazla kapı numarası/);
  assert.equal(r.mahalle, 'Emek');
});

test('Adres: kapı no yoksa uyarı, ayrıştırılamayan parça uyarı olarak bildirilir', () => {
  assert.ok(adresAyristir('Emek Mah. Kavak Sk.').uyarilar.includes('Dış kapı numarası bulunamadı'));
  const r = adresAyristir('Emek Mah. Kavak Sk. No:9 ARKA GİRİŞ');
  assert.ok(r.uyarilar.some(u => u.includes('ARKA GİRİŞ')), r.uyarilar.join());
});

test('Adres: UAVT biçimi "DIŞ KAPI NO:12 İÇ KAPI NO:4" dış/iç kapı no olarak ayrılır', () => {
  const r = adresAyristir('Emek Mah. Kavak Sk. DIŞ KAPI NO:12 İÇ KAPI NO:4 TEPEBAŞI/ESKİŞEHİR');
  assert.deepEqual([r.dis_kapi_no, r.ic_kapi_no, r.hata], ['12', '4', null]);
  assert.deepEqual(r.uyarilar, []);
  const k = adresAyristir('Emek Mahallesi Kavak Sokak Dış Kapı No: 7 İç Kapı No: 2');
  assert.deepEqual([k.dis_kapi_no, k.ic_kapi_no, k.hata], ['7', '2', null]);
});

test('Adres: bina sözcüğünü yol sözcüğü izliyorsa sokak adıdır ("GÜLLÜK SİTE SK.")', () => {
  const r = adresAyristir('Emek Mah. Güllük Site Sk. No:3');
  assert.equal(r.cadde_sokak, 'Güllük Site Sk.');
  assert.equal(r.bina_adi, null);
  assert.equal(adresAyristir('Emek Mah. Gül Sk. Zeytin Sitesi No:3').bina_adi, 'Zeytin Sitesi');
});

test('Adres: "TEPEBAŞI - ESKİŞEHİR" (tire ile) ilçe/il olarak ayrılır; "D-BLOK" ilçe/il sanılmaz', () => {
  const r = adresAyristir('Emek Mah. Kavak Sk. No:9 TEPEBAŞI - ESKİŞEHİR');
  assert.deepEqual([r.ilce, r.il, r.dis_kapi_no], ['TEPEBAŞI', 'ESKİŞEHİR', '9']);
  const b = adresAyristir('Emek Mah. Kavak Sk. No:9 D-BLOK');
  assert.equal(b.il, null);
});

// ---------- sütun eşleme ----------
const KIVANC = ['kaynak_dosya', 'uyari_sayisi', 'Rapor No', 'Rapor Tipi', 'Rapor Tarihi', 'Muayene Tarihi', 'Müşteri Adı', 'Müşteri Telefon',
  'Müşteri E-posta', 'Tesisat No', 'İl', 'İlçe', 'Adres', 'Sonuç', 'Muayeneyi Yapan', 'Onaylayan', 'Standartlar', 'yakma_tertibati', 'baca_konumu',
  'cihaz_marka', 'M01', 'M20', 'notlar', 'sonuc_metni'];

test('Eşleme: Word dönüştürücüsünün başlıkları tanınır, zorunlu alan eksik kalmaz', () => {
  const { harita, eksik, tanimsiz } = sutunEsle(KIVANC);
  assert.deepEqual(eksik, []);
  assert.equal(harita['Müşteri Telefon'], 'telefon');
  assert.equal(harita['Müşteri E-posta'], 'eposta');
  assert.equal(harita['Rapor No'], 'eski_rapor_no');
  assert.equal(harita['Rapor Tarihi'], 'rapor_tarihi');
  assert.equal(harita['Muayene Tarihi'], 'muayene_tarihi');
  assert.equal(harita['Adres'], 'adres');
  assert.equal(harita['sonuc_metni'], 'aciklama');
  assert.equal(harita['M01'], 'madde:M01');
  assert.equal(harita['cihaz_marka'], 'cihaz_marka');          // VG-93 (0013): cihaz bilgisi artık aktarılır
  assert.deepEqual(tanimsiz.sort(), ['kaynak_dosya', 'uyari_sayisi']);
});

test('Eşleme: sütun sırası sonucu değiştirmez (Muayene Tarihi önde olsa da Rapor Tarihi rapor tarihidir)', () => {
  const a = sutunEsle(['Muayene Tarihi', 'Tarih', 'Rapor Tarihi', 'İl', 'İlçe', 'Mahalle', 'Müşteri', 'Tür']).harita;
  const b = sutunEsle(['Rapor Tarihi', 'İl', 'Tarih', 'İlçe', 'Mahalle', 'Müşteri', 'Tür', 'Muayene Tarihi']).harita;
  assert.equal(a['Rapor Tarihi'], 'rapor_tarihi');
  assert.equal(b['Rapor Tarihi'], 'rapor_tarihi');
  assert.equal(a['Muayene Tarihi'], 'muayene_tarihi');
  assert.equal(a['Tarih'], undefined);
  assert.equal(b['Tarih'], undefined);
});

test('Hazırlama: rapor tarihi yoksa muayene tarihi yedek olur; tek adres sütunu parçalanır', () => {
  const { harita } = sutunEsle(KIVANC);
  const o = satiriHazirla({ 'Rapor Tipi': 'Periyodik', 'Rapor Tarihi': null, 'Muayene Tarihi': '05.03.2025', 'Müşteri Adı': 'Deneme Kişi',
    'İl': 'ESKİŞEHİR', 'İlçe': 'TEPEBAŞI', 'Adres': 'YENİBAĞLAR MH. ZEYTİN SK. NO:5/2 TEPEBAŞI/ESKİŞEHİR', 'Sonuç': 'UYGUN DEĞİL', 'M01': 'U' }, harita);
  assert.equal(o.rapor_tarihi, '2025-03-05');
  assert.equal(o.muayene_tarihi, '2025-03-05');
  assert.equal(o.rapor_tipi, 'PERIYODIK');
  assert.equal(o.sonuc, 'UYGUN_DEGIL');
  assert.deepEqual([o.mahalle, o.cadde_sokak, o.dis_kapi_no, o.ic_kapi_no], ['YENİBAĞLAR', 'ZEYTİN SK.', '5', '2']);
  assert.deepEqual(o.kontrol_listesi, { M01: 'U' });
  const d = satirDenetle(o);
  assert.deepEqual(d.hatalar, []);
  assert.ok(d.uyarilar.some(u => /muayene tarihi kullanıldı/.test(u)));
});

test('Hazırlama: ayrıştırılamayan adres satırı hatalı işaretlenir', () => {
  const { harita } = sutunEsle(KIVANC);
  const o = satiriHazirla({ 'Rapor Tipi': 'Periyodik', 'Rapor Tarihi': '01.02.2025', 'Müşteri Adı': 'X', 'İl': 'ESKİŞEHİR', 'İlçe': 'TEPEBAŞI',
    'Adres': 'SANAYİ BÖLGESİ TEPEBAŞI/ESKİŞEHİR' }, harita);
  assert.ok(o.adres_hatasi);
  assert.ok(satirDenetle(o).hatalar.some(h => /mahalle/.test(h)));
});

test('Sonuç: Türkçe büyük/küçük harf ve kısaltmalar doğru eşlenir', () => {
  for (const v of ['UYGUN', 'Uygun', 'uygun', 'U']) assert.equal(sonucCoz(v), 'UYGUN', v);
  for (const v of ['UYGUN DEĞİL', 'Uygun Değil', 'uygun değil', 'UYGUN DEGIL', 'UYGUN_DEGIL', 'U.D.', 'UD', 'uygun deği̇l']) assert.equal(sonucCoz(v), 'UYGUN_DEGIL', v);
  assert.equal(sonucCoz('BELİRSİZ'), 'BELİRSİZ');   // tanınmayan değer olduğu gibi kalır → önizlemede hata, sunucuda red
  assert.equal(sonucCoz(''), null);
});
