import { ACHIEVEMENTS, CHALLENGES, DAILY, DEX_MILESTONES, MAIN_MISSIONS, type Goal, type MissionDef } from '../config/missions';
import { SPECIES_MAP } from '../config/species';
import type { Game } from '../game/Game';
import type { ActionResult, GameState } from '../game/types';
import { biomeSpeciesCaught, familiesComplete, speciesCaught } from '../collection/collection';
import { grant } from '../inventory/inventory';
import { hashString, seeded } from '../utils/rng';

/** Current absolute value of the counter a goal tracks. */
export function goalValue(s: GameState, goal: Goal): number {
  switch (goal.kind) {
    case 'caught': return s.stats.caught;
    case 'species': return speciesCaught(s);
    case 'team': return s.team.length;
    case 'battles': return s.stats.battlesWon;
    case 'nodes': return s.stats.nodesCollected;
    case 'level': return s.creatures.reduce((m, c) => Math.max(m, c.level), 0);
    case 'research': return s.research.includes(goal.target!) ? 1 : 0;
    case 'bred': return s.stats.bred;
    case 'evolved': return s.stats.evolved;
    case 'hidden': return s.discovered.filter(d => d.startsWith('hidden:') && (!goal.biome || d.startsWith(`hidden:${goal.biome}:`))).length;
    case 'areas': return s.discovered.filter(d => d.startsWith(`area:${goal.biome}:`) || d.startsWith(`hidden:${goal.biome}:`)).length;
    case 'biome': return s.unlockedBiomes.includes(goal.target as GameState['unlockedBiomes'][number]) ? 1 : 0;
    case 'biomeSpecies': return biomeSpeciesCaught(s, goal.biome!);
    case 'rare': return s.stats.rareCaught;
    case 'mutations': return s.creatures.filter(c => c.mutation).length;
    case 'family': return familiesComplete(s);
    case 'legendary': return s.creatures.filter(c => ['legendary', 'mythic'].includes(SPECIES_MAP[c.species].rarity)).length;
    case 'researcher': return s.researcher.level;
    case 'generation': return s.creatures.reduce((m, c) => Math.max(m, c.generation), 0);
  }
}

export const currentMain = (s: GameState): MissionDef | null => MAIN_MISSIONS[s.mainMission] ?? null;
export const mainDone = (s: GameState) => { const m = currentMain(s); return !!m && goalValue(s, m.goal) >= m.goal.count; };

export function claimMain(g: Game): ActionResult {
  const m = currentMain(g.state);
  if (!m || !mainDone(g.state)) return { ok: false, msg: 'Noch nicht geschafft.' };
  grant(g, m.reward);
  g.state.mainMission++;
  g.bus.emit('mission', m);
  return { ok: true, msg: `Mission erfüllt: ${m.text}` };
}

export function claimChallenge(g: Game, id: string): ActionResult {
  const c = CHALLENGES.find(x => x.id === id);
  if (!c || g.state.claimed.includes(id)) return { ok: false };
  if (goalValue(g.state, c.goal) < c.goal.count) return { ok: false, msg: 'Noch nicht geschafft.' };
  g.state.claimed.push(id);
  grant(g, c.reward);
  return { ok: true, msg: `Herausforderung geschafft: ${c.text}` };
}

export function claimMilestone(g: Game, id: string): ActionResult {
  const m = DEX_MILESTONES.find(x => x.id === id);
  if (!m || g.state.claimed.includes(id)) return { ok: false };
  if (speciesCaught(g.state) < m.count) return { ok: false, msg: 'Noch nicht erreicht.' };
  g.state.claimed.push(id);
  grant(g, m.reward);
  return { ok: true, msg: `Dex-Meilenstein: ${m.count} Arten!` };
}

function today(now: number) { const d = new Date(now); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; }

export function ensureDaily(g: Game, now = Date.now()) {
  const s = g.state;
  const key = today(now);
  if (s.daily.date === key) return;
  const rng = seeded(hashString(key + s.createdAt));
  const pool = [...DAILY];
  const list = [];
  while (list.length < 3 && pool.length) {
    const t = pool.splice(Math.floor(rng() * pool.length), 1)[0];
    list.push({ id: t.id, baseline: goalValue(s, { kind: t.goal, count: t.count }), claimed: false });
  }
  s.daily = { date: key, list };
}

export function dailyProgress(s: GameState, i: number): { value: number; target: number; text: string } {
  const d = s.daily.list[i];
  const t = DAILY.find(x => x.id === d.id)!;
  return { value: Math.max(0, goalValue(s, { kind: t.goal, count: t.count }) - d.baseline), target: t.count, text: t.text(t.count) };
}

export function claimDaily(g: Game, i: number): ActionResult {
  const d = g.state.daily.list[i];
  if (!d || d.claimed) return { ok: false };
  const p = dailyProgress(g.state, i);
  if (p.value < p.target) return { ok: false, msg: 'Noch nicht geschafft.' };
  d.claimed = true;
  grant(g, DAILY.find(x => x.id === d.id)!.reward);
  return { ok: true, msg: 'Tagesauftrag erledigt!' };
}

export function tickAchievements(g: Game) {
  for (const a of ACHIEVEMENTS) {
    if (g.state.achievements.includes(a.id)) continue;
    if (goalValue(g.state, a.goal) >= a.goal.count) {
      g.state.achievements.push(a.id);
      g.addResearcherXp(30);
      g.bus.emit('achievement', a);
    }
  }
}
