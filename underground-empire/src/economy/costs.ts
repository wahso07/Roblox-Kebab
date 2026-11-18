import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import type { Amounts, Building, GameState, ResourceId } from '../game/types';

export function scale(a: Amounts, k: number): Amounts {
  const out: Amounts = {};
  for (const [r, v] of Object.entries(a) as [ResourceId, number][]) out[r] = Math.ceil(v * k);
  return out;
}

export function canAfford(s: GameState, cost: Amounts): boolean {
  for (const [r, v] of Object.entries(cost) as [ResourceId, number][]) if ((s.resources[r] ?? 0) < v - 1e-9) return false;
  return true;
}

export function missing(s: GameState, cost: Amounts): Amounts {
  const out: Amounts = {};
  for (const [r, v] of Object.entries(cost) as [ResourceId, number][]) {
    const have = s.resources[r] ?? 0;
    if (have < v) out[r] = v - have;
  }
  return out;
}

export function pay(s: GameState, cost: Amounts): boolean {
  if (!canAfford(s, cost)) return false;
  for (const [r, v] of Object.entries(cost) as [ResourceId, number][]) s.resources[r] -= v;
  return true;
}

export function grant(s: GameState, a: Amounts, countAsEarned = true): void {
  for (const [r, v] of Object.entries(a) as [ResourceId, number][]) {
    if (!v) continue;
    s.resources[r] += v;
    if (r === 'money' && countAsEarned) { s.stats.runEarned += v; s.stats.totalEarned += v; }
  }
}

export function countOfType(s: GameState, type: string): number {
  return s.buildings.filter(b => b.type === type).length;
}

export function buildCost(s: GameState, type: string): Amounts {
  const d = BUILDING_MAP[type];
  return scale(d.cost, Math.pow(d.costGrowth, countOfType(s, type)));
}

export function upgradeCost(b: Building): Amounts {
  const d = BUILDING_MAP[b.type];
  return scale(d.cost, 0.8 * Math.pow(BALANCE.level.costGrowth, b.level));
}

function grow(base: Amounts, moneyGrowth: number, matGrowth: number, n: number): Amounts {
  const out: Amounts = {};
  for (const [r, v] of Object.entries(base) as [ResourceId, number][]) out[r] = Math.ceil(v * Math.pow(r === 'money' ? moneyGrowth : matGrowth, n));
  return out;
}

export function elevatorCost(level: number): Amounts {
  const e = BALANCE.elevator;
  return grow(e.cost, e.costGrowth, e.materialGrowth, level - 1);
}

export function conveyorCost(level: number): Amounts {
  const c = BALANCE.conveyor;
  return grow(c.cost, c.costGrowth, c.materialGrowth, level);
}

export function repairCost(b: Building): number {
  const d = BUILDING_MAP[b.type];
  return Math.ceil((d.cost.money ?? 100) * BALANCE.breakdown.repairCostFactor * (1 + 0.3 * (b.level - 1)));
}
