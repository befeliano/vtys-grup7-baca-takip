// Migrasyonları PGlite'a kurar ve şemayı (tablo, sütun, tip, PK, FK, tekil, boş olabilir, hesaplanan) JSON'a döker.
// Kullanım: node tools/er/sema.mjs  →  docs/er/sema.json
import { yeniVeritabani } from '../db.mjs';
import { writeFileSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const db = await yeniVeritabani();
const q = async (s) => (await db.query(s)).rows;

const kolonlar = await q(`
  select c.relname tablo, a.attnum sira, a.attname ad, format_type(a.atttypid, a.atttypmod) tip,
         not a.attnotnull bos, a.attgenerated <> '' hesaplanan, a.attidentity <> '' kimlik, t.typtype = 'e' enum
    from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace n on n.oid = c.relnamespace
    join pg_type t on t.oid = a.atttypid
   where n.nspname = 'public' and c.relkind = 'r' and a.attnum > 0 and not a.attisdropped
   order by c.relname, a.attnum`);
const kisitlar = await q(`
  select c.conname ad, c.contype tur, r.relname tablo,
         (select array_agg(a.attname order by k.o) from unnest(c.conkey) with ordinality k(n, o) join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.n) kolonlar,
         f.relname hedef,
         (select array_agg(a.attname order by k.o) from unnest(c.confkey) with ordinality k(n, o) join pg_attribute a on a.attrelid = c.confrelid and a.attnum = k.n) hedef_kolonlar,
         c.confdeltype silme
    from pg_constraint c join pg_class r on r.oid = c.conrelid join pg_namespace n on n.oid = r.relnamespace
    left join pg_class f on f.oid = c.confrelid
   where n.nspname = 'public' and c.contype in ('p', 'u', 'f')
   order by r.relname, c.conname`);
const kisaTip = t => t.replace('character varying', 'varchar').replace('timestamp with time zone', 'timestamptz')
  .replace(/^character\((\d+)\)/, 'char($1)').replace('double precision', 'float8');

const tablolar = {};
for (const k of kolonlar) {
  (tablolar[k.tablo] ??= { ad: k.tablo, kolonlar: [] }).kolonlar.push({ ad: k.ad, tip: kisaTip(k.tip), bos: k.bos, hesaplanan: k.hesaplanan, kimlik: k.kimlik, enum: k.enum, pk: false, fk: false, tekil: false });
}
const iliskiler = [], bilesikTekil = [];
for (const c of kisitlar) {
  const t = tablolar[c.tablo];
  const kol = ad => t.kolonlar.find(x => x.ad === ad);
  if (c.tur === 'p') c.kolonlar.forEach(a => { kol(a).pk = true; });
  if (c.tur === 'u') { if (c.kolonlar.length === 1) kol(c.kolonlar[0]).tekil = true; else bilesikTekil.push({ tablo: c.tablo, kolonlar: c.kolonlar, ad: c.ad }); }
  if (c.tur === 'f') {
    c.kolonlar.forEach(a => { kol(a).fk = true; });
    const k = kol(c.kolonlar[0]);
    iliskiler.push({ ad: c.ad, cocuk: c.tablo, kolon: c.kolonlar[0], ebeveyn: c.hedef, hedef_kolon: c.hedef_kolonlar[0],
      zorunlu: !k.bos, tekil: k.tekil || (k.pk && t.kolonlar.filter(x => x.pk).length === 1), silme: { r: 'RESTRICT', a: 'NO ACTION', n: 'SET NULL', c: 'CASCADE' }[c.silme] });
  }
}
// tekillik, tüm kısıtlar işlendikten sonra hesaplanır (kısıt ad sırası FK'yı UNIQUE'ten önce getirebilir)
for (const f of iliskiler) {
  const t = tablolar[f.cocuk], k = t.kolonlar.find(x => x.ad === f.kolon);
  f.tekil = k.tekil || (k.pk && t.kolonlar.filter(x => x.pk).length === 1);
}
mkdirSync(join(kok, 'docs', 'er'), { recursive: true });
writeFileSync(join(kok, 'docs', 'er', 'sema.json'), JSON.stringify({ uretim: new Date().toISOString(), tablolar, iliskiler, bilesikTekil }, null, 1));
console.log(`${Object.keys(tablolar).length} tablo, ${kolonlar.length} sütun, ${iliskiler.length} ilişki → docs/er/sema.json`);
