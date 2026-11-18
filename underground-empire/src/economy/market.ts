import { BALANCE } from '../config/balance';
import { RESOURCES } from '../config/resources';
import type { GameState, ItemId } from '../game/types';
import type { Rng } from '../utils/rng';

function shortageMult(s: GameState, item: ItemId): number {
  return s.events.some(e => e.type === 'shortage' && e.item === item) ? 1.8 : 1;
}

/** Current unit sell price of an item. */
export function sellPrice(s: GameState, item: ItemId, priceMult = 1): number {
  const r = RESOURCES[item];
  const mk = s.market[item];
  return (r.base * mk.trend * shortageMult(s, item) * priceMult) / (1 + mk.pressure);
}

export function buyPrice(s: GameState, item: ItemId): number {
  const r = RESOURCES[item];
  const mk = s.market[item];
  return r.base * mk.trend * shortageMult(s, item) * BALANCE.market.buyMarkup * (1 + mk.pressure * 0.25);
}

/**
 * Revenue for selling q units, integrating the price drop caused by market pressure:
 * price(p) = base*trend/(1+p), each unit adds 1/depth pressure.
 */
export function quoteSell(s: GameState, item: ItemId, q: number, priceMult = 1): number {
  if (q <= 0) return 0;
  const r = RESOURCES[item];
  const mk = s.market[item];
  const p0 = mk.pressure;
  const p1 = p0 + q / r.depth;
  return r.base * mk.trend * shortageMult(s, item) * priceMult * r.depth * Math.log((1 + p1) / (1 + p0));
}

/** Executes a sale. Returns money earned. */
export function sell(s: GameState, item: ItemId, q: number, priceMult = 1): number {
  q = Math.min(q, s.resources[item]);
  if (q <= 0) return 0;
  const money = quoteSell(s, item, q, priceMult);
  s.resources[item] -= q;
  s.market[item].pressure += q / RESOURCES[item].depth;
  s.resources.money += money;
  s.stats.runEarned += money;
  s.stats.totalEarned += money;
  s.stats.historyAcc += money;
  s.stats.sold[item] = (s.stats.sold[item] ?? 0) + q;
  return money;
}

export function tickMarket(s: GameState, dt: number, rng: Rng): void {
  const k = Math.exp(-dt / BALANCE.market.decaySeconds);
  for (const item of Object.keys(s.market) as ItemId[]) {
    const mk = s.market[item];
    mk.pressure *= k;
    if (mk.pressure < 1e-4) mk.pressure = 0;
    mk.trend += (rng() - 0.5) * 2 * BALANCE.market.trendVolatility * Math.sqrt(dt) - (mk.trend - 1) * dt * BALANCE.market.trendRevert;
    mk.trend = Math.min(BALANCE.market.trendMax, Math.max(BALANCE.market.trendMin, mk.trend));
  }
}
