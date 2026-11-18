import { BALANCE } from '../config/balance';
import { ITEM_IDS } from '../config/resources';
import type { Game } from '../game/Game';
import type { ActionResult, ItemId } from '../game/types';
import { canAfford, conveyorCost, elevatorCost, pay } from '../economy/costs';
import { sell } from '../economy/market';

export function upgradeElevator(g: Game): ActionResult {
  const s = g.state;
  if (s.elevatorLevel >= BALANCE.elevator.maxLevel) return { ok: false, msg: 'Elevator at max level.' };
  const cost = elevatorCost(s.elevatorLevel);
  if (!pay(s, cost)) return { ok: false, msg: 'Not enough resources.' };
  s.elevatorLevel++;
  s.stats.upgrades++;
  g.bus.emit('elevator', s.elevatorLevel);
  return { ok: true, msg: `Elevator upgraded to level ${s.elevatorLevel}.` };
}

export function upgradeConveyor(g: Game): ActionResult {
  const s = g.state;
  if (s.floors.length < 2) return { ok: false, msg: 'Conveyor systems need floor -2.' };
  if (s.conveyorLevel >= BALANCE.conveyor.maxLevel) return { ok: false, msg: 'Conveyors at max level.' };
  const cost = conveyorCost(s.conveyorLevel);
  if (!canAfford(s, cost)) return { ok: false, msg: 'Not enough resources.' };
  pay(s, cost);
  s.conveyorLevel++;
  s.stats.upgrades++;
  g.bus.emit('conveyor', s.conveyorLevel);
  return { ok: true, msg: `Conveyor belts upgraded to level ${s.conveyorLevel}.` };
}

export function setAutoSell(g: Game, item: ItemId, on: boolean, keep?: number): ActionResult {
  if (!g.mods.autoSell) return { ok: false, msg: 'Research Market Automation first.' };
  const rule = g.state.autoSell[item];
  rule.on = on;
  if (keep !== undefined && isFinite(keep)) rule.keep = Math.max(0, Math.floor(keep));
  return { ok: true };
}

/** Sells everything above the configured stock level. */
export function tickAutoSell(g: Game): number {
  if (!g.mods.autoSell) return 0;
  let earned = 0;
  for (const item of ITEM_IDS) {
    const rule = g.state.autoSell[item];
    if (!rule.on) continue;
    const extra = Math.floor(g.state.resources[item] - rule.keep);
    if (extra >= 1) earned += sell(g.state, item, extra, g.mods.sellPrice);
  }
  return earned;
}
