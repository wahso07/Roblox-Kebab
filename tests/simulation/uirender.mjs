// Rendert exportierte Bildschirm-UIs (shots/*.ui.json) als PNG.
// Aufruf: node uirender.mjs ui_hud.json [hintergrund.png] ...   (Dateien in shots/)
const pw = (await import(process.env.PLAYWRIGHT || 'playwright')).default; const { chromium } = pw;
import http from 'http'; import fs from 'fs'; import path from 'path';
const dir = path.dirname(new URL(import.meta.url).pathname);
const types = { '.js': 'text/javascript', '.html': 'text/html', '.png': 'image/png', '.json': 'application/json' };
const server = http.createServer((q, r) => {
  const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]));
  if (!fs.existsSync(f)) { r.writeHead(404); r.end(); return; }
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' }); r.end(fs.readFileSync(f));
}).listen(8766);
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 840 } });
page.on('console', m => console.log('page:', m.text()));
page.on('pageerror', e => console.log('page error:', e.message));
await page.goto('http://localhost:8766/uirender.html');
await page.waitForFunction('window.ready === true');
const args = process.argv.slice(2);
for (const arg of args) {
  const [file, bg] = arg.split(':');
  const data = JSON.parse(fs.readFileSync(path.join(dir, 'shots', file), 'utf8'));
  await page.setViewportSize({ width: Math.round(data.w), height: Math.round(data.h) });
  await page.evaluate(([d, b]) => window.renderGui(d, b), [data, bg ? '/shots/' + bg : null]);
  await page.waitForTimeout(300);
  const out = path.join(dir, 'shots', file.replace(/\.json$/, '.png'));
  await page.locator('#screen').screenshot({ path: out });
  console.log('ui shot', out);
}
await browser.close(); server.close();
