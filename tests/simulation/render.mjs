const pw = (await import(process.env.PLAYWRIGHT || 'playwright')).default; const { chromium } = pw;
import http from 'http'; import fs from 'fs'; import path from 'path';
const dir = path.dirname(new URL(import.meta.url).pathname);
const server = http.createServer((q, r) => { const f = path.join(dir, decodeURIComponent(q.url.split('?')[0])); r.writeHead(200, {'Content-Type': f.endsWith('.js')?'text/javascript':f.endsWith('.html')?'text/html':'application/json'}); r.end(fs.readFileSync(f)); }).listen(8765);
const browser = await chromium.launch({ args: ['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 1400, height: 850 } });
page.on('console', m => console.log('page:', m.text()));
await page.goto('http://localhost:8765/render.html?s=' + (process.env.SCENE || 'scene.json'));
await page.waitForFunction('window.ready === true', null, { timeout: 120000 });
const views = JSON.parse(process.argv[2]);
for (const [name, v] of Object.entries(views)) {
  await page.evaluate(v => window.shot(...v), v);
  await page.locator('#c').screenshot({ path: path.join(dir, 'shots', name + '.png') });
  console.log('shot', name);
}
await browser.close(); server.close();
