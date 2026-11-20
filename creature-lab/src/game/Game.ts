import { BALANCE } from '../config/balance';
import { RARITY_INFO } from '../config/rarity';
import { SPECIES_MAP } from '../config/species';
import { hatchReady } from '../breeding/breeding';
import { addCreature, markSeen } from '../collection/collection';
import { makeCreature, maxHp } from '../creatures/creatures';
import { lab } from '../laboratory/lab';
import { ensureDaily, mainDone, tickAchievements } from '../missions/missions';
import { Emitter } from '../utils/emitter';
import type { Rng } from '../utils/rng';
import { createState } from './state';
import type { ActionResult, BiomeId, Creature, GameState, TimeOfDay } from './types';

/**
 * Simulation root. Pure logic (no DOM / rendering). The world scene and the UI
 * observe `state` and react to `bus` events.
 */
export class Game {
  state!: GameState;
  readonly bus = new Emitter();
  rng: Rng;
  inBattle = false;
  private secAcc = 0;
  private mainReadyNotified = false;

  constructor(state?: GameState, rng: Rng = Math.random) {
    this.rng = rng;
    this.load(state ?? createState());
  }

  load(s: GameState) {
    this.state = s;
    ensureDaily(this);
    this.bus.emit('loaded');
  }

  timeOfDay(): TimeOfDay {
    const m = this.state.clock;
    return m >= 6 * 60 && m < 20 * 60 ? 'day' : 'night';
  }

  /** 0 (full day) .. 1 (deep night) */
  darkness(): number {
    const h = this.state.clock / 60;
    if (h >= 7 && h < 18.5) return 0;
    if (h >= 18.5 && h < 21) return (h - 18.5) / 2.5;
    if (h >= 21 || h < 5) return 1;
    return 1 - (h - 5) / 2; // dawn 5..7
  }

  addRp(n: number) {
    this.state.resources.rp += Math.max(1, Math.round(n * lab.rpMult(this.state)));
  }

  addResearcherXp(n: number) {
    const r = this.state.researcher;
    if (r.level >= BALANCE.researcherMax) return;
    r.xp += Math.round(n);
    while (r.level < BALANCE.researcherMax && r.xp >= BALANCE.researcherXp(r.level)) {
      r.xp -= BALANCE.researcherXp(r.level);
      r.level++;
      this.state.resources.credits += 50 * r.level;
      this.bus.emit('researcherLevel', r.level);
    }
  }

  /** Starts a new run with a chosen starter. */
  startNew(starter: string) {
    const c = makeCreature(this, starter, 5, { origin: 'starter', mutation: null });
    c.history.push({ type: 'starter', at: Date.now() });
    markSeen(this, starter);
    addCreature(this, c);
    this.state.started = true;
  }

  /** Called when a capsule succeeds. */
  completeCatch(wild: Creature, biome: BiomeId): ActionResult {
    const s = this.state;
    wild.caughtIn = biome;
    wild.caughtAt = Date.now();
    wild.history.push({ type: 'caught', at: Date.now(), note: biome });
    const r = addCreature(this, wild);
    if (!r.ok) return r;
    const sp = SPECIES_MAP[wild.species];
    const info = RARITY_INFO[sp.rarity];
    s.stats.caught++;
    if (['rare', 'epic', 'legendary', 'mythic'].includes(sp.rarity)) s.stats.rareCaught++;
    s.resources.samples += info.samples;
    this.addRp(3 + info.samples * 2);
    this.addResearcherXp(info.xp);
    return { ok: true, msg: `${sp.name} gefangen! +${info.samples} Genproben` };
  }

  tick(dt: number) {
    const s = this.state;
    s.stats.playTime += dt;
    s.clock = (s.clock + (dt * 1440) / BALANCE.dayLength) % 1440;
    if (!this.inBattle) {
      for (const c of s.creatures) {
        const m = maxHp(c);
        if (c.hp < m) c.hp = Math.min(m, c.hp + m * BALANCE.regenPerSec * dt);
      }
    }
    this.secAcc += dt;
    if (this.secAcc >= 1) {
      this.secAcc = 0;
      hatchReady(this);
      ensureDaily(this);
      tickAchievements(this);
      const ready = mainDone(s);
      if (ready && !this.mainReadyNotified) this.bus.emit('mainReady');
      this.mainReadyNotified = ready;
    }
  }
}
