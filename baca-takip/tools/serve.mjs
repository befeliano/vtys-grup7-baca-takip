// Bağımlılıksız statik sunucu (yerel önizleme). Kullanım: npm start
import { createServer } from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import { join, extname, normalize, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const kok = join(dirname(fileURLToPath(import.meta.url)), '..', 'web');
const port = Number(process.env.PORT) || 5173;
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8', '.webmanifest': 'application/manifest+json',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.ico': 'image/x-icon', '.woff2': 'font/woff2', '.wasm': 'application/wasm',
  '.data': 'application/octet-stream', '.gz': 'application/gzip', '.sql': 'text/plain; charset=utf-8' };

createServer(async (req, res) => {
  try {
    let yol = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    if (yol.endsWith('/')) yol += 'index.html';
    const tam = normalize(join(kok, yol));
    if (!tam.startsWith(kok)) { res.writeHead(403).end(); return; }
    const s = await stat(tam).catch(() => null);
    const dosya = s?.isFile() ? tam : join(kok, 'index.html');          // SPA: bilinmeyen yol → index.html
    res.writeHead(200, { 'Content-Type': MIME[extname(dosya)] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
    res.end(await readFile(dosya));
  } catch (e) { res.writeHead(500).end(String(e)); }
}).listen(port, () => console.log(`http://localhost:${port}`));
