// 0015: veri tabanı nesneleri ekranı (fn_vt_nesneleri) ve COMMENT ON açıklamaları.
// Çalıştırma: npm test
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { yeniVeritabani, olarak, anonOlarak, MIGRASYON_DIZINI } from '../../tools/db.mjs';

let db;
const U = {};
const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const q1 = async (sql, p = []) => (await q(sql, p))[0];
async function kod(fn) { try { await fn(); return 'YOK'; } catch (e) { return e.code || e.message; } }

before(async () => {
  db = await yeniVeritabani();
  const firma = (await q1(`insert into firma (unvan, firma_turu) values ('Adil Muayene','MUAYENE') returning firma_id`)).firma_id;
  for (const [k, e] of [['yon', 'yon@vt.test'], ['muh', 'muh@vt.test'], ['buro', 'buro@vt.test'], ['bekleyen', 'bek@vt.test']]) {
    U[k] = (await q1(`insert into auth.users (email) values ($1) returning id`, [e])).id;
  }
  await q(`select sp_ilk_yonetici_ata('yon@vt.test','Selim','Aydın',$1)`, [firma]);
  const kid = async u => (await q1(`select kullanici_id from kullanici where auth_kullanici_id=$1`, [u])).kullanici_id;
  const per = async ad => (await q1(`insert into personel (firma_id, ad, soyad) values ($1,$2,'Test') returning personel_id`, [firma, ad])).personel_id;
  const pm = await per('Mehmet'), pb = await per('Can');
  await olarak(db, U.yon, async () => {
    await q(`select sp_kullanici_onayla($1,$2,'MUAYENE_MUHENDISI')`, [await kid(U.muh), pm]);
    await q(`select sp_kullanici_onayla($1,$2,'BURO')`, [await kid(U.buro), pb]);
  });
});

test('fn_vt_nesneleri: yönetici ve mühendis görür; büro, onay bekleyen ve anonim göremez', async () => {
  const v = await olarak(db, U.yon, async () => (await q1(`select fn_vt_nesneleri() as v`)).v);
  assert.ok(v.yordamlar.length > 0 && v.tetikleyiciler.length > 0 && v.tetikleyici_fonksiyonlari.length > 0);
  const m = await olarak(db, U.muh, async () => (await q1(`select fn_vt_nesneleri() as v`)).v);
  assert.equal(m.ozet.tetikleyici, v.ozet.tetikleyici);
  assert.equal(await kod(() => olarak(db, U.buro, () => q(`select fn_vt_nesneleri()`))), 'VT006');
  assert.equal(await kod(() => olarak(db, U.bekleyen, () => q(`select fn_vt_nesneleri()`))), 'VT014');
  assert.equal(await kod(() => anonOlarak(db, () => q(`select fn_vt_nesneleri()`))), '42501');
  assert.equal(await kod(() => anonOlarak(db, () => q(`select fn_vt_nesne_kullanim(30)`))), '42501');
  assert.equal(await kod(() => olarak(db, U.muh, () => q(`select fn_vt_nesne_kullanim(30)`))), 'VT006');
});

test('fn_vt_nesneleri: sayılar katalogla ve 00_bilgiler.md taban sayılarıyla tutarlı', async () => {
  const v = await olarak(db, U.yon, async () => (await q1(`select fn_vt_nesneleri() as v`)).v);
  const o = v.ozet;
  const k = await q1(`select
      (select count(*)::int from information_schema.tables where table_schema='public' and table_type='BASE TABLE') tablo,
      (select count(*)::int from information_schema.views where table_schema='public') gorunum,
      (select count(*)::int from pg_trigger t join pg_class c on c.oid=t.tgrelid where c.relnamespace='public'::regnamespace and not t.tgisinternal) tetikleyici,
      (select count(*)::int from pg_policies where schemaname='public') politika,
      (select count(*)::int from pg_indexes where schemaname='public') dizin`);
  for (const a of ['tablo', 'gorunum', 'tetikleyici', 'politika', 'dizin']) assert.equal(o[a], k[a], a);
  // 00_bilgiler.md (0001–0012): 31 tablo, 7 görünüm, 57 tetikleyici (+1 auth.users), 24 tetikleyici fonksiyonu,
  // 48 fonksiyon/yordam (17 sp_), 63 politika, 96 dizin. Sonraki migrasyonlar yalnız ekleyebilir; 0015 iki fonksiyon ekler.
  assert.ok(o.tablo >= 31 && o.gorunum >= 7 && o.tetikleyici >= 57 && o.politika >= 63 && o.dizin >= 96, JSON.stringify(o));
  assert.equal(o.tetikleyici_diger_sema, 1, 'auth.users üzerindeki tg_auth_yeni_kullanici');
  assert.ok(o.tetikleyici_fonksiyonu >= 24 && o.yordam >= 17 && o.fonksiyon >= 50, JSON.stringify(o));
  assert.equal(o.fonksiyon, v.yordamlar.length);
  assert.equal(o.tetikleyici + o.tetikleyici_diger_sema, v.tetikleyiciler.length);
  assert.equal(o.yordam, v.yordamlar.filter(y => y.tur === 'yordam').length);
});

test('Açıklamalar ve kod: her yordam, fonksiyon ve tetikleyicide "Kullanıldığı yer" var; kod okunur', async () => {
  const v = await olarak(db, U.yon, async () => (await q1(`select fn_vt_nesneleri() as v`)).v);
  // 0001–0012 ve 0015'te tanımlanan nesneler (sonraki migrasyonlar kendi açıklamasını yazar ya da 0015'teki sözlükten alır)
  const sql = readdirSync(MIGRASYON_DIZINI).filter(f => /^(00(0\d|1[0-2])|0015)_.*\.sql$/.test(f)).map(f => readFileSync(join(MIGRASYON_DIZINI, f), 'utf8')).join('\n');
  const bilinen = new Set([...sql.matchAll(/create (?:or replace )?function (\w+)\(/gi), ...sql.matchAll(/create trigger (\w+)/gi)].map(m => m[1]));
  bilinen.add('tg_99_log').add('tg_05_guncelleme');   // format() ile döngüde oluşturulanlar
  const eksik = [...v.yordamlar, ...v.tetikleyici_fonksiyonlari, ...v.tetikleyiciler]
    .filter(x => bilinen.has(x.ad) && !/Kullanıldığı yer:/.test(x.aciklama || '')).map(x => x.ad);
  assert.ok(bilinen.size > 70);
  assert.deepEqual(eksik, [], 'açıklaması eksik: ' + eksik.join(', '));
  const onay = v.yordamlar.find(y => y.ad === 'sp_raporu_onayla');
  assert.equal(onay.tur, 'yordam'); assert.equal(onay.guvenlik, 'definer'); assert.equal(onay.istemci, true); assert.equal(onay.anonim, false);
  assert.match(onay.kod, /ikinci göz/);
  assert.equal(v.yordamlar.find(y => y.ad === 'fn_rapor_dogrula').anonim, true);
  const log = v.tetikleyiciler.find(t => t.ad === 'tg_99_log' && t.tablo === 'rapor');
  assert.equal(log.zaman, 'AFTER'); assert.deepEqual(log.olaylar, ['INSERT', 'UPDATE', 'DELETE']); assert.equal(log.fonksiyon, 'tg_islem_logu');
  assert.match(log.aciklama, /rapor tablosundaki/);
  assert.match(log.kod, /CREATE TRIGGER tg_99_log AFTER INSERT OR DELETE OR UPDATE ON (public\.)?rapor/i);
  const kilit = v.tetikleyiciler.find(t => t.ad === 'tg_01_kilit' && t.tablo === 'rapor');
  assert.equal(kilit.zaman, 'BEFORE');
});

test('fn_vt_nesne_kullanim: tetikleyicinin işlem günlüğüne yazdığı satırlar sayılır', async () => {
  await olarak(db, U.yon, () => q(`update sistem_parametresi set deger = deger where parametre_adi = 'periyodik_ay'`));
  await olarak(db, U.buro, () => q(`insert into musteri (musteri_tipi, ad_unvan) values ('SAHIS','Günlük Deneme')`));
  const k = await olarak(db, U.yon, async () => (await q1(`select fn_vt_nesne_kullanim(30) as k`)).k);
  const m = k.tablolar.find(t => t.tablo === 'musteri');
  assert.ok(m && m.ekleme >= 1, JSON.stringify(k));
  assert.equal(k.toplam, k.tablolar.reduce((a, t) => a + t.toplam, 0));
});
