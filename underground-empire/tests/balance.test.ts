/**
 * Balance simulation: a simple greedy "bot player" plays the real simulation and
 * records when milestones happen. Guards against economies that stall or explode.
 * Run with `npx vitest run tests/balance.test.ts` and set BALANCE_LOG=1 to print the timeline.
 */
import { describe, expect, it } from 'vitest';
import { BUILDING_MAP } from '../src/config/buildings';
import { FLOORS } from '../src/config/floors';
import { RESEARCH } from '../src/config/research';
import { Game } from '../src/game/Game';
import { createState } from '../src/game/state';
import type { Amounts, ItemId } from '../src/game/types';
import { checkPlacement, isUnlocked, place, repair, upgrade } from '../src/buildings/buildings';
import { assign, hire, refreshCandidates } from '../src/employees/employees';
import { upgradeConveyor, upgradeElevator, setAutoSell } from '../src/automation/automation';
import { claimMain, claimDaily } from '../src/missions/missions';
import { unlockFloor, expandFloor, reconstruct, canPrestige } from '../src/progression/progression';
import { doResearch } from '../src/research/research';
import { buildCost, canAfford, upgradeCost } from '../src/economy/costs';
import { resolveEvent } from '../src/events/events';
import { seeded } from '../src/utils/rng';

const env = (globalThis as unknown as { process?: { env: Record<string, string | undefined> } }).process?.env ?? {};
const log = env.BALANCE_LOG ? console.log : () => {};

function tryBuild(g: Game, type: string): boolean {
  if (!isUnlocked(g, type) || !canAfford(g.state, buildCost(g.state, type))) return false;
  const s = g.state;
  const min = BUILDING_MAP[type].minFloor;
  const order = [...Array(s.floors.length).keys()].map(i => i + 1).filter(d => d >= min);
  for (const d of order) {
    for (let i = 0; i < s.floors[d - 1].slots; i++) {
      if (checkPlacement(g, type, d, i).ok) return place(g, type, d, i).ok;
    }
  }
  return false;
}

function count(g: Game, t: string) { return g.state.buildings.filter(b => b.type === t).length; }

/** Things the bot keeps in stock instead of selling. */
const PLAN: [string, number][] = [
  ['mine', 2], ['ore_processing', 1], ['mine', 4], ['ore_processing', 2], ['storage', 1],
  ['fuel_refinery', 2], ['metal_factory', 1], ['mine', 6], ['ore_processing', 3], ['metal_factory', 2], ['power_station', 1], ['deep_drill', 1],
  ['electronics_factory', 1], ['assembly_plant', 1], ['fuel_refinery', 3], ['electronics_factory', 2], ['storage', 2],
  ['office', 2], ['research_lab', 1], ['quarters', 1], ['training', 1], ['maintenance', 1], ['assembly_plant', 2],
  ['advanced_facility', 1], ['tech_center', 1], ['office', 3], ['research_lab', 2], ['advanced_facility', 2], ['quarters', 2],
  ['geothermal', 1], ['quantum_foundry', 1], ['advanced_facility', 3],
];
function nextPlanned(g: Game): string | null {
  for (const [t, n] of PLAN) if (count(g, t) < n && BUILDING_MAP[t].minFloor <= g.state.floors.length && isUnlocked(g, t)) return t;
  return null;
}
function reserve(g: Game, clamp = true): Amounts {
  const next = FLOORS[g.state.floors.length];
  const r: Record<string, number> = { fuel: 30, data: 30, electronics: 20, components: 20 };
  const add = (a: Amounts) => { for (const [k, v] of Object.entries(a)) if (k !== 'money' && k !== 'rp') r[k] = Math.max(r[k] ?? 0, v as number); };
  if (next) add(next.unlockCost);
  const t = nextPlanned(g);
  if (t) add(buildCost(g.state, t));
  if (clamp) for (const k of Object.keys(r)) r[k] = Math.min(r[k], g.storageCap);
  return r as Amounts;
}

function botTurn(g: Game) {
  const s = g.state;
  while (s.mainClaimable) claimMain(g);
  s.daily.list.forEach((_, i) => claimDaily(g, i));
  for (const ev of [...s.events]) {
    if (ev.type === 'delivery') resolveEvent(g, ev.id, 'accept');
    if (ev.type === 'special_order') resolveEvent(g, ev.id, 'deliver');
  }
  for (const b of s.buildings) if (b.broken && b.repairLeft <= 0) repair(g, b.uid);

  // sell surplus (manual until auto-sell research)
  const res = reserve(g);
  for (const item of ['ore', 'metal', 'fuel', 'components', 'electronics', 'machinery', 'modules', 'cores', 'data'] as ItemId[]) {
    const keep = (res[item] ?? 0) + (item === 'ore' ? 30 : 0);
    if (g.mods.autoSell) { setAutoSell(g, item, true, keep); continue; }
    if (s.resources[item] > keep + 5) g.sellItem(item, s.resources[item] - keep);
  }

  const next = FLOORS[s.floors.length];
  if (next && canAfford(s, next.unlockCost)) unlockFloor(g);
  // saving up: once the materials for the next floor exist, stop spending money elsewhere
  const saving = !!next && !next.research && Object.entries(next.unlockCost).every(([k, v]) => k === 'money' || (s.resources as Record<string, number>)[k] >= (v as number))
    && s.resources.money < (next.unlockCost.money ?? 0);

  // research the cheapest available
  for (const r of [...RESEARCH].sort((a, b) => (a.cost.rp ?? 0) - (b.cost.rp ?? 0))) {
    if (!s.research.includes(r.id) && r.requires.every(q => s.research.includes(q)) && canAfford(s, r.cost)) doResearch(g, r.id);
  }

  // power first
  if (g.power.supply < g.power.demand * 1.15 + 3) {
    const gens = s.buildings.filter(b => b.type === 'generator' && b.buildLeft <= 0).sort((a, b) => a.level - b.level);
    if (!(s.floors.length >= 5 && tryBuild(g, 'reactor')) && !(s.floors.length >= 2 && s.resources.fuel > 50 && tryBuild(g, 'power_station'))) {
      if (!(gens.length < 4 && tryBuild(g, 'generator')) && gens[0]) upgrade(g, gens[0].uid);
    }
  }
  if (g.logistics.ratio < 0.95) { upgradeElevator(g); upgradeConveyor(g); }

  if (saving) return;
  // production plan by floor
  const want = nextPlanned(g);
  if (want) tryBuild(g, want);
  // storage when anything we keep is near the cap
  if (Object.values(reserve(g, false)).some(v => (v as number) > g.storageCap * 0.9)) { const st = s.buildings.find(b => b.type === 'storage'); if (!(st && upgrade(g, st.uid).ok)) tryBuild(g, 'storage'); }
  // expand when full
  for (let d = 1; d <= s.floors.length; d++) {
    const used = s.buildings.filter(b => b.floor === d).reduce((a, b) => a + BUILDING_MAP[b.type].size, 0);
    if (used >= s.floors[d - 1].slots - 1) expandFloor(g, d);
  }

  // staff
  if (!s.candidates.length) refreshCandidates(g);
  const needy = s.buildings.filter(b => BUILDING_MAP[b.type].staff > (g.staffMap.get(b.uid)?.length ?? 0) && b.buildLeft <= 0);
  for (const b of needy) {
    const d = BUILDING_MAP[b.type];
    let e = s.employees.find(x => x.assigned == null && d.jobs.includes(x.job));
    if (!e) {
      const c = s.candidates.find(x => d.jobs.includes(x.job));
      if (c && hire(g, c.id).ok) e = s.employees.find(x => x.id === c.id);
    }
    if (e) assign(g, e.id, b.uid);
  }

  // upgrade the cheapest building with spare money (keep a buffer)
  const cands = s.buildings.filter(b => b.buildLeft <= 0 && BUILDING_MAP[b.type].recipe).sort((a, b) => (upgradeCost(a).money ?? 0) - (upgradeCost(b).money ?? 0));
  for (const b of cands.slice(0, 3)) {
    const c = upgradeCost(b);
    if ((c.money ?? 0) * 2.5 < s.resources.money) upgrade(g, b.uid);
  }
}

function play(hours: number, seed: number) {
  const g = new Game(createState(0), seeded(seed));
  for (let i = 0; i < 30; i++) g.manualDig();
  const timeline: Record<string, number> = {};
  const mark = (k: string) => { if (timeline[k] === undefined) { timeline[k] = g.state.stats.runTime; log(`${(g.state.stats.runTime / 60).toFixed(1)} min  ${k}  money=${Math.round(g.state.resources.money)}`); } };
  const total = hours * 3600;
  let t = 0;
  while (t < total) {
    for (let k = 0; k < 10; k++) g.step(0.5, false);
    t += 5;
    botTurn(g);
    mark(`floor${g.state.floors.length}`);
    if (g.state.stats.runEarned > 1e6) mark('1M');
    if (canPrestige(g).ok && !timeline.prestigeReady) { mark('prestigeReady'); }
    if (Math.round(t) % (t < 1800 ? 300 : 1800) === 0) log(`  t=${t / 60}m money=${Math.round(g.state.resources.money)} rate=${g.rates.money.toFixed(2)} earned=${Math.round(g.state.stats.runEarned)} pw=${g.power.supply.toFixed(0)}/${g.power.demand.toFixed(0)} log=${g.logistics.ratio.toFixed(2)} b=${g.state.buildings.map(b => b.type.slice(0, 4) + b.level + ':' + b.status.slice(0, 4)).join(',')} emp=${g.state.employees.length} res=${JSON.stringify(Object.fromEntries(Object.entries(g.state.resources).map(([k, v]) => [k, Math.round(v)])))}`);
  }
  return { g, timeline };
}

describe('economy pacing (bot player)', () => {
  it('progresses through floors at a sensible pace', () => {
    const { g, timeline } = play(Number(env.BALANCE_HOURS ?? 4), 42);
    log('final', { floors: g.state.floors.length, earned: Math.round(g.state.stats.runEarned), buildings: g.state.buildings.length, emps: g.state.employees.length, research: g.state.research.length, mission: g.state.mainMission });
    expect(timeline.floor2).toBeLessThan(15 * 60);
    expect(timeline.floor3).toBeLessThan(70 * 60);
    expect(timeline.floor4).toBeLessThan(3 * 3600);
    expect(g.state.stats.runEarned).toBeGreaterThan(50000);
    // reconstruction should still be a later goal, not instant
    expect(timeline.floor2).toBeGreaterThan(60);
  }, 120000);

  it('reconstruction gives a faster second run', () => {
    const { g } = play(0.3, 7);
    g.state.stats.runEarned = 4e6;
    reconstruct(g);
    expect(g.mods.global).toBeGreaterThan(1.5);
  }, 60000);
});
