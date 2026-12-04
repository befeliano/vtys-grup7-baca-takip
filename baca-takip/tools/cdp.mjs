// Edge (headless) + DevTools protokolü: sayfa açma, betik çalıştırma, bölge ekran görüntüsü.
import { spawn } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const bekle = ms => new Promise(r => setTimeout(r, ms));

export async function tarayici({ genislik = 1440, yukseklik = 1000, port = 9340 } = {}) {
  const proc = spawn(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', `--remote-debugging-port=${port}`,
    `--user-data-dir=${join(tmpdir(), 'baca-cdp-' + port)}`, `--window-size=${genislik},${yukseklik}`, '--allow-file-access-from-files', 'about:blank'], { stdio: 'ignore' });
  let v; for (let i = 0; i < 60; i++) { try { v = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json(); break; } catch { await bekle(250); } }
  if (!v) { proc.kill(); throw new Error('Edge başlatılamadı'); }
  const hedef = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' })).json();
  const ws = new WebSocket(hedef.webSocketDebuggerUrl); await new Promise(r => ws.addEventListener('open', r));
  let n = 0; const bek = new Map();
  ws.addEventListener('message', e => { const m = JSON.parse(e.data); if (m.id && bek.has(m.id)) { bek.get(m.id)(m); bek.delete(m.id); } });
  const cmd = (method, params = {}) => new Promise(r => { const id = ++n; bek.set(id, r); ws.send(JSON.stringify({ id, method, params })); });
  const ev = async js => (await cmd('Runtime.evaluate', { expression: js, awaitPromise: true, returnByValue: true })).result?.result?.value;
  await cmd('Page.enable'); await cmd('Runtime.enable');
  await cmd('Emulation.setDeviceMetricsOverride', { width: genislik, height: yukseklik, deviceScaleFactor: 1, mobile: false });
  return {
    cmd, ev,
    async git(url) { await cmd('Page.navigate', { url }); await bekle(400); },
    async bekleKosul(js, ms = 30000) { for (let i = 0; i < ms / 200; i++) { if (await ev(js)) return true; await bekle(200); } throw new Error('Koşul sağlanmadı: ' + js); },
    async goruntu(dosya, { x, y, w, h, scale = 1 }) {
      const s = await cmd('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true, clip: { x, y, width: w, height: h, scale } });
      writeFileSync(dosya, Buffer.from(s.result.data, 'base64'));
    },
    async kapat() { try { ws.close(); } catch { /* */ } proc.kill(); },
  };
}
