import { yeniVeritabani } from '../db.mjs';
import { writeFileSync } from 'node:fs';
const db = await yeniVeritabani();
const q = async s => (await db.query(s)).rows;
const tetik = await q(`select c.relname tablo, t.tgname ad, p.proname fonk,
   case when t.tgtype & 2 = 2 then 'BEFORE' else 'AFTER' end zaman,
   concat_ws('/', case when t.tgtype & 4 = 4 then 'INSERT' end, case when t.tgtype & 16 = 16 then 'UPDATE' end, case when t.tgtype & 8 = 8 then 'DELETE' end) olay
  from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace join pg_proc p on p.oid=t.tgfoid
  where not t.tgisinternal and n.nspname in ('public','auth') order by p.proname, c.relname`);
const fonk = await q(`select p.proname ad, pg_get_function_identity_arguments(p.oid) arg, format_type(p.prorettype,null) don, p.prosecdef definer, l.lanname dil
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace join pg_language l on l.oid=p.prolang where n.nspname='public' and p.prorettype <> 'trigger'::regtype order by 1`);
const dizin = await q(`select tablename tablo, indexname ad, indexdef tanim from pg_indexes where schemaname='public' order by 1,2`);
writeFileSync('docs/rapor/katalog.json', JSON.stringify({ tetik, fonk, dizin }, null, 1));
console.log(tetik.length, fonk.length, dizin.length);
const gruplu = {}; tetik.forEach(t => (gruplu[t.fonk] ??= []).push(`${t.tablo}`));
for (const [f, tl] of Object.entries(gruplu)) console.log(f, '|', [...new Set(tl)].join(', '), '|', tetik.find(x=>x.fonk===f).zaman, tetik.find(x=>x.fonk===f).olay);
console.log(fonk.map(f => `${f.ad}(${f.arg}) -> ${f.don}${f.definer ? ' [DEF]' : ''}`).join('\n'));
