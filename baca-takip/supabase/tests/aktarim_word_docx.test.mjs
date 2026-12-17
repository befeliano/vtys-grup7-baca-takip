// Word (.docx) dosyalarının tarayıcıda doğrudan aktarımı (web/js/lib/word-oku.js) ve VG-93 alanları (0013).
// Örnek .docx dosyaları testte programatik üretilir (veri/word_ornek.mjs; tamamen uydurma veri).
// Beklenen çıktı (veri/word_ornek_beklenen.json) Python aracının (tools/word_xlsx/json_cikti.py → donustur.rapor_oku)
// aynı dosyalar için ürettiği çıktıdır; Python ve python-docx kuruluysa karşılaştırma ayrıca canlı yapılır.
// Çalıştırma: npm test
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { yeniVeritabani, olarak } from '../../tools/db.mjs';
import { raporOku, wordSatirlari, sayiAyir, SABLON_SUTUNLARI } from '../../web/js/lib/word-oku.js';
import { sutunEsle, satiriHazirla, satirDenetle } from '../../web/js/lib/xlsx-io.js';
import { ornekDocxler } from './veri/word_ornek.mjs';

const X = createRequire(import.meta.url)('xlsx');
const BEKLENEN = JSON.parse(readFileSync(new URL('./veri/word_ornek_beklenen.json', import.meta.url), 'utf8'));
const PY_ARAC = fileURLToPath(new URL('../../tools/word_xlsx/json_cikti.py', import.meta.url));

let belgeler;
const oku = () => belgeler.map(b => ({ ad: b.ad, ...raporOku(b.veri, X) }));
before(async () => { belgeler = await ornekDocxler(); });

test('Word ayrıştırıcı: JS çıktısı Python aracının (donustur.rapor_oku) çıktısıyla alan alan ve uyarı uyarı aynı', () => {
  const js = oku();
  assert.equal(js.length, BEKLENEN.length);
  for (const [i, b] of BEKLENEN.entries()) {
    assert.equal(js[i].ad, b.dosya);
    assert.deepEqual(js[i].satir, b.satir, b.dosya);
    assert.deepEqual(js[i].uyarilar, b.uyarilar, b.dosya + ' (uyarılar)');
  }
});

test('Word ayrıştırıcı: Python kuruluysa aynı dosyalar canlı karşılaştırılır', t => {
  const py = ['py', 'python3', 'python'].find(k => spawnSync(k, ['-c', 'import docx'], { encoding: 'utf8' }).status === 0);
  if (!py) return t.skip('Python + python-docx yok');
  const dizin = mkdtempSync(join(tmpdir(), 'word-ornek-'));
  try {
    const yollar = belgeler.map(b => { const y = join(dizin, b.ad); writeFileSync(y, b.veri); return y; });
    const r = spawnSync(py, [PY_ARAC, ...yollar], { encoding: 'utf8', env: { ...process.env, PYTHONIOENCODING: 'utf-8' } });
    assert.equal(r.status, 0, r.stderr);
    const canli = JSON.parse(r.stdout);
    const js = oku();
    for (const [i, c] of canli.entries()) {
      assert.deepEqual(js[i].satir, c.satir, c.dosya);
      assert.deepEqual(js[i].uyarilar, c.uyarilar, c.dosya);
    }
  } finally { rmSync(dizin, { recursive: true, force: true }); }
});

test('Word ayrıştırıcı: okunan alanlar (üst/alt bilgi, birleştirilmiş hücreler, cihaz/hat, kontrol listesi)', () => {
  const [per, mon, pro, siz, tan] = oku();
  assert.deepEqual([per.satir.rapor_no, per.satir.rapor_tipi, per.satir.rapor_tarihi, per.satir.muayene_tarihi],
    ['B-PE-202500201', 'Periyodik', '12.03.2025', '10.03.2025']);                 // dikey birleştirilmiş üst bilgi hücresi
  assert.deepEqual([per.satir.muayeneyi_yapan, per.satir.onaylayan], ['DENEME MÜHENDİS', 'DENEME ONAYCI']);
  assert.deepEqual([per.satir.tesisat_no, per.satir.il, per.satir.ilce, per.satir.sonuc], ['1000000006', 'ESKİŞEHİR', 'TEPEBAŞI', 'UYGUN']);
  assert.deepEqual([per.satir.isil_guc, per.satir.isil_guc_birim, per.satir.rakim, per.satir.yatay_etkili_yukseklik], [24, 'kW', 792, 0.5]);
  assert.equal(per.satir.M20, 'U');
  assert.match(per.uyarilar[0], /Standart farklı yazılmış/);
  assert.equal(mon.satir.rapor_tarihi, '02.05.2025', 'ikinci bölüm üst bilgiyi devralır');
  assert.deepEqual([mon.satir.M03, mon.satir.M20, mon.satir.isil_guc, mon.satir.dikey_etkili_yukseklik], ['UD', 'UD', 90000, null]);
  assert.equal(pro.satir.eposta, 'ornek8@example.com', 'köprü içindeki metin');
  assert.deepEqual([pro.satir.proje_fuk_belgesi, pro.satir.seri_no], ['NU', null]);
  assert.equal(siz.satir.hesaplanan_test_sonucu, 'SAĞLAMADI');
  assert.ok(siz.uyarilar.some(u => /çelişiyor/.test(u)));
  assert.equal(tan.satir.rapor_tipi, null);
});

test('Word ayrıştırıcı: .docx olmayan dosya anlaşılır hatayla reddedilir; sayı ayrıştırma Python ile aynı', () => {
  assert.throws(() => raporOku(new TextEncoder().encode('düz metin'), X), /Word \(\.docx\) belgesi değil/);
  assert.throws(() => raporOku(new Uint8Array([0xd0, 0xcf, 0x11, 0xe0, 0, 0, 0, 0]), X), /\.doc\)/);
  assert.deepEqual(sayiAyir('154.4 kw'), [154.4, 'kw', []]);
  assert.deepEqual(sayiAyir('73,2  m3/h'), [73.2, 'm3/h', []]);
  assert.deepEqual(sayiAyir('90.000 kcal/h')[0], 90000);
  assert.deepEqual(sayiAyir('17 m (1) - 1 m (2)'), [null, null, ["Sayı okunamadı, ham değer korunmalı: '17 m (1) - 1 m (2)'"]]);
  assert.deepEqual(sayiAyir('1,2.3'), [null, null, ["Sayı biçimi anlaşılamadı: '1,2.3'"]]);
});

test('Word → satırlar: Python aracının Excel "Veri" sütunlarıyla aynı adlar; hatalı dosya ayrı listelenir', () => {
  const okunan = [...oku(), { ad: 'bozuk.docx', hata: 'Dosya bir Word (.docx) belgesi değil.' }];
  const { satirlar, uyarilar, hatalar } = wordSatirlari(okunan);
  assert.equal(satirlar.length, 5);
  assert.deepEqual(hatalar, [{ dosya: 'bozuk.docx', hata: 'Dosya bir Word (.docx) belgesi değil.' }]);
  const basliklar = Object.keys(satirlar[0]);
  assert.deepEqual(basliklar.slice(0, 2), ['kaynak_dosya', 'uyari_sayisi']);
  assert.deepEqual(basliklar.slice(2, 17), Object.values(SABLON_SUTUNLARI));
  assert.ok(basliklar.includes('M01') && basliklar.includes('dikey_toplam_uzunluk_ham'));
  for (const s of satirlar) assert.deepEqual(Object.keys(s), basliklar, 'her satırda aynı sütunlar');
  assert.equal(satirlar[0].uyari_sayisi, BEKLENEN[0].uyarilar.length);
  assert.equal(uyarilar.length, BEKLENEN.reduce((t, b) => t + b.uyarilar.length, 0));
});

test('Word → aktarım hazırlığı: VG-93 alanları birimleriyle çevrilir, eksik/okunamayan değer uyarı olur', () => {
  const { satirlar } = wordSatirlari(oku());
  const { harita, eksik } = sutunEsle(Object.keys(satirlar[0]));
  assert.deepEqual(eksik, []);
  assert.equal(harita['isil_guc_ham'], 'isil_guc');
  assert.equal(harita['yatay_cap_ham'], 'yatay_cap');
  const [per, mon, pro, siz, tan] = satirlar.map(r => satiriHazirla(r, harita));
  assert.deepEqual([per.cihaz_marka, per.cihaz_model, per.yakit_turu, per.isil_guc, per.isil_guc_birim, per.atik_gaz_sicakligi, per.cikis_capi,
    per.cihaz_sayisi, per.brulor_tipi, per.seri_no, per.rakim],
    ['ÖRNEKMARKA', 'KOMBİ 24', 'DOGALGAZ', 24, 'KW', 65, 60, 1, 'YOGUSMALI', 'SN-0006', 792]);
  assert.deepEqual([per.yatay_cap, per.yatay_etkili_yukseklik, per.yatay_toplam_uzunluk, per.yatay_bolum_sayisi, per.yatay_uretici, per.dikey_cap, per.dikey_toplam_uzunluk],
    [60, 0.5, 1.5, 2, 'ÖRNEK BACA İMALAT A.Ş.', 80, 12.5]);
  assert.deepEqual([per.imalatci_firma, per.montajci_firma], ['ÖRNEK BACA İMALAT A.Ş.', 'ÖRNEK TESİSAT LTD.']);
  assert.deepEqual([mon.isil_guc, mon.isil_guc_birim, mon.brulor_tipi, mon.dikey_etkili_yukseklik, mon.rakim], [90000, 'KCAL_H', 'UFLEMELI', null, null]);
  assert.ok(mon.aktarim_uyarilari.some(u => /Dikey hat ölçüleri eksik/.test(u)));
  assert.deepEqual([pro.isil_guc_birim, pro.brulor_tipi, pro.rakim, pro.imalatci_firma], ['KW', 'ATMOSFERIK', 792, null]);
  assert.deepEqual([siz.cihaz_marka, siz.isil_guc, siz.yatay_cap], [null, null, null]);
  assert.deepEqual(satirDenetle(per).hatalar, []);
  assert.ok(satirDenetle(tan).hatalar.some(h => /Rapor türü boş/.test(h)));
});

test('Şablon (Excel) sütunları: cihaz/hat/rakım/firma başlıkları eşlenir; birimli metin ve aralık denetimi', () => {
  const basliklar = ['İl', 'İlçe', 'Mahalle', 'Müşteri adı', 'Rapor türü', 'Rapor tarihi', 'Cihaz markası', 'Cihaz modeli', 'Yakıt türü', 'Isıl güç',
    'Isıl güç birimi', 'Atık gaz sıcaklığı (°C)', 'Cihaz çıkış çapı (mm)', 'Cihaz sayısı', 'Brülör tipi', 'Cihaz seri no', 'Rakım (m)',
    'Yatay hat çapı (mm)', 'Yatay hat etkili yükseklik (m)', 'Yatay hat toplam uzunluk (m)', 'Dikey hat çapı (mm)', 'Dikey hat etkili yükseklik (m)',
    'Dikey hat toplam uzunluk (m)', 'Dikey hat üreticisi', 'İmalatçı firma', 'Montajcı firma'];
  const { harita, tanimsiz } = sutunEsle(basliklar);
  assert.deepEqual(tanimsiz, []);
  const o = satiriHazirla({ 'İl': 'Eskişehir', 'İlçe': 'Tepebaşı', 'Mahalle': 'Emek', 'Müşteri adı': 'X', 'Rapor türü': 'Periyodik', 'Rapor tarihi': '2025-01-01',
    'Cihaz markası': 'M', 'Cihaz modeli': 'N', 'Yakıt türü': 'Doğal gaz', 'Isıl güç': '24,5', 'Isıl güç birimi': 'kcal/h', 'Atık gaz sıcaklığı (°C)': '900',
    'Cihaz çıkış çapı (mm)': '6 cm', 'Brülör tipi': 'bilinmiyor', 'Rakım (m)': '-', 'Yatay hat çapı (mm)': 80, 'Yatay hat etkili yükseklik (m)': '50 cm',
    'Yatay hat toplam uzunluk (m)': '2', 'Dikey hat çapı (mm)': 'Ø80', 'İmalatçı firma': ' Örnek İmalat ' }, harita);
  assert.deepEqual([o.yakit_turu, o.isil_guc, o.isil_guc_birim, o.atik_gaz_sicakligi, o.cikis_capi, o.brulor_tipi, o.rakim],
    ['DOGALGAZ', 24.5, 'KCAL_H', null, 60, 'DIGER', null]);
  assert.deepEqual([o.yatay_cap, o.yatay_etkili_yukseklik, o.yatay_toplam_uzunluk, o.dikey_cap, o.imalatci_firma], [80, 0.5, 2, null, 'Örnek İmalat']);
  assert.ok(o.aktarim_uyarilari.some(u => /Atık gaz sıcaklığı .* aralık dışında/.test(u)));
  assert.ok(o.aktarim_uyarilari.some(u => /Dikey hat çapı .* okunamadı/.test(u)));
});

// ---------------------------------------------------------------- veri tabanı (0013)
let db, buro, aktarimId;
const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const q1 = async (sql, p = []) => (await q(sql, p))[0];
const aktar = (n, o) => olarak(db, buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [aktarimId, n, JSON.stringify(o)])).d);

test('VG-93 (0013): Word raporlarından cihaz, hatlar, rakım ve firmalar ilgili tablolara yazılır', async () => {
  db = await yeniVeritabani();
  const firma = (await q1(`insert into firma (unvan, firma_turu) values ('Deneme Muayene','MUAYENE') returning firma_id`)).firma_id;
  const yon = (await q1(`insert into auth.users (email) values ('yonetici@docx.test') returning id`)).id;
  buro = (await q1(`insert into auth.users (email) values ('buro@docx.test') returning id`)).id;
  await q(`select sp_ilk_yonetici_ata('yonetici@docx.test','Deneme','Yönetici',$1)`, [firma]);
  const per = (await q1(`insert into personel (firma_id, ad, soyad) values ($1,'Deneme','Büro') returning personel_id`, [firma])).personel_id;
  const kid = (await q1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [buro])).kullanici_id;
  await olarak(db, yon, () => q(`select sp_kullanici_onayla($1,$2,'BURO')`, [kid, per]));
  aktarimId = await olarak(db, buro, async () => (await q1(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi)
      values (fn_kullanici_id(), '5 Word raporu') returning aktarim_id`)).aktarim_id);

  const { satirlar } = wordSatirlari(oku());
  const { harita } = sutunEsle(Object.keys(satirlar[0]));
  const sonuc = [];
  for (const [i, r] of satirlar.entries()) sonuc.push(await aktar(i + 1, satiriHazirla(r, harita)));
  assert.deepEqual(sonuc, ['BASARILI', 'BASARILI', 'BASARILI', 'BASARILI', 'HATALI']);

  const baca = no => q1(`select c.baca_id, c.imalatci_firma_id, c.montajci_firma_id, b.rakim::float8 rakim, c.baca_konumu, c.yakma_tertibati
      from rapor r join kontrol k using (kontrol_id) join baca c using (baca_id) join bina b using (bina_id) where r.rapor_no = $1`, [no]);
  // periyodik: cihaz + iki hat + rakım + iki firma
  const b1 = await baca('B-PE-202500201');
  assert.deepEqual([b1.rakim, b1.baca_konumu, b1.yakma_tertibati], [792, 'BINA_DISI', 'C_TIPI']);
  const c1 = await q1(`select marka, model, yakit_turu, isil_guc_deger::float8 g, isil_guc_birim, isil_guc_kcal_h::float8 kcal, atik_gaz_sicakligi::float8 atik,
      cikis_capi, cihaz_sayisi, brulor_tipi, seri_no from yakici_cihaz where baca_id = $1 and aktif_mi`, [b1.baca_id]);
  assert.deepEqual(c1, { marka: 'ÖRNEKMARKA', model: 'KOMBİ 24', yakit_turu: 'DOGALGAZ', g: 24, isil_guc_birim: 'KW', kcal: 20636.28, atik: 65,
    cikis_capi: 60, cihaz_sayisi: 1, brulor_tipi: 'YOGUSMALI', seri_no: 'SN-0006' });
  const h1 = await q(`select h.hat_tipi, h.cap, h.etkili_yukseklik::float8 e, h.toplam_uzunluk::float8 t, h.bolum_sayisi, h.model, h.sistem_tanimi, f.unvan
      from baca_hatti h left join firma f on f.firma_id = h.uretici_firma_id where h.baca_id = $1 order by h.hat_tipi`, [b1.baca_id]);
  assert.deepEqual(h1, [
    { hat_tipi: 'YATAY', cap: 60, e: 0.5, t: 1.5, bolum_sayisi: 2, model: 'YH-60', sistem_tanimi: 'T200 N1 D Vm L50040 O00', unvan: 'ÖRNEK BACA İMALAT A.Ş.' },
    { hat_tipi: 'DIKEY', cap: 80, e: 12, t: 12.5, bolum_sayisi: 6, model: 'DH-80', sistem_tanimi: 'T200 N1 D Vm L50040 O00', unvan: 'ÖRNEK BACA İMALAT A.Ş.' }]);
  const f = await q(`select unvan, firma_turu from firma where firma_id in ($1, $2) order by unvan`, [b1.imalatci_firma_id, b1.montajci_firma_id]);
  assert.deepEqual(f, [{ unvan: 'ÖRNEK BACA İMALAT A.Ş.', firma_turu: 'IMALAT' }, { unvan: 'ÖRNEK TESİSAT LTD.', firma_turu: 'MONTAJ' }]);
  assert.equal((await q1(`select hata_mesaji from aktarim_satiri where aktarim_id=$1 and satir_no=1`, [aktarimId])).hata_mesaji, null);

  // montaj: kcal/h cihaz, yatay hat; dikey hat ölçüsü eksik → not; firma var olanla eşleşir (yinelenmez)
  const b2 = await baca('B-M-202500031');
  assert.equal(b2.imalatci_firma_id, b1.imalatci_firma_id);
  assert.equal(b2.montajci_firma_id, b1.imalatci_firma_id);
  assert.equal((await q1(`select count(*)::int n from firma where unvan_normalize = fn_ad_normalize('ÖRNEK BACA İMALAT A.Ş.')`)).n, 1);
  assert.deepEqual(await q1(`select isil_guc_birim, isil_guc_kcal_h::float8 kcal from yakici_cihaz where baca_id = $1`, [b2.baca_id]), { isil_guc_birim: 'KCAL_H', kcal: 90000 });
  assert.deepEqual((await q(`select hat_tipi, cap from baca_hatti where baca_id = $1`, [b2.baca_id])), [{ hat_tipi: 'YATAY', cap: 130 }]);
  const n2 = await q1(`select a.durum, a.hata_mesaji, r.veri_goruntusu -> 'aktarim_notlari' notlar from aktarim_satiri a join rapor r on r.kontrol_id = a.olusturulan_kontrol_id
      where a.aktarim_id = $1 and a.satir_no = 2`, [aktarimId]);
  assert.equal(n2.durum, 'BASARILI');
  assert.match(n2.hata_mesaji, /^Not: Dikey hat bilgisi eksik \(etkili yükseklik\); hat kaydedilmedi\./);
  assert.equal(n2.notlar.length, 1);

  // proje: firma yok ('-'), birimsiz rakım; sızdırmazlık: cihaz/hat bilgisi yok
  const b3 = await baca('B-PR-202500012');
  assert.deepEqual([b3.rakim, b3.imalatci_firma_id, b3.montajci_firma_id], [792, null, null]);
  assert.equal((await q1(`select count(*)::int n from baca_hatti where baca_id = $1`, [b3.baca_id])).n, 2);
  const b4 = await baca('B-S-202500077');
  assert.equal((await q1(`select count(*)::int n from yakici_cihaz where baca_id = $1`, [b4.baca_id])).n, 0);
  assert.equal(b4.rakim, null);
});

test('VG-93 (0013): var olan bilgi ezilmez; bozuk isteğe bağlı değer satırı düşürmez, not olarak kalır', async () => {
  const temel = { il: 'Eskişehir', ilce: 'Tepebaşı', mahalle: 'Çamlıca', cadde_sokak: 'Çınar Sk.', dis_kapi_no: '8', musteri_adi: 'ÖRNEK KİŞİ ALTI',
    telefon: '05000000006', tesisat_no: '1000000006', rapor_tipi: 'PERIYODIK' };
  // aynı baca, sonraki yılın raporu: farklı cihaz, farklı rakım, farklı imalatçı → hiçbiri ezilmez
  assert.equal(await aktar(11, { ...temel, rapor_tarihi: '2026-03-12', cihaz_marka: 'BAŞKA', cihaz_model: 'B-1', yakit_turu: 'DOGALGAZ', isil_guc: 30,
    isil_guc_birim: 'KW', rakim: 800, imalatci_firma: 'BAŞKA İMALAT', yatay_cap: 100, yatay_etkili_yukseklik: 1, yatay_toplam_uzunluk: 2 }), 'BASARILI');
  const b = await q1(`select c.baca_id, b.rakim::float8 rakim, f.unvan from baca c join bina b using (bina_id) join firma f on f.firma_id = c.imalatci_firma_id
      where c.tesisat_no = '1000000006'`);
  assert.deepEqual([b.rakim, b.unvan], [792, 'ÖRNEK BACA İMALAT A.Ş.']);
  assert.deepEqual(await q(`select marka from yakici_cihaz where baca_id = $1 and aktif_mi`, [b.baca_id]), [{ marka: 'ÖRNEKMARKA' }]);
  assert.deepEqual(await q(`select cap from baca_hatti where baca_id = $1 and hat_tipi = 'YATAY' and aktif_mi`, [b.baca_id]), [{ cap: 60 }]);
  const n = (await q1(`select hata_mesaji from aktarim_satiri where aktarim_id=$1 and satir_no=11`, [aktarimId])).hata_mesaji;
  assert.match(n, /farklı bir imalatçı firma/);
  assert.match(n, /başka bir aktif cihaz/);
  assert.match(n, /Yatay hat bacada farklı ölçüyle/);

  // yeni bina: tanınmayan yakıt kodu, aralık dışı rakım, toplam < etkili hat → satır BAŞARILI, parçalar atlanır
  assert.equal(await aktar(12, { ...temel, mahalle: 'Ihlamurkent', cadde_sokak: 'Deneme Sk.', dis_kapi_no: '99', tesisat_no: null, rapor_tarihi: '2025-06-01',
    cihaz_marka: 'M', cihaz_model: 'N', yakit_turu: 'ODUN', isil_guc: 10, isil_guc_birim: 'KW', rakim: 9000,
    dikey_cap: 100, dikey_etkili_yukseklik: 5, dikey_toplam_uzunluk: 3 }), 'BASARILI');
  const s = await q1(`select a.hata_mesaji, k.baca_id from aktarim_satiri a join kontrol k on k.kontrol_id = a.olusturulan_kontrol_id
      where a.aktarim_id=$1 and a.satir_no=12`, [aktarimId]);
  assert.match(s.hata_mesaji, /Rakım kaydedilmedi/);
  assert.match(s.hata_mesaji, /Cihaz kaydedilmedi/);
  assert.match(s.hata_mesaji, /Dikey hat kaydedilmedi/);
  assert.equal((await q1(`select (select count(*) from yakici_cihaz where baca_id = $1) + (select count(*) from baca_hatti where baca_id = $1) n`, [s.baca_id])).n, 0);

  // elle eşleştirme akışı bozulmadı: bekleyen satır VG-93 alanlarıyla birlikte işlenir
  assert.equal(await aktar(13, { ...temel, dis_kapi_no: '18', tesisat_no: null, rapor_tarihi: '2025-07-01',
    cihaz_marka: 'E', cihaz_model: 'F', yakit_turu: 'LPG', isil_guc: 12, isil_guc_birim: 'KW' }), 'ELLE_ESLESTIRME_BEKLIYOR');
  const bek = await q1(`select satir_id from aktarim_satiri where aktarim_id=$1 and satir_no=13`, [aktarimId]);
  assert.equal(await olarak(db, buro, async () => (await q1(`select sp_arsiv_elle_esle($1, null) as d`, [bek.satir_id])).d), 'BASARILI');
  assert.deepEqual(await q1(`select y.yakit_turu from aktarim_satiri a join kontrol k on k.kontrol_id = a.olusturulan_kontrol_id
      join yakici_cihaz y on y.baca_id = k.baca_id where a.satir_id = $1`, [bek.satir_id]), { yakit_turu: 'LPG' });
});
