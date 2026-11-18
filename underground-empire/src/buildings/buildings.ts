import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import type { Game } from '../game/Game';
import type { ActionResult, Building } from '../game/types';
import { buildCost, canAfford, pay, repairCost, scale, upgradeCost } from '../economy/costs';

export interface PlacementCheck {
  ok: boolean;
  reason?: string;
}

export function isUnlocked(g: Game, type: string): boolean {
  const d = BUILDING_MAP[type];
  return !d.research || g.state.research.includes(d.research);
}

export function occupied(g: Game, floor: number, slot: number): Building | undefined {
  return g.state.buildings.find(b => b.floor === floor && slot >= b.slot && slot < b.slot + BUILDING_MAP[b.type].size);
}

/** Validates a placement without resource checks (used for slot highlighting). */
export function checkSlot(g: Game, type: string, floor: number, slot: number): PlacementCheck {
  const d = BUILDING_MAP[type];
  const f = g.state.floors[floor - 1];
  if (!f) return { ok: false, reason: 'Etage gesperrt' };
  if (floor < d.minFloor) return { ok: false, reason: `Erst ab Etage -${d.minFloor}` };
  if (slot < 0 || slot + d.size > f.slots) return { ok: false, reason: 'Zu wenig Platz' };
  for (let i = 0; i < d.size; i++) if (occupied(g, floor, slot + i)) return { ok: false, reason: 'Belegt' };
  return { ok: true };
}

export function checkPlacement(g: Game, type: string, floor: number, slot: number): PlacementCheck {
  if (!isUnlocked(g, type)) return { ok: false, reason: 'Noch nicht erforscht' };
  const c = checkSlot(g, type, floor, slot);
  if (!c.ok) return c;
  if (!canAfford(g.state, buildCost(g.state, type))) return { ok: false, reason: 'Nicht genug Geld/Material' };
  return { ok: true };
}

export function place(g: Game, type: string, floor: number, slot: number): ActionResult {
  const chk = checkPlacement(g, type, floor, slot);
  if (!chk.ok) return { ok: false, msg: chk.reason };
  const s = g.state;
  const cost = buildCost(s, type);
  pay(s, cost);
  const d = BUILDING_MAP[type];
  const t = Math.max(1, d.buildTime * g.mods.buildTime);
  const b: Building = {
    uid: s.nextUid++, type, floor, slot, level: 1, progress: 0, buildLeft: t, buildTotal: t,
    broken: false, repairLeft: 0, paused: false, status: 'constructing', efficiency: 0, produced: 0, cycles: 0,
  };
  s.buildings.push(b);
  s.stats.built++;
  g.bus.emit('placed', b);
  return { ok: true, msg: `${d.name} wird gebaut …` };
}

export function canUpgrade(g: Game, b: Building): PlacementCheck {
  const d = BUILDING_MAP[b.type];
  if (b.buildLeft > 0) return { ok: false, reason: 'Wird gebaut' };
  if (b.level >= Math.min(d.maxLevel, BALANCE.maxBuildingLevel)) return { ok: false, reason: 'Höchststufe' };
  if (!canAfford(g.state, upgradeCost(b))) return { ok: false, reason: 'Nicht genug Geld/Material' };
  return { ok: true };
}

export function upgrade(g: Game, uid: number): ActionResult {
  const b = g.state.buildings.find(x => x.uid === uid);
  if (!b) return { ok: false };
  const chk = canUpgrade(g, b);
  if (!chk.ok) return { ok: false, msg: chk.reason };
  pay(g.state, upgradeCost(b));
  b.level++;
  g.state.stats.upgrades++;
  g.bus.emit('upgraded', b);
  return { ok: true, msg: `${BUILDING_MAP[b.type].name} ist jetzt Stufe ${b.level}!` };
}

export function demolishRefund(b: Building) {
  return scale(BUILDING_MAP[b.type].cost, 0.4);
}

export function demolish(g: Game, uid: number): ActionResult {
  const s = g.state;
  const b = s.buildings.find(x => x.uid === uid);
  if (!b) return { ok: false };
  const refund = demolishRefund(b);
  for (const [r, v] of Object.entries(refund)) s.resources[r as keyof typeof s.resources] += v as number;
  s.buildings = s.buildings.filter(x => x.uid !== uid);
  for (const e of s.employees) if (e.assigned === uid) e.assigned = null;
  g.rebuildStaffMap();
  g.bus.emit('demolished', b);
  return { ok: true, msg: `${BUILDING_MAP[b.type].name} abgerissen. 40 % der Kosten erstattet.` };
}

export function repair(g: Game, uid: number): ActionResult {
  const b = g.state.buildings.find(x => x.uid === uid);
  if (!b || !b.broken) return { ok: false };
  const cost = repairCost(b);
  if (g.state.resources.money < cost) return { ok: false, msg: `Die Reparatur kostet ${cost} $.` };
  g.state.resources.money -= cost;
  b.broken = false;
  b.repairLeft = 0;
  g.bus.emit('repaired', b);
  return { ok: true, msg: `${BUILDING_MAP[b.type].name} repariert.` };
}

export function crewRepairTime(g: Game, b: Building): number {
  const hasTech = (g.staffMap.get(b.uid) ?? []).some(e => e.job === 'technician');
  if (hasTech) return BALANCE.breakdown.technicianRepairTime;
  return g.mods.autoRepair ? BALANCE.breakdown.autoRepairTime : BALANCE.breakdown.crewRepairTime;
}

/** Breaks a machine. An on-site crew always repairs it for free after a delay (no soft-locks). */
export function breakBuilding(g: Game, b: Building): void {
  b.broken = true;
  b.repairLeft = crewRepairTime(g, b);
  g.bus.emit('broken', b);
}

export function togglePause(g: Game, uid: number): ActionResult {
  const b = g.state.buildings.find(x => x.uid === uid);
  if (!b) return { ok: false };
  b.paused = !b.paused;
  return { ok: true, msg: b.paused ? 'Pausiert.' : 'Läuft wieder.' };
}

/** Construction progress, random breakdowns and automatic repairs. */
export function tickBuildings(g: Game, dt: number, offline: boolean): void {
  const s = g.state;
  const maintFloors = new Map<number, number>();
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (d.maintenance && b.buildLeft <= 0) maintFloors.set(b.floor, (maintFloors.get(b.floor) ?? 0) + b.level);
  }
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (b.buildLeft > 0) {
      b.buildLeft -= dt;
      if (b.buildLeft <= 0) { b.buildLeft = 0; b.status = 'ok'; g.bus.emit('built', b); }
      continue;
    }
    if (b.broken) {
      // a technician assigned after the breakdown speeds up the repair
      b.repairLeft = Math.min(b.repairLeft > 0 ? b.repairLeft : Infinity, crewRepairTime(g, b)) - dt;
      if (b.repairLeft <= 0) { b.broken = false; b.repairLeft = 0; g.bus.emit('repaired', b); }
      continue;
    }
    if (!d.canBreak || b.paused) continue;
    const maint = maintFloors.get(b.floor) ?? 0;
    const chance = BALANCE.breakdown.chancePerSec * g.mods.breakdown * Math.pow(0.6, maint) * (offline ? BALANCE.breakdown.offlineFactor : 1);
    if (g.rng() < chance * dt) {
      breakBuilding(g, b);
      if (offline) g.offlineLog.breakdowns++;
    }
  }
}
