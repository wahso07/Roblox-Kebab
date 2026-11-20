import { BALANCE } from '../config/balance';
import { MUTATIONS } from '../config/mutations';
import type { Game } from '../game/Game';
import type { ActionResult } from '../game/types';
import { maxHp } from '../creatures/creatures';
import { isCarrier } from '../genetics/genetics';

/**
 * Mutagen experiment: a creature that carries one hidden mutation allele can have it
 * activated (both alleles), with a 50 % chance. Costs samples and materials.
 */
export function mutagen(g: Game, uid: number): ActionResult {
  const s = g.state;
  if (!s.research.includes('mut_boost')) return { ok: false, msg: 'Erforsche zuerst das Mutagen-Labor.' };
  const c = s.creatures.find(x => x.uid === uid);
  if (!c) return { ok: false };
  if (c.mutation) return { ok: false, msg: 'Diese Kreatur ist bereits mutiert.' };
  const m = isCarrier(c.genes);
  if (!m) return { ok: false, msg: 'Diese Kreatur trägt kein Mutations-Gen.' };
  const { samples, materials, chance } = BALANCE.mutagen;
  if (s.resources.samples < samples || s.resources.materials < materials) return { ok: false, msg: `Braucht ${samples} Genproben und ${materials} Evolutionsmaterial.` };
  s.resources.samples -= samples;
  s.resources.materials -= materials;
  if (g.rng() < chance) {
    const ratio = c.hp / maxHp(c);
    c.genes.mutation = [m, m];
    c.mutation = m;
    c.hp = Math.round(maxHp(c) * ratio);
    c.history.push({ type: 'mutated', at: Date.now(), to: m });
    s.stats.mutations++;
    const d = s.dex[c.species];
    if (d && !d.mutations.includes(m)) d.mutations.push(m);
    g.addResearcherXp(80);
    g.bus.emit('mutated', c);
    return { ok: true, msg: `Erfolg! ${MUTATIONS[m].name}-Mutation aktiviert.` };
  }
  return { ok: false, msg: 'Das Experiment ist fehlgeschlagen. Das Gen bleibt verborgen.' };
}
