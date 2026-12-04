// Gerçek Edge (headless) + DevTools protokolü ile sayfa ekran görüntüsü / senaryo koşturma.
// Kullanım: node tools/shot.mjs <çıktı-klasörü> <kullanıcı> <genişlik> <rota1> [rota2 ...]
//   örn.   node tools/shot.mjs shots selim.aydin 1440 /panel /binalar
import { spawn } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const PORT = 9333;
const [cikti, kullanici, genislik, ...rotalar] = process.argv.slice(2);
mkdirSync(cikti, { recursive: true });
const bekle = ms => new Promise(r => setTimeout(r, ms));

const proc = spawn(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', `--remote-debugging-port=${PORT}`,
  `--user-data-dir=${join(tmpdir(), 'baca-shot-prof')}`, `--window-size=${genislik},1000`, 'about:blank'], { stdio: 'ignore' });
try {
  let v; for (let i = 0; i < 40; i++) { try { v = await (await fetch(`http://127.0.0.1:${PORT}/json/version`)).json(); break; } catch { await bekle(250); } }
  if (!v) throw new Error('Edge başlamadı');
  const hedef = await (await fetch(`http://127.0.0.1:${PORT}/json/new?about:blank`, { method: 'PUT' })).json();
  const ws = new WebSocket(hedef.webSocketDebuggerUrl); await new Promise(r => ws.addEventListener('open', r));
  let n = 0; const bekleyen = new Map(); const konsol = [];
  ws.addEventListener('message', e => { const m = JSON.parse(e.data); if (m.id && bekleyen.has(m.id)) { bekleyen.get(m.id)(m); bekleyen.delete(m.id); }
    if (m.method === 'Runtime.exceptionThrown') konsol.push('EXC ' + (m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text));
    if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') konsol.push('ERR ' + m.params.args.map(a => a.value ?? a.description).join(' ')); });
  const cmd = (method, params = {}) => new Promise(r => { const id = ++n; bekleyen.set(id, r); ws.send(JSON.stringify({ id, method, params })); });
  const ev = async js => { const r = await cmd('Runtime.evaluate', { expression: js, awaitPromise: true, returnByValue: true }); return r.result?.result?.value; };
  await cmd('Page.enable'); await cmd('Runtime.enable');
  await cmd('Emulation.setDeviceMetricsOverride', { width: Number(genislik), height: 1000, deviceScaleFactor: 1, mobile: Number(genislik) < 700 });
  await cmd('Page.navigate', { url: `http://localhost:5173/?demo=${kullanici}` });
  for (let i = 0; i < 180; i++) { if (await ev(`(document.querySelector('#icerik')?.innerText||'').length > 40`)) break; await bekle(500); }
  for (const r of rotalar) {
    await ev(`location.hash = '#${r}'`);
    await cmd('Emulation.setDeviceMetricsOverride', { width: Number(genislik), height: 1000, deviceScaleFactor: 1, mobile: Number(genislik) < 700 });
    await bekle(600);
    for (let i = 0; i < 40; i++) { if (await ev(`!document.querySelector('#icerik .iskelet')`)) break; await bekle(400); }
    await bekle(500);
    const h = await ev(`Math.min(4000, Math.max(1000, document.documentElement.scrollHeight))`);
    await cmd('Emulation.setDeviceMetricsOverride', { width: Number(genislik), height: h, deviceScaleFactor: 1, mobile: Number(genislik) < 700 });
    await bekle(300);
    const s = await cmd('Page.captureScreenshot', { format: 'png' });
    const ad = r.replace(/[^a-z0-9]+/gi, '_').replace(/^_|_$/g, '') || 'kok';
    writeFileSync(join(cikti, `${ad}.png`), Buffer.from(s.result.data, 'base64'));
    console.log('ok', r, h);
  }
  if (konsol.length) console.log('KONSOL:\n' + konsol.join('\n'));
  ws.close();
} finally { proc.kill(); }
