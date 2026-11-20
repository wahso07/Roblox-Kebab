import { BALANCE } from '../config/balance';
import { CAPSULES } from '../config/items';
import { RARITY_INFO } from '../config/rarity';
import { SPECIES_MAP } from '../config/species';
import type { Game } from '../game/Game';
import type { CapsuleId, Creature } from '../game/types';
import { maxHp } from '../creatures/creatures';
import { lab } from '../laboratory/lab';

/**
 * Catch probability: species base rate x rarity, raised by low HP, lowered by level,
 * multiplied by the capsule and lab bonus. Never guaranteed except near-certain cases.
 */
export function catchChance(g: Game, wild: Creature, capsule: CapsuleId): number {
  const s = SPECIES_MAP[wild.species];
  const hpRatio = Math.max(0, wild.hp) / maxHp(wild);
  const levelFactor = Math.max(0.4, 1 - wild.level * BALANCE.catch.levelPenalty);
  const mutFactor = wild.mutation ? 0.7 : 1;
  // a weakened creature is much easier to catch
  const weak = 0.55 + BALANCE.catch.hpWeight * (1 - hpRatio);
  let p = s.catchRate * RARITY_INFO[s.rarity].catchMult * 1.6 * weak * levelFactor * mutFactor;
  p *= CAPSULES[capsule].mult * (1 + lab.catchBonus(g.state));
  return Math.max(BALANCE.catch.min, Math.min(BALANCE.catch.max, p));
}

export interface CatchResult { success: boolean; shakes: number; chance: number }

export function attemptCatch(g: Game, wild: Creature, capsule: CapsuleId): CatchResult | null {
  if (g.state.capsules[capsule] <= 0) return null;
  g.state.capsules[capsule]--;
  const chance = catchChance(g, wild, capsule);
  // three shake checks; success needs all three
  const per = Math.cbrt(chance);
  let shakes = 0;
  for (let i = 0; i < 3; i++) { if (g.rng() < per) shakes++; else break; }
  const success = shakes === 3;
  if (!success) g.state.stats.failedCatches++;
  return { success, shakes, chance };
}
