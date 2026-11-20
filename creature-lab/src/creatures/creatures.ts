import { BALANCE } from '../config/balance';
import { MUTATIONS } from '../config/mutations';
import { SPECIES_MAP } from '../config/species';
import type { Game } from '../game/Game';
import type { Creature, Genes, MutationId, Stats } from '../game/types';
import { expressedMutation, geneValue, randomGenes } from '../genetics/genetics';

export function speciesOf(c: Creature) {
  return SPECIES_MAP[c.species];
}

export function displayName(c: Creature): string {
  return c.nickname || speciesOf(c).name;
}

/** Stats from species base, growth profile, level, genes and mutation. */
export function statsOf(c: Creature): Stats {
  const s = speciesOf(c);
  const m = c.mutation ? MUTATIONS[c.mutation].stats : { hp: 1, atk: 1, def: 1, spd: 1 };
  const gene = (v: number) => 1 + (v / BALANCE.genes.max) * 0.3;
  const lv = (g: number) => 0.5 + (c.level * g) / 20;
  return {
    hp: Math.round((s.base.hp * lv(s.growth.hp) * gene((geneValue(c.genes.defense) + geneValue(c.genes.power)) / 2) + 10 + c.level * 2) * m.hp),
    atk: Math.round(s.base.atk * lv(s.growth.atk) * gene(geneValue(c.genes.power)) * m.atk) + 3,
    def: Math.round(s.base.def * lv(s.growth.def) * gene(geneValue(c.genes.defense)) * m.def) + 3,
    spd: Math.round(s.base.spd * lv(s.growth.spd) * gene(geneValue(c.genes.speed)) * m.spd) + 3,
  };
}

export const maxHp = (c: Creature) => statsOf(c).hp;

export function makeCreature(g: Game, species: string, level: number, opts: { genes?: Genes; mutation?: MutationId | null; origin?: Creature['origin']; generation?: number; parents?: [number, number] } = {}): Creature {
  const s = SPECIES_MAP[species];
  const quality = { common: 0, uncommon: 0.3, rare: 0.6, epic: 0.9, legendary: 1.2, mythic: 1.5 }[s.rarity];
  const genes = opts.genes ?? randomGenes(g.rng, s.element, quality);
  let mutation = opts.mutation !== undefined ? opts.mutation : expressedMutation(genes);
  if (opts.mutation === undefined && !mutation && opts.origin !== 'bred' && g.rng() < BALANCE.genes.wildMutation) {
    // rare wild mutant: make it genetically consistent (homozygous)
    const ids = Object.keys(MUTATIONS) as MutationId[];
    mutation = ids[Math.floor(g.rng() * ids.length)];
    genes.mutation = [mutation, mutation];
  }
  const c: Creature = {
    uid: g.state.nextUid++, species, level, xp: 0, hp: 0, genes, mutation, origin: opts.origin ?? 'wild',
    generation: opts.generation ?? 1, parents: opts.parents, caughtAt: Date.now(), history: [],
  };
  c.hp = maxHp(c);
  return c;
}

/** Adds XP, handles level-ups. Returns number of levels gained. */
export function gainXp(g: Game, c: Creature, xp: number): number {
  if (c.level >= BALANCE.maxLevel) return 0;
  c.xp += Math.round(xp);
  let ups = 0;
  while (c.level < BALANCE.maxLevel && c.xp >= BALANCE.xpForLevel(c.level)) {
    c.xp -= BALANCE.xpForLevel(c.level);
    const before = maxHp(c);
    c.level++;
    c.hp += maxHp(c) - before;
    ups++;
  }
  if (ups) g.bus.emit('levelup', { c, ups });
  return ups;
}
