import { ACHIEVEMENTS, DAILY_TEMPLATES, MAIN_MISSIONS, endlessMission, type MainMissionDef } from '../config/missions';
import type { Game } from '../game/Game';
import type { ActionResult, DailyMission, GameState, MissionGoal, ResourceId } from '../game/types';
import { grant } from '../economy/costs';
import { hashString, seeded } from '../utils/rng';

/** Current absolute value of the counter a goal tracks. */
export function goalValue(s: GameState, goal: MissionGoal): number {
  switch (goal.kind) {
    case 'manual': return s.stats.manualOre;
    case 'build': return goal.target ? s.buildings.filter(b => b.type === goal.target).length : s.stats.built;
    case 'produce': return s.stats.produced[goal.target as ResourceId] ?? 0;
    case 'sell': return s.stats.sold[goal.target as ResourceId] ?? 0;
    case 'earn': return s.stats.runEarned;
    case 'money': return s.stats.totalEarned;
    case 'hire': return s.employees.length;
    case 'assign': return s.employees.filter(e => e.assigned != null).length;
    case 'level': return s.buildings.reduce((m, b) => Math.max(m, b.level), 0);
    case 'elevator': return s.elevatorLevel;
    case 'floor': return s.floors.length;
    case 'research': return s.research.length;
    case 'prestige': return s.prestige.count;
    case 'upgrades': return s.stats.upgrades;
    case 'orders': return s.stats.ordersDone;
  }
}

export function currentMain(s: GameState): MainMissionDef {
  return s.mainMission < MAIN_MISSIONS.length ? MAIN_MISSIONS[s.mainMission] : endlessMission(s.mainMission - MAIN_MISSIONS.length);
}

export function mainProgress(s: GameState): { value: number; target: number } {
  const m = currentMain(s);
  return { value: Math.min(goalValue(s, m.goal), m.goal.count), target: m.goal.count };
}

export function claimMain(g: Game): ActionResult {
  const s = g.state;
  if (!s.mainClaimable) return { ok: false, msg: 'Objective not complete yet.' };
  const m = currentMain(s);
  grant(s, m.reward, false);
  s.mainMission++;
  s.mainClaimable = false;
  g.bus.emit('mission', m);
  return { ok: true, msg: `Objective complete: ${m.text}` };
}

function todayKey(now: number): string {
  const d = new Date(now);
  return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
}

export function ensureDaily(g: Game, now = Date.now()): void {
  const s = g.state;
  const key = todayKey(now);
  if (s.daily.date === key && s.daily.list.length) return;
  const rng = seeded(hashString(key + s.createdAt));
  const pool = [...DAILY_TEMPLATES];
  const list: DailyMission[] = [];
  while (list.length < 3 && pool.length) {
    const t = pool.splice(Math.floor(rng() * pool.length), 1)[0];
    const m = t.make(s.floors.length, rng);
    list.push({ id: t.id, text: m.text, goal: m.goal, reward: m.reward, baseline: goalValue(s, m.goal), claimed: false });
  }
  s.daily = { date: key, list };
}

/** After a Reconstruction, run-based counters reset; keep daily progress fair. */
export function rebaseDaily(s: GameState): void {
  for (const m of s.daily.list) m.baseline = Math.min(m.baseline, goalValue(s, m.goal));
}

export function dailyProgress(s: GameState, m: DailyMission): number {
  if (m.goal.kind === 'build' && !m.goal.target) return Math.max(0, s.stats.built - m.baseline);
  return Math.max(0, goalValue(s, m.goal) - m.baseline);
}

export function claimDaily(g: Game, idx: number): ActionResult {
  const m = g.state.daily.list[idx];
  if (!m || m.claimed) return { ok: false };
  if (dailyProgress(g.state, m) < m.goal.count) return { ok: false, msg: 'Not complete yet.' };
  m.claimed = true;
  grant(g.state, m.reward, false);
  return { ok: true, msg: 'Daily mission reward claimed.' };
}

export function tickMissions(g: Game): void {
  const s = g.state;
  if (!s.mainClaimable) {
    const m = currentMain(s);
    if (goalValue(s, m.goal) >= m.goal.count) { s.mainClaimable = true; g.bus.emit('mainReady', m); }
  }
  for (const a of ACHIEVEMENTS) {
    if (s.achievements.includes(a.id)) continue;
    if (goalValue(s, a.goal) >= a.goal.count) {
      s.achievements.push(a.id);
      g.refreshMods();
      g.bus.emit('achievement', a);
    }
  }
}
