import { ABILITIES, type AbilityDef } from '../config/abilities';
import { BALANCE } from '../config/balance';
import { typeMult } from '../config/elements';
import { RARITY_INFO } from '../config/rarity';
import { SPECIES_MAP } from '../config/species';
import type { Game } from '../game/Game';
import type { Creature, Element } from '../game/types';
import { displayName, gainXp, maxHp, statsOf } from '../creatures/creatures';
import { secondaryElement } from '../genetics/genetics';

interface Buffs { guard: number; focus: number; weaken: number }
export interface Fighter { c: Creature; buffs: Buffs }
export type Side = 'player' | 'foe';
export interface BattleEvent {
  actor: Side;
  ability: string;
  text: string;
  damage?: number;
  heal?: number;
  mult?: number;
  crit?: boolean;
  miss?: boolean;
  fainted?: Side;
}

const fresh = (c: Creature): Fighter => ({ c, buffs: { guard: 0, focus: 0, weaken: 0 } });

/**
 * Lightweight turn-based battle: your lead creature vs a wild creature (or a trainer's team).
 * Elements, speed order, buffs and abilities matter; collecting stays the main focus.
 */
export class Battle {
  player: Fighter;
  foe: Fighter;
  foeQueue: Creature[];
  over: null | 'won' | 'lost' | 'fled' | 'caught' = null;
  trainer?: string;
  participants = new Set<number>();
  log: string[] = [];

  constructor(private g: Game, foe: Creature, opts: { trainer?: string; queue?: Creature[] } = {}) {
    const lead = this.firstReady();
    this.player = fresh(lead ?? g.state.creatures[0]);
    this.participants.add(this.player.c.uid);
    this.foe = fresh(foe);
    this.foeQueue = opts.queue ?? [];
    this.trainer = opts.trainer;
  }

  firstReady(): Creature | undefined {
    const s = this.g.state;
    return s.team.map(id => s.creatures.find(c => c.uid === id)).find(c => c && c.hp > 0) as Creature | undefined;
  }

  canFight(): boolean {
    return this.player.c.hp > 0;
  }

  private elements(c: Creature): Element[] {
    const sp = SPECIES_MAP[c.species];
    const sec = secondaryElement(c.genes, sp.element);
    return sec ? [sp.element, sec] : [sp.element];
  }

  private damage(att: Fighter, def: Fighter, ab: AbilityDef): { dmg: number; mult: number; crit: boolean } {
    const a = statsOf(att.c), d = statsOf(def.c);
    const atk = a.atk * (att.buffs.focus > 0 ? 1.5 : 1);
    const dfn = d.def * (def.buffs.guard > 0 ? 1.5 : 1) * (def.buffs.weaken > 0 ? 0.7 : 1);
    let mult = 1;
    if (ab.element !== 'neutral') for (const e of this.elements(def.c)) mult *= typeMult(ab.element, e);
    const stab = ab.element !== 'neutral' && this.elements(att.c).includes(ab.element) ? 1.25 : 1;
    const crit = this.g.rng() < 0.06;
    const base = ((2 * att.c.level) / 5 + 2) * ab.power * (atk / Math.max(1, dfn)) / 50 + 2;
    const dmg = Math.max(1, Math.round(base * mult * stab * (0.85 + this.g.rng() * 0.15) * (crit ? 1.5 : 1)));
    return { dmg, mult, crit };
  }

  private act(side: Side, abilityId: string): BattleEvent {
    const me = side === 'player' ? this.player : this.foe;
    const other = side === 'player' ? this.foe : this.player;
    const ab = ABILITIES[abilityId];
    const name = displayName(me.c);
    if (this.g.rng() > ab.acc) return { actor: side, ability: ab.id, text: `${name} setzt ${ab.name} ein … daneben!`, miss: true };
    const ev: BattleEvent = { actor: side, ability: ab.id, text: '' };
    if (ab.effect === 'heal') {
      const heal = Math.round(maxHp(me.c) * 0.35);
      me.c.hp = Math.min(maxHp(me.c), me.c.hp + heal);
      ev.heal = heal;
      ev.text = `${name} setzt ${ab.name} ein und heilt ${heal} KP.`;
      return ev;
    }
    if (ab.effect === 'guard') { me.buffs.guard = 3; ev.text = `${name} geht in Abwehrhaltung.`; return ev; }
    if (ab.effect === 'focus') { me.buffs.focus = 3; ev.text = `${name} konzentriert sich.`; return ev; }
    const r = this.damage(me, other, ab);
    other.c.hp = Math.max(0, other.c.hp - r.dmg);
    if (ab.effect === 'weaken') other.buffs.weaken = 3;
    ev.damage = r.dmg; ev.mult = r.mult; ev.crit = r.crit;
    ev.text = `${name} setzt ${ab.name} ein: ${r.dmg} Schaden${r.mult > 1 ? ' – sehr effektiv!' : r.mult < 1 ? ' – nicht sehr effektiv.' : '.'}${r.crit ? ' Volltreffer!' : ''}`;
    if (other.c.hp <= 0) ev.fainted = side === 'player' ? 'foe' : 'player';
    return ev;
  }

  private foeAbility(): string {
    const list = SPECIES_MAP[this.foe.c.species].abilities;
    if (this.foe.c.hp < maxHp(this.foe.c) * 0.35 && list.includes('wurzelkraft') && this.g.rng() < 0.5) return 'wurzelkraft';
    const dmg = list.filter(a => ABILITIES[a].power > 0);
    const pool = dmg.length && this.g.rng() < 0.85 ? dmg : list;
    return pool[Math.floor(this.g.rng() * pool.length)] ?? 'rempler';
  }

  private tickBuffs() {
    for (const f of [this.player, this.foe]) for (const k of ['guard', 'focus', 'weaken'] as const) if (f.buffs[k] > 0) f.buffs[k]--;
  }

  /** Player uses an ability; foe answers. Order by speed. */
  turn(abilityId: string): BattleEvent[] {
    if (this.over) return [];
    const events: BattleEvent[] = [];
    const ps = statsOf(this.player.c).spd, fs = statsOf(this.foe.c).spd;
    const playerFirst = ps > fs || (ps === fs && this.g.rng() < 0.5);
    const order: Side[] = playerFirst ? ['player', 'foe'] : ['foe', 'player'];
    for (const side of order) {
      if (this.over) break;
      const ev = this.act(side, side === 'player' ? abilityId : this.foeAbility());
      events.push(ev);
      if (ev.fainted) { this.handleFaint(ev.fainted, events); break; }
    }
    this.tickBuffs();
    return events;
  }

  /** Foe gets a free move (after switching or a failed catch). */
  foeMove(): BattleEvent[] {
    if (this.over) return [];
    const ev = this.act('foe', this.foeAbility());
    const events = [ev];
    if (ev.fainted) this.handleFaint(ev.fainted, events);
    this.tickBuffs();
    return events;
  }

  switchTo(uid: number): BattleEvent[] {
    const c = this.g.state.creatures.find(x => x.uid === uid);
    if (!c || c.hp <= 0 || c.uid === this.player.c.uid) return [];
    this.player = fresh(c);
    this.participants.add(c.uid);
    const events: BattleEvent[] = [{ actor: 'player', ability: 'switch', text: `Los, ${displayName(c)}!` }];
    return events.concat(this.foeMove());
  }

  tryFlee(): boolean {
    if (this.trainer) return false;
    const p = statsOf(this.player.c).spd, f = statsOf(this.foe.c).spd;
    const ok = this.g.rng() < Math.min(0.95, 0.55 + (p - f) / 100);
    if (ok) this.over = 'fled';
    return ok;
  }

  private handleFaint(side: Side, events: BattleEvent[]) {
    if (side === 'foe') {
      if (this.foeQueue.length) {
        this.reward(false);
        this.foe = fresh(this.foeQueue.shift()!);
        events.push({ actor: 'foe', ability: 'switch', text: `Der Gegner schickt ${displayName(this.foe.c)}!` });
        return;
      }
      this.over = 'won';
      this.reward(true);
      return;
    }
    const next = this.firstReady();
    if (next) {
      events.push({ actor: 'player', ability: 'faint', text: `${displayName(this.player.c)} ist erschöpft. ${displayName(next)} übernimmt!` });
      this.player = fresh(next);
      this.participants.add(next.uid);
    } else this.over = 'lost';
  }

  /** XP for every creature that fought, plus credits / samples / materials. */
  rewardSummary = { xp: 0, credits: 0, samples: 0, materials: 0 };
  private reward(final: boolean) {
    const s = this.g.state;
    const sp = SPECIES_MAP[this.foe.c.species];
    const xp = Math.round(RARITY_INFO[sp.rarity].xp * (0.6 + this.foe.c.level / 6));
    for (const uid of this.participants) {
      const c = s.creatures.find(x => x.uid === uid);
      if (c && c.hp > 0) gainXp(this.g, c, xp);
    }
    this.rewardSummary.xp += xp;
    const credits = Math.round(BALANCE.rewards.battleCredits * (1 + this.foe.c.level / 5) * (this.trainer ? 2 : 1));
    s.resources.credits += credits;
    this.rewardSummary.credits += credits;
    if (this.g.rng() < 0.4) { s.resources.samples += 1; this.rewardSummary.samples += 1; }
    if (this.g.rng() < 0.18 + (this.trainer ? 0.3 : 0)) { s.resources.materials += 1; this.rewardSummary.materials += 1; }
    if (final) {
      s.stats.battlesWon++;
      this.g.addResearcherXp(15 + this.foe.c.level);
      this.g.addRp(2);
    }
  }
}
