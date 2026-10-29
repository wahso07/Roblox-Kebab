// Rendert Pets aus der GLB-Datei zur Kontrolle: node render.mjs out.png dog,cat [winkel] [glb]
import { createRequire } from 'module';
import http from 'http';
import fs from 'fs';
import path from 'path';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright');
const [out, pets, angle = '25', file = 'KebabPets.glb'] = process.argv.slice(2);
const here = path.dirname(new URL(import.meta.url).pathname);
const roots = { '/three/': process.env.THREE_DIR, '/': here };
const glbDir = process.env.GLB_DIR;
const server = http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0]);
  let p;
  if (url.startsWith('/three/')) p = path.join(process.env.THREE_DIR, url.slice(7));
  else if (url.endsWith('.glb')) p = path.join(glbDir, path.basename(url));
  else p = path.join(here, url);
  fs.readFile(p, (err, data) => {
    if (err) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': p.endsWith('.js') ? 'text/javascript' : p.endsWith('.html') ? 'text/html' : 'application/octet-stream' });
    res.end(data);
  });
}).listen(0);
const port = server.address().port;
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 1800, height: 1200 } });
page.on('console', m => console.log('page:', m.text()));
page.on('pageerror', e => console.log('error:', e.message));
await page.goto(`http://localhost:${port}/preview.html?pets=${pets}&angle=${angle}&file=${file}`);
await page.waitForFunction(() => document.title === 'done', null, { timeout: 120000 });
const canvas = await page.$('canvas');
await canvas.screenshot({ path: out });
await browser.close();
server.close();
console.log('bild:', out);
