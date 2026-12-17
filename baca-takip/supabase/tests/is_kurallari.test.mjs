// Çalıştırma: npm test   (PGlite ile bellekte, gerçek PostgreSQL motorunda çalışır)
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { yeniVeritabani, olarak, anonOlarak } from '../../tools/db.mjs';

let db;
const U = { yon: null, muh: null, onay: null, buro: null, bekleyen: null };   // auth uuid'leri
const ID = {};                                                                   // oluşan kayıt kimlikleri

const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const q1 = async (sql, p = []) => (await q(sql, p))[0];
// beklenen hata kodunu döndürür (yoksa 'YOK')
async function kod(fn) { try { await fn(); return 'YOK'; } catch (e) { return e.code || e.message; } }
const jsonb = v => JSON.stringify(v);

async function authKullanici(eposta) {
  const r = await q1(`insert into auth.users (email) values ($1) returning id`, [eposta]);
  return r.id;
}

before(async () => {
  db = await yeniVeritabani();
  ID.firma = (await q1(`insert into firma (unvan, firma_turu, vergi_no) values ('Adil Muayene Kontrol ve Eğitim Hizmetleri','MUAYENE','1234567890') returning firma_id`)).firma_id;
  ID.montajFirma = (await q1(`insert into firma (unvan, firma_turu) values ('Örnek Montaj Ltd.','MONTAJ') returning firma_id`)).firma_id;
  U.yon = await authKullanici('yonetici@adil.test');
  U.muh = await authKullanici('muhendis@adil.test');
  U.onay = await authKullanici('onay@adil.test');
  U.buro = await authKullanici('buro@adil.test');
  U.bekleyen = await authKullanici('yeni@adil.test');
  await q1(`select sp_ilk_yonetici_ata('yonetici@adil.test','Selim','Aydın',$1)`, [ID.firma]);
  // personeller
  for (const [k, ad, soyad, onay] of [['muh', 'Mehmet', 'Yılmaz', false], ['onay', 'Ayşe', 'Demir', true], ['buro', 'Can', 'Kaya', false]]) {
    ID['p_' + k] = (await q1(`insert into personel (firma_id, ad, soyad, onay_yetkisi, myk_seviye, myk_belge_no) values ($1,$2,$3,$4,'SEVIYE_4','MYK-1') returning personel_id`,
      [ID.firma, ad, soyad, onay])).personel_id;
  }
  ID.p_yon = (await q1(`select personel_id from kullanici where auth_kullanici_id = $1`, [U.yon])).personel_id;
  // yönetici diğer kullanıcıları onaylar
  const kid = async uuid => (await q1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [uuid])).kullanici_id;
  await olarak(db, U.yon, async () => {
    await q(`select sp_kullanici_onayla($1,$2,'MUAYENE_MUHENDISI')`, [await kid(U.muh), ID.p_muh]);
    await q(`select sp_kullanici_onayla($1,$2,'ONAY_MUHENDISI')`, [await kid(U.onay), ID.p_onay]);
    await q(`select sp_kullanici_onayla($1,$2,'BURO')`, [await kid(U.buro), ID.p_buro]);
  });
  // ortak veri
  ID.ilce = (await q1(`select ilce_id from ilce where ilce_adi='Odunpazarı'`)).ilce_id;
  ID.musteri = (await q1(`insert into musteri (musteri_tipi, ad_unvan, telefon, eposta) values ('SAHIS','Ali Veli','+90 532 123 45 67','ALI@Test.com') returning musteri_id`)).musteri_id;
});

test('Auth kaydı kullanıcıyı "BEKLIYOR" olarak açar; onaysız kullanıcı veri göremez', async () => {
  const k = await q1(`select durum, rol from kullanici where auth_kullanici_id=$1`, [U.bekleyen]);
  assert.equal(k.durum, 'BEKLIYOR');
  assert.equal(k.rol, null);
  await olarak(db, U.bekleyen, async () => {
    const g = (await q1(`select sp_giris() as g`)).g;
    assert.equal(g.durum, 'BEKLIYOR');
    assert.equal((await q(`select * from bina`)).length, 0);
    assert.equal((await q(`select * from kullanici`)).length, 1, 'yalnız kendi satırı');
    assert.equal(await kod(() => q(`select sp_kontrol_kaydet('{}'::jsonb)`)), 'VT014');
  });
});

test('Telefon ve e-posta normalize edilir; kW → kcal/h otomatik hesaplanır', async () => {
  const m = await q1(`select telefon, eposta from musteri where musteri_id=$1`, [ID.musteri]);
  assert.equal(m.telefon, '05321234567');
  assert.equal(m.eposta, 'ali@test.com');
});

test('Bina: adres kısaltmaları açılır, aynı adres ikinci kez eklenemez, kapı no farkı ayrı bina', async () => {
  const b = await q1(`insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, adres_ham, adres_normalize)
                      values ($1,'Atatürk Mah.','Gül Sk.','5','', '') returning bina_id, adres_normalize`, [ID.ilce]);
  ID.bina = b.bina_id;
  assert.equal(b.adres_normalize, 'ataturk gul sokak no 5');
  assert.equal(await kod(() => q(`insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, adres_ham, adres_normalize)
        values ($1,'ATATÜRK MAHALLESİ','gül sokağı','5','', '')`, [ID.ilce])), '23505');
  const b2 = await q1(`insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, adres_ham, adres_normalize)
        values ($1,'Atatürk Mah.','Gül Sk.','15','', '') returning bina_id`, [ID.ilce]);
  assert.ok(b2.bina_id !== ID.bina);
  // benzerlik: aynı sokakta 5 ↔ 15 asla "aynı" sayılmaz
  const s = await q(`select * from fn_benzer_bina_bul($1,'Atatürk','Gül Sokak','15',null)`, [ID.ilce]);
  assert.equal(s[0].bina_id, b2.bina_id);
  assert.equal(Number(s[0].skor) >= 0.85, true);
  const s2 = await q(`select * from fn_benzer_bina_bul($1,'Atatürk','Gül Sokak','25',null)`, [ID.ilce]);
  assert.ok(s2.every(x => Number(x.skor) < 0.85), 'rakamı farklı bina otomatik eşleşmemeli');
});

test('Büro kullanıcısı (RLS altında) bina ekler, benzerlik arar, görünümlerden arama yapar', async () => {
  await olarak(db, U.buro, async () => {
    const b = await q1(`insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no) values ($1,'Hoşnudiye Mah.','Menekşe Sk.','3') returning bina_id, adres_normalize`, [ID.ilce]);
    assert.equal(b.adres_normalize, 'hosnudiye menekse sokak no 3');
    const s = await q(`select * from fn_benzer_bina_bul($1,'Hoşnudiye','Menekşe Sokağı','3',null)`, [ID.ilce]);
    assert.equal(s[0].bina_id, b.bina_id);
    const v = await q(`select adres_ham, ara from v_bina_ozet where ara like '%menekse%'`);
    assert.equal(v.length, 1);
    assert.equal((await q(`select * from v_baca_ozet`)).length >= 0, true);
    assert.equal((await q(`select * from v_kontrol_liste`)).length >= 0, true);
    assert.equal((await q(`select * from v_rapor_liste`)).length >= 0, true);
  });
});

test('Cihaz: kW girişi kcal/h olarak saklanır (1 kW = 859,845 kcal/h)', async () => {
  ID.baca = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu, montajci_firma_id)
                       values ($1,'B_TIPI','BINA_DISI','YENI',$2) returning baca_id`, [ID.bina, ID.montajFirma])).baca_id;
  const c = await q1(`insert into yakici_cihaz (baca_id, marka, model, yakit_turu, isil_guc_deger, isil_guc_birim)
                      values ($1,'Bosch','Condens','DOGALGAZ',24,'KW') returning isil_guc_kcal_h`, [ID.baca]);
  assert.equal(Number(c.isil_guc_kcal_h), 20636.28);
});

test('Süreç sırası: yeni bacada proje onaylanmadan montaj/sızdırmazlık açılamaz', async () => {
  const yeni = tur => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({
    kontrol: { baca_id: ID.baca, musteri_id: ID.musteri, kontrol_turu: tur, talep_kaynagi: 'SAHSI',
               muayene_tarihi: '2026-10-01', yapan_personel_id: ID.p_muh } })]));
  assert.equal(await kod(() => yeni('MONTAJ')), 'VT001');
  assert.equal(await kod(() => yeni('SIZDIRMAZLIK')), 'VT001');
});

const cekisPayload = (uygun = true) => ({
  hesap_tarihi: '2026-09-20', hava_temini: 'Dışarıdan', rakim: 800,
  yukler: [
    { yuk_durumu: 'TAM_YUK', nominal_guc_kw: 24, basinc_sarti: 12.5, negatif_basinc: 8.1, sicaklik_farki: uygun ? 15 : -4 },
    { yuk_durumu: 'KISMI_YUK', nominal_guc_kw: 8, basinc_sarti: 6.2, negatif_basinc: 3.3, sicaklik_farki: 20 }],
});

test('PROJE: kayıt → rapor taslağı → onay (ikinci göz) → değişmez kopya ve kilit', async () => {
  const sonuc = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({
    kontrol: { baca_id: ID.baca, musteri_id: ID.musteri, kontrol_turu: 'PROJE', talep_kaynagi: 'MONTAJ_FIRMASI',
               talep_eden_firma_id: ID.montajFirma, muayene_tarihi: '2026-10-01', yapan_personel_id: ID.p_muh },
    cekis: cekisPayload(true), standartlar: [1, 5], notlar: [{ not_id: 1 }, { serbest_metin: 'Çatı çıkış yüksekliği ölçüldü.' }] })])).r);
  assert.equal(sonuc.sonuc, 'BASARILI');
  ID.kontrolProje = sonuc.kontrol_id;
  const hesap = await q1(`select genel_sonuc from cekis_hesabi where kontrol_id=$1`, [ID.kontrolProje]);
  assert.equal(hesap.genel_sonuc, 'UYGUN');

  ID.raporProje = await olarak(db, U.muh, async () => (await q1(`select sp_rapor_olustur($1) as id`, [ID.kontrolProje])).id);
  const r = await q1(`select rapor_no, durum from rapor where rapor_id=$1`, [ID.raporProje]);
  assert.match(r.rapor_no, /^B-PR-2026\d{5}$|^B-PR-\d{9}$/);
  assert.equal(r.durum, 'TASLAK');

  // rolü onaya uygun olmayan (muayene mühendisi) onaylayamaz
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_raporu_onayla($1)`, [ID.raporProje]))), 'VT006');
  // onay mühendisi onaylar
  const on = await olarak(db, U.onay, async () => (await q1(`select sp_raporu_onayla($1) as r`, [ID.raporProje])).r);
  assert.equal(on.sonuc, 'UYGUN');
  const onayli = await q1(`select durum, onay_zamani, veri_goruntusu from rapor where rapor_id=$1`, [ID.raporProje]);
  assert.equal(onayli.durum, 'ONAYLANDI');
  assert.ok(onayli.veri_goruntusu.cekis.yukler.length === 2);
  assert.equal(onayli.veri_goruntusu.musteri.ad_unvan, 'Ali Veli');
  assert.deepEqual(onayli.veri_goruntusu.standartlar, ['TS 7363', 'TS EN 13384-1+A1']);
  // kilit: onaylı raporun kontrolü ve ayrıntıları değişmez, silinmez
  assert.equal(await kod(() => q(`update kontrol set sonuc_aciklamasi='x' where kontrol_id=$1`, [ID.kontrolProje])), 'VT004');
  assert.equal(await kod(() => q(`delete from cekis_yuk_degeri`)), 'VT004');
  assert.equal(await kod(() => q(`update rapor set rapor_tarihi='2020-01-01' where rapor_id=$1`, [ID.raporProje])), 'VT004');
  assert.equal(await kod(() => q(`delete from rapor where rapor_id=$1`, [ID.raporProje])), 'VT004');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`,
    [jsonb({ kontrol: { kontrol_id: ID.kontrolProje, musteri_id: ID.musteri, kontrol_turu: 'PROJE', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-01', yapan_personel_id: ID.p_muh } })]))), 'VT004');
});

test('İkinci göz: raporu hazırlayan kişi aynı raporu onaylayamaz', async () => {
  // onay mühendisi (Ayşe) kontrolü yapan olarak yazılır; yine Ayşe onaylamaya çalışır
  const baca2 = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'C_TIPI','BINA_ICI','YENI') returning baca_id`, [ID.bina])).baca_id;
  const r = await olarak(db, U.onay, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({
    kontrol: { baca_id: baca2, musteri_id: ID.musteri, kontrol_turu: 'PROJE', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-02', yapan_personel_id: ID.p_onay },
    cekis: cekisPayload(true) })])).r);
  const rid = await olarak(db, U.onay, async () => (await q1(`select sp_rapor_olustur($1) as id`, [r.kontrol_id])).id);
  assert.equal(await kod(() => olarak(db, U.onay, () => q(`select sp_raporu_onayla($1)`, [rid]))), 'VT006');
});

test('Uygun değil sonuç: açıklama yoksa rapor üretilemez; çekiş sonucu işaretlerden türer', async () => {
  const baca3 = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','YENI') returning baca_id`, [ID.bina])).baca_id;
  ID.baca3 = baca3;
  const payload = ac => ({ kontrol: { baca_id: baca3, musteri_id: ID.musteri, kontrol_turu: 'PROJE', talep_kaynagi: 'SAHSI',
      muayene_tarihi: '2026-10-03', yapan_personel_id: ID.p_muh, sonuc_aciklamasi: ac }, cekis: cekisPayload(false) });
  const r = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb(payload(null))])).r);
  assert.equal((await q1(`select genel_sonuc from cekis_hesabi where kontrol_id=$1`, [r.kontrol_id])).genel_sonuc, 'UYGUN_DEGIL');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_rapor_olustur($1)`, [r.kontrol_id]))), 'VT003');
  await olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ kontrol: { kontrol_id: r.kontrol_id, musteri_id: ID.musteri, kontrol_turu: 'PROJE',
      talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-03', yapan_personel_id: ID.p_muh, sonuc_aciklamasi: 'Sıcaklık farkı negatif.' } })]));
  const rid = await olarak(db, U.muh, async () => (await q1(`select sp_rapor_olustur($1) as id`, [r.kontrol_id])).id);
  assert.ok(rid > 0);
  // elle tutarsız işaret girmek de reddedilir
  assert.equal(await kod(() => q(`update cekis_yuk_degeri set sicaklik_uygun = true where sicaklik_farki < 0`)), '23514');
  // onaylı ama UYGUN DEĞİL proje: montaj açılamaz (FR-23)
  await olarak(db, U.onay, () => q(`select sp_raporu_onayla($1)`, [rid]));
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ kontrol: { baca_id: baca3, musteri_id: ID.musteri, kontrol_turu: 'MONTAJ', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-04', yapan_personel_id: ID.p_muh } })]))), 'VT001');
});

test('Revizyon: aynı numaranın sonraki sürümü açılır, onaylanınca eski sürüm GEÇERSİZ olur', async () => {
  const rev = await olarak(db, U.muh, async () => (await q1(`select sp_revizyon_ac($1,'Çap değeri düzeltildi') as id`, [ID.raporProje])).id);
  const y = await q1(`select rapor_no, revizyon_no, durum, onceki_rapor_id, kontrol_id from rapor where rapor_id=$1`, [rev]);
  const e = await q1(`select rapor_no from rapor where rapor_id=$1`, [ID.raporProje]);
  assert.equal(y.rapor_no, e.rapor_no);
  assert.equal(y.revizyon_no, 1);
  assert.equal(y.durum, 'TASLAK');
  // yeni kontrolün ayrıntıları kopyalandı, gerekçe nota yazıldı
  assert.equal((await q1(`select count(*)::int n from cekis_yuk_degeri y join cekis_hesabi h using(hesap_id) where h.kontrol_id=$1`, [y.kontrol_id])).n, 2);
  assert.match((await q1(`select string_agg(serbest_metin, '|') s from kontrol_notu where kontrol_id=$1`, [y.kontrol_id])).s, /Revizyon gerekçesi: Çap değeri/);
  // ikinci revizyon aynı anda açılamaz
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_revizyon_ac($1,'tekrar')`, [ID.raporProje]))), 'VT012');
  await olarak(db, U.onay, () => q(`select sp_raporu_onayla($1)`, [rev]));
  assert.equal((await q1(`select durum from rapor where rapor_id=$1`, [ID.raporProje])).durum, 'GECERSIZ');
  assert.equal((await q1(`select durum from rapor where rapor_id=$1`, [rev])).durum, 'ONAYLANDI');
  ID.raporProjeGuncel = rev;
});

const tumMaddeler = (sonuc = 'U') => q(`select madde_id from kontrol_maddesi order by sira_no`)
  .then(r => r.map(m => ({ madde_id: m.madde_id, sonuc })));

test('MONTAJ: kontrol listesi eksikse rapor üretilmez; UD için açıklama zorunlu; sonuç maddelerden türer', async () => {
  const k = (extra = {}) => ({ kontrol: { baca_id: ID.baca, musteri_id: ID.musteri, kontrol_turu: 'MONTAJ', talep_kaynagi: 'SAHSI',
      muayene_tarihi: '2026-10-10', yapan_personel_id: ID.p_muh, ...extra } });
  const r = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({ ...k(), madde_sonuclari: (await tumMaddeler()).slice(0, 10) })])).r);
  ID.kontrolMontaj = r.kontrol_id;
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_rapor_olustur($1)`, [ID.kontrolMontaj]))), 'VT011');
  // UD açıklamasız → kontrol kısıtı
  const md = await tumMaddeler(); md[2] = { ...md[2], sonuc: 'UD' };
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`,
    [jsonb({ ...k({ kontrol_id: ID.kontrolMontaj }), madde_sonuclari: md })]))), '23514');
  // hepsi U ve bir NU → UYGUN
  const md2 = await tumMaddeler(); md2[5] = { ...md2[5], sonuc: 'NU' };
  await olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ ...k({ kontrol_id: ID.kontrolMontaj }), madde_sonuclari: md2 })]));
  const rid = await olarak(db, U.muh, async () => (await q1(`select sp_rapor_olustur($1) as id`, [ID.kontrolMontaj])).id);
  await olarak(db, U.onay, () => q(`select sp_raporu_onayla($1)`, [rid]));
  const kn = await q1(`select sonuc, durum from kontrol where kontrol_id=$1`, [ID.kontrolMontaj]);
  assert.deepEqual([kn.sonuc, kn.durum], ['UYGUN', 'TAMAMLANDI']);
});

test('SIZDIRMAZLIK: eski kalibrasyon reddedilir; sonuç ölçümden türer; başarılıysa baca MEVCUT olur', async () => {
  assert.equal((await q1(`select baca_statusu from baca where baca_id=$1`, [ID.baca])).baca_statusu, 'YENI');
  const p = (kal, olculen) => ({ kontrol: { baca_id: ID.baca, musteri_id: ID.musteri, kontrol_turu: 'SIZDIRMAZLIK', talep_kaynagi: 'SAHSI',
      muayene_tarihi: '2026-10-20', yapan_personel_id: ID.p_muh },
    sizdirmazlik: { cihaz_marka: 'Testo', cihaz_model: '320', cihaz_seri_no: 'S123', kalibrasyon_tarihi: kal,
                    test_basinci: 200, baca_capi: 80, test_uzunlugu: 12, izin_verilen_kacak: 2.5, olculen_kacak: olculen } });
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb(p('2024-01-01', 1.2))]))), 'VT007');
  const r = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb(p('2026-05-01', 1.2))])).r);
  assert.equal((await q1(`select sonuc from sizdirmazlik_testi where kontrol_id=$1`, [r.kontrol_id])).sonuc, 'SAGLADI');
  const rid = await olarak(db, U.muh, async () => (await q1(`select sp_rapor_olustur($1) as id`, [r.kontrol_id])).id);
  assert.match((await q1(`select rapor_no from rapor where rapor_id=$1`, [rid])).rapor_no, /^B-S-/);
  await olarak(db, U.onay, () => q(`select sp_raporu_onayla($1)`, [rid]));
  assert.equal((await q1(`select baca_statusu from baca where baca_id=$1`, [ID.baca])).baca_statusu, 'MEVCUT');
});

test('Güvenlik: silme yok, büro kontrol açamaz, anon tablo okuyamaz ama rapor doğrulayabilir', async () => {
  await olarak(db, U.yon, async () => {
    assert.equal(await kod(() => q(`delete from bina`)), '42501');
    assert.equal(await kod(() => q(`update rapor set durum='GECERSIZ'`)), '42501');
  });
  assert.equal(await kod(() => olarak(db, U.buro, () => q(`select sp_kontrol_kaydet('{}'::jsonb)`))), 'VT006');
  assert.equal(await kod(() => olarak(db, U.buro, () => q(`insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, muayene_tarihi, yapan_personel_id)
       values (${ID.baca}, ${ID.musteri}, 'PERIYODIK','SAHSI','2026-10-21', ${ID.p_muh})`))), '42501');
  await anonOlarak(db, async () => {
    assert.equal(await kod(() => q(`select * from bina`)), '42501');
  });
  const dk = (await q1(`select dogrulama_kodu from rapor where rapor_id=$1`, [ID.raporProjeGuncel])).dogrulama_kodu;
  const g = await anonOlarak(db, async () => (await q1(`select fn_rapor_dogrula($1) as r`, [dk.toLowerCase()])).r);
  assert.equal(g.bulundu, true);
  assert.equal(g.guncel_mi, true);
  assert.equal(g.revizyon_no, 1);
  assert.equal(g.il, 'Eskişehir');
  assert.ok(!('musteri' in g) && !('adres' in g), 'kişisel veri dönmemeli');
  const eskiKod = (await q1(`select dogrulama_kodu from rapor where rapor_id=$1`, [ID.raporProje])).dogrulama_kodu;
  const eski = await anonOlarak(db, async () => (await q1(`select fn_rapor_dogrula($1) as r`, [eskiKod])).r);
  assert.equal(eski.guncel_mi, false);
  assert.equal(eski.daha_yeni_surum_var, true);
  assert.equal((await anonOlarak(db, async () => (await q1(`select fn_rapor_dogrula('YOKTUR') as r`)).r)).bulundu, false);
});

test('Çevrimdışı eşitleme: aynı istemci kimliği tekrar gönderilirse kopya oluşmaz; sürüm çakışması bildirilir', async () => {
  const uuid = 'a3f0c6a2-5a1e-4c1a-9a55-0d6b8d9f7c11';
  const baca4 = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','MEVCUT') returning baca_id`, [ID.bina])).baca_id;
  const payload = { kontrol: { istemci_kimligi: uuid, baca_id: baca4, musteri_id: ID.musteri, kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI',
      muayene_tarihi: '2026-10-25', yapan_personel_id: ID.p_muh }, madde_sonuclari: (await tumMaddeler()).slice(0, 3) };
  const a = await olarak(db, U.muh, async () => (await q1(`select sp_taslak_esitle($1::jsonb,'Telefon-1',now()) as r`, [jsonb(payload)])).r);
  const b = await olarak(db, U.muh, async () => (await q1(`select sp_taslak_esitle($1::jsonb,'Telefon-1',now()) as r`, [jsonb(payload)])).r);
  assert.equal(a.sonuc, 'BASARILI');
  assert.equal(b.tekrar, true);
  assert.equal(b.kontrol_id, a.kontrol_id);
  assert.equal((await q1(`select count(*)::int n from kontrol where istemci_kimligi=$1`, [uuid])).n, 1);
  // başka cihaz eski sürümle (surum 1 bekliyor) değiştirmeye çalışır; sunucuda ise sürüm artmıştır
  await q(`update kontrol set sonuc_aciklamasi='Ofiste düzeltildi' where kontrol_id=$1`, [a.kontrol_id]);
  const c = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`,
    [jsonb({ beklenen_surum: 1, kontrol: { kontrol_id: a.kontrol_id, musteri_id: ID.musteri, kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI',
      muayene_tarihi: '2026-10-25', yapan_personel_id: ID.p_muh, sonuc_aciklamasi: 'Sahada yazıldı' } })])).r);
  assert.equal(c.sonuc, 'CAKISMA');
  assert.equal((await q1(`select sonuc_aciklamasi s from kontrol where kontrol_id=$1`, [a.kontrol_id])).s, 'Ofiste düzeltildi');
  // doğrudan güncellemede de sürüm denetimi
  assert.equal(await kod(() => q(`update kontrol set surum=99, sonuc_aciklamasi='x' where kontrol_id=$1`, [a.kontrol_id])), 'VT013');
});

test('Çevrimdışı eşitleme: aynı kontrolde art arda iki çevrimdışı düzenleme ikisi de sunucuya yazılır', async () => {
  const ist = '5b7a1c3e-2d4f-4a6b-8c9d-0e1f2a3b4c5d';
  const baca5 = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','MEVCUT') returning baca_id`, [ID.bina])).baca_id;
  const temel = { istemci_kimligi: ist, baca_id: baca5, musteri_id: ID.musteri, kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-11-02', yapan_personel_id: ID.p_muh };
  const esitle = p => olarak(db, U.muh, async () => (await q1(`select sp_taslak_esitle($1::jsonb,'Tablet',now()) as r`, [jsonb(p)])).r);
  // kontrol çevrimiçi açılır (istemci_kimligi kontrolün kalıcı kimliği)
  const ilk = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({ kontrol: temel })])).r);
  const kid = ilk.kontrol_id;
  // 1. çevrimdışı oturum
  const a = await esitle({ esitleme_kimligi: '11111111-1111-4111-8111-111111111111', beklenen_surum: ilk.surum, kontrol: { ...temel, kontrol_id: kid, sonuc_aciklamasi: 'birinci' } });
  assert.equal(a.sonuc, 'BASARILI');
  // 2. çevrimdışı oturum (aynı kontrol, yeni eşitleme kimliği) → eskiden "tekrar" sayılıp atlanıyordu
  const b = await esitle({ esitleme_kimligi: '22222222-2222-4222-8222-222222222222', beklenen_surum: a.surum, kontrol: { ...temel, kontrol_id: kid, sonuc_aciklamasi: 'ikinci' } });
  assert.equal(b.sonuc, 'BASARILI'); assert.ok(!b.tekrar, 'ikinci düzenleme tekrar sayılmamalı');
  assert.equal((await q1(`select sonuc_aciklamasi s from kontrol where kontrol_id=$1`, [kid])).s, 'ikinci');
  // aynı gönderim ağ kopması yüzünden yeniden gelirse uygulanmaz
  const c = await esitle({ esitleme_kimligi: '22222222-2222-4222-8222-222222222222', beklenen_surum: a.surum, kontrol: { ...temel, kontrol_id: kid, sonuc_aciklamasi: 'ikinci' } });
  assert.equal(c.tekrar, true);
  assert.equal((await q1(`select count(*)::int n from esitleme_kaydi where kontrol_id=$1 and sonuc='BASARILI'`, [kid])).n, 2);
  assert.equal((await q1(`select count(*)::int n from kontrol where istemci_kimligi=$1`, [ist])).n, 1);
});

test('Geçmiş rapor aktarımı: aynı bina otomatik eşleşir, benzer bina elle eşleştirmeye düşer, hatalı satır diğerlerini bozmaz', async () => {
  const ak = await olarak(db, U.buro, async () => (await q1(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi)
       values (fn_kullanici_id(), 'eski_raporlar.xlsx') returning aktarim_id`)).aktarim_id);
  const satir = (n, o) => olarak(db, U.buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [ak, n, jsonb(o)])).d);
  const temel = { il: 'Eskişehir', ilce: 'Tepebaşı', mahalle: 'Yenibağlar', cadde_sokak: 'Zeytin Sk.', dis_kapi_no: '12',
                  musteri_adi: 'Zeynep Arslan', telefon: '0 (222) 111 22 33', rapor_tipi: 'RPR003', rapor_tarihi: '2024-03-10', sonuc: 'UYGUN', eski_rapor_no: 'ESK-77' };
  assert.equal(await satir(1, temel), 'BASARILI');
  // aynı bina, farklı yazım → aynı kayda eşleşir (yeni bina açılmaz)
  assert.equal(await satir(2, { ...temel, mahalle: 'YENİBAĞLAR MAH.', cadde_sokak: 'zeytin sokağı', rapor_tarihi: '2025-03-12', eski_rapor_no: 'ESK-90' }), 'BASARILI');
  assert.equal((await q1(`select count(*)::int n from bina where mahalle ilike 'yeni%'`)).n, 1);
  // "Zeytin Çıkmazı 12" benzer ama aynı değil → elle eşleştirme
  assert.equal(await satir(3, { ...temel, cadde_sokak: 'Zeytin Çıkmazı', rapor_tarihi: '2023-01-01' }), 'ELLE_ESLESTIRME_BEKLIYOR');
  // hatalı satır
  assert.equal(await satir(4, { ...temel, rapor_tipi: 'XYZ' }), 'HATALI');
  // yinelenen rapor (aynı baca, tür, tarih)
  assert.equal(await satir(5, temel), 'HATALI');
  const durumlar = await q(`select satir_no, durum, hata_mesaji from aktarim_satiri where aktarim_id=$1 order by satir_no`, [ak]);
  assert.deepEqual(durumlar.map(d => d.durum), ['BASARILI', 'BASARILI', 'ELLE_ESLESTIRME_BEKLIYOR', 'HATALI', 'HATALI']);
  assert.match(durumlar[3].hata_mesaji, /Rapor tipi tanınmadı/);
  const rapor = await q(`select rapor_no, kaynak, durum from rapor where kaynak='ARSIV' order by rapor_tarihi`);
  assert.equal(rapor.length, 2);
  assert.ok(rapor.every(r => r.durum === 'ONAYLANDI' && /^B-PE-\d{9}$/.test(r.rapor_no)));
  // elle eşleştirme: "yeni bina olarak aç"
  const bekleyen = await q1(`select satir_id from aktarim_satiri where durum='ELLE_ESLESTIRME_BEKLIYOR'`);
  const d = await olarak(db, U.buro, async () => (await q1(`select sp_arsiv_elle_esle($1, null) as d`, [bekleyen.satir_id])).d);
  assert.equal(d, 'BASARILI');
  assert.equal((await q1(`select count(*)::int n from bina where mahalle ilike 'yeni%'`)).n, 2);
});

test('Hatırlatma: yaklaşan periyodik kontrol e-postası bir kez kuyruğa alınır', async () => {
  const y = await olarak(db, U.yon, () => q(`select * from fn_yaklasan_periyodik(30)`));
  assert.ok(y.length >= 1);
  await q(`update musteri set eposta='zeynep@test.com' where ad_normalize='zeynep arslan'`);
  const n1 = await olarak(db, U.yon, async () => (await q1(`select sp_hatirlatma_planla() as n`)).n);
  const n2 = await olarak(db, U.yon, async () => (await q1(`select sp_hatirlatma_planla() as n`)).n);
  assert.ok(n1 >= 1);
  assert.equal(n2, 0, 'ikinci çalıştırma kopya üretmemeli');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_hatirlatma_planla()`))), 'VT006');
});

test('Kullanıcı yönetimi: son yönetici korunur; işlem günlüğü değiştirilemez', async () => {
  const kid = (await q1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [U.yon])).kullanici_id;
  assert.equal(await kod(() => olarak(db, U.yon, () => q(`select sp_kullanici_durum_ayarla($1,false)`, [kid]))), 'VT009');
  assert.equal(await kod(() => olarak(db, U.yon, () => q(`select sp_kullanici_rol_degistir($1,'BURO')`, [kid]))), 'VT009');
  await olarak(db, U.yon, () => q(`select sp_kullanici_reddet(kullanici_id) from kullanici where durum='BEKLIYOR'`));
  assert.equal((await q1(`select durum from kullanici where auth_kullanici_id=$1`, [U.bekleyen])).durum, 'RED');
  const log = await q1(`select count(*)::int n from islem_logu where tablo_adi='rapor'`);
  assert.ok(log.n > 0, 'rapor işlemleri günlüğe yazılmış olmalı');
  assert.equal(await kod(() => q(`update islem_logu set islem_turu='DELETE'`)), 'VT004');
  assert.equal((await olarak(db, U.muh, () => q(`select * from islem_logu`))).length, 0, 'yönetici dışı günlük göremez');
});

test('Süreç zinciri (FR-22/25): montaj ve sızdırmazlık önceki adıma bağlanır; yeni bacada periyodik, mevcut bacada proje açılamaz', async () => {
  const m = await q1(`select k.onceki_kontrol_id, o.kontrol_turu from kontrol k join kontrol o on o.kontrol_id = k.onceki_kontrol_id where k.kontrol_id = $1`, [ID.kontrolMontaj]);
  assert.equal(m.kontrol_turu, 'PROJE');
  const s = await q1(`select o.kontrol_turu from kontrol k join kontrol o on o.kontrol_id = k.onceki_kontrol_id where k.baca_id = $1 and k.kontrol_turu = 'SIZDIRMAZLIK'`, [ID.baca]);
  assert.equal(s.kontrol_turu, 'MONTAJ');
  const yeni = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','YENI') returning baca_id`, [ID.bina])).baca_id;
  const mevcut = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','MEVCUT') returning baca_id`, [ID.bina])).baca_id;
  const ac = (baca, tur) => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ kontrol: { baca_id: baca, musteri_id: ID.musteri, kontrol_turu: tur,
    talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-26', yapan_personel_id: ID.p_muh } })]));
  assert.equal(await kod(() => ac(yeni, 'PERIYODIK')), 'VT001');
  assert.equal(await kod(() => ac(mevcut, 'PROJE')), 'VT001');
  assert.equal(await kod(() => ac(mevcut, 'MONTAJ')), 'VT001');
  assert.equal(await kod(() => ac(mevcut, 'SIZDIRMAZLIK')), 'YOK');
});

test('Varsayılan standart tanımları raporun Tablo 2.1 tablosuna uyar (RPR001–RPR004)', async () => {
  const v = async kol => (await q(`select standart_kodu from standart where ${kol} order by standart_kodu`)).map(x => x.standart_kodu);
  assert.deepEqual(await v('proje_varsayilan'), ['TS EN 13384-1+A1', 'TS EN 13384-2+A1']);
  assert.deepEqual(await v('montaj_varsayilan'), ['TS 7363', 'TS EN 15287-1+A1', 'TS EN 15287-2']);
  assert.deepEqual(await v('periyodik_varsayilan'), ['TS 7363', 'TS EN 13384-1+A1', 'TS EN 13384-2+A1', 'TS EN 15287-1+A1', 'TS EN 15287-2']);
  assert.deepEqual(await v('sizdirmazlik_varsayilan'), ['TS EN 15287-1+A1', 'TS EN 15287-2']);
});

test('Varsayılan standartlar (FR-27) kontrol açılırken eklenir; periyodikte çekiş hesabı sonucu etkiler (FR-29)', async () => {
  const baca = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','MEVCUT') returning baca_id`, [ID.bina])).baca_id;
  const r = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({ kontrol: { baca_id: baca, musteri_id: ID.musteri,
    kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-27', yapan_personel_id: ID.p_muh, sonuc_aciklamasi: 'Çekiş yetersiz.' },
    madde_sonuclari: (await tumMaddeler()), cekis: cekisPayload(false) })])).r);
  const std = (await q(`select s.standart_kodu from kontrol_standart k join standart s using (standart_id) where k.kontrol_id = $1 order by 1`, [r.kontrol_id])).map(x => x.standart_kodu);
  assert.deepEqual(std, ['TS 7363', 'TS EN 13384-1+A1', 'TS EN 13384-2+A1', 'TS EN 15287-1+A1', 'TS EN 15287-2']);   // Tablo 2.1, RPR003
  // tüm maddeler U ama çekiş hesabı uygun değil → kontrol sonucu UYGUN_DEGIL
  await olarak(db, U.muh, () => q(`select sp_rapor_olustur($1)`, [r.kontrol_id]));
  assert.equal((await q1(`select sonuc from kontrol where kontrol_id = $1`, [r.kontrol_id])).sonuc, 'UYGUN_DEGIL');
});

test('PERİYODİK (FR-29, VG-61): çekiş hesabı girilmeden rapor üretilmez (VT011); girilince rapor oluşur', async () => {
  const baca = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','MEVCUT') returning baca_id`, [ID.bina])).baca_id;
  const k = (extra = {}) => ({ kontrol: { baca_id: baca, musteri_id: ID.musteri, kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI',
    muayene_tarihi: '2026-10-29', yapan_personel_id: ID.p_muh, ...extra } });
  const r = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({ ...k(), madde_sonuclari: await tumMaddeler() })])).r);
  let hata = null;
  try { await olarak(db, U.muh, () => q(`select sp_rapor_olustur($1)`, [r.kontrol_id])); } catch (e) { hata = e; }
  assert.equal(hata?.code, 'VT011');
  assert.match(hata.message, /Periyodik kontrol için çekiş hesabı/);
  const md = await tumMaddeler();
  await olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ ...k({ kontrol_id: r.kontrol_id }), madde_sonuclari: md, cekis: cekisPayload(true) })]));
  const rid = await olarak(db, U.muh, async () => (await q1(`select sp_rapor_olustur($1) as id`, [r.kontrol_id])).id);
  assert.ok(rid > 0);
  assert.equal((await q1(`select sonuc from kontrol where kontrol_id = $1`, [r.kontrol_id])).sonuc, 'UYGUN');
});

test('Arşiv aktarımı: sistem biçimindeki eski numara korunur, sayaç devam eder (VG-95/96); bozuk kodlama HATALI (VG-111)', async () => {
  const ak = await olarak(db, U.buro, async () => (await q1(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi) values (fn_kullanici_id(), 'arsiv2.csv') returning aktarim_id`)).aktarim_id);
  const satir = (n, o) => olarak(db, U.buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [ak, n, jsonb(o)])).d);
  const temel = { il: 'Eskişehir', ilce: 'Odunpazarı', mahalle: 'Vişnelik', cadde_sokak: 'Ihlamur Sk.', dis_kapi_no: '4', musteri_adi: 'Deniz Kaya',
                  rapor_tipi: 'Periyodik', rapor_tarihi: '2024-04-01', sonuc: 'UYGUN' };
  assert.equal(await satir(1, { ...temel, eski_rapor_no: 'B-PE-202400117' }), 'BASARILI');
  assert.equal((await q1(`select count(*)::int n from rapor where rapor_no = 'B-PE-202400117' and kaynak = 'ARSIV'`)).n, 1);
  assert.equal(await satir(2, { ...temel, rapor_tarihi: '2024-09-01' }), 'BASARILI');           // numarasız → 2024 sayacının devamı
  assert.equal((await q1(`select max(rapor_no) m from rapor where rapor_no like 'B-PE-2024%'`)).m, 'B-PE-202400118');
  assert.equal(await satir(3, { ...temel, rapor_tarihi: '2024-10-01', eski_rapor_no: 'B-PE-202400117' }), 'HATALI');   // aynı numara
  assert.equal(await satir(4, { ...temel, rapor_tarihi: '2024-11-01', eski_rapor_no: 'B-M-202400001' }), 'HATALI');   // tür uyuşmuyor
  assert.equal(await satir(5, { ...temel, rapor_tarihi: '2024-12-01', musteri_adi: 'Ay�e Y�lmaz' }), 'HATALI');
  const h = await q1(`select hata_mesaji from aktarim_satiri where aktarim_id = $1 and satir_no = 5`, [ak]);
  assert.match(h.hata_mesaji, /UTF-8/);
});

test('Hatırlatma alıcıları muayene personeli ve yöneticidir (FR-65); istatistik özeti üretilir (FR-55)', async () => {
  const alicilar = (await q(`select distinct alici_adresi from eposta_kaydi`)).map(x => x.alici_adresi);
  assert.ok(alicilar.includes('yonetici@adil.test'), alicilar.join(','));
  assert.ok(!alicilar.includes('zeynep@test.com'), 'müşteriye e-posta gitmemeli');
  const s = await olarak(db, U.yon, async () => (await q1(`select fn_istatistik(null, null) as s`)).s);
  assert.ok(s.toplam.rapor > 0);
  assert.ok(s.aylik.length > 0 && 'uygun_degil' in s.aylik[0]);
  assert.ok(s.personel.some(p => p.ad === 'Mehmet Yılmaz' && p.kontrol > 0));
  assert.ok(Array.isArray(s.sik_uygunsuzluk));
  const bos = await olarak(db, U.bekleyen, async () => (await q1(`select fn_istatistik(null, null) as s`)).s);
  assert.equal(bos.toplam.rapor, 0, 'onaysız kullanıcı RLS nedeniyle hiçbir şey saymamalı');
});

test('Rol–erişim matrisi (VG-99, Tablo 5.17): yönetici kontrol yazamaz ve onaylayamaz; onay mühendisi bina ekler; büro firma güncelleyemez', async () => {
  const p = { kontrol: { baca_id: ID.baca, musteri_id: ID.musteri, kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-10-28', yapan_personel_id: ID.p_muh } };
  assert.equal(await kod(() => olarak(db, U.yon, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb(p)]))), 'VT006');
  const taslak = await q1(`select rapor_id from rapor where durum = 'TASLAK' limit 1`);
  if (taslak) assert.equal(await kod(() => olarak(db, U.yon, () => q(`select sp_raporu_onayla($1)`, [taslak.rapor_id]))), 'VT006');
  await olarak(db, U.onay, async () => {
    const b = await q1(`insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no) values ($1,'Emek','Kavak Sk.','9') returning bina_id`, [ID.ilce]);
    assert.ok(b.bina_id > 0);
  });
  await olarak(db, U.buro, async () => {
    const f = await q1(`insert into firma (unvan, firma_turu) values ('Deneme Montaj','MONTAJ') returning firma_id`);
    assert.equal((await q(`update firma set telefon = '02220000000' where firma_id = $1 returning firma_id`, [f.firma_id])).length, 0, 'büro firmayı güncelleyememeli (RLS)');
  });
  assert.equal(await kod(() => olarak(db, U.yon, () => q(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi) values (fn_kullanici_id(), 'x.csv')`))), '42501');
});
test('Bütünlük (0011): statü, sonuç ve aynı gün kontrol elle yazılamaz; tek aktif hat; gelecek tarihli arşiv satırı hatalı', async () => {
  const baca = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','YENI') returning baca_id`, [ID.bina])).baca_id;
  // FR-22/VG-55: büro bacayı elle "mevcut" yapıp süreç sırasını atlayamaz
  assert.equal(await kod(() => olarak(db, U.buro, () => q(`update baca set baca_statusu='MEVCUT' where baca_id=$1`, [baca]))), 'VT001');
  // VG-57: mühendis sonucu/durumu doğrudan yazamaz, kontrolü tamamlanmış ekleyemez
  const kac = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({ kontrol: { baca_id: baca, musteri_id: ID.musteri,
      kontrol_turu: 'PROJE', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-11-03', yapan_personel_id: ID.p_muh } })])).r);
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`update kontrol set sonuc='UYGUN' where kontrol_id=$1`, [kac.kontrol_id]))), 'VT004');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`update kontrol set durum='TAMAMLANDI' where kontrol_id=$1`, [kac.kontrol_id]))), 'VT004');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, muayene_tarihi, yapan_personel_id, sonuc, durum, olusturan_kullanici_id)
      values ($1,$2,'PROJE','SAHSI','2026-11-04',$3,'UYGUN','TAMAMLANDI', fn_kullanici_id())`, [baca, ID.musteri, ID.p_muh]))), 'VT004');
  // VG-63: aynı baca, aynı gün, aynı tür (açık kontrol iptal edilince de, iptal hariç kuralıyla) ikinci kez açılamaz
  await olarak(db, U.muh, () => q(`select sp_kontrol_iptal($1,'deneme')`, [kac.kontrol_id]));
  const yeniden = () => olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ kontrol: { baca_id: baca, musteri_id: ID.musteri,
      kontrol_turu: 'PROJE', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-11-03', yapan_personel_id: ID.p_muh } })]));
  assert.equal(await kod(yeniden), 'YOK', 'iptal edilen kontrol aynı gün yeniden açılabilmeli');
  await q(`update kontrol set durum='IPTAL' where baca_id=$1 and durum='ACIK'`, [baca]);   // test sahibi rolüyle
  await yeniden();
  assert.equal(await kod(async () => { await q(`update kontrol set durum='ACIK' where kontrol_id=(select max(kontrol_id) from kontrol where baca_id=$1)`, [baca]); await yeniden(); }), 'VT001');
  // VG-42: aynı tipte ikinci aktif hat
  const hat = `insert into baca_hatti (baca_id, hat_tipi, cap, etkili_yukseklik, toplam_uzunluk) values ($1,'YATAY',150,0,2)`;
  await q(hat, [baca]);
  assert.equal(await kod(() => q(hat, [baca])), '23505');
  // FR-60: onay bekleyen kullanıcı sonuç hesabını çağıramaz
  assert.equal(await kod(() => olarak(db, U.bekleyen, () => q(`select fn_kontrol_sonuc_hesapla($1)`, [kac.kontrol_id]))), '42501');
  // VG-54 + FR-65: arşivde gelecek tarihli rapor HATALI; muayeneyi yapan adı personelle eşleşir
  const ak = await olarak(db, U.buro, async () => (await q1(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi) values (fn_kullanici_id(), 'denetim.xlsx') returning aktarim_id`)).aktarim_id);
  const satir = (n, o) => olarak(db, U.buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,$2,$3::jsonb) as d`, [ak, n, jsonb(o)])).d);
  const t = { il: 'Eskişehir', ilce: 'Tepebaşı', mahalle: 'Hoşnudiye', cadde_sokak: 'Ihlamur Sk.', dis_kapi_no: '8', musteri_adi: 'Deniz Kurt',
              rapor_tipi: 'RPR003', sonuc: 'UYGUN', muayeneyi_yapan: 'MEHMET YILMAZ' };
  assert.equal(await satir(1, { ...t, rapor_tarihi: '2099-05-01' }), 'HATALI');
  assert.equal(await satir(2, { ...t, rapor_tarihi: '2024-05-01' }), 'BASARILI');
  const yapan = (await q1(`select k.yapan_personel_id p from aktarim_satiri s join kontrol k on k.kontrol_id=s.olusturulan_kontrol_id where s.aktarim_id=$1 and s.satir_no=2`, [ak])).p;
  assert.equal(String(yapan), String(ID.p_muh));
});

test('Tamamlama (0012): VG-86–90 sorguları, imzalı PDF bağlama, ayrıntı günlüğü, arşiv talep kaynağı, personel araması', async () => {
  // VG-86/87/89: istatistik yeni kırılımları döndürür
  const ist = await olarak(db, U.yon, async () => (await q1(`select fn_istatistik(null, null) as r`)).r);
  for (const a of ['sik_uygunsuzluk_tur_yil', 'muhendis_aylik', 'cekis_uygunluk']) assert.ok(Array.isArray(ist[a]), a);
  assert.ok(ist.muhendis_aylik.some(x => x.ad === 'Mehmet Yılmaz' && x.kontrol > 0), 'mühendis aylık sayısı');
  // VG-88: süre parametresi düşürülünce onaylı projesi olup montajı yapılmamış yeni baca listelenir
  await q(`update sistem_parametresi set deger='-1' where parametre_adi='yeni_baca_bekleme_gun'`);
  const yb = await olarak(db, U.yon, async () => (await q(`select * from fn_tamamlanmamis_yeni_baca()`)));
  await q(`update sistem_parametresi set deger='90' where parametre_adi='yeni_baca_bekleme_gun'`);
  const beklenen = (await q1(`select count(distinct k.baca_id)::int n from kontrol k join rapor r on r.kontrol_id=k.kontrol_id and r.durum='ONAYLANDI'
      join baca b on b.baca_id=k.baca_id where b.baca_statusu='YENI' and b.aktif_mi and k.sonuc='UYGUN' and k.kontrol_turu in ('PROJE','MONTAJ')`)).n;
  assert.ok(yb.length <= beklenen && (beklenen === 0 || yb.length > 0), `yeni baca listesi ${yb.length}/${beklenen}`);
  // VG-90: aynı adlı iki müşteri olası mükerrer olarak listelenir
  await q(`insert into musteri (ad_unvan, musteri_tipi, telefon) values ('Kemal Öztürk','SAHIS','05321112233'), ('KEMAL ÖZTÜRK','SAHIS','05329998877')`);
  const muk = await olarak(db, U.yon, async () => (await q1(`select fn_olasi_mukerrer(500) as r`)).r);
  assert.ok(muk.musteri.some(x => x.neden === 'Aynı ad' && /kemal/i.test(x.ad1)));
  // FR-44: imzalı PDF yüklenince onaylı rapora bağlanır
  const r1 = await q1(`select rapor_id, kontrol_id from rapor where durum='ONAYLANDI' and kaynak='SISTEM' order by rapor_id limit 1`);
  const kul = (await q1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [U.onay])).kullanici_id;
  const dosya = (await q1(`insert into ek_dosya (kontrol_id, dosya_turu, dosya_adi, dosya_yolu, boyut_bayt, yukleyen_id)
      values ($1,'IMZALI_RAPOR','imzali.pdf',$2,1000,$3) returning dosya_id`, [r1.kontrol_id, `${r1.kontrol_id}/imzali.pdf`, kul])).dosya_id;
  assert.equal(String((await q1(`select imzali_pdf_dosya_id d from rapor where rapor_id=$1`, [r1.rapor_id])).d), String(dosya));
  assert.equal(await kod(() => q(`insert into ek_dosya (kontrol_id, dosya_turu, dosya_adi, dosya_yolu, boyut_bayt, yukleyen_id) values ($1,'DIGER','x.exe','x/x.exe',5,$2)`, [r1.kontrol_id, kul])), '23514');
  // VG-38: kontrol ayrıntısı değişince işlem günlüğüne tek özet satırı düşer
  const baca = (await q1(`insert into baca (bina_id, yakma_tertibati, baca_konumu, baca_statusu) values ($1,'B_TIPI','BINA_DISI','MEVCUT') returning baca_id`, [ID.bina])).baca_id;
  const temel = { baca_id: baca, musteri_id: ID.musteri, kontrol_turu: 'PERIYODIK', talep_kaynagi: 'SAHSI', muayene_tarihi: '2026-11-05', yapan_personel_id: ID.p_muh };
  const kk = await olarak(db, U.muh, async () => (await q1(`select sp_kontrol_kaydet($1::jsonb) as r`, [jsonb({ kontrol: temel })])).r);
  const once = (await q1(`select count(*)::int n from islem_logu where tablo_adi='kontrol_ayrinti' and kayit_anahtari=$1`, [String(kk.kontrol_id)])).n;
  const maddeler = (await tumMaddeler()).slice(0, 2);
  await olarak(db, U.muh, () => q(`select sp_kontrol_kaydet($1::jsonb)`, [jsonb({ beklenen_surum: kk.surum, kontrol: { ...temel, kontrol_id: kk.kontrol_id }, madde_sonuclari: maddeler })]));
  const log = await q1(`select islem_turu, yeni_deger from islem_logu where tablo_adi='kontrol_ayrinti' and kayit_anahtari=$1 order by log_id desc limit 1`, [String(kk.kontrol_id)]);
  assert.equal((await q1(`select count(*)::int n from islem_logu where tablo_adi='kontrol_ayrinti' and kayit_anahtari=$1`, [String(kk.kontrol_id)])).n, once + 1);
  assert.equal(Object.keys(log.yeni_deger.maddeler).length, 2);
  // VG-83: kontroller görünümünde personel adıyla arama
  const bul = await olarak(db, U.buro, async () => (await q(`select kontrol_id from v_kontrol_liste where ara ilike '%mehmet%' and ara ilike '%yilmaz%'`)));
  assert.ok(bul.some(x => String(x.kontrol_id) === String(kk.kontrol_id)));
  // FR-58: arşivde "Esgaz" talepli satır gaz dağıtım talebi olarak kaydedilir
  await q(`insert into firma (unvan, firma_turu) values ('Esgaz Eskişehir Doğalgaz Dağıtım','GAZ_DAGITIM')`);
  const ak = await olarak(db, U.buro, async () => (await q1(`insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi) values (fn_kullanici_id(), 'gaz.xlsx') returning aktarim_id`)).aktarim_id);
  const d = await olarak(db, U.buro, async () => (await q1(`select sp_arsiv_satiri_aktar($1,1,$2::jsonb) as d`, [ak, jsonb({ il: 'Eskişehir', ilce: 'Odunpazarı',
      mahalle: 'Şirintepe', cadde_sokak: 'Menekşe Bulvarı', dis_kapi_no: '77', musteri_adi: 'Nur Ak', rapor_tipi: 'RPR003', rapor_tarihi: '2025-02-01', sonuc: 'UYGUN',
      talep_kaynagi: 'Esgaz', talep_eden_firma: 'Esgaz' })])).d);
  assert.equal(d, 'BASARILI');
  const tk = await q1(`select k.talep_kaynagi, f.unvan from aktarim_satiri s join kontrol k on k.kontrol_id=s.olusturulan_kontrol_id join firma f on f.firma_id=k.talep_eden_firma_id where s.aktarim_id=$1`, [ak]);
  assert.equal(tk.talep_kaynagi, 'GAZ_DAGITIM');
  // NFR-01: RLS işlevleri tek seferlik alt sorguya alınmış
  assert.equal((await q1(`select count(*)::int n from pg_policies where schemaname='public' and qual ~ 'fn_aktif_mi\\(\\)' and qual !~* 'select fn_aktif_mi'`)).n, 0);
});

// ---------- 0014: sınıf sunumu araçları, reddedilen denemeler, kısaltma → adres anahtarı, Türkçe sıralama ----------
test('Sınıf sunumu (0014): test verisi yüklenir, ekranlar dolar; tekrar yüklenmez; yalnız yönetici; sıfırlama onay metni ister ve tanımlara dokunmaz', async () => {
  // Ayrı veri tabanı: sıfırlama diğer testlerin verisini silmesin
  const d2 = await yeniVeritabani();
  const sq = async (s, p = []) => (await d2.query(s, p)).rows;
  const sq1 = async (s, p = []) => (await sq(s, p))[0];
  const yeniAuth = async e => (await sq1(`insert into auth.users (email) values ($1) returning id`, [e])).id;
  const firma = (await sq1(`insert into firma (unvan, firma_turu) values ('Adil Muayene','MUAYENE') returning firma_id`)).firma_id;
  const a = { yon: await yeniAuth('y@x.test'), muh: await yeniAuth('m@x.test'), onay: await yeniAuth('o@x.test') };
  await sq(`select sp_ilk_yonetici_ata('y@x.test','Yön','Etici',$1)`, [firma]);
  const per = async (ad, onay) => (await sq1(`insert into personel (firma_id, ad, soyad, onay_yetkisi, myk_seviye, myk_belge_no) values ($1,$2,'Test',$3,'SEVIYE_4','MYK') returning personel_id`, [firma, ad, onay])).personel_id;
  const pMuh = await per('Mühendis', false), pOnay = await per('Onaycı', true);
  const kid = async u => (await sq1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [u])).kullanici_id;
  await olarak(d2, a.yon, async () => {
    await sq(`select sp_kullanici_onayla($1,$2,'MUAYENE_MUHENDISI')`, [await kid(a.muh), pMuh]);
    await sq(`select sp_kullanici_onayla($1,$2,'ONAY_MUHENDISI')`, [await kid(a.onay), pOnay]);
  });
  const sayilar = () => sq1(`select (select count(*)::int from musteri) musteri, (select count(*)::int from bina) bina, (select count(*)::int from baca) baca,
      (select count(*)::int from kontrol) kontrol, (select count(*)::int from rapor) rapor, (select count(*)::int from kullanici) kullanici,
      (select count(*)::int from ilce) ilce, (select count(*)::int from kontrol_maddesi) madde, (select count(*)::int from standart) standart,
      (select count(*)::int from sistem_parametresi) param, (select count(*)::int from adres_kisaltma) kisaltma`);

  const kodu = async fn => { try { await fn(); return 'YOK'; } catch (e) { return e.code || e.message; } };
  assert.equal(await kodu(() => olarak(d2, a.muh, () => sq(`select sp_test_verisi_yukle()`))), 'VT006', 'yönetici olmayan yükleyemez');
  const yuk = await olarak(d2, a.yon, async () => (await sq1(`select sp_test_verisi_yukle() r`)).r);
  assert.equal(yuk.musteri, 9); assert.equal(yuk.bina, 12); assert.equal(yuk.baca, 15); assert.equal(yuk.kontrol, 20);
  assert.equal(yuk.onayli_rapor, 16); assert.equal(yuk.taslak_rapor, 2); assert.equal(yuk.gecersiz_rapor, 1); assert.equal(yuk.acik_kontrol, 3);
  assert.equal(String(yuk.yapan_personel_id), String(pMuh), 'kontrolü aktif muayene mühendisi yapar');
  assert.equal(String(yuk.onaylayan_personel_id), String(pOnay), 'onay mühendisi onaylar');
  assert.equal((await sq1(`select count(*)::int n from kontrol where onaylayan_personel_id = yapan_personel_id`)).n, 0, 'ikinci göz');
  assert.equal((await sq1(`select count(*)::int n from auth.users`)).n, 3, 'auth.users değişmez');

  await olarak(d2, a.yon, async () => {
    const p = (await sq1(`select fn_panel_ozeti() r`)).r;
    assert.ok(p.acik_kontrol >= 1 && p.onay_bekleyen_rapor >= 2 && p.yaklasan_periyodik >= 1 && p.geciken_periyodik >= 1, JSON.stringify(p));
    assert.ok(p.uygun_degil_son_12_ay >= 2);
    const yb = await sq(`select * from fn_tamamlanmamis_yeni_baca()`);
    assert.deepEqual(yb.map(x => x.bekleyen_adim).sort(), ['MONTAJ', 'SIZDIRMAZLIK'], 'VG-88: 90 günü aşan iki yeni baca');
    const muk = (await sq1(`select fn_olasi_mukerrer() r`)).r;
    assert.ok(muk.bina.length >= 2 && muk.musteri.length >= 1, 'benzer bina ve aynı adlı müşteri');
    const ist = (await sq1(`select fn_istatistik() r`)).r;
    assert.ok(ist.toplam.rapor >= 16 && ist.toplam.uygun_degil >= 2 && ist.cekis_uygunluk.length > 0 && ist.sik_uygunsuzluk.length > 0);
    assert.equal((await sq(`select * from v_rapor_liste where revizyon_no = 1 and durum = 'ONAYLANDI'`)).length, 1, 'revizyonlu rapor');
    assert.equal((await sq1(`select count(*)::int n from baca where tesisat_no = '400113' and baca_statusu = 'MEVCUT'`)).n, 1, 'sızdırmazlık onayıyla baca MEVCUT');
  });
  const kod1 = (await sq1(`select dogrulama_kodu from rapor where durum = 'ONAYLANDI' limit 1`)).dogrulama_kodu;
  assert.equal((await anonOlarak(d2, () => sq1(`select fn_rapor_dogrula($1) r`, [kod1]))).r.bulundu, true);

  // ikinci çağrı çift kayıt üretmez
  const once = await sayilar();
  assert.equal(await kodu(() => olarak(d2, a.yon, () => sq(`select sp_test_verisi_yukle()`))), 'VT015');
  assert.deepEqual(await sayilar(), once);

  // sıfırlama: yanlış metin / yönetici olmayan reddedilir; doğru metinle iş tabloları boşalır, tanımlar kalır
  assert.equal(await kodu(() => olarak(d2, a.yon, () => sq(`select sp_tum_verileri_sifirla('tüm verileri sil')`))), 'VT015');
  assert.equal(await kodu(() => olarak(d2, a.muh, () => sq(`select sp_tum_verileri_sifirla('TÜM VERİLERİ SİL')`))), 'VT006');
  assert.deepEqual(await sayilar(), once, 'reddedilen sıfırlama hiçbir şey silmez');
  const s = await olarak(d2, a.yon, async () => (await sq1(`select sp_tum_verileri_sifirla('TÜM VERİLERİ SİL') r`)).r);
  assert.equal(s.silinen.kontrol, 20);
  const sonra = await sayilar();
  for (const k of ['musteri', 'bina', 'baca', 'kontrol', 'rapor']) assert.equal(sonra[k], 0, k);
  for (const k of ['kullanici', 'ilce', 'madde', 'standart', 'param', 'kisaltma']) assert.equal(sonra[k], once[k], k);
  assert.equal((await sq1(`select count(*)::int n from rapor_numara_sayaci`)).n, 0, 'rapor numaraları baştan başlar');
  assert.equal((await sq1(`select count(*)::int n from personel where personel_id in ($1,$2)`, [pMuh, pOnay])).n, 2, 'kullanıcıya bağlı personel kalır');
  assert.equal((await sq1(`select count(*)::int n from firma where eposta like '%@ornek.test'`)).n, 0, 'test firmaları silinir');
  const log = await sq(`select tablo_adi, kullanici_id from islem_logu`);
  assert.equal(log.length, 1); assert.equal(log[0].tablo_adi, 'tum_veriler');
  assert.equal(String(log[0].kullanici_id), String(await kid(a.yon)));
  // sıfırlamadan sonra yeniden yüklenebilir
  const y2 = await olarak(d2, a.yon, async () => (await sq1(`select sp_test_verisi_yukle() r`)).r);
  assert.equal(y2.kontrol, 20);
  assert.equal((await sq1(`select min(rapor_no) n from rapor where rapor_tipi = 'RPR001'`)).n.slice(-5), '00001');
  await d2.close();
});

test('Reddedilen denemeler (NFR-11, VG-38): sp_hata_kaydet kendi kimliğiyle yazar, yalnız yönetici okur, kimse değiştiremez', async () => {
  const id = await olarak(db, U.muh, async () => (await q1(`select sp_hata_kaydet('rpc:sp_raporu_onayla','vt006','Bu işlem için yetkiniz yok.', $1::jsonb) as id`,
    [jsonb({ ayrinti: null, parametreler: '{"p_rapor_id":1}' })])).id);
  assert.ok(Number(id) > 0);
  const h = await q1(`select h.*, k.auth_kullanici_id from hata_kaydi h join kullanici k using (kullanici_id) where hata_id = $1`, [id]);
  assert.equal(h.auth_kullanici_id, U.muh); assert.equal(h.sqlstate, 'VT006'); assert.equal(h.islem, 'rpc:sp_raporu_onayla');
  assert.equal((await olarak(db, U.muh, () => q(`select * from hata_kaydi`))).length, 0, 'mühendis okuyamaz');
  assert.ok((await olarak(db, U.yon, () => q(`select * from hata_kaydi`))).length >= 1, 'yönetici okur');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`insert into hata_kaydi (kullanici_id, islem, ileti) values (fn_kullanici_id(),'x','y')`))), '42501');
  assert.equal(await kod(() => q(`update hata_kaydi set ileti='degisti' where hata_id=$1`, [id])), 'VT004');
  assert.equal(await kod(() => olarak(db, U.bekleyen, () => q(`select sp_hata_kaydet('x','VT001','y',null)`))), 'VT014');
});

test('VG-33: kısaltma eklenince var olan binaların adres anahtarı yeniden hesaplanır; çakışan bina raporlanır', async () => {
  const ekle = (sokak, no) => olarak(db, U.buro, async () => (await q1(`insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no) values ($1,'Deneme Mah.',$2,$3) returning bina_id, adres_normalize`, [ID.ilce, sokak, no])));
  const a = await ekle('Kavak Yolu', '3'), b = await ekle('Kavak Yol', '5'), c = await ekle('Kavak Yolu', '5');
  assert.equal(a.adres_normalize, 'deneme kavak yolu no 3');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select sp_adres_anahtarlarini_yenile()`))), 'VT006');
  await olarak(db, U.yon, () => q(`insert into adres_kisaltma (kisaltma, acik_hali) values ('yolu','yol')`));
  assert.equal((await q1(`select adres_normalize from bina where bina_id=$1`, [a.bina_id])).adres_normalize, 'deneme kavak yol no 3', 'tetikleyici anahtarı yeniledi');
  const r = await olarak(db, U.yon, async () => (await q1(`select sp_adres_anahtarlarini_yenile() r`)).r);
  assert.equal(r.guncellenen, 0);
  assert.ok(r.cakisan.some(x => String(x.bina_id) === String(c.bina_id) && String(x.ayni_anahtarli_bina_id) === String(b.bina_id)), JSON.stringify(r));
  // kısaltma pasife alınınca anahtar eski hâline döner (silme yok)
  await olarak(db, U.yon, () => q(`update adres_kisaltma set aktif_mi=false where kisaltma='yolu'`));
  assert.equal((await q1(`select adres_normalize from bina where bina_id=$1`, [a.bina_id])).adres_normalize, 'deneme kavak yolu no 3');
});

test('NFR-14: ad/adres sütunları ve görünümleri Türkçe harmanlamayla sıralanır; görünümlerin seçenek ve yetkileri korunur', async () => {
  const c = await q(`select a.attrelid::regclass::text t, a.attname, co.collname from pg_attribute a join pg_collation co on co.oid = a.attcollation
                      where (a.attrelid::regclass::text, a.attname) in (('musteri','ad_unvan'),('bina','adres_ham'),('firma','unvan'),('v_bina_ozet','adres_ham'),('v_personel_liste','ad'))`);
  assert.equal(c.length, 5); assert.ok(c.every(x => x.collname === 'tr_siralama'), JSON.stringify(c));
  await q(`insert into musteri (ad_unvan, musteri_tipi) values ('Zzsıra Çınar','SAHIS'),('Zzsıra Cem','SAHIS'),('Zzsıra Dilek','SAHIS')`);
  const s = await olarak(db, U.buro, () => q(`select ad_unvan from musteri where ad_unvan like 'Zzsıra%' order by ad_unvan`));
  assert.deepEqual(s.map(x => x.ad_unvan), ['Zzsıra Cem', 'Zzsıra Çınar', 'Zzsıra Dilek']);
  const v = await q(`select relname, reloptions from pg_class where relkind='v' and relnamespace='public'::regnamespace`);
  assert.ok(v.length >= 7 && v.every(x => (x.reloptions || []).includes('security_invoker=true')), 'görünümler security_invoker kalır');
  assert.ok((await olarak(db, U.buro, () => q(`select * from v_bina_ozet limit 1`))).length >= 0);
});
