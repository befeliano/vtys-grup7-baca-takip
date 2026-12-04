// PGlite ile Supabase benzeri bir ortam kurar: auth şeması + roller + migrasyonlar.
// Kullanım: import { yeniVeritabani } from './db.mjs'
import { PGlite } from '@electric-sql/pglite';
import { pg_trgm } from '@electric-sql/pglite/contrib/pg_trgm';
import { unaccent } from '@electric-sql/pglite/contrib/unaccent';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..');
export const MIGRASYON_DIZINI = join(kok, 'supabase', 'migrations');
const SUPABASE_TAKLIT = readFileSync(join(kok, 'supabase', 'demo_taklit.sql'), 'utf8');

export async function yeniVeritabani({ migrasyon = true, veriDizini } = {}) {
  const secenekler = { extensions: { pg_trgm, unaccent } };
  const db = veriDizini ? new PGlite(veriDizini, secenekler) : new PGlite(secenekler);
  await db.waitReady;
  await db.exec(SUPABASE_TAKLIT);
  if (migrasyon) await migrasyonlariUygula(db);
  return db;
}

export async function migrasyonlariUygula(db) {
  const dosyalar = readdirSync(MIGRASYON_DIZINI).filter(f => f.endsWith('.sql')).sort();
  for (const d of dosyalar) {
    const sql = readFileSync(join(MIGRASYON_DIZINI, d), 'utf8');
    try { await db.exec(sql); }
    catch (e) { throw new Error(`Migrasyon hatası (${d}): ${e.message}`); }
  }
  return dosyalar;
}

// Belirli bir kullanıcı gibi (RLS altında) sorgu çalıştırır
export async function olarak(db, authId, fn) {
  await db.exec(`set role authenticated; select set_config('request.jwt.claim.sub', '${authId}', false);`);
  try { return await fn(); }
  finally { await db.exec(`reset role; select set_config('request.jwt.claim.sub', '', false);`); }
}

export async function anonOlarak(db, fn) {
  await db.exec(`set role anon; select set_config('request.jwt.claim.sub', '', false);`);
  try { return await fn(); } finally { await db.exec(`reset role;`); }
}
