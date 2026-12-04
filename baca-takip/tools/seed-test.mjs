import { yeniVeritabani } from './db.mjs';
import { readFileSync } from 'node:fs';
const db = await yeniVeritabani();
await db.exec(readFileSync(new URL('../supabase/seed.sql', import.meta.url), 'utf8'));
const say = async t => (await db.query(`select count(*)::int n from ${t}`)).rows[0].n;
for (const t of ['kullanici','bina','baca','kontrol','rapor','eposta_kaydi','islem_logu']) console.log(t, await say(t));
console.log((await db.query(`select rapor_no, durum, rapor_tipi from rapor order by rapor_id`)).rows);
console.log((await db.query(`select * from fn_yaklasan_periyodik(30)`)).rows.map(r => [r.adres, r.vade, r.kalan_gun]));
