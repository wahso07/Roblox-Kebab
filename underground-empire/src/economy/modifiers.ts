import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import { RESEARCH_MAP } from '../config/research';
import type { BuildingCategory, GameState } from '../game/types';

export interface Mods {
  prod: Record<BuildingCategory, number>;
  global: number;
  power: number;
  fuelUse: number;
  storage: number;
  elevator: number;
  autoBase: number;
  autoSell: boolean;
  autoRepair: boolean;
  salary: number;
  xp: number;
  research: number;
  breakdown: number;
  offlineHours: number;
  buildTime: number;
  sellPrice: number;
  eventProd: number;
  eventPower: number;
}

/** Aggregates every multiplier from research, prestige, achievements, staff and active events. */
export function computeMods(s: GameState): Mods {
  const m: Mods = {
    prod: { infrastructure: 1, resource: 1, manufacturing: 1, management: 1, research: 1 },
    global: 1, power: 1, fuelUse: 1, storage: 1, elevator: 1,
    autoBase: BALANCE.staffing.autoBase, autoSell: true, autoRepair: false,
    salary: 1, xp: 1, research: 1, breakdown: 1, offlineHours: BALANCE.offline.baseCapHours,
    buildTime: 1, sellPrice: 1, eventProd: 1, eventPower: 1,
  };
  let allBonus = 0;
  for (const id of s.research) {
    const r = RESEARCH_MAP[id];
    if (!r) continue;
    for (const e of r.effects) {
      switch (e.kind) {
        case 'prod': if (e.cat === 'all') allBonus += e.v; else m.prod[e.cat] += e.v; break;
        case 'power': m.power += e.v; break;
        case 'fuelEff': m.fuelUse *= 1 - e.v; break;
        case 'storage': m.storage += e.v; break;
        case 'elevator': m.elevator += e.v; break;
        case 'autoBase': m.autoBase = Math.max(m.autoBase, e.v); break;
        case 'sellPrice': m.sellPrice += e.v; break;
        case 'autoRepair': m.autoRepair = true; break;
        case 'salary': m.salary *= 1 - e.v; break;
        case 'xp': m.xp += e.v; break;
        case 'research': m.research += e.v; break;
        case 'breakdown': m.breakdown *= 1 - e.v; break;
        case 'offline': m.offlineHours += e.v; break;
        case 'buildTime': m.buildTime *= 1 - e.v; break;
      }
    }
  }
  const p = s.prestige;
  const perk = (id: string) => p.perks[id] ?? 0;
  m.power += perk('grid') * 0.1;
  m.offlineHours += perk('vault') * 2;
  m.buildTime *= Math.pow(0.85, perk('builders'));
  m.sellPrice += perk('brokers') * 0.05;

  // Managers assigned to any building add +2% global efficiency per level.
  let managerBonus = 0;
  for (const e of s.employees) if (e.job === 'manager' && e.assigned != null) managerBonus += 0.02 * e.level;

  m.global = (1 + allBonus)
    * (1 + p.totalBlueprints * BALANCE.prestige.bonusPerBlueprint)
    * (1 + s.achievements.length * BALANCE.achievementBonus)
    * (1 + Math.min(0.5, managerBonus));

  for (const ev of s.events) {
    if (ev.type === 'bonus') m.eventProd *= 1.5;
    if (ev.type === 'power_outage') m.eventPower *= 0.5;
  }

  // Training centers speed up XP.
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (d?.xpBonus && b.buildLeft <= 0) m.xp += d.xpBonus * b.level;
  }
  return m;
}
