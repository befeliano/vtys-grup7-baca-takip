// DEMO modu: gerçek PostgreSQL motoru (PGlite) tarayıcıda çalışır; migrasyonlar ve RLS aynen uygulanır.
// supabase-js'in kullandığımız küçük bir alt kümesini (from/select/insert/update/rpc/auth) taklit eder.
import { PGlite, types } from '../../vendor/pglite/index.js';
import { pg_trgm } from '../../vendor/pglite/contrib/pg_trgm.js';
import { unaccent } from '../../vendor/pglite/contrib/unaccent.js';

const SQL_DIZIN = './demo-sql/';
const KIMLIK = /^[a-z_][a-z0-9_]*$/;
const tirnak = k => { if (!KIMLIK.test(k)) throw new Error('Geçersiz alan adı: ' + k); return '"' + k + '"'; };

function hataDonustur(e) {
  return { message: e.message || String(e), code: e.code || undefined, details: e.detail || null, hint: e.hint || null };
}

class Sorgu {
  constructor(ist, tablo) {
    Object.assign(this, { ist, tablo, islem: 'select', kolon: '*', f: [], sira: [], lim: null, ofs: null, tekil: null, veri: null, say: null, head: false, don: false, cakisma: null });
  }
  select(k = '*', opt = {}) { this.kolon = k; if (this.islem !== 'select') this.don = true; if (opt.count) this.say = opt.count; this.head = !!opt.head; return this; }
  insert(v) { this.islem = 'insert'; this.veri = v; return this; }
  update(v) { this.islem = 'update'; this.veri = v; return this; }
  upsert(v, opt = {}) { this.islem = 'upsert'; this.veri = v; this.cakisma = opt.onConflict; return this; }
  delete() { this.islem = 'delete'; return this; }
  _f(kol, op, v) { this.f.push({ kol, op, v }); return this; }
  eq(k, v) { return this._f(k, '=', v); } neq(k, v) { return this._f(k, '<>', v); }
  gt(k, v) { return this._f(k, '>', v); } gte(k, v) { return this._f(k, '>=', v); }
  lt(k, v) { return this._f(k, '<', v); } lte(k, v) { return this._f(k, '<=', v); }
  like(k, v) { return this._f(k, 'like', v); } ilike(k, v) { return this._f(k, 'ilike', v); }
  is(k, v) { return this._f(k, 'is', v); } in(k, v) { return this._f(k, 'in', v); }
  or(ifade) { this.f.push({ or: ifade }); return this; }
  order(k, { ascending = true, nullsFirst } = {}) { this.sira.push(tirnak(k) + (ascending ? ' asc' : ' desc') + (nullsFirst === undefined ? '' : nullsFirst ? ' nulls first' : ' nulls last')); return this; }
  limit(n) { this.lim = n; return this; }
  range(a, b) { this.ofs = a; this.lim = b - a + 1; return this; }
  single() { this.tekil = 'tek'; return this; }
  maybeSingle() { this.tekil = 'belki'; return this; }
  then(ok, hata) { return this._calistir().then(ok, hata); }

  _kosul(p) {
    const parcalar = [];
    const tek = ({ kol, op, v }) => {
      const c = tirnak(kol);
      if (op === 'is') return v === null ? `${c} is null` : `${c} is ${v ? 'true' : 'false'}`;
      if (op === 'in') { p.push(v); return `${c} = any($${p.length})`; }
      p.push(v); return `${c} ${op} $${p.length}`;
    };
    for (const f of this.f) {
      if (f.or) {
        const alt = f.or.split(/,(?![^()]*\))/).map(s => {
          const m = s.match(/^([a-z_0-9]+)\.(eq|neq|gt|gte|lt|lte|like|ilike|is)\.(.*)$/);
          if (!m) throw new Error('or() ifadesi anlaşılamadı: ' + s);
          const OP = { eq: '=', neq: '<>', gt: '>', gte: '>=', lt: '<', lte: '<=', like: 'like', ilike: 'ilike', is: 'is' }[m[2]];
          let v = m[3]; if (OP === 'is') v = v === 'null' ? null : v === 'true';
          return tek({ kol: m[1], op: OP, v });
        });
        parcalar.push('(' + alt.join(' or ') + ')');
      } else parcalar.push(tek(f));
    }
    return parcalar.length ? ' where ' + parcalar.join(' and ') : '';
  }

  async _calistir() {
    const p = []; let sql; const ist = this.ist;
    try {
      const kolonlar = this.kolon === '*' ? '*' : this.kolon.split(',').map(s => tirnak(s.trim())).join(', ');
      if (this.islem === 'select') {
        let sayi = null;
        if (this.say) { const pc = []; const r = await ist._sql(`select count(*)::int as n from ${tirnak(this.tablo)}${this._kosul(pc)}`, pc); sayi = r.rows[0].n; }
        if (this.head) return { data: null, error: null, count: sayi };
        sql = `select ${kolonlar} from ${tirnak(this.tablo)}${this._kosul(p)}`;
        if (this.sira.length) sql += ' order by ' + this.sira.join(', ');
        if (this.lim != null) sql += ` limit ${Number(this.lim)}`;
        if (this.ofs != null) sql += ` offset ${Number(this.ofs)}`;
        return this._sonuc(await ist._sql(sql, p), sayi);
      }
      if (this.islem === 'insert' || this.islem === 'upsert') {
        const satirlar = Array.isArray(this.veri) ? this.veri : [this.veri];
        if (!satirlar.length) return { data: [], error: null };
        const kols = [...new Set(satirlar.flatMap(s => Object.keys(s)))];
        const degerler = satirlar.map(s => '(' + kols.map(k => { p.push(s[k] === undefined ? null : s[k]); return '$' + p.length; }).join(', ') + ')').join(', ');
        sql = `insert into ${tirnak(this.tablo)} (${kols.map(tirnak).join(', ')}) values ${degerler}`;
        if (this.islem === 'upsert') {
          const hedef = (this.cakisma || '').split(',').map(s => tirnak(s.trim())).join(', ');
          sql += ` on conflict (${hedef}) do update set ` + kols.filter(k => !(this.cakisma || '').split(',').map(s => s.trim()).includes(k)).map(k => `${tirnak(k)} = excluded.${tirnak(k)}`).join(', ');
        }
        if (this.don) sql += ` returning ${kolonlar}`;
        return this._sonuc(await ist._sql(sql, p), null);
      }
      if (this.islem === 'update') {
        const kols = Object.keys(this.veri);
        sql = `update ${tirnak(this.tablo)} set ` + kols.map(k => { p.push(this.veri[k] === undefined ? null : this.veri[k]); return `${tirnak(k)} = $${p.length}`; }).join(', ') + this._kosul(p);
        if (this.don) sql += ` returning ${kolonlar}`;
        return this._sonuc(await ist._sql(sql, p), null);
      }
      if (this.islem === 'delete') {
        sql = `delete from ${tirnak(this.tablo)}${this._kosul(p)}${this.don ? ' returning ' + kolonlar : ''}`;
        return this._sonuc(await ist._sql(sql, p), null);
      }
    } catch (e) { return { data: null, error: hataDonustur(e), count: null }; }
  }

  _sonuc(r, sayi) {
    let veri = this.don || this.islem === 'select' ? r.rows : null;
    if (this.tekil && veri) {
      if (veri.length === 1) veri = veri[0];
      else if (veri.length === 0 && this.tekil === 'belki') veri = null;
      else return { data: null, count: sayi, error: { message: 'JSON object requested, multiple (or no) rows returned', code: 'PGRST116' } };
    }
    return { data: veri, error: null, count: sayi };
  }
}

// Sunucu dosya yerine hata sayfası (403/404 HTML) gönderirse SQL diye çalıştırılmaz, anlaşılır hata verilir.
async function sqlIndir(ad) {
  const r = await fetch(SQL_DIZIN + ad, { cache: 'no-cache' });
  const metin = r.ok ? await r.text() : '';
  if (!r.ok || /^\s*</.test(metin)) {
    throw new Error(`Demo veritabanı dosyası indirilemedi (${ad}, HTTP ${r.status}). Sunucu demo-sql klasörüne erişimi engelliyor olabilir.`);
  }
  return metin;
}

export async function demoIstemciOlustur(ilerleme = () => {}) {
  const parseTarih = v => v;
  const parseZaman = v => { let s = String(v).replace(' ', 'T'); if (/[+-]\d\d$/.test(s)) s += ':00'; return s; };
  const idx = JSON.parse(await sqlIndir('index.json'));
  if (localStorage.getItem('demo-uretim') !== String(idx.uretim)) {   // SQL değişmiş: eski demo verisi atılır
    ilerleme('Demo veritabanı yenileniyor…', 0.05);
    await new Promise(res => { const r = indexedDB.deleteDatabase('/pglite/baca-takip-demo'); r.onsuccess = r.onerror = r.onblocked = () => res(); });
  }
  ilerleme('PostgreSQL motoru yükleniyor…', 0.1);
  const db = new PGlite('idb://baca-takip-demo', {
    extensions: { pg_trgm, unaccent },
    parsers: { [types.DATE]: parseTarih, [types.TIMESTAMPTZ]: parseZaman, [types.TIMESTAMP]: parseZaman,
               [types.NUMERIC]: v => parseFloat(v), [types.INT8]: v => Number(v) },
  });
  await db.waitReady;

  const var_ = (await db.query(`select to_regclass('public.kullanici') as t`)).rows[0].t;
  if (!var_) {
    const tum = [idx.taklit || 'taklit.txt', ...idx.migrasyonlar, idx.tohum];
    for (let i = 0; i < tum.length; i++) {
      ilerleme(`Veritabanı kuruluyor (${i + 1}/${tum.length})…`, 0.15 + 0.8 * (i / tum.length));
      const sql = await sqlIndir(tum[i]);
      try { await db.exec(sql); } catch (e) { throw new Error(`${tum[i]}: ${e.message}`); }
    }
    localStorage.setItem('demo-uretim', String(idx.uretim));
  }

  // --- tek bağlantıda rol/oturum değişimi güvenli olsun diye sıraya alınır ---
  let oturum = null;
  try { oturum = JSON.parse(localStorage.getItem('demo-oturum') || 'null'); } catch { /* yok say */ }
  let kuyruk = Promise.resolve();
  const sirala = fn => { const s = kuyruk.then(fn, fn); kuyruk = s.catch(() => {}); return s; };
  const dinleyiciler = new Set();
  const bildir = olay => dinleyiciler.forEach(cb => { try { cb(olay, oturumNesnesi()); } catch (e) { console.error(e); } });
  const oturumNesnesi = () => oturum ? { user: { id: oturum.id, email: oturum.email } } : null;
  const prorets = new Map();
  let uygulanan = null;
  // ?demo=selim.aydin  → belirtilen demo kullanıcısıyla otomatik giriş (sunum ve otomatik testler için)
  const otoGiris = new URLSearchParams(location.search).get('demo');
  if (otoGiris) {
    const u = (await db.query(`select id, email from auth.users where email like $1 || '%' order by email limit 1`, [otoGiris])).rows[0];
    if (u) { oturum = { id: u.id, email: u.email }; localStorage.setItem('demo-oturum', JSON.stringify(oturum)); }
  }

  const ist = {
    mod: 'demo',
    _db: db,
    // Rol/oturum yalnızca değiştiğinde ayarlanır (her sorguda set/reset yapmak yavaştı)
    _sql(sql, p = []) {
      return sirala(async () => {
        const anahtar = oturum ? oturum.id : 'anon';
        if (uygulanan !== anahtar) {
          await db.exec(`set role ${oturum ? 'authenticated' : 'anon'}; select set_config('request.jwt.claim.sub', '${oturum ? oturum.id : ''}', false);`);
          uygulanan = anahtar;
        }
        return db.query(sql, p);
      });
    },
    // yetkisiz (sahip) sorgu: rol sıfırlanır
    _ham(fn) { return sirala(async () => { await db.exec('reset role'); uygulanan = null; return fn(); }); },
    from(tablo) { return new Sorgu(ist, tablo); },
    async rpc(ad, args = {}) {
      try {
        if (!KIMLIK.test(ad)) throw new Error('Geçersiz yordam adı');
        if (!prorets.has(ad)) {
          const m = await ist._ham(() => db.query(`select proretset, prorettype::regtype::text as rt from pg_proc where proname = $1 limit 1`, [ad]));
          prorets.set(ad, m.rows[0] || { proretset: false, rt: 'unknown' });
        }
        const bilgi = prorets.get(ad);
        const anahtarlar = Object.keys(args);
        const p = anahtarlar.map(k => args[k] === undefined ? null : args[k]);
        const sql = `select * from ${tirnak(ad)}(${anahtarlar.map((k, i) => `${tirnak(k)} => $${i + 1}`).join(', ')})`;
        const r = await ist._sql(sql, p);
        if (bilgi.proretset || bilgi.rt === 'record') return { data: r.rows, error: null };
        if (bilgi.rt === 'void') return { data: null, error: null };
        const satir = r.rows[0]; return { data: satir ? Object.values(satir)[0] : null, error: null };
      } catch (e) { return { data: null, error: hataDonustur(e) }; }
    },
    auth: {
      async getSession() { return { data: { session: oturumNesnesi() }, error: null }; },
      onAuthStateChange(cb) { dinleyiciler.add(cb); setTimeout(() => cb('INITIAL_SESSION', oturumNesnesi()), 0); return { data: { subscription: { unsubscribe: () => dinleyiciler.delete(cb) } } }; },
      async signOut() { oturum = null; localStorage.removeItem('demo-oturum'); bildir('SIGNED_OUT'); return { error: null }; },
      async signInWithOAuth() { return { error: { message: 'Demo modunda Google girişi yoktur; aşağıdan bir kullanıcı seçin.' } }; },
    },
    async demoKullanicilari() {
      const r = await ist._ham(() => db.query(`select u.id, u.email, k.durum, k.rol, p.ad, p.soyad, p.unvan
                                  from auth.users u left join kullanici k on k.auth_kullanici_id = u.id
                                  left join personel p on p.personel_id = k.personel_id order by u.email`));
      return r.rows;
    },
    async demoGiris(id) {
      const u = (await ist._ham(() => db.query(`select id, email from auth.users where id = $1`, [id]))).rows[0];
      if (!u) throw new Error('Kullanıcı bulunamadı');
      oturum = { id: u.id, email: u.email }; localStorage.setItem('demo-oturum', JSON.stringify(oturum)); bildir('SIGNED_IN');
    },
    async demoSifirla() {
      localStorage.removeItem('demo-uretim'); localStorage.removeItem('demo-oturum');
      await db.close().catch(() => {});
      await new Promise(res => { const r = indexedDB.deleteDatabase('/pglite/baca-takip-demo'); r.onsuccess = r.onerror = r.onblocked = () => res(); });
      location.reload();
    },
    storage: { from: () => ({
      async upload() { return { data: null, error: { message: 'Demo modunda dosya yüklenmez (Supabase Storage gerekir).' } }; },
      async createSignedUrl() { return { data: null, error: { message: 'Demo modunda dosya yoktur.' } }; },
    }) },
  };
  return ist;
}
