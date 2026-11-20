import { BIOMES } from '../config/biomes';
import { RESEARCH_MAP } from '../config/research';
import { SPECIES_MAP } from '../config/species';
import type { Game } from '../game/Game';
import type { ActionResult, Creature } from '../game/types';
import { maxHp } from '../creatures/creatures';
import { geneValue } from '../genetics/genetics';
import { lab } from '../laboratory/lab';

const GENE_NAME = { power: 'Kraft', speed: 'Tempo', defense: 'Abwehr' } as const;

export interface EvoCheck {
  target: string;
  materials: number;
  conditions: { text: string; ok: boolean }[];
  ok: boolean;
}

/** Lists every evolution requirement and whether it is met right now. */
export function checkEvolution(g: Game, c: Creature): EvoCheck | null {
  const sp = SPECIES_MAP[c.species];
  const e = sp.evolves;
  if (!e) return null;
  const s = g.state;
  const materials = Math.max(1, Math.round(e.materials * lab.matsMult(s)));
  const conds: { text: string; ok: boolean }[] = [
    { text: `Stufe ${e.level}`, ok: c.level >= e.level },
    { text: `${materials} Evolutionsmaterial`, ok: s.resources.materials >= materials },
  ];
  if (e.research) conds.push({ text: `Forschung: ${RESEARCH_MAP[e.research].name}`, ok: s.research.includes(e.research) });
  if (e.gene) conds.push({ text: `${GENE_NAME[e.gene.gene]}-Gen mindestens ${e.gene.min}`, ok: geneValue(c.genes[e.gene.gene]) >= e.gene.min });
  if (e.biome) conds.push({ text: `Nur in: ${BIOMES[e.biome].name}`, ok: s.player.biome === e.biome });
  if (e.time) conds.push({ text: e.time === 'night' ? 'Nur bei Nacht' : 'Nur bei Tag', ok: g.timeOfDay() === e.time });
  return { target: e.to, materials, conditions: conds, ok: conds.every(x => x.ok) };
}

/** Evolves a creature. Must be triggered explicitly by the player (UI confirmation). */
export function evolve(g: Game, uid: number): ActionResult {
  const c = g.state.creatures.find(x => x.uid === uid);
  if (!c) return { ok: false };
  const chk = checkEvolution(g, c);
  if (!chk) return { ok: false, msg: 'Diese Art entwickelt sich nicht weiter.' };
  if (!chk.ok) return { ok: false, msg: 'Noch nicht alle Bedingungen erfüllt.' };
  const from = c.species;
  const hpRatio = c.hp / maxHp(c);
  g.state.resources.materials -= chk.materials;
  c.species = chk.target;
  c.hp = Math.round(maxHp(c) * hpRatio);
  c.history.push({ type: 'evolved', at: Date.now(), from, to: chk.target });
  g.state.stats.evolved++;
  const d = (g.state.dex[chk.target] ??= { seen: 0, caught: 0, mutations: [] });
  d.seen++;
  if (!d.caught) d.firstCaught = Date.now();
  d.caught++;
  if (c.mutation && !d.mutations.includes(c.mutation)) d.mutations.push(c.mutation);
  g.addResearcherXp(60);
  g.addRp(8);
  g.bus.emit('evolved', { c, from });
  return { ok: true, msg: `${SPECIES_MAP[from].name} hat sich zu ${SPECIES_MAP[chk.target].name} entwickelt!` };
}
