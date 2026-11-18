import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import { RESOURCE_IDS } from '../config/resources';
import { tickAutoSell } from '../automation/automation';
import { tickBuildings } from '../buildings/buildings';
import { buyPrice, sell, tickMarket } from '../economy/market';
import { computeMods, type Mods } from '../economy/modifiers';
import { employeeCap, storageCap } from '../economy/storage';
import { refreshCandidates, tickEmployees } from '../employees/employees';
import { tickEvents } from '../events/events';
import { ensureDaily, tickMissions } from '../missions/missions';
import { upkeepOf } from '../production/levels';
import { tickProduction } from '../production/production';
import { Emitter } from '../utils/emitter';
import type { Rng } from '../utils/rng';
import { createState } from './state';
import type { ActionResult, Amounts, Employee, GameState, ItemId, ResourceId } from './types';

export const STEP = 0.1; // fixed simulation step in seconds

export interface OfflineReport {
  seconds: number;
  requested: number;
  gained: Amounts;
  earned: number;
  breakdowns: number;
  storageFull: ItemId[];
  powerShort: boolean;
  unpaid: boolean;
}

/**
 * The simulation. Pure logic: no rendering, no DOM. Rendering and UI observe
 * `state` and listen to `bus` events.
 */
export class Game {
  state!: GameState;
  readonly bus = new Emitter();
  rng: Rng;
  mods!: Mods;
  storageCap = 0;
  employeeCap = 0;
  staffMap = new Map<number, Employee[]>();
  power = { supply: 0, demand: 0, ratio: 1 };
  logistics = { cap: 0, demand: 0, ratio: 1 };
  rates = {} as Record<ResourceId, number>;
  offlineLog = { breakdowns: 0 };
  private acc = 0;
  private missionClock = 0;

  constructor(state?: GameState, rng: Rng = Math.random) {
    this.rng = rng;
    this.load(state ?? createState());
  }

  load(state: GameState): void {
    this.state = state;
    for (const r of RESOURCE_IDS) this.rates[r] = 0;
    this.rebuildStaffMap();
    this.refreshMods();
    ensureDaily(this);
    if (!state.candidates.length) refreshCandidates(this);
    this.bus.emit('loaded');
  }

  rebuildStaffMap(): void {
    this.staffMap.clear();
    const uids = new Set(this.state.buildings.map(b => b.uid));
    for (const e of this.state.employees) {
      if (e.assigned == null) continue;
      if (!uids.has(e.assigned)) { e.assigned = null; continue; }
      const list = this.staffMap.get(e.assigned) ?? [];
      list.push(e);
      this.staffMap.set(e.assigned, list);
    }
  }

  refreshMods(): void {
    this.mods = computeMods(this.state);
    this.storageCap = storageCap(this.state, this.mods);
    this.employeeCap = employeeCap(this.state);
  }

  /** Advance by real elapsed seconds using fixed steps. */
  update(dt: number): void {
    this.acc += Math.min(dt, 1);
    while (this.acc >= STEP) {
      this.step(STEP, false);
      this.acc -= STEP;
    }
  }

  upkeepPerSecond(): number {
    let u = 0;
    for (const b of this.state.buildings) {
      if (b.buildLeft > 0 || b.paused) continue;
      u += upkeepOf(BUILDING_MAP[b.type], b.level);
    }
    return u;
  }

  step(dt: number, offline: boolean): void {
    const s = this.state;
    const before = offline ? null : { ...s.resources };
    this.refreshMods();
    tickBuildings(this, dt, offline);
    tickProduction(this, dt);
    const salaries = tickEmployees(this, dt);
    const cost = (salaries + this.upkeepPerSecond()) * dt;
    if (s.resources.money >= cost) {
      s.resources.money -= cost;
      s.unpaid = false;
    } else {
      s.resources.money = 0;
      if (!s.unpaid) this.bus.emit('toast', { text: 'Kein Geld mehr! Gehälter offen: Produktion -50 %.', kind: 'warn' });
      s.unpaid = true;
    }
    tickAutoSell(this);
    tickMarket(s, dt, this.rng);
    if (!offline) tickEvents(this, dt);

    s.stats.playTime += dt;
    s.stats.runTime += dt;
    s.stats.historyClock += dt;
    if (s.stats.historyClock >= 60) {
      s.stats.history.push(Math.round(s.stats.historyAcc));
      if (s.stats.history.length > 30) s.stats.history.shift();
      s.stats.historyClock -= 60;
      s.stats.historyAcc = 0;
    }
    this.missionClock += dt;
    if (this.missionClock >= 1 || offline) {
      this.missionClock = 0;
      tickMissions(this);
      if (!offline) ensureDaily(this);
    }
    if (before) {
      const k = 1 - Math.exp(-dt / 4);
      for (const r of RESOURCE_IDS) this.rates[r] += ((s.resources[r] - before[r]) / dt - this.rates[r]) * k;
    }
  }

  /** Simulates time away from the game. Capped by the offline limit. */
  simulateOffline(seconds: number): OfflineReport {
    const s = this.state;
    const cap = this.mods.offlineHours * 3600;
    const total = Math.max(0, Math.min(seconds, cap));
    const before = { ...s.resources };
    const earnedBefore = s.stats.runEarned;
    this.offlineLog = { breakdowns: 0 };
    let powerShort = false, unpaid = false;
    const full = new Set<ItemId>();
    let t = 0;
    while (t < total) {
      const dt = Math.min(BALANCE.offline.step, total - t);
      this.step(dt, true);
      if (this.power.ratio < 0.95) powerShort = true;
      if (s.unpaid) unpaid = true;
      for (const b of s.buildings) {
        if (b.status === 'storage_full') {
          const out = BUILDING_MAP[b.type].recipe?.out ?? {};
          for (const r of Object.keys(out)) if (r !== 'rp' && r !== 'money') full.add(r as ItemId);
        }
      }
      t += dt;
    }
    const gained: Amounts = {};
    for (const r of RESOURCE_IDS) {
      const d = s.resources[r] - before[r];
      if (Math.abs(d) >= 0.5) gained[r] = d;
    }
    return { seconds: total, requested: seconds, gained, earned: s.stats.runEarned - earnedBefore,
      breakdowns: this.offlineLog.breakdowns, storageFull: [...full], powerShort, unpaid };
  }

  manualDig(): number {
    const s = this.state;
    const amount = BALANCE.manualOrePerTap * (1 + 0.5 * (s.floors.length - 1));
    const got = Math.max(0, Math.min(amount, this.storageCap - s.resources.ore));
    s.resources.ore += got;
    s.stats.manualOre += got > 0 ? 1 : 0;
    s.stats.produced.ore = (s.stats.produced.ore ?? 0) + got;
    this.bus.emit('dig', got);
    return got;
  }

  sellItem(item: ItemId, q: number): ActionResult {
    q = Math.floor(Math.min(q, this.state.resources[item]));
    if (q <= 0) return { ok: false, msg: 'Nichts zu verkaufen.' };
    const money = sell(this.state, item, q, this.mods.sellPrice);
    this.bus.emit('sold', { item, q, money });
    return { ok: true, msg: `${q} verkauft für ${Math.round(money).toLocaleString('de-DE')} $.` };
  }

  buyItem(item: ItemId, q: number): ActionResult {
    const s = this.state;
    const price = buyPrice(s, item);
    const space = Math.floor(this.storageCap - s.resources[item]);
    q = Math.min(q, space, Math.floor(s.resources.money / price));
    if (q <= 0) return { ok: false, msg: space <= 0 ? 'Lager voll.' : 'Nicht genug Geld.' };
    s.resources.money -= q * price;
    s.resources[item] += q;
    return { ok: true, msg: `${q} gekauft für ${Math.round(q * price).toLocaleString('de-DE')} $.` };
  }
}
