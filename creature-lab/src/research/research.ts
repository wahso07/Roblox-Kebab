import { RESEARCH_MAP } from '../config/research';
import type { Game } from '../game/Game';
import type { ActionResult, BiomeId } from '../game/types';

export type ResearchState = 'done' | 'available' | 'locked';

export function researchState(g: Game, id: string): ResearchState {
  const s = g.state;
  const r = RESEARCH_MAP[id];
  if (s.research.includes(id)) return 'done';
  if (r.requires && !s.research.includes(r.requires)) return 'locked';
  if (s.researcher.level < r.level) return 'locked';
  return 'available';
}

export function doResearch(g: Game, id: string): ActionResult {
  const r = RESEARCH_MAP[id];
  const st = researchState(g, id);
  if (st === 'done') return { ok: false, msg: 'Bereits erforscht.' };
  if (st === 'locked') return { ok: false, msg: r.requires && !g.state.research.includes(r.requires) ? 'Erst die Voraussetzung erforschen.' : `Erst ab Forscherstufe ${r.level}.` };
  if (g.state.resources.rp < r.rp) return { ok: false, msg: `Du brauchst ${r.rp} Forschungspunkte.` };
  g.state.resources.rp -= r.rp;
  g.state.research.push(id);
  if (id.startsWith('biome_')) {
    const b = id.slice(6) as BiomeId;
    if (!g.state.unlockedBiomes.includes(b)) g.state.unlockedBiomes.push(b);
  }
  g.addResearcherXp(40);
  g.bus.emit('research', id);
  return { ok: true, msg: `Erforscht: ${r.name}!` };
}
