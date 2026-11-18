import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import type { GameState } from '../game/types';
import type { Mods } from './modifiers';

/** Storage limit applied to every item resource. */
export function storageCap(s: GameState, m: Mods): number {
  let cap = BALANCE.baseStorage;
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (d?.storage && b.buildLeft <= 0) cap += d.storage * b.level;
  }
  return Math.floor(cap * m.storage);
}

export function employeeCap(s: GameState): number {
  let cap = BALANCE.baseEmployeeCap + BALANCE.employeeCapPerFloor * (s.floors.length - 1);
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (d?.employeeCap && b.buildLeft <= 0) cap += d.employeeCap * b.level;
  }
  return cap;
}
