// Browser smoke test: node tests/e2e/smoke.mjs [url] [outdir]
// Loads the built game on phone/tablet/desktop viewports, plays through the first steps
// via real taps where practical, and fails on any console/runtime error.
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright'); // pre-installed globally or via npm i -D playwright

const url = process.argv[2] ?? 'http://localhost:4173/?test';
const out = process.argv[3] ?? 'test-results';
const errors = [];
const browser = await chromium.launch();

async function open(name, ctxOpts) {
  const ctx = await browser.newContext(ctxOpts);
  const page = await ctx.newPage();
  page.on('pageerror', e => errors.push(`[${name}] ${e.message}`));
  page.on('console', m => { if (m.type() === 'error') errors.push(`[${name}] console: ${m.text()}`); });
  await page.goto(url);
  await page.waitForFunction(() => window.__ue && document.querySelector('#game canvas'));
  await page.waitForTimeout(800);
  return { ctx, page };
}

// ---- iPhone portrait: real gameplay flow
{
  const { ctx, page } = await open('iphone', { ...devices['iPhone 13'] });
  await page.screenshot({ path: `${out}/01-phone-start.png` });
  await page.click('[data-act=modalclose]');
  // tap rock face 5x via world coordinates
  const tapWorld = async (wx, wy) => {
    const p = await page.evaluate(([wx, wy]) => {
      const cam = window.__phaser.scene.getScene('world').cameras.main;
      const dpr = window.__phaser.registry.get('dpr');
      return { x: (wx - cam.worldView.x) * cam.zoom / dpr, y: (wy - cam.worldView.y) * cam.zoom / dpr };
    }, [wx, wy]);
    await page.touchscreen.tap(p.x, p.y);
  };
  for (let i = 0; i < 5; i++) { await tapWorld(36 + 6 * 40 + 6, 25); await page.waitForTimeout(120); }
  await page.waitForTimeout(1300);
  const ore = await page.evaluate(() => window.__ue.game.state.resources.ore);
  if (ore < 5) errors.push(`manual dig failed: ore=${ore}`);
  await page.click('#objective');
  await page.waitForTimeout(300);
  await page.click('[data-act=claimmain]');
  // build generator by tapping empty slot 0
  await page.click('[data-act=close]');
  await tapWorld(36 + 20, 30);
  await page.waitForTimeout(300);
  await page.click('[data-act=pick][data-arg=generator]');
  await page.waitForTimeout(200);
  await page.screenshot({ path: `${out}/02-phone-placing.png` });
  await page.click('[data-act=confirmplace]');
  await page.waitForTimeout(300);
  // build mine via Build menu + slot tap
  await page.click('#nav-build');
  await page.click('[data-act=pick][data-arg=mine]');
  await tapWorld(36 + 60, 30);
  await page.click('[data-act=confirmplace]');
  await page.waitForTimeout(6000);
  const st = await page.evaluate(() => ({ b: window.__ue.game.state.buildings.map(b => [b.type, b.status]), ore: window.__ue.game.stats }));
  if (st.b.length !== 2) errors.push('expected 2 buildings, got ' + JSON.stringify(st.b));
  // select building, open panels
  await tapWorld(36 + 60, 30);
  await page.waitForTimeout(300);
  await page.screenshot({ path: `${out}/03-phone-building.png` });
  for (const tab of ['staff', 'research', 'production', 'market', 'missions', 'stats', 'build']) {
    await page.click(`#nav-${tab}`);
    await page.waitForTimeout(250);
    await page.screenshot({ path: `${out}/04-phone-${tab}.png` });
  }
  await page.click('[data-act=open][data-arg=settings]');
  await page.waitForTimeout(200);
  await page.screenshot({ path: `${out}/05-phone-settings.png` });
  // persistence
  await page.evaluate(() => window.__ue.save());
  await page.reload();
  await page.waitForFunction(() => window.__ue);
  const n = await page.evaluate(() => window.__ue.game.state.buildings.length);
  if (n !== 2) errors.push('save/reload lost buildings: ' + n);
  await ctx.close();
}

// ---- Late-game state on iPad landscape & desktop (rendering of many floors/buildings)
for (const [name, opts] of [['ipad', { ...devices['iPad Pro 11 landscape'] }], ['desktop', { viewport: { width: 1440, height: 900 } }], ['phone-landscape', { ...devices['iPhone 13 landscape'] }]]) {
  const { ctx, page } = await open(name, opts);
  await page.evaluate(() => {
    const { game } = window.__ue;
    const s = game.state;
    s.resources.money = 1e9; s.resources.metal = 1e5; s.resources.components = 1e5; s.resources.electronics = 1e5;
    s.resources.machinery = 1e5; s.resources.rp = 1e5; s.resources.modules = 1e4;
    s.research.push('e1', 'e2', 'e3', 'm1', 'm2', 'f1', 'f2', 'f3', 'a1', 'a2', 'x1', 'x2');
    game.refreshMods();
    window.__ueTest.unlockAll();
  });
  await page.waitForTimeout(1500);
  await page.click('[data-act=modalclose]').catch(() => {});
  await page.screenshot({ path: `${out}/10-${name}-world.png` });
  await page.click('#nav-production');
  await page.waitForTimeout(400);
  await page.screenshot({ path: `${out}/11-${name}-production.png` });
  await ctx.close();
}

await browser.close();
if (errors.length) { console.error('FAILED:\n' + errors.join('\n')); process.exit(1); }
console.log('Smoke test passed.');
