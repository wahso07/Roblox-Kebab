import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import { FIRST_NAMES, JOBS, JOB_IDS, JOB_UNLOCK_FLOOR, LAST_NAMES } from '../config/employees';
import type { Game } from '../game/Game';
import type { ActionResult, Employee, JobId } from '../game/types';
import { employeeCap } from '../economy/storage';
import { pick, type Rng } from '../utils/rng';

export const xpForLevel = (level: number) => Math.round(BALANCE.xp.base * Math.pow(level, BALANCE.xp.exponent));
export const salaryOf = (e: Employee) => JOBS[e.job].salary * (1 + BALANCE.employee.salaryPerLevel * (e.level - 1));
export const employeeProductivity = (e: Employee) => 1 + BALANCE.employee.productivityPerLevel * (e.level - 1);
export const hireFee = (e: Employee) => Math.ceil(salaryOf(e) * BALANCE.hiring.feeSeconds);
export const trainCost = (e: Employee) => Math.ceil(BALANCE.employee.trainCost * Math.pow(e.level, 2) * (JOBS[e.job].salary / 0.2));

export function unlockedJobs(floors: number): JobId[] {
  return JOB_IDS.filter(j => JOB_UNLOCK_FLOOR[j] <= floors);
}

export function makeCandidate(g: Game, rng: Rng, job?: JobId): Employee {
  const floors = g.state.floors.length;
  const j = job ?? pick(unlockedJobs(floors), rng);
  const level = 1 + (rng() < 0.2 ? 1 : 0) + (floors >= 5 && rng() < 0.2 ? 1 : 0);
  return { id: g.state.nextUid++, name: `${pick(FIRST_NAMES, rng)} ${pick(LAST_NAMES, rng)}`, job: j, level, xp: 0, assigned: null };
}

export function refreshCandidates(g: Game): void {
  const s = g.state;
  s.candidates = [];
  const jobs = unlockedJobs(s.floors.length);
  // Always offer one worker and one of the newest unlocked job.
  s.candidates.push(makeCandidate(g, g.rng, 'worker'));
  s.candidates.push(makeCandidate(g, g.rng, jobs[jobs.length - 1]));
  while (s.candidates.length < BALANCE.hiring.candidates) s.candidates.push(makeCandidate(g, g.rng));
  s.candidateTimer = BALANCE.hiring.refresh;
}

export function hire(g: Game, id: number): ActionResult {
  const s = g.state;
  const c = s.candidates.find(e => e.id === id);
  if (!c) return { ok: false, msg: 'Diese Person ist nicht mehr verfügbar.' };
  if (s.employees.length >= employeeCap(s)) return { ok: false, msg: 'Kein Platz mehr für Personal. Grabe tiefer oder baue eine Personalunterkunft.' };
  const fee = hireFee(c);
  if (s.resources.money < fee) return { ok: false, msg: `Du brauchst ${fee} $ Einstellungsgebühr.` };
  s.resources.money -= fee;
  s.candidates = s.candidates.filter(e => e.id !== id);
  s.employees.push(c);
  s.candidates.push(makeCandidate(g, g.rng));
  g.bus.emit('hired', c);
  return { ok: true, msg: `${c.name} ist jetzt dabei (${JOBS[c.job].name}).` };
}

export function paidRefresh(g: Game): ActionResult {
  if (g.state.resources.money < BALANCE.hiring.refreshCost) return { ok: false, msg: 'Nicht genug Geld.' };
  g.state.resources.money -= BALANCE.hiring.refreshCost;
  refreshCandidates(g);
  return { ok: true };
}

export function slotsFor(type: string): number {
  const d = BUILDING_MAP[type];
  return d.staff === 0 ? 0 : d.staff + BALANCE.staffing.extraSlots;
}

export function assign(g: Game, empId: number, uid: number | null): ActionResult {
  const s = g.state;
  const e = s.employees.find(x => x.id === empId);
  if (!e) return { ok: false, msg: 'Unbekannte Person.' };
  if (uid == null) { e.assigned = null; g.rebuildStaffMap(); return { ok: true, msg: `${e.name} hat jetzt frei.` }; }
  const b = s.buildings.find(x => x.uid === uid);
  if (!b) return { ok: false, msg: 'Unbekanntes Gebäude.' };
  const cap = slotsFor(b.type);
  if (cap === 0) return { ok: false, msg: 'Dieses Gebäude braucht kein Personal.' };
  const current = s.employees.filter(x => x.assigned === uid && x.id !== empId).length;
  if (current >= cap) return { ok: false, msg: 'Hier ist kein Arbeitsplatz mehr frei.' };
  e.assigned = uid;
  g.rebuildStaffMap();
  g.bus.emit('assigned', e);
  return { ok: true, msg: `${e.name} arbeitet jetzt im Gebäude ${BUILDING_MAP[b.type].name}.` };
}

export function isGoodFit(e: Employee, type: string): boolean {
  const d = BUILDING_MAP[type];
  return d.jobs.includes(e.job) || JOBS[e.job].good.includes(d.category);
}

/** Assigns the best idle employee to a building. */
export function autoAssign(g: Game, uid: number): ActionResult {
  const b = g.state.buildings.find(x => x.uid === uid);
  if (!b) return { ok: false };
  const idle = g.state.employees.filter(e => e.assigned == null);
  if (!idle.length) return { ok: false, msg: 'Niemand ist frei. Stelle neues Personal ein.' };
  const score = (e: Employee) => (isGoodFit(e, b.type) ? 100 : 0) + e.level;
  idle.sort((a, c) => score(c) - score(a));
  return assign(g, idle[0].id, uid);
}

/** Hires the best-fitting person for a building and assigns them right away. */
export function hireFor(g: Game, uid: number): ActionResult {
  const s = g.state;
  const b = s.buildings.find(x => x.uid === uid);
  if (!b) return { ok: false };
  const d = BUILDING_MAP[b.type];
  if (slotsFor(b.type) === 0) return { ok: false, msg: 'Dieses Gebäude braucht kein Personal.' };
  if (s.employees.filter(e => e.assigned === uid).length >= slotsFor(b.type)) return { ok: false, msg: 'Hier ist kein Arbeitsplatz mehr frei.' };
  const idle = s.employees.find(e => e.assigned == null && isGoodFit(e, b.type));
  if (idle) return assign(g, idle.id, uid);
  let c = s.candidates.find(e => isGoodFit(e, b.type));
  if (!c) {
    const job = d.jobs.find(j => unlockedJobs(s.floors.length).includes(j)) ?? d.jobs[0];
    c = makeCandidate(g, g.rng, job);
    s.candidates.push(c);
  }
  const r = hire(g, c.id);
  if (!r.ok) return r;
  assign(g, c.id, uid);
  return { ok: true, msg: `${c.name} (${JOBS[c.job].name}) arbeitet jetzt hier.` };
}

export function hireCostFor(g: Game, type: string): number {
  const c = g.state.candidates.find(e => isGoodFit(e, type));
  return c ? hireFee(c) : Math.ceil(JOBS[BUILDING_MAP[type].jobs[0]].salary * BALANCE.hiring.feeSeconds);
}

export function dismiss(g: Game, empId: number): ActionResult {
  const s = g.state;
  const e = s.employees.find(x => x.id === empId);
  if (!e) return { ok: false };
  s.employees = s.employees.filter(x => x.id !== empId);
  g.rebuildStaffMap();
  return { ok: true, msg: `${e.name} wurde entlassen.` };
}

export function hasTraining(g: Game): boolean {
  return g.state.buildings.some(b => b.type === 'training' && b.buildLeft <= 0);
}

export function train(g: Game, empId: number): ActionResult {
  const e = g.state.employees.find(x => x.id === empId);
  if (!e) return { ok: false };
  if (!hasTraining(g)) return { ok: false, msg: 'Baue zuerst ein Schulungszentrum (Etage -4).' };
  if (e.level >= BALANCE.xp.maxLevel) return { ok: false, msg: 'Schon auf Höchststufe.' };
  const cost = trainCost(e);
  if (g.state.resources.money < cost) return { ok: false, msg: `Die Schulung kostet ${cost} $.` };
  g.state.resources.money -= cost;
  e.level++;
  e.xp = 0;
  g.bus.emit('levelup', e);
  return { ok: true, msg: `${e.name} ist jetzt auf Stufe ${e.level}.` };
}

/** XP and candidate refresh. Returns salary cost per second. */
export function tickEmployees(g: Game, dt: number): number {
  const s = g.state;
  let salaries = 0;
  for (const e of s.employees) {
    salaries += salaryOf(e);
    if (e.assigned != null && e.level < BALANCE.xp.maxLevel) {
      e.xp += dt * BALANCE.xp.perSecond * g.mods.xp;
      const need = xpForLevel(e.level);
      if (e.xp >= need) { e.xp -= need; e.level++; g.bus.emit('levelup', e); }
    }
  }
  s.candidateTimer -= dt;
  if (s.candidateTimer <= 0 || s.candidates.length === 0) refreshCandidates(g);
  return salaries * g.mods.salary;
}
