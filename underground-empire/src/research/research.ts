import { RESEARCH_MAP } from '../config/research';
import type { Game } from '../game/Game';
import type { ActionResult } from '../game/types';
import { canAfford, pay } from '../economy/costs';

export type ResearchState = 'done' | 'available' | 'locked';

export function researchState(g: Game, id: string): ResearchState {
  const s = g.state;
  if (s.research.includes(id)) return 'done';
  const r = RESEARCH_MAP[id];
  return r.requires.every(q => s.research.includes(q)) ? 'available' : 'locked';
}

export function doResearch(g: Game, id: string): ActionResult {
  const r = RESEARCH_MAP[id];
  if (!r) return { ok: false };
  const st = researchState(g, id);
  if (st === 'done') return { ok: false, msg: 'Already researched.' };
  if (st === 'locked') return { ok: false, msg: 'Research the prerequisites first.' };
  if (!canAfford(g.state, r.cost)) return { ok: false, msg: 'Not enough research points or money.' };
  pay(g.state, r.cost);
  g.state.research.push(id);
  g.state.stats.researchDone++;
  g.refreshMods();
  g.bus.emit('researched', r);
  return { ok: true, msg: `Research complete: ${r.name}.` };
}
