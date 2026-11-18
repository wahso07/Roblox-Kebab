// Browser smoke test: node tests/e2e/smoke.mjs [url] [outdir]
// Plays the whole interactive tutorial with real taps on a phone viewport, opens every
// panel, checks persistence, then renders a late-game layout on tablet/desktop/landscape.
// Fails on any console/runtime error or if the tutorial cannot be completed.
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
  page.on('console', m => { if (m.type() === 'error' && !m.text().includes('fonts.g')) errors.push(`[${name}] console: ${m.text()}`); });
  await page.goto(url);
  await page.waitForFunction(() => window.__ue && document.querySelector('#game canvas'));
  await page.waitForTimeout(900);
  return { ctx, page };
}
const tapWorld = async (page, wx, wy) => {
  const p = await page.evaluate(([wx, wy]) => window.__ue.bridge.worldRectToScreen({ x: wx, y: wy, w: 0, h: 0 }), [wx, wy]);
  await page.touchscreen.tap(p.x, p.y);
  await page.waitForTimeout(150);
};
const step = page => page.evaluate(() => document.querySelector('.c-bubble p')?.textContent ?? '');
const expectStep = async (page, text) => {
  const t = await step(page);
  if (!t.includes(text)) errors.push(`tutorial: expected "${text}" but coach says "${t}"`);
};
// world coordinates (see src/world/layout.ts): slot i on floor -1 => x = 36 + i*40 + 20, y = 30
const slotX = i => 36 + i * 40 + 20;

// ---------------------------------------------------------------- phone: full tutorial
{
  const { ctx, page } = await open('iphone', { ...devices['iPhone 13'] });
  await page.screenshot({ path: `${out}/01-welcome.png` });
  await page.click('[data-coach=next]');
  await page.waitForTimeout(300);
  await expectStep(page, 'Felswand');
  await page.screenshot({ path: `${out}/02-dig.png` });
  for (let i = 0; i < 5; i++) await tapWorld(page, 36 + 6 * 40 + 6, 25);
  await page.waitForTimeout(300);
  await expectStep(page, 'Bauen');
  await page.click('#nav-build');
  await page.waitForTimeout(300);
  await expectStep(page, 'Generator');
  await page.screenshot({ path: `${out}/03-build.png` });
  await page.click('.btile[data-arg=generator]');
  await page.waitForTimeout(500);
  await expectStep(page, 'grün');
  await tapWorld(page, slotX(0), 30);
  await page.waitForTimeout(200);
  await page.screenshot({ path: `${out}/04-place.png` });
  await page.click('#placebar [data-act=confirmplace]');
  await page.waitForTimeout(400);
  await expectStep(page, 'Mine');
  await tapWorld(page, slotX(1), 30);
  await page.waitForTimeout(300);
  await page.click('.btile[data-arg=mine]');
  await page.waitForTimeout(300);
  await page.click('#placebar [data-act=confirmplace]');
  await page.waitForTimeout(800);
  await page.screenshot({ path: `${out}/05-constructing.png` });
  await page.waitForFunction(() => window.__ue.game.state.buildings.every(b => b.buildLeft <= 0), null, { timeout: 15000 });
  await page.waitForTimeout(500);
  await expectStep(page, 'Tippe auf die Mine');
  await tapWorld(page, slotX(1), 30);
  await page.waitForTimeout(600);
  await page.screenshot({ path: `${out}/06-building.png` });
  await page.click('[data-act=hirefor]');
  await page.waitForTimeout(400);
  await expectStep(page, 'Markt');
  await page.click('#nav-market');
  await page.waitForTimeout(300);
  await page.screenshot({ path: `${out}/07-market.png` });
  await page.click('[data-act=autosell][data-arg=ore]');
  await page.waitForTimeout(400);
  await expectStep(page, 'Super gemacht');
  await page.click('[data-coach=next]');
  await page.waitForTimeout(300);
  const done = await page.evaluate(() => window.__ue.game.state.tutorial.done);
  if (!done) errors.push('tutorial did not finish');
  await page.click('[data-act=close]').catch(() => {});
  await page.waitForTimeout(2500);
  await page.screenshot({ path: `${out}/08-after-tutorial.png` });

  for (const tab of ['build', 'staff', 'research', 'market', 'missions']) {
    await page.click(`#nav-${tab}`);
    await page.waitForTimeout(250);
    await page.screenshot({ path: `${out}/10-tab-${tab}.png` });
  }
  await page.click('#hud-menu');
  await page.waitForTimeout(250);
  await page.screenshot({ path: `${out}/11-menu.png` });
  for (const p of ['overview', 'help', 'stats', 'prestige', 'settings']) {
    await page.click('#hud-menu');
    await page.waitForTimeout(150);
    if (!(await page.isVisible(`.mtile[data-arg=${p}]`))) await page.click('#hud-menu');
    await page.click(`.mtile[data-arg=${p}]`);
    await page.waitForTimeout(250);
    await page.screenshot({ path: `${out}/12-menu-${p}.png` });
  }
  await page.click('[data-act=close]');
  await page.click('#hud-stock');
  await page.waitForTimeout(250);
  await page.screenshot({ path: `${out}/13-stock.png` });
  await page.evaluate(() => window.__ue.save());
  await page.reload();
  await page.waitForFunction(() => window.__ue);
  const st = await page.evaluate(() => ({ n: window.__ue.game.state.buildings.length, t: window.__ue.game.state.tutorial.done, e: window.__ue.game.state.employees.length }));
  if (st.n !== 2 || !st.t || st.e !== 1) errors.push('save/reload mismatch: ' + JSON.stringify(st));
  await ctx.close();
}

// ---------------------------------------------------------------- late game on other screens
for (const [name, opts] of [['ipad', { ...devices['iPad Pro 11 landscape'] }], ['desktop', { viewport: { width: 1440, height: 900 } }], ['phone-landscape', { ...devices['iPhone 13 landscape'] }], ['phone-late', { ...devices['iPhone 13'] }]]) {
  const { ctx, page } = await open(name, opts);
  await page.evaluate(() => {
    const { game } = window.__ue;
    const s = game.state;
    s.tutorial.done = true;
    s.resources.money = 1e9; s.resources.rp = 1e5;
    s.research.push('e1', 'e2', 'e3', 'm1', 'm2', 'f1', 'f2', 'f3', 'a1', 'a2', 'x1', 'x2');
    window.__ueTest.unlockAll();
    game.refreshMods();
  });
  await page.waitForTimeout(1800);
  await page.screenshot({ path: `${out}/20-${name}-world.png` });
  await page.click('#nav-build');
  await page.waitForTimeout(300);
  await page.screenshot({ path: `${out}/21-${name}-build.png` });
  await ctx.close();
}

await browser.close();
if (errors.length) { console.error('FAILED:\n' + errors.join('\n')); process.exit(1); }
console.log('Smoke test passed.');
