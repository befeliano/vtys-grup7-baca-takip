// Word → Excel dönüştürücüsünün (tools/word_xlsx) çıktısı uçtan uca: xlsx → sütun eşleme → satır hazırlama → sp_arsiv_satiri_aktar.
// Örnek dosya (supabase/tests/veri/word_aktarim_ornek.xlsx) tamamen uydurma veridir; donustur.py'nin yazıcısıyla aynı başlık ve sayfa düzenindedir.
// Çalıştırma: npm test
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { yeniVeritabani, olarak } from '../../tools/db.mjs';
import { sutunEsle, satiriHazirla, satirDenetle } from '../../web/js/lib/xlsx-io.js';

const XLSX = createRequire(import.meta.url)('xlsx');
const ORNEK = new URL('./veri/word_aktarim_ornek.xlsx', import.meta.url);

let db, buro, aktarimId;
const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const q1 = async (sql, p = []) => (await q(sql, p))[0];

// Tarayıcıdaki dosyaOku ile aynı okuma: ilk sayfa, boş hücre null, ham değer
function dosyaOku(yol) {
  const wb = XLSX.read(readFileSync(yol), { type: 'buffer', cellDates: true });
  return { sayfalar: wb.SheetNames, satirlar: XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]], { defval: null, raw: true }) };
}

before(async () => {
  db = await yeniVeritabani();
  const firma = (await q1(`insert into firma (unvan, firma_turu) values ('Deneme Muayene','MUAYENE') returning firma_id`)).firma_id;
  const yon = (await q1(`insert into auth.users (email) values ('yonetici@word.test') returning id`)).id;
  buro = (await q1(`insert into auth.users (email) values ('buro@word.test') returning id`)).id;
  await q(`select sp_ilk_yonetici_ata('yonetici@word.test','Deneme','Yönetici',$1)`, [firma]);
  const per = (await q1(`insert into personel (firma_id, ad, soyad) values ($1,'Deneme','Büro') returning personel_id`, [firma])).personel_id;
  const kid = (await q1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [buro])).kullanici_id;
  await olarak(db, yon, () => q(`select sp_kullanici_onayla($1,$2,'BURO')`, [kid, per]));
  aktarimId = await olarak(db, buro, async () => (await q1(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi)
      values (fn_kullanici_id(), 'word_aktarim_ornek.xlsx') returning aktarim_id`)).aktarim_id);
});

test('Word dönüştürücü çıktısı: başlıklar eşlenir, zorunlu alanlar adres ayrıştırmasıyla dolar', () => {
  const { sayfalar, satirlar } = dosyaOku(ORNEK);
  assert.deepEqual(sayfalar, ['Veri', 'Uyarı Özeti', 'Uyarılar', 'Hatalar']);
  const { harita, eksik } = sutunEsle(Object.keys(satirlar[0]));
  assert.deepEqual(eksik, []);
  const hazir = satirlar.map(r => satiriHazirla(r, harita));
  const denetim = hazir.map(satirDenetle);
  // 1–4: hatasız; 5: mahallesiz adres → hata
  assert.deepEqual(denetim.map(d => d.hatalar.length > 0), [false, false, false, false, true]);
  assert.deepEqual([hazir[0].mahalle, hazir[0].cadde_sokak, hazir[0].dis_kapi_no], ['YENİBAĞLAR', 'ZEYTİN SK.', '5']);
  assert.deepEqual([hazir[1].dis_kapi_no, hazir[1].ic_kapi_no, hazir[1].sonuc], ['15', '3', 'UYGUN_DEGIL']);
  assert.deepEqual([hazir[2].rapor_tipi, hazir[2].ic_kapi_no], ['SIZDIRMAZLIK', '3']);
  assert.deepEqual([hazir[3].rapor_tarihi, hazir[3].muayene_tarihi, hazir[3].bina_adi], ['2025-05-02', '2025-05-02', 'ÖRNEK APT.']);
  assert.equal(Object.keys(hazir[0].kontrol_listesi).length, 20);
});

test('Word dönüştürücü çıktısı PGlite üzerinde sp_arsiv_satiri_aktar ile aktarılır', async () => {
  const { satirlar } = dosyaOku(ORNEK);
  const { harita } = sutunEsle(Object.keys(satirlar[0]));
  const sonuc = [];
  for (const [i, r] of satirlar.entries()) {
    const o = satiriHazirla(r, harita);
    sonuc.push(await olarak(db, buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [aktarimId, i + 2, JSON.stringify(o)])).d));
  }
  // NO:15 aynı sokaktaki NO:5'e asla otomatik bağlanmaz → elle eşleştirme bekler; mahallesiz adres HATALI
  assert.deepEqual(sonuc, ['BASARILI', 'ELLE_ESLESTIRME_BEKLIYOR', 'BASARILI', 'BASARILI', 'HATALI']);
  const h = await q1(`select hata_mesaji from aktarim_satiri where aktarim_id=$1 and satir_no=6`, [aktarimId]);
  assert.match(h.hata_mesaji, /Adres ayrıştırılamadı: .*mahalle/);

  // eski numara korunur; rapor tarihi ile muayene tarihi ayrı tutulur
  const r1 = await q1(`select r.rapor_tarihi::text rt, k.muayene_tarihi::text mt, k.sonuc, b.mahalle, b.cadde_sokak, b.dis_kapi_no, c.baca_konumu, c.tesisat_no, m.telefon, m.eposta,
       r.veri_goruntusu -> 'ham_veri' -> 'kontrol_listesi' ->> 'M20' m20
       from rapor r join kontrol k using (kontrol_id) join baca c using (baca_id) join bina b using (bina_id) join musteri m using (musteri_id)
      where r.rapor_no = 'B-PE-202500101' and r.kaynak = 'ARSIV'`);
  assert.deepEqual(r1, { rt: '2025-03-12', mt: '2025-03-10', sonuc: 'UYGUN', mahalle: 'YENİBAĞLAR', cadde_sokak: 'ZEYTİN SK.', dis_kapi_no: '5',
    baca_konumu: 'BINA_DISI', tesisat_no: '1000000001', telefon: '05000000001', eposta: 'ornek1@example.com', m20: 'NU' });
  const r4 = await q1(`select r.rapor_tipi, r.rapor_tarihi::text rt, k.muayene_tarihi::text mt, b.bina_adi from rapor r join kontrol k using (kontrol_id)
      join baca c using (baca_id) join bina b using (bina_id) where r.rapor_no = 'B-M-202500007'`);
  assert.deepEqual(r4, { rapor_tipi: 'RPR002', rt: '2025-05-02', mt: '2025-05-02', bina_adi: 'ÖRNEK APT.' });
  assert.equal((await q1(`select count(*)::int n from rapor where rapor_no = 'B-S-202500044'`)).n, 1);

  // elle eşleştirme: NO:15/3 yeni bina olarak açılır; "Uygun değil" sonucu ve açıklaması korunur
  const bek = await q1(`select satir_id from aktarim_satiri where aktarim_id=$1 and durum='ELLE_ESLESTIRME_BEKLIYOR'`, [aktarimId]);
  assert.equal(await olarak(db, buro, async () => (await q1(`select sp_arsiv_elle_esle($1, null) as d`, [bek.satir_id])).d), 'BASARILI');
  const r2 = await q1(`select k.sonuc, k.sonuc_aciklamasi, b.dis_kapi_no, b.ic_kapi_no from rapor r join kontrol k using (kontrol_id)
      join baca c using (baca_id) join bina b using (bina_id) where r.rapor_no = 'B-PE-202500102'`);
  assert.deepEqual([r2.sonuc, r2.dis_kapi_no, r2.ic_kapi_no], ['UYGUN_DEGIL', '15', '3']);
  assert.match(r2.sonuc_aciklamasi, /uygun olmadığı/);
  assert.equal((await q1(`select count(*)::int n from bina where mahalle = 'YENİBAĞLAR'`)).n, 2, 'NO:5 ve NO:15 iki ayrı bina');
});

test('Sunucu: muayene tarihi rapor tarihinden sonra olamaz; tanınmayan sonuç reddedilir; Türkçe "UYGUN DEĞİL" tanınır', async () => {
  const temel = { il: 'Eskişehir', ilce: 'Tepebaşı', mahalle: 'Emek', cadde_sokak: 'Kavak Sk.', dis_kapi_no: '9', musteri_adi: 'Deneme Kişi', rapor_tipi: 'PERIYODIK' };
  const aktar = (n, o) => olarak(db, buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [aktarimId, n, JSON.stringify(o)])).d);
  assert.equal(await aktar(101, { ...temel, rapor_tarihi: '2025-01-01', muayene_tarihi: '2025-01-05' }), 'HATALI');
  assert.equal(await aktar(102, { ...temel, rapor_tarihi: '2025-01-02', sonuc: 'BELİRSİZ' }), 'HATALI');
  assert.equal(await aktar(103, { ...temel, rapor_tarihi: '2025-01-03', sonuc: 'UYGUN DEĞİL', aciklama: 'Deneme' }), 'BASARILI');
  const m = await q(`select satir_no, hata_mesaji from aktarim_satiri where aktarim_id=$1 and satir_no in (101,102) order by satir_no`, [aktarimId]);
  assert.match(m[0].hata_mesaji, /Muayene tarihi/);
  assert.match(m[1].hata_mesaji, /Sonuç tanınmadı/);
  const k = await q1(`select k.sonuc from aktarim_satiri a join kontrol k on k.kontrol_id = a.olusturulan_kontrol_id where a.aktarim_id=$1 and a.satir_no=103`, [aktarimId]);
  assert.equal(k.sonuc, 'UYGUN_DEGIL');
});

test('Sunucu: tesisat no bacaları ayırt eder; aynı gün aynı binadaki iki tesisat iki ayrı bacaya yazılır', async () => {
  const temel = { il: 'Eskişehir', ilce: 'Tepebaşı', mahalle: 'Tesisat', cadde_sokak: 'Deneme Sk.', dis_kapi_no: '1', musteri_adi: 'Deneme Yönetim',
                  rapor_tipi: 'PERIYODIK', rapor_tarihi: '2025-02-10' };
  const aktar = (n, o) => olarak(db, buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [aktarimId, n, JSON.stringify(o)])).d);
  const bacalar = async () => (await q(`select c.baca_id, c.tesisat_no from baca c join bina b using (bina_id) where b.mahalle = 'Tesisat' order by c.baca_id`));
  // 1) tesisat no'suz ilk rapor → yeni baca (tesisat no boş)
  assert.equal(await aktar(201, { ...temel, rapor_tarihi: '2024-02-10' }), 'BASARILI');
  // 2) tesisat no'lu rapor, binada tesisat no'su boş TEK baca var → o bacaya bağlanır ve tesisat no doldurulur
  assert.equal(await aktar(202, { ...temel, tesisat_no: '111' }), 'BASARILI');
  let b = await bacalar();
  assert.deepEqual(b.map(x => x.tesisat_no), ['111']);
  // 3) aynı gün, aynı bina, farklı tesisat no → "zaten aktarılmış" sayılmaz, yeni baca açılır
  assert.equal(await aktar(203, { ...temel, tesisat_no: '222' }), 'BASARILI');
  // 4) aynı tesisat no ikinci kez → aynı baca, aynı gün aynı tür → yinelenen
  assert.equal(await aktar(204, { ...temel, tesisat_no: '222' }), 'HATALI');
  b = await bacalar();
  assert.deepEqual(b.map(x => x.tesisat_no), ['111', '222']);
  // 5) tesisat no'suz rapor, binada iki baca var → hangi baca olduğu bilinemez → HATALI
  assert.equal(await aktar(205, { ...temel, rapor_tarihi: '2025-06-01' }), 'HATALI');
  const m = await q(`select satir_no, hata_mesaji from aktarim_satiri where aktarim_id=$1 and satir_no in (204, 205) order by satir_no`, [aktarimId]);
  assert.match(m[0].hata_mesaji, /zaten aktarılmış/);
  assert.match(m[1].hata_mesaji, /2 aktif baca var; .*tesisat no gerekli/);
  // tesisat no'ya göre doğru bacaya gidildi
  const r = await q(`select c.tesisat_no from rapor r join kontrol k using (kontrol_id) join baca c using (baca_id) join bina b using (bina_id)
                      where b.mahalle = 'Tesisat' and r.rapor_tarihi = '2025-02-10' order by c.tesisat_no`);
  assert.deepEqual(r.map(x => x.tesisat_no), ['111', '222']);
});

test('Sunucu: tanımlı ilde bulunmayan ilçe sessizce açılmaz (HATALI); arşivdeki periyodik rapor çekiş hesabı istemez', async () => {
  const temel = { il: 'Eskişehir', mahalle: 'Emek', cadde_sokak: 'Ilgın Sk.', dis_kapi_no: '3', musteri_adi: 'Deneme Kişi',
                  rapor_tipi: 'PERIYODIK', rapor_tarihi: '2025-03-03' };
  const aktar = (n, o) => olarak(db, buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [aktarimId, n, JSON.stringify(o)])).d);
  const ilceSay = async () => (await q1(`select count(*)::int n from ilce where il_id = 26`)).n;
  const once = await ilceSay();
  assert.equal(await aktar(301, { ...temel, ilce: 'Tepebasi Merkez' }), 'HATALI');
  assert.equal(await ilceSay(), once, 'yeni ilçe açılmamalı');
  const h = await q1(`select hata_mesaji from aktarim_satiri where aktarim_id=$1 and satir_no=301`, [aktarimId]);
  assert.match(h.hata_mesaji, /İlçe "Tepebasi Merkez" Eskişehir ilinde tanımlı değil/);
  // yazımı farklı ama tanımlı ilçe (TEPEBAŞI ↔ Tepebasi) tanınır; arşiv periyodiği çekişsiz aktarılır (FR-29 kuralından muaf)
  assert.equal(await aktar(302, { ...temel, ilce: 'TEPEBASI' }), 'BASARILI');
  const k = await q1(`select k.kontrol_turu, (select count(*)::int from cekis_hesabi c where c.kontrol_id = k.kontrol_id) cekis
                        from aktarim_satiri a join kontrol k on k.kontrol_id = a.olusturulan_kontrol_id where a.aktarim_id=$1 and a.satir_no=302`, [aktarimId]);
  assert.deepEqual(k, { kontrol_turu: 'PERIYODIK', cekis: 0 });
});
