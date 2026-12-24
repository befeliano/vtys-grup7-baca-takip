// docs/er/sema.json'dan E/R diyagramları üretir: docs/er/er.html + şekil başına PNG (2x).
// Kullanım: node tools/er/sema.mjs && node tools/er/ciz.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { tarayici } from '../cdp.mjs';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const sema = JSON.parse(readFileSync(join(kok, 'docs/er/sema.json'), 'utf8'));
const fontYol = pathToFileURL(join(kok, 'web/assets/fonts')).href;

// Grup renkleri (sunum paleti) — tablo hangi şekildeyse o rengi alır; tanım tabloları gri
const RENK = { A: ['#7B4F7D', '#F1E7F1'], B: ['#687A2B', '#EDF0DD'], C: ['#C2551F', '#FBE8DC'], D: ['#3B5A82', '#E4EBF4'], E: ['#1E5E5A', '#E2EEEB'], T: ['#6F757E', '#ECECEA'] };
const TANIM = new Set(['il', 'ilce', 'adres_kisaltma', 'standart', 'kontrol_maddesi', 'not_sablonu', 'sistem_parametresi', 'rapor_numara_sayaci']);

const SEKILLER = [
  { id: 'A', baslik: 'Adres, kişi ve kurum tabloları', kolonlar: [['il', 'ilce'], ['bina', 'adres_kisaltma'], ['musteri', 'firma'], ['personel', 'kullanici']],
    notlar: [['Adres tekilliği', 'bina: (ilce_id, adres_normalize) tekildir. adres_normalize, kısaltmaları açılmış sade adrestir; tetikleyici üretir.'],
             ['Benzerlik', 'pg_trgm GIN dizini ile benzer bina aranır (≥ 0,85 aynı, 0,60–0,85 uyarı).'],
             ['Kullanıcı onayı', 'Google ile ilk giriş BEKLIYOR açılır; AKTIF için personel ve rol zorunludur. onaylayan_id: onaylayan yönetici.']] },
  { id: 'B', baslik: 'Baca ve bileşen tabloları', kolonlar: [['@bina', '@firma', '@personel'], ['baca'], ['yakici_cihaz', 'baca_hatti'], ['hat_direnc_unsuru', '@firma']],
    notlar: [['Güç birimi', 'isil_guc_kcal_h hesaplanan sütundur: kW girilirse × 859,845.'],
             ['MYK', 'myk3 / myk4 personelinin belge seviyesi ve geçerliliği tetikleyiciyle denetlenir.'],
             ['Hat', 'toplam_uzunluk ≥ etkili_yukseklik (CHECK). Aynı hatta aynı direnç türü bir kez yazılır, adet tutulur.']] },
  { id: 'C', baslik: 'Kontrol tablosu ve ayrıntıları', kolonlar: [['@baca', '@musteri', '@firma', '@personel', '@kullanici'], ['kontrol', 'sizdirmazlik_testi'], ['cekis_hesabi', 'kontrol_madde_sonucu', 'kontrol_standart'], ['cekis_yuk_degeri', 'kontrol_maddesi', 'standart']],
    notlar: [['Süreç sırası', 'Yeni bacada proje → montaj → sızdırmazlık; onceki_kontrol_id revizyon zincirini kurar.'],
             ['Türetilen sonuç', 'genel_sonuc yük satırlarından, sızdırmazlık sonucu ölçümden hesaplanır; elle girilmez.'],
             ['Çevrimdışı / eşzamanlılık', 'istemci_kimligi tekrar gönderimde kopyayı, surum aynı anda düzenlemede ezilmeyi önler.']] },
  { id: 'D', baslik: 'Rapor, aktarım ve sistem tabloları', kolonlar: [['@kontrol', '@kullanici'], ['rapor', 'kontrol_notu'], ['ek_dosya', 'not_sablonu', 'rapor_numara_sayaci'], ['@kontrol', '@kullanici', '@bina'], ['aktarim_kaydi', 'aktarim_satiri'], ['islem_logu', 'sistem_parametresi', '@kullanici']],
    notlar: [['Değişmez rapor', 'Onayda tüm içerik veri_goruntusu (JSONB) olarak saklanır; onaylı rapor ve kontrolü tetikleyiciyle kilitlenir.'],
             ['Numara', 'rapor_numara_sayaci (tip, yıl) başına kesintisiz sıra: B-PE-2026 00001.'],
             ['Aktarım', 'Her Excel/CSV satırı ayrı alt işlemde (SAVEPOINT) işlenir; hatalı satır diğerlerini bozmaz.']] },
  { id: 'E', baslik: 'Bildirim, eşitleme ve hata kaydı tabloları', kolonlar: [['@kullanici', '@kontrol'], ['esitleme_kaydi', 'hata_kaydi'], ['eposta_kaydi'], ['@baca', '@personel']],
    notlar: [['Eşitleme', 'Çevrimdışı taslağın her gönderimi kaydedilir; istemci_kimligi tekil olduğu için tekrar gönderim kopya üretmez.'],
             ['E-posta', 'Aynı baca, alıcı ve vade için tek kayıt (UNIQUE NULLS NOT DISTINCT); gönderimi Edge Function yapar.'],
             ['Hata kaydı', 'Geri alınan işlem denemeleri ayrı çağrıyla yazılır; yalnız yönetici okur.']] },
];
const sekilOf = {}; SEKILLER.forEach(s => s.kolonlar.flat().forEach(t => { if (!t.startsWith('@')) sekilOf[t] = s.id; }));
const eksik = Object.keys(sema.tablolar).filter(t => !sekilOf[t]);
if (eksik.length) throw new Error('Şekle yerleşmeyen tablo: ' + eksik.join(', '));

const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;');
const renkOf = t => RENK[TANIM.has(t) ? 'T' : sekilOf[t]];
function kutu(t, sid, i) {
  if (t.startsWith('@')) {
    const ad = t.slice(1); const [r, s] = renkOf(ad);
    return `<div class="kutu taslak" data-t="${ad}" data-kopya="${i}" style="--r:${r};--s:${s}"><div class="bas">${ad}<small>Şekil ${sekilOf[ad]}</small></div></div>`;
  }
  const tb = sema.tablolar[t]; const [r, s] = renkOf(t);
  const sat = tb.kolonlar.map(k => `<div class="sat" data-k="${k.ad}"><span class="rozet">${k.pk ? '<b class="pk">PK</b>' : ''}${k.fk ? '<b class="fk">FK</b>' : ''}</span>
    <span class="ad ${k.pk ? 'kalin' : ''}">${esc(k.ad)}</span><span class="tip ${k.enum ? 'enum' : ''}">${esc(k.tip)}</span>
    <span class="bayrak">${k.tekil ? '<i class="u">U</i>' : ''}${k.bos && !k.pk ? '<i class="n">N</i>' : ''}${k.hesaplanan ? '<i class="g">G</i>' : ''}</span></div>`).join('');
  return `<div class="kutu" data-t="${t}" style="--r:${r};--s:${s}"><div class="bas">${t}</div>${sat}</div>`;
}
const sekilHtml = s => `<section class="sekil" id="sekil-${s.id}"><div class="izgara">${s.kolonlar.map(k => `<div class="kol">${k.map((t, i) => kutu(t, s.id, i)).join('')}</div>`).join('')}
  <div class="kol notlar">${s.notlar.map(([b, m]) => `<div class="not"><b>${b}</b><p>${m}</p></div>`).join('')}</div></div><svg class="cizgi"></svg>${aciklama}</section>`;
const aciklama = `<div class="lejant"><span><b class="pk">PK</b> birincil anahtar</span><span><b class="fk">FK</b> yabancı anahtar</span><span><i class="u">U</i> tekil</span><span><i class="n">N</i> boş olabilir</span>
  <span><i class="g">G</i> hesaplanan sütun</span><span><em>eğik tip</em> = sabit değer kümesi (ENUM)</span><span class="kesik">kesik kutu: başka şekilde ayrıntılı</span>
  <span>uçlar: ─┼ bir (zorunlu) · ─o┼ sıfır ya da bir · ─&lt; çok</span></div>`;

// ---- genel bakış: Graphviz (WASM) yerleşimi; kümeler = şekiller, çizgiler = ilişkiler ----
const { instance } = await import('@viz-js/viz');
const viz = await instance();
const KUME = { A: 'Adres, kişi, kurum', B: 'Baca ve bileşenler', C: 'Kontrol ve ayrıntılar', D: 'Rapor, aktarım, sistem', E: 'Bildirim, eşitleme, hata kaydı' };
let dot = `digraph G { rankdir=LR; bgcolor="transparent"; splines=spline; nodesep=0.28; ranksep=1.1; newrank=true;
  graph [fontname="Onest", fontsize=15, fontcolor="#5E6774", labeljust=l, penwidth=1.2, style="rounded,dashed", color="#D8CFC0"];
  node [shape=box, style="rounded,filled", fontname="Onest", fontsize=15, penwidth=1.6, margin="0.34,0.07", height=0.5];
  edge [penwidth=1.3, arrowsize=0.8, dir=both];\n`;
for (const [k, ad] of Object.entries(KUME)) {
  dot += `subgraph cluster_${k} { label="${ad}";\n`;
  for (const t of Object.keys(sema.tablolar).filter(x => sekilOf[x] === k)) {
    const [r, s] = renkOf(t);
    dot += `  "${t}" [label=<<b>${t}</b><br/><font point-size="11">${sema.tablolar[t].kolonlar.length} sütun</font>>, color="${r}", fillcolor="${s}", fontcolor="${r}"];\n`;
  }
  dot += '}\n';
}
for (const f of sema.iliskiler) {
  if (f.cocuk === f.ebeveyn) { dot += `"${f.cocuk}" -> "${f.cocuk}" [arrowhead="${f.tekil ? 'teetee' : 'crow'}", arrowtail="${f.zorunlu ? 'teetee' : 'teeodot'}", color="#9AA1AB", style=dashed];\n`; continue; }
  dot += `"${f.ebeveyn}" -> "${f.cocuk}" [arrowtail="${f.zorunlu ? 'teetee' : 'teeodot'}", arrowhead="${f.tekil ? 'teetee' : 'crow'}", color="${renkOf(f.cocuk)[0]}"${f.zorunlu ? '' : ', style=dashed'}];\n`;
}
dot += '}';
writeFileSync(join(kok, 'docs/er/genel.dot'), dot);
const genelSvg = viz.renderString(dot, { format: 'svg' }).replace(/^[\s\S]*?<svg/, '<svg');
const genelHtml = `<section class="sekil genel" id="sekil-G"><div class="gsvg">${genelSvg}</div>
  <div class="lejant"><span>${Object.keys(sema.tablolar).length} tablo · ${sema.iliskiler.length} ilişki · kesik çizgi: isteğe bağlı (boş olabilir) yabancı anahtar · uçlar: ─┼┼ bir · ─o┼ sıfır ya da bir · ─&lt; çok · ayrıntılar Şekil A–E'de</span></div></section>`;
const html = `<!doctype html><html lang="tr"><head><meta charset="utf-8"><style>
@font-face{font-family:Onest;src:url(${fontYol}/onest-latin-ext.woff2) format("woff2");unicode-range:U+0100-02BA,U+1E00-1E9F}
@font-face{font-family:Onest;src:url(${fontYol}/onest-latin.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+2000-206F}
body{margin:0;background:#fff;font:13px/1.25 Onest,sans-serif;color:#1B2430}
.sekil{position:relative;display:inline-block;padding:22px 26px 14px;background:#FAF7F2;margin:0 0 40px}
.izgara{display:flex;gap:74px;align-items:flex-start}.kol{display:flex;flex-direction:column;gap:30px}
.kutu{background:#fff;border:1.6px solid var(--r);border-radius:10px;min-width:250px;overflow:hidden;position:relative;z-index:2}
.kutu .bas{background:var(--s);color:var(--r);font-weight:700;font-size:15px;padding:7px 12px;text-align:center;border-bottom:1.4px solid var(--r)}
.kutu .bas small{display:block;font-weight:500;font-size:11px;opacity:.8}
.kutu.taslak{border-style:dashed;min-width:170px;background:var(--s)}.kutu.taslak .bas{border:0}
.sat{display:grid;grid-template-columns:52px 1fr auto 40px;align-items:center;gap:6px;padding:3px 10px;height:24px;box-sizing:border-box}
.sat:nth-child(odd){background:#fbfaf7}.ad{font-weight:500}.ad.kalin{font-weight:700}.tip{color:#5E6774;font-size:12px}.tip.enum{font-style:italic;color:#7B4F7D}
.rozet{display:flex;gap:2px}.rozet b,.lejant b.pk,.lejant b.fk{font-size:9.5px;font-weight:700;padding:1px 4px;border-radius:4px;border:1px solid}
.pk{background:#FBF1C9;color:#8A6A00;border-color:#E2CB6B!important}.fk{background:#E2F1E6;color:#2F6B45;border-color:#9DCBAA!important}
.bayrak{display:flex;gap:2px;justify-content:flex-end}.bayrak i,.lejant i{font-style:normal;font-size:9.5px;font-weight:700;border:1px solid #9AA1AB;border-radius:4px;padding:0 3px;color:#3c4654;background:#fff}
i.u{border-color:#6f8fc0;color:#3B5A82}i.g{border-color:#c79a62;color:#8a5a1a}
.notlar{width:250px}.not{background:#fff;border:1px solid #E6DFD3;border-radius:10px;padding:10px 13px}.not b{color:#C2551F;font-size:14px}.not p{margin:5px 0 0;color:#3c4654}
svg.cizgi{position:absolute;left:0;top:0;pointer-events:none;z-index:1;overflow:visible}
.lejant{display:flex;flex-wrap:wrap;gap:6px 18px;margin-top:20px;color:#5E6774;font-size:12px;align-items:center}.lejant .kesik{border:1.2px dashed #9AA1AB;border-radius:5px;padding:0 6px}
.gsvg svg{display:block;height:auto}.gsvg text{font-family:Onest}.genel .izgara{gap:46px}.genel .kol{gap:18px}.kutu.mini{min-width:200px}.kutu.mini .bas{border:0;font-size:14px;padding:9px 12px}
</style></head><body>${SEKILLER.map(sekilHtml).join('')}${genelHtml}
<script>
const ILISKI = ${JSON.stringify(sema.iliskiler)};
function ciz(sec, genel) {
  const svg = sec.querySelector('svg.cizgi'), o = sec.getBoundingClientRect();
  svg.setAttribute('width', o.width); svg.setAttribute('height', o.height);
  const R = el => { const r = el.getBoundingClientRect(); return { l: r.left - o.left, r: r.right - o.left, t: r.top - o.top, b: r.bottom - o.top, cx: (r.left + r.right) / 2 - o.left, cy: (r.top + r.bottom) / 2 - o.top }; };
  const kutular = [...sec.querySelectorAll('.kutu')];
  const bul = (t, yakin) => { const a = kutular.filter(k => k.dataset.t === t); if (!a.length) return null; if (!yakin) return a.find(k => !k.classList.contains('taslak')) || a[0];
    const gercek = a.find(k => !k.classList.contains('taslak')); if (gercek) return gercek;
    return a.sort((x, y) => Math.abs(R(x).cx - yakin.cx) + Math.abs(R(x).cy - yakin.cy) * .3 - Math.abs(R(y).cx - yakin.cx) - Math.abs(R(y).cy - yakin.cy) * .3)[0]; };
  let p = '', serit = {};
  const yol = (d, renk, kesik) => { p += '<path d="' + d + '" fill="none" stroke="' + renk + '" stroke-width="' + (genel ? 1.3 : 1.7) + '"' + (kesik ? ' stroke-dasharray="7 5"' : '') + '/>'; };
  // uç işareti: (x,y) noktasında, yön: +1 sağa (kutudan dışarı doğru) / -1 sola
  const uc = (x, y, yon, cok, opsiyonel, renk) => {
    const a = x + yon * 16, b = x + yon * 26;
    if (cok) { yol('M' + x + ',' + (y - 8) + ' L' + a + ',' + y + ' L' + x + ',' + (y + 8), renk); yol('M' + (x + yon * 20) + ',' + (y - 7) + ' v14', renk); }
    else { yol('M' + (x + yon * 10) + ',' + (y - 7) + ' v14', renk); yol('M' + (x + yon * 15) + ',' + (y - 7) + ' v14', renk); }
    if (opsiyonel) p += '<circle cx="' + b + '" cy="' + y + '" r="4.2" fill="#fff" stroke="' + renk + '" stroke-width="1.6"/>';
  };
  ILISKI.forEach((f, i) => {
    const ck = bul(f.cocuk); if (!ck || ck.classList.contains('taslak')) return;
    const satir = genel ? ck : (ck.querySelector('[data-k="' + f.kolon + '"]') || ck);
    const rs = R(satir), rc = R(ck);
    const ek = bul(f.ebeveyn, rc); if (!ek) return;
    const re = R(ek); const hedefSat = genel || ek.classList.contains('taslak') ? ek.querySelector('.bas') : (ek.querySelector('[data-k="' + f.hedef_kolon + '"]') || ek.querySelector('.bas'));
    const rh = R(hedefSat); const ys = genel ? rc.cy : rs.cy, ye = rh.cy;
    const renk = getComputedStyle(ck).getPropertyValue('--r').trim() || '#555', kesik = !f.zorunlu;
    if (ek === ck) {               // kendine bağlı (revizyon / onaylayan)
      const x = rc.r, ya = R(ck.querySelector('[data-k="' + f.hedef_kolon + '"]') || ck.querySelector('.bas')).cy;
      yol('M' + x + ',' + ys + ' H' + (x + 34) + ' V' + ya + ' H' + x, renk, kesik); uc(x, ys, 1, !f.tekil, false, renk); uc(x, ya, 1, false, !f.zorunlu, renk); return;
    }
    let xs, xe, ds, de, mx;
    const ayniKolon = !(rc.r < re.l || re.r < rc.l);
    if (ayniKolon) { xs = rc.r; xe = re.r; ds = 1; de = 1; const k = Math.round(Math.max(xs, xe)); serit[k] = (serit[k] || 0) + 1; mx = Math.max(xs, xe) + 22 + serit[k] * 9; }
    else if (rc.cx < re.cx) { xs = rc.r; xe = re.l; ds = 1; de = -1; const k = Math.round(xs); serit[k] = (serit[k] || 0) + 1; mx = xs + 30 + (serit[k] % 5) * 7; }
    else { xs = rc.l; xe = re.r; ds = -1; de = 1; const k = Math.round(xe); serit[k] = (serit[k] || 0) + 1; mx = xe + 30 + (serit[k] % 5) * 7; }
    yol('M' + xs + ',' + ys + ' H' + mx + ' V' + ye + ' H' + xe, renk, kesik);
    uc(xs, ys, ds, !f.tekil, false, renk);
    uc(xe, ye, de, false, !f.zorunlu, renk);
  });
  svg.innerHTML = p;
}
document.fonts.ready.then(() => { document.querySelectorAll('.sekil:not(.genel)').forEach(s => ciz(s, false)); document.body.dataset.hazir = '1'; });
</script></body></html>`;
const htmlYol = join(kok, 'docs/er/er.html');
writeFileSync(htmlYol, html);

const t = await tarayici({ genislik: 3800, yukseklik: 2600 });
try {
  await t.git(pathToFileURL(htmlYol).href);
  await t.bekleKosul(`document.body.dataset.hazir === '1'`, 20000);
  for (const id of [...SEKILLER.map(s => s.id), 'G']) {
    const r = await t.ev(`(()=>{const b=document.getElementById('sekil-${id}').getBoundingClientRect();return {x:b.left+scrollX,y:b.top+scrollY,w:b.width,h:b.height}})()`);
    await t.goruntu(join(kok, `docs/er/sekil_${id}.png`), { ...r, scale: 2 });
    console.log('ok', id, Math.round(r.w), 'x', Math.round(r.h));
  }
} finally { await t.kapat(); }
