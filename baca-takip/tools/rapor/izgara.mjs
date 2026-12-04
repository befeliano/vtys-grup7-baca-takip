// PDF sayfa PNG'lerinden temas sayfası (küçük resim ızgarası) üretir. Kullanım: node izgara.mjs <png-klasörü> <çıktı-öneki> <ilk> <son> [sütun]
import { readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { tarayici } from '../cdp.mjs';

const [klasor, onek, ilk, son, sutun = '8'] = process.argv.slice(2);
const dosyalar = readdirSync(klasor).filter(f => /^s\d{3}\.png$/.test(f)).filter(f => { const n = +f.slice(1, 4); return n >= +ilk && n <= +son; }).sort();
const html = `<!doctype html><meta charset="utf-8"><style>body{margin:0;background:#888;font:12px sans-serif}.g{display:grid;grid-template-columns:repeat(${sutun},1fr);gap:8px;padding:8px}
figure{margin:0;background:#fff}img{width:100%;display:block;border:1px solid #444}figcaption{background:#222;color:#fff;padding:2px 4px}</style>
<div class="g">${dosyalar.map(f => `<figure><figcaption>${+f.slice(1, 4)}</figcaption><img src="${pathToFileURL(join(klasor, f)).href}"></figure>`).join('')}</div>`;
const yol = join(klasor, `_izgara_${ilk}.html`); writeFileSync(yol, html);
const t = await tarayici({ genislik: 1800, yukseklik: 1000, port: 9343 });
try {
  await t.git(pathToFileURL(yol).href);
  await t.bekleKosul(`[...document.images].every(i => i.complete)`, 20000);
  const h = await t.ev('document.documentElement.scrollHeight');
  await t.goruntu(`${onek}_${ilk}-${son}.png`, { x: 0, y: 0, w: 1800, h, scale: 1 });
  console.log('ok', h);
} finally { await t.kapat(); }
