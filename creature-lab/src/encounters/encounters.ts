import { BIOMES } from '../config/biomes';
import { RARITY_INFO } from '../config/rarity';
import { SPECIES } from '../config/species';
import type { BiomeId, SpeciesDef, TimeOfDay, Zone } from '../game/types';
import type { Rng } from '../utils/rng';

/**
 * Encounter rarity: picks a species for a spawn spot. Probability = rarity weight
 * (50/25/15/7/2.5/0.5) split among matching species, filtered by zone and time of day.
 * Later evolution stages appear less often in the wild.
 */
export function pickWildSpecies(biome: BiomeId, zone: Zone, time: TimeOfDay, rng: Rng): SpeciesDef | null {
  const pool = SPECIES.filter(s => s.biome === biome && (s.zone === zone || s.zone === 'any' || zone === 'any') && (!s.time || s.time === time));
  if (!pool.length) return null;
  const byRarity = new Map<string, SpeciesDef[]>();
  for (const s of pool) byRarity.set(s.rarity, [...(byRarity.get(s.rarity) ?? []), s]);
  const weights: [SpeciesDef, number][] = [];
  for (const [r, list] of byRarity) {
    for (const s of list) weights.push([s, (RARITY_INFO[r as SpeciesDef['rarity']].encounter / list.length) * (s.stage === 3 && s.family !== s.id ? 0.5 : 1)]);
  }
  const total = weights.reduce((a, [, w]) => a + w, 0);
  let x = rng() * total;
  for (const [s, w] of weights) { x -= w; if (x <= 0) return s; }
  return weights[weights.length - 1][0];
}

export function wildLevel(biome: BiomeId, species: SpeciesDef, rng: Rng): number {
  const [lo, hi] = BIOMES[biome].levels;
  const stageBonus = (species.stage - 1) * 4 + (species.rarity === 'legendary' || species.rarity === 'mythic' ? 6 : 0);
  return Math.max(1, Math.round(lo + rng() * (hi - lo) + stageBonus));
}
