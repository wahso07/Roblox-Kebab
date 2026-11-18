import { describe, expect, it } from 'vitest';
import { Game } from '../src/game/Game';
import { createState } from '../src/game/state';
import { place, upgrade, demolish, checkSlot } from '../src/buildings/buildings';
import { hire, assign, refreshCandidates } from '../src/employees/employees';
import { doResearch } from '../src/research/research';
import { unlockFloor, expandFloor, reconstruct, prestigeGain, buyPerk } from '../src/progression/progression';
import { upgradeElevator, setAutoSell } from '../src/automation/automation';
import { spawnEvent, resolveEvent } from '../src/events/events';
import { claimMain, currentMain } from '../src/missions/missions';
import { loadGame, saveGame, exportSave, importSave, parseEnvelope, serialize, SAVE_KEY, BACKUP_KEY, type KV } from '../src/save/save';
import { seeded } from '../src/utils/rng';
import { quoteSell } from '../src/economy/market';

function newGame(seed = 1) {
  return new Game(createState(0), seeded(seed));
}
function run(g: Game, seconds: number) {
  for (let t = 0; t < seconds; t += 0.1) g.step(0.1, false);
}
function memKV(): KV & { data: Map<string, string> } {
  const data = new Map<string, string>();
  return { data, getItem: k => data.get(k) ?? null, setItem: (k, v) => void data.set(k, v), removeItem: k => void data.delete(k) };
}
function finishConstruction(g: Game) {
  for (const b of g.state.buildings) b.buildLeft = 0;
}

describe('construction', () => {
  it('validates placement and charges resources', () => {
    const g = newGame();
    const money = g.state.resources.money;
    expect(checkSlot(g, 'power_station', 1, 0).ok).toBe(false); // needs floor -2
    expect(place(g, 'generator', 1, 0).ok).toBe(true);
    expect(g.state.resources.money).toBe(money - 60);
    expect(place(g, 'mine', 1, 0).ok).toBe(false); // occupied
    expect(place(g, 'mine', 1, 99).ok).toBe(false); // out of bounds
    expect(g.state.buildings[0].buildLeft).toBeGreaterThan(0);
    run(g, 5);
    expect(g.state.buildings[0].buildLeft).toBe(0);
  });

  it('upgrades and demolishes', () => {
    const g = newGame();
    g.state.resources.money = 1e6;
    place(g, 'mine', 1, 0);
    finishConstruction(g);
    const uid = g.state.buildings[0].uid;
    expect(upgrade(g, uid).ok).toBe(true);
    expect(g.state.buildings[0].level).toBe(2);
    expect(demolish(g, uid).ok).toBe(true);
    expect(g.state.buildings.length).toBe(0);
  });
});

describe('production chain', () => {
  it('mine -> ore processing -> metal, with power', () => {
    const g = newGame();
    g.state.resources.money = 10000;
    place(g, 'generator', 1, 0);
    place(g, 'mine', 1, 1);
    place(g, 'mine', 1, 2);
    place(g, 'ore_processing', 1, 3);
    finishConstruction(g);
    run(g, 60);
    expect(g.state.stats.produced.ore).toBeGreaterThan(10);
    expect(g.state.stats.produced.metal).toBeGreaterThan(2);
  });

  it('stops without electricity', () => {
    const g = newGame();
    place(g, 'mine', 1, 0);
    finishConstruction(g);
    run(g, 30);
    expect(g.state.stats.produced.ore ?? 0).toBe(0);
    expect(g.power.ratio).toBe(0);
  });

  it('slows down when power is insufficient', () => {
    const g = newGame();
    g.state.resources.money = 1e5;
    place(g, 'generator', 1, 0);
    for (let i = 1; i < 6; i++) place(g, 'mine', 1, i); // 15 demand vs 10 supply
    finishConstruction(g);
    run(g, 5);
    expect(g.power.ratio).toBeLessThan(1);
    expect(g.power.ratio).toBeGreaterThan(0.5);
  });

  it('stops at the storage limit', () => {
    const g = newGame();
    g.state.resources.money = 1e5;
    place(g, 'generator', 1, 0);
    place(g, 'mine', 1, 1);
    finishConstruction(g);
    g.state.resources.ore = g.storageCap;
    run(g, 10);
    expect(g.state.resources.ore).toBeLessThanOrEqual(g.storageCap);
    expect(g.state.buildings[1].status).toBe('storage_full');
  });

  it('stops without inputs', () => {
    const g = newGame();
    g.state.resources.money = 1e5;
    place(g, 'generator', 1, 0);
    place(g, 'ore_processing', 1, 1);
    finishConstruction(g);
    run(g, 10);
    expect(g.state.buildings[1].status).toBe('no_input');
  });

  it('elevator capacity limits deeper floors', () => {
    const g = newGame();
    g.state.resources.money = 1e6;
    g.state.resources.metal = 1000;
    expect(unlockFloor(g).ok).toBe(true);
    g.state.floors[1].slots = 12;
    for (let i = 0; i < 6; i++) place(g, 'generator', 1, i);
    g.state.research.push('a1', 'a3', 'a4', 'a5', 'm1', 'm2');
    g.state.resources.components = 1000;
    g.state.resources.metal = 5000;
    g.state.resources.fuel = 100;
    for (let i = 0; i < 6; i++) place(g, 'deep_drill', 2, i * 2);
    finishConstruction(g);
    for (const b of g.state.buildings) if (b.type === 'generator') b.level = 8;
    run(g, 3);
    expect(g.logistics.ratio).toBeLessThan(1);
    const before = g.logistics.cap;
    expect(upgradeElevator(g).ok).toBe(true);
    run(g, 1);
    expect(g.logistics.cap).toBeGreaterThan(before);
  });
});

describe('employees', () => {
  it('hire and assign increases efficiency', () => {
    const g = newGame();
    g.state.resources.money = 1e5;
    place(g, 'generator', 1, 0);
    place(g, 'mine', 1, 1);
    finishConstruction(g);
    run(g, 2);
    const before = g.state.buildings[1].efficiency;
    refreshCandidates(g);
    const c = g.state.candidates.find(e => e.job === 'worker')!;
    expect(hire(g, c.id).ok).toBe(true);
    expect(assign(g, c.id, g.state.buildings[1].uid).ok).toBe(true);
    run(g, 2);
    expect(g.state.buildings[1].efficiency).toBeGreaterThan(before * 2);
  });

  it('pays salaries and goes unpaid when broke', () => {
    const g = newGame();
    refreshCandidates(g);
    g.state.resources.money = 1000;
    hire(g, g.state.candidates[0].id);
    g.state.resources.money = 0.01;
    run(g, 2);
    expect(g.state.unpaid).toBe(true);
  });
});

describe('research, floors, prestige', () => {
  it('research applies modifiers', () => {
    const g = newGame();
    g.state.resources.rp = 100;
    g.state.resources.money = 1e5;
    expect(doResearch(g, 'm2').ok).toBe(false); // needs m1
    expect(doResearch(g, 'm1').ok).toBe(true);
    expect(g.mods.prod.resource).toBeCloseTo(1.25);
    expect(doResearch(g, 'm2').ok).toBe(true);
  });

  it('floor unlocks and expansion', () => {
    const g = newGame();
    expect(unlockFloor(g).ok).toBe(false);
    g.state.resources.money = 1e5; g.state.resources.metal = 100;
    expect(unlockFloor(g).ok).toBe(true);
    expect(g.state.floors.length).toBe(2);
    const slots = g.state.floors[0].slots;
    expect(expandFloor(g, 1).ok).toBe(true);
    expect(g.state.floors[0].slots).toBe(slots + 1);
  });

  it('reconstruction keeps prestige and achievements, resets facility', () => {
    const g = newGame();
    g.state.stats.runEarned = 4e6;
    g.state.stats.totalEarned = 4e6;
    g.state.achievements.push('first_build');
    g.state.resources.money = 1e6;
    place(g, 'generator', 1, 0);
    const gain = prestigeGain(g);
    expect(gain).toBe(20);
    expect(reconstruct(g).ok).toBe(true);
    expect(g.state.buildings.length).toBe(0);
    expect(g.state.prestige.blueprints).toBe(20);
    expect(g.state.achievements).toContain('first_build');
    expect(g.mods.global).toBeGreaterThan(1.5);
    expect(buyPerk(g, 'seed').ok).toBe(true);
  });
});

describe('market, events, missions', () => {
  it('selling pushes the price down', () => {
    const g = newGame();
    const small = quoteSell(g.state, 'metal', 1);
    const big = quoteSell(g.state, 'metal', 500) / 500;
    expect(big).toBeLessThan(small);
    g.state.resources.metal = 50;
    expect(g.sellItem('metal', 50).ok).toBe(true);
    expect(g.state.resources.money).toBeGreaterThan(250);
  });

  it('auto-sell after research', () => {
    const g = newGame();
    g.state.research.push('a2');
    g.refreshMods();
    g.state.resources.metal = 100;
    expect(setAutoSell(g, 'metal', true, 10).ok).toBe(true);
    run(g, 0.2);
    expect(g.state.resources.metal).toBeLessThanOrEqual(10.01);
  });

  it('special order can be fulfilled', () => {
    const g = newGame();
    g.state.stats.produced.metal = 10;
    const ev = spawnEvent(g, 'special_order')!;
    g.state.resources[ev.item!] = 100000;
    const r = resolveEvent(g, ev.id, 'deliver');
    expect(r.ok).toBe(true);
    expect(g.state.stats.ordersDone).toBe(1);
  });

  it('main mission chain advances', () => {
    const g = newGame();
    expect(currentMain(g.state).goal.kind).toBe('manual');
    for (let i = 0; i < 5; i++) g.manualDig();
    run(g, 1.1);
    expect(g.state.mainClaimable).toBe(true);
    expect(claimMain(g).ok).toBe(true);
    expect(g.state.mainMission).toBe(1);
  });
});

describe('offline progression', () => {
  it('produces while away, respects caps and storage', () => {
    const g = newGame();
    g.state.resources.money = 1e5;
    place(g, 'generator', 1, 0);
    place(g, 'mine', 1, 1);
    finishConstruction(g);
    const rep = g.simulateOffline(3600);
    expect(rep.seconds).toBe(3600);
    expect(g.state.resources.ore).toBeLessThanOrEqual(g.storageCap);
    expect(rep.storageFull.includes('ore') || rep.breakdowns > 0).toBe(true);
    expect(g.state.buildings.every(b => !b.broken || b.repairLeft > 0)).toBe(true);
    const rep2 = g.simulateOffline(100 * 3600);
    expect(rep2.seconds).toBe(4 * 3600); // capped
  });
});

describe('save system', () => {
  it('round-trips through save/load and export/import', () => {
    const g = newGame();
    g.state.resources.money = 12345;
    place(g, 'generator', 1, 0);
    const kv = memKV();
    expect(saveGame(kv, g.state)).toBe(true);
    const loaded = loadGame(kv);
    expect(loaded.source).toBe('main');
    expect(loaded.state.resources.money).toBe(g.state.resources.money);
    expect(loaded.state.buildings.length).toBe(1);
    const code = exportSave(g.state);
    expect(importSave(code).buildings.length).toBe(1);
  });

  it('falls back to backup when the main save is corrupted', () => {
    const g = newGame();
    const kv = memKV();
    saveGame(kv, g.state);
    g.state.resources.money = 999;
    saveGame(kv, g.state);
    kv.setItem(SAVE_KEY, kv.getItem(SAVE_KEY)!.replace('"money":999', '"money":999999'));
    const r = loadGame(kv);
    expect(r.source).toBe('backup');
    expect(kv.getItem(BACKUP_KEY)).not.toBeNull();
  });

  it('rejects garbage and migrates old versions', () => {
    expect(() => importSave('hello')).toThrow();
    const g = newGame();
    const old: any = JSON.parse(JSON.stringify(g.state));
    delete old.conveyorLevel;
    delete old.autoSell;
    const env = JSON.stringify({ v: 1, t: 0, sum: 'x', data: old });
    const s = parseEnvelope(env);
    expect(s.conveyorLevel).toBe(0);
    expect(s.autoSell.metal.keep).toBe(50);
    expect(s.version).toBe(2);
    expect(parseEnvelope(serialize(s)).version).toBe(2);
  });
});
