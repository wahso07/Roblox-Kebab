// Rendert Vorschaubilder aller Modelle aus tests/simulation/scene_modelle.json (Chromium + three.js)
import { createRequire } from 'module'; import http from 'http'; import fs from 'fs'; import path from 'path';
const hier = path.dirname(new URL(import.meta.url).pathname), root = path.resolve(hier, '../..');
const sim = path.join(root, 'tests/simulation');
const require = createRequire(path.join(sim, 'package.json'));
const pw = require('playwright');
const dateien = {
  '/ansicht.html': path.join(hier, 'ansicht.html'),
  '/three.module.js': path.join(sim, 'node_modules/three/build/three.module.js'),
  '/RoomEnvironment.js': path.join(sim, 'node_modules/three/examples/jsm/environments/RoomEnvironment.js'),
  '/szene.json': path.join(sim, 'scene_modelle.json'),
};
const server = http.createServer((q, a) => {
  const f = dateien[q.url.split('?')[0]];
  if (!f) { a.writeHead(404); a.end(); return; }
  let txt = fs.readFileSync(f, 'utf8');
  if (f.endsWith('RoomEnvironment.js')) txt = txt.replace("from 'three'", "from './three.module.js'");
  a.writeHead(200, { 'Content-Type': f.endsWith('.json') ? 'application/json' : f.endsWith('.html') ? 'text/html' : 'text/javascript' });
  a.end(txt);
}).listen(8772);
const browser = await pw.chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
page.on('pageerror', e => console.log('Seitenfehler:', e.message));
await page.goto('http://localhost:8772/ansicht.html');
await page.waitForFunction('window.bereit === true', null, { timeout: 120000 });
const modelle = await page.evaluate(() => window.modelle);
async function foto(lo, hi, w, h, datei, kipp, nurBereich) {
  await page.evaluate(([lo, hi, w, h, kipp, nb]) => window.foto(lo, hi, w, h, kipp, nb), [lo, hi, w, h, kipp, nurBereich]);
  fs.mkdirSync(path.dirname(datei), { recursive: true });
  await page.locator('#c').screenshot({ path: datei });
  console.log('Bild:', path.relative(root, datei));
}
const ordner = { KebabEier: 'build/eier/vorschau', KebabTiere: 'build/tiere/vorschau' };
const gruppen = {};
for (const m of modelle) (gruppen[m.gruppe] ??= []).push(m);
for (const [gruppe, liste] of Object.entries(gruppen)) {
  const dir = path.join(root, ordner[gruppe]);
  for (const m of liste) await foto(m.lo, m.hi, 900, 900, path.join(dir, m.n + '.png'), undefined, true);
  const lo = [0, 1, 2].map(i => Math.min(...liste.map(m => m.lo[i])));
  const hi = [0, 1, 2].map(i => Math.max(...liste.map(m => m.hi[i])));
  await foto(lo, hi, 1800, 1000, path.join(dir, 'alle.png'), 0.55);
  if (gruppe === 'KebabTiere') for (let i = 0; i < liste.length; i += 5) { // eine Reihe pro Ei
    const reihe = liste.slice(i, i + 5);
    const rlo = [0, 1, 2].map(k => Math.min(...reihe.map(m => m.lo[k])) - 1);
    const rhi = [0, 1, 2].map(k => Math.max(...reihe.map(m => m.hi[k])) + 1);
    await foto(rlo, rhi, 1800, 800, path.join(dir, 'Ei' + (i / 5 + 1) + '_Tiere.png'), 0.3, true);
  }
}
await browser.close(); server.close();
