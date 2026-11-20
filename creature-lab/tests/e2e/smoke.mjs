// Browser smoke test: node tests/e2e/smoke.mjs [url] [outdir]
// Plays the opening with real clicks/keys on a phone viewport (starter, tutorial, encounter, battle, catch),
// exercises every menu, breeding, evolution and travel to all biomes, then checks save/reload.
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');

const url = process.argv[2] ?? 'http://localhost:4173/';
const out = process.argv[3] ?? 'test-results';
const errors = [];
const b = await chromium.launch();
const sleep = ms => new Promise(r => setTimeout(r, ms));

async function open(name, opts) {
  const ctx = await b.newContext(opts);
  const page = await ctx.newPage();
  page.on('pageerror', e => errors.push(`[${name}] ${e.message}`));
  page.on('console', m => { if (m.type() === 'error' && !m.text().includes('fonts.g')) errors.push(`[${name}] console: ${m.text()}`); });
  await page.goto(url);
  await page.waitForFunction(() => window.__cl && document.querySelector('#game canvas'));
  await sleep(1200);
  return { ctx, page };
}
const scene = 'window.__cl.phaser.scene.getScene("world")';
const coach = page => page.evaluate(() => document.querySelector('#coach.show .c-bubble p')?.textContent ?? '');

/** Teleports the researcher next to the nearest wild creature (test helper). */
async function goToCreature(page) {
  return page.evaluate(sc => {
    const s = eval(sc);
    const w = s.wilds.filter(w => w.sprite.alpha > 0.5).sort((a, b) => Math.hypot(a.sprite.x - s.player.x, a.sprite.y - s.player.y) - Math.hypot(b.sprite.x - s.player.x, b.sprite.y - s.player.y))[0];
    if (!w) return false;
    s.player.x = w.sprite.x - 10; s.player.y = w.sprite.y + 2;
    return true;
  }, scene);
}

// ======================================================== phone: full opening
{
  const { ctx, page } = await open('iphone', { ...devices['iPhone 13'] });
  await page.screenshot({ path: `${out}/01-title.png` });
  await page.click('[data-act=newgame]');
  await sleep(400);
  await page.screenshot({ path: `${out}/02-starter.png` });
  await page.click('[data-act=pickstarter][data-arg=sprossel]');
  await sleep(1200);
  if (!(await coach(page)).includes('Professorin Ivy')) errors.push('tutorial welcome missing: ' + (await coach(page)));
  await page.screenshot({ path: `${out}/03-welcome.png` });
  await page.click('[data-coach=next]');
  await sleep(300);
  if (!(await coach(page)).includes('Joystick')) errors.push('tutorial move step missing');
  const x0 = await page.evaluate(sc => eval(sc).player.x, scene);
  await page.keyboard.down('d'); await sleep(1500); await page.keyboard.up('d');
  const x1 = await page.evaluate(sc => eval(sc).player.x, scene);
  if (x1 - x0 < 30) errors.push(`keyboard movement too small: ${x1 - x0}px`);
  // headless rendering is slow; top up the step counter so the tutorial can advance
  await page.evaluate(() => { window.__cl.game.state.stats.steps = Math.max(6, window.__cl.game.state.stats.steps); });
  await sleep(500);
  await page.screenshot({ path: `${out}/04-world.png` });
  await page.evaluate(() => { window.__cl.game.state.capsules.basic = 40; });

  let caught = false;
  for (let attempt = 0; attempt < 12 && !caught; attempt++) {
    await goToCreature(page);
    await sleep(1200);
    if (!(await page.isVisible('#action'))) continue;
    if (attempt === 0) await page.screenshot({ path: `${out}/05-near-creature.png` });
    try { await page.click('#action', { timeout: 3000 }); } catch { continue; } // the creature may wander off
    await sleep(900);
    if (!(await page.isVisible('#encounter'))) { errors.push('encounter did not open'); break; }
    if (attempt === 0) await page.screenshot({ path: `${out}/06-encounter.png` });
    // weaken it once in battle
    if (await page.isEnabled('[data-enc=fightmenu]')) {
      await page.click('[data-enc=fightmenu]');
      await sleep(200);
      if (attempt === 0) await page.screenshot({ path: `${out}/07-abilities.png` });
      await page.click('[data-enc=ability] >> nth=1');
      await sleep(2200);
    }
    for (let k = 0; k < 6 && !caught; k++) {
      await page.waitForSelector('[data-enc=catchmenu], [data-enc=close]', { timeout: 15000 });
      if (await page.isVisible('[data-enc=close]')) break;
      await page.click('[data-enc=catchmenu]');
      await sleep(200);
      if (attempt === 0 && k === 0) await page.screenshot({ path: `${out}/08-capsules.png` });
      await page.click('[data-enc=throw][data-arg=basic]');
      await sleep(1500);
      await page.waitForSelector('[data-enc=catchmenu], [data-enc=close]', { timeout: 20000 });
      caught = await page.evaluate(() => window.__cl.game.state.stats.caught > 0);
    }
    if (caught) await page.screenshot({ path: `${out}/09-caught.png` });
    if (await page.isVisible('[data-enc=close]')) await page.click('[data-enc=close]');
    else if (await page.isVisible('[data-enc=flee]')) { await page.click('[data-enc=flee]'); await sleep(800); if (await page.isVisible('[data-enc=close]')) await page.click('[data-enc=close]'); }
    await sleep(400);
  }
  if (!caught) errors.push('could not catch a creature in 12 attempts');
  await sleep(500);
  if (!(await coach(page)).includes('Kreaturen')) errors.push('tutorial creatures step missing: ' + (await coach(page)));
  await page.click('#nav-creatures'); await sleep(400);
  await page.screenshot({ path: `${out}/10-creatures.png` });
  await page.click('.ccard >> nth=0'); await sleep(300);
  await page.screenshot({ path: `${out}/11-creature-detail.png` });
  await page.click('#nav-dex'); await sleep(400);
  await page.screenshot({ path: `${out}/12-dex.png` });
  await page.click('.dexcell.caught >> nth=0'); await sleep(300);
  await page.screenshot({ path: `${out}/13-dex-detail.png` });
  await page.click('#nav-lab'); await sleep(400);
  await page.screenshot({ path: `${out}/14-lab.png` });
  await page.click('[data-act=close]'); await sleep(300);
  if (!(await coach(page)).includes('Mission')) { errors.push('tutorial finish step missing: ' + (await coach(page)) + ' ' + JSON.stringify(await page.evaluate(() => window.__cl.game.state.tutorial))); }
  else { await page.click('[data-coach=next]'); await sleep(300); }
  const tut = await page.evaluate(() => window.__cl.game.state.tutorial.done);
  if (!tut) errors.push('tutorial not finished');

  // ---- breeding through the UI
  await page.evaluate(() => {
    const { game } = window.__cl; const s = game.state;
    s.research.push('breed_lab', 'mut_scan'); s.resources.samples = 50; s.resources.credits = 5000; s.upgrades.analysis = 2;
    for (const c of s.creatures) c.level = Math.max(c.level, 8);
  });
  await page.evaluate(() => { const { game } = window.__cl; const s = game.state; const c0 = s.creatures[0]; const sp = c0.species; window.__extra = sp; });
  // make sure there is a compatible partner: copy of the starter family
  await page.evaluate(() => { const { game } = window.__cl; const s = game.state; const st = s.creatures.find(c => c.origin === 'starter'); const twin = JSON.parse(JSON.stringify(st)); twin.uid = s.nextUid++; twin.origin = 'wild'; s.creatures.push(twin); });
  await page.click('#nav-lab'); await sleep(300);
  await page.click('[data-act=labtab][data-arg=breeding]'); await sleep(300);
  await page.click('[data-act=pickslot][data-arg=A]'); await sleep(300);
  await page.click('[data-act=pickparent] >> nth=0'); await sleep(200);
  await page.click('[data-act=pickslot][data-arg=B]'); await sleep(300);
  const n = await page.locator('[data-act=pickparent]').count();
  await page.click(`[data-act=pickparent] >> nth=${n - 1}`); await sleep(300);
  await page.screenshot({ path: `${out}/15-breeding.png` });
  await page.click('[data-act=breed]'); await sleep(500);
  const inc = await page.evaluate(() => window.__cl.game.state.incubators.length);
  if (inc !== 1) errors.push('breeding did not start');
  await page.evaluate(() => { window.__cl.game.state.incubators.forEach(i => (i.readyAt = Date.now())); });
  await sleep(1600);
  const bred = await page.evaluate(() => window.__cl.game.state.stats.bred);
  if (bred !== 1) errors.push('egg did not hatch');
  await page.screenshot({ path: `${out}/16-hatched.png` });

  // ---- evolution with confirmation
  await page.evaluate(() => { const s = window.__cl.game.state; const c = s.creatures.find(c => c.origin === 'starter'); c.level = 13; s.resources.materials = 10; });
  await page.click('[data-act=labtab][data-arg=evolution]'); await sleep(300);
  const starterUid = await page.evaluate(() => window.__cl.game.state.creatures.find(c => c.origin === 'starter').uid);
  await page.click(`[data-act=evosel][data-arg="${starterUid}"]`); await sleep(200);
  await page.screenshot({ path: `${out}/17-evolution.png` });
  await page.click('[data-act=evolve]'); await sleep(200);
  const notYet = await page.evaluate(() => window.__cl.game.state.creatures.find(c => c.origin === 'starter').species);
  if (notYet !== 'sprossel') errors.push('evolution happened without confirmation');
  await page.click('[data-act=evolve]'); await sleep(1500);
  await page.screenshot({ path: `${out}/18-evolved.png` });
  const evolved = await page.evaluate(() => window.__cl.game.state.creatures.find(c => c.origin === 'starter').species);
  if (evolved !== 'blattrix') errors.push('evolution failed: ' + evolved);
  await page.click('[data-act=modalclose]'); await sleep(200);

  for (const tab of ['research', 'mutation', 'upgrades']) {
    await page.click(`[data-act=labtab][data-arg=${tab}]`); await sleep(250);
    await page.screenshot({ path: `${out}/19-lab-${tab}.png` });
  }
  for (const nav of ['inventory', 'missions', 'settings']) {
    await page.click(`#nav-${nav}`); await sleep(300);
    await page.screenshot({ path: `${out}/20-${nav}.png` });
  }
  await page.click('[data-act=close]'); await sleep(200);

  // ---- travel to every biome
  await page.evaluate(() => { const s = window.__cl.game.state; s.unlockedBiomes = ['valley', 'ember', 'frost', 'crystal', 'shadow']; });
  for (const biome of ['ember', 'frost', 'crystal', 'shadow']) {
    await page.click('#nav-inventory'); await sleep(250);
    await page.click(`[data-act=travel][data-arg=${biome}]`); await sleep(1500);
    const here = await page.evaluate(() => window.__cl.game.state.player.biome);
    if (here !== biome) errors.push('travel failed: ' + biome);
    await page.screenshot({ path: `${out}/21-biome-${biome}.png` });
  }
  // night view
  await page.evaluate(() => { window.__cl.game.state.clock = 23 * 60; });
  await sleep(600);
  await page.screenshot({ path: `${out}/22-night.png` });

  // ---- persistence
  await page.evaluate(() => window.__cl.save());
  const before = await page.evaluate(() => ({ n: window.__cl.game.state.creatures.length, b: window.__cl.game.state.player.biome }));
  await page.reload();
  await page.waitForFunction(() => window.__cl);
  await sleep(800);
  await page.click('[data-act=continue]');
  await sleep(800);
  const after = await page.evaluate(() => ({ n: window.__cl.game.state.creatures.length, b: window.__cl.game.state.player.biome }));
  if (JSON.stringify(before) !== JSON.stringify(after)) errors.push('save/reload mismatch ' + JSON.stringify([before, after]));
  await ctx.close();
}

// ======================================================== other screens
for (const [name, opts] of [['desktop', { viewport: { width: 1440, height: 900 } }], ['ipad', { ...devices['iPad Pro 11 landscape'] }], ['phone-landscape', { ...devices['iPhone 13 landscape'] }]]) {
  const { ctx, page } = await open(name, opts);
  await page.click('[data-act=newgame]'); await sleep(300);
  await page.click('[data-act=pickstarter][data-arg=tropfi]'); await sleep(900);
  await page.click('[data-coach=skip]').catch(() => {});
  await sleep(500);
  await page.screenshot({ path: `${out}/30-${name}-world.png` });
  await page.click('#nav-dex'); await sleep(400);
  await page.screenshot({ path: `${out}/31-${name}-dex.png` });
  await ctx.close();
}

await b.close();
if (errors.length) { console.error('FAILED:\n' + errors.join('\n')); process.exit(1); }
console.log('Smoke test passed.');
