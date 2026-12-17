// web/ klasörünü çalıştırılabilir hale getirir: kütüphaneleri vendor/ altına kopyalar,
// demo için SQL dosyalarını web/demo-sql/ altına alır. (Cloudflare Pages doğrudan web/ klasörünü yayımlar.)
// Kullanım: npm run build
import { cpSync, mkdirSync, readdirSync, readFileSync, writeFileSync, existsSync, rmSync, statSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..');
const nm = join(kok, 'node_modules');
const web = join(kok, 'web');
const vendor = join(web, 'vendor');
mkdirSync(vendor, { recursive: true });

// --- supabase-js, SheetJS, QR ---
cpSync(join(nm, '@supabase/supabase-js/dist/umd/supabase.js'), join(vendor, 'supabase.js'));
cpSync(join(nm, 'xlsx/dist/xlsx.full.min.js'), join(vendor, 'xlsx.full.min.js'));
cpSync(join(nm, 'qrcode-generator/dist/qrcode.js'), join(vendor, 'qrcode.js'));

// --- PGlite (yalnız demo modu için; üretimde yüklenmez) ---
const pg = join(nm, '@electric-sql/pglite/dist');
const hedef = join(vendor, 'pglite');
rmSync(hedef, { recursive: true, force: true });
mkdirSync(join(hedef, 'contrib'), { recursive: true });
for (const f of readdirSync(pg)) {
  const yol = join(pg, f);
  if (statSync(yol).isFile() && /\.(js|wasm|data)$/.test(f) && !f.endsWith('.map') && !f.endsWith('.cjs')) cpSync(yol, join(hedef, f));
}
for (const e of ['pg_trgm', 'unaccent']) {
  cpSync(join(pg, 'contrib', e + '.js'), join(hedef, 'contrib', e + '.js'));
  cpSync(join(pg, e + '.tar.gz'), join(hedef, e + '.tar.gz'));
}

// --- demo SQL (migrasyonlar + tohum) ---
const demo = join(web, 'demo-sql');
rmSync(demo, { recursive: true, force: true });
mkdirSync(demo, { recursive: true });
const mig = readdirSync(join(kok, 'supabase/migrations')).filter(f => f.endsWith('.sql')).sort();
// Dosyalar .txt uzantısıyla yayımlanır: Hostinger gibi barındırma hizmetleri dışarıdan .sql erişimini 403 ile engeller.
const txt = f => f.replace(/\.sql$/, '.txt');
for (const f of mig) cpSync(join(kok, 'supabase/migrations', f), join(demo, txt(f)));
cpSync(join(kok, 'supabase/seed.sql'), join(demo, 'seed.txt'));
cpSync(join(kok, 'supabase/demo_taklit.sql'), join(demo, 'taklit.txt'));
writeFileSync(join(demo, 'index.json'), JSON.stringify({ taklit: 'taklit.txt', migrasyonlar: mig.map(txt), tohum: 'seed.txt', uretim: Date.now() }));

// --- canlı kurulum: tüm migrasyonlar tek dosyada, tek işlem (Supabase SQL Editor'e bir kez yapıştırılır) ---
{
  const parca = mig.map(f => `-- ===== ${f} =====\n` + readFileSync(join(kok, 'supabase/migrations', f), 'utf8'));
  writeFileSync(join(kok, 'supabase/kurulum_tek_dosya.sql'),
`-- Baca Takip: canlı Supabase kurulumu (${mig[0].slice(0,4)}…${mig.at(-1).slice(0,4)} + ilk firma). OTOMATİK ÜRETİLİR (npm run build); elle düzenlemeyin.
-- Supabase > SQL Editor > New query: bu dosyanın tamamını yapıştırıp Run. Hata olursa hiçbir değişiklik kalmaz (tek işlem).
-- seed.sql ve demo_taklit.sql canlıda ÇALIŞTIRILMAZ.
begin;

${parca.join('\n\n')}

-- ===== ilk firma (yönetici atamak için gerekli; varsa eklenmez) =====
insert into firma (unvan, firma_turu)
select 'Adil Muayene Kontrol ve Eğitim Hizmetleri', 'MUAYENE'
where not exists (select 1 from firma where firma_turu = 'MUAYENE');

commit;

-- Kontrol (beklenen: tablo 31, tetikleyici 57 + auth.users üzerinde 1, dizin 96, politika 63)
select
  (select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE') as tablo,
  (select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and not t.tgisinternal) as tetikleyici_public,
  (select count(*) from pg_indexes where schemaname='public') as dizin,
  (select count(*) from pg_policies where schemaname='public') as politika,
  (select count(*) from firma) as firma;
`);
}

// --- yazı tipi (Onest) sunum dosyasından bir kez çıkarılır ---
const fontCikti = join(web, 'assets/fonts');
const kaynakCss = process.env.ONEST_CSS;
if (!existsSync(join(fontCikti, 'onest-latin.woff2')) && kaynakCss && existsSync(kaynakCss)) {
  mkdirSync(fontCikti, { recursive: true });
  const css = readFileSync(kaynakCss, 'utf8');
  const parcalar = [...css.matchAll(/url\(data:font\/woff2;base64,([A-Za-z0-9+/=]+)\)/g)];
  const adlar = ['onest-latin-ext.woff2', 'onest-latin.woff2'];   // kaynakta önce latin-ext gelir
  parcalar.slice(0, 2).forEach((m, i) => writeFileSync(join(fontCikti, adlar[i]), Buffer.from(m[1], 'base64')));
  console.log('Yazı tipi çıkarıldı:', parcalar.length, 'parça');
}
console.log('web/ hazır. Önizleme: npm start  →  http://localhost:5173');
