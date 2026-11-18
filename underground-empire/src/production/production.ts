import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import { JOBS } from '../config/employees';
import type { Game } from '../game/Game';
import type { Building, BuildingDef, Employee, ItemId, ResourceId } from '../game/types';
import { employeeProductivity } from '../employees/employees';
import { fuelUse, powerOut, powerUse, speedMult } from './levels';

const STORABLE = (r: ResourceId): r is ItemId => r !== 'money' && r !== 'rp';

/** Staffing efficiency for a building given its assigned employees. */
export function staffMult(d: BuildingDef, staff: Employee[], autoBase: number): number {
  if (d.staff === 0) return 1;
  let power = 0;
  for (const e of staff) {
    const match = d.jobs.includes(e.job) || JOBS[e.job].good.includes(d.category);
    power += employeeProductivity(e) * (match ? 1 : 0.5);
  }
  const ratio = power / d.staff;
  return autoBase + (1 - autoBase) * Math.min(1, ratio) + BALANCE.staffing.overstaffBonus * Math.min(1, Math.max(0, ratio - 1));
}

export function isActive(b: Building): boolean {
  return b.buildLeft <= 0 && !b.broken && !b.paused;
}

/** Floor-level bonuses from maintenance rooms. */
function floorMaintenance(g: Game): Map<number, number> {
  const map = new Map<number, number>();
  for (const b of g.state.buildings) {
    const d = BUILDING_MAP[b.type];
    if (d.maintenance && b.buildLeft <= 0) map.set(b.floor, Math.min(0.4, (map.get(b.floor) ?? 0) + d.maintenance * b.level));
  }
  return map;
}

/** Logistics demand (items/s moved through the elevator) of a recipe building at full speed. */
function itemFlow(d: BuildingDef, level: number): number {
  if (!d.recipe) return 0;
  let n = 0;
  for (const [r, v] of Object.entries(d.recipe.in) as [ResourceId, number][]) if (STORABLE(r)) n += v;
  for (const [r, v] of Object.entries(d.recipe.out) as [ResourceId, number][]) if (STORABLE(r)) n += v;
  return (n / d.recipe.time) * speedMult(level);
}

export function elevatorCapacity(g: Game): number {
  const s = g.state;
  return BALANCE.elevator.baseCap * Math.pow(BALANCE.elevator.capGrowth, s.elevatorLevel - 1)
    * g.mods.elevator * (1 + s.conveyorLevel * BALANCE.conveyor.logisticsBonus);
}

/** Main production step: electricity, logistics, recipes, upkeep. */
export function tickProduction(g: Game, dt: number): void {
  const s = g.state, m = g.mods;
  const maint = floorMaintenance(g);
  const staffMap = g.staffMap;
  const unpaid = s.unpaid ? BALANCE.staffing.unpaidMult : 1;
  const conveyor = 1 + s.conveyorLevel * BALANCE.conveyor.speedBonus;

  // ---- Electricity ----
  let supply = 0, demand = 0;
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (b.buildLeft > 0) { b.status = 'constructing'; continue; }
    if (b.broken) { b.status = 'broken'; continue; }
    if (b.paused) { b.status = 'paused'; continue; }
    if (d.power > 0) {
      const eff = staffMult(d, staffMap.get(b.uid) ?? [], m.autoBase);
      let out = powerOut(d, b.level) * m.power * m.eventPower * eff;
      if (d.fuel) {
        const need = fuelUse(d, b.level) * m.fuelUse * dt;
        const ratio = need > 0 ? Math.min(1, s.resources.fuel / need) : 1;
        s.resources.fuel -= need * ratio;
        out *= ratio;
        b.status = ratio < 0.999 ? 'no_fuel' : 'ok';
        b.efficiency = eff * ratio;
      } else {
        b.status = 'ok';
        b.efficiency = eff;
      }
      supply += out;
    } else if (d.power < 0) {
      // Buildings stalled on input/storage draw only standby power.
      const stalled = b.status === 'no_input' || b.status === 'storage_full';
      demand += powerUse(d, b.level) * (stalled ? 0.15 : 1);
    }
  }
  const powerRatio = demand > 0 ? Math.min(1, supply / demand) : 1;
  g.power = { supply, demand, ratio: powerRatio };

  // ---- Logistics (elevator transport for floors below -1) ----
  let ldemand = 0;
  for (const b of s.buildings) {
    if (b.floor <= 1 || !isActive(b)) continue;
    if (b.status === 'no_input' || b.status === 'storage_full') continue;
    const d = BUILDING_MAP[b.type];
    const pre = staffMult(d, staffMap.get(b.uid) ?? [], m.autoBase) * m.prod[d.category] * m.global * m.eventProd * conveyor
      * (d.power < 0 ? powerRatio : 1);
    ldemand += itemFlow(d, b.level) * pre;
  }
  const lcap = elevatorCapacity(g);
  const lratio = ldemand > 0 ? Math.min(1, lcap / ldemand) : 1;
  g.logistics = { cap: lcap, demand: ldemand, ratio: lratio };

  // ---- Recipes ----
  const cap = g.storageCap;
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (!d.recipe || !isActive(b)) continue;
    const staff = staffMult(d, staffMap.get(b.uid) ?? [], m.autoBase);
    let eff = staff * m.prod[d.category] * m.global * m.eventProd * unpaid * conveyor * (1 + (maint.get(b.floor) ?? 0));
    if (d.power < 0) eff *= powerRatio;
    if (b.floor > 1) eff *= lratio;
    const researchOut = d.recipe.out.rp !== undefined || d.recipe.out.data !== undefined;
    if (researchOut) eff *= m.research;
    b.efficiency = eff;
    b.progress += (dt * eff * speedMult(b.level)) / d.recipe.time;

    let status: Building['status'] = powerRatio < 0.5 && d.power < 0 ? 'no_power' : 'ok';
    let cycles = 0;
    while (b.progress >= 1 && cycles < 2000) {
      let ok = true;
      for (const [r, v] of Object.entries(d.recipe.in) as [ResourceId, number][]) {
        if (s.resources[r] < v) { ok = false; status = 'no_input'; break; }
      }
      if (ok) {
        for (const [r, v] of Object.entries(d.recipe.out) as [ResourceId, number][]) {
          if (STORABLE(r) && s.resources[r] + v > cap + 1e-9) { ok = false; status = 'storage_full'; break; }
        }
      }
      if (!ok) { b.progress = 1; break; }
      for (const [r, v] of Object.entries(d.recipe.in) as [ResourceId, number][]) s.resources[r] -= v;
      for (const [r, v] of Object.entries(d.recipe.out) as [ResourceId, number][]) {
        s.resources[r] += v;
        s.stats.produced[r] = (s.stats.produced[r] ?? 0) + v;
        b.produced += v;
      }
      b.progress -= 1;
      cycles++;
    }
    b.cycles += cycles;
    if (status === 'ok' && eff < 0.01) status = 'idle';
    b.status = status;
    if (cycles > 0) g.bus.emit('cycle', { uid: b.uid, cycles });
  }

  // Non-recipe consumers (storage, maintenance...) simply report power state.
  for (const b of s.buildings) {
    const d = BUILDING_MAP[b.type];
    if (d.recipe || d.power > 0 || !isActive(b)) continue;
    b.status = powerRatio < 0.5 && d.power < 0 ? 'no_power' : 'ok';
    b.efficiency = d.power < 0 ? powerRatio : 1;
  }

  // Clamp storable items to the cap (e.g. after a storage building is removed).
  for (const r of Object.keys(s.resources) as ResourceId[]) {
    if (STORABLE(r) && s.resources[r] > cap) s.resources[r] = cap;
    if (s.resources[r] < 0 && r !== 'money') s.resources[r] = 0;
  }
}
