import { yeniVeritabani } from './db.mjs';
const db = await yeniVeritabani();
const r = await db.query(`select count(*)::int as n from information_schema.tables where table_schema='public' and table_type='BASE TABLE'`);
console.log('public tablo sayisi:', r.rows[0].n);
