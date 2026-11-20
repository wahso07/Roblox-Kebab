import { BALANCE } from '../config/balance';
import { ELEMENT_INFO } from '../config/elements';
import { SPECIES_MAP, baseOfFamily } from '../config/species';
import type { Game } from '../game/Game';
import type { ActionResult, Creature } from '../game/types';
import { addCreature } from '../collection/collection';
import { makeCreature } from '../creatures/creatures';
import { expressedMutation, inherit } from '../genetics/genetics';
import { lab } from '../laboratory/lab';

export interface Compat { ok: boolean; reason?: string; offspring: string[] }

/**
 * Two creatures are compatible when they share an evolution family or an element.
 * Legendary/mythic species cannot breed. Offspring is the first stage of one parent's family.
 */
export function compatibility(a: Creature, b: Creature): Compat {
  const sa = SPECIES_MAP[a.species], sb = SPECIES_MAP[b.species];
  if (a.uid === b.uid) return { ok: false, reason: 'Wähle zwei verschiedene Kreaturen.', offspring: [] };
  if (['legendary', 'mythic'].includes(sa.rarity) || ['legendary', 'mythic'].includes(sb.rarity)) return { ok: false, reason: 'Legendäre Kreaturen lassen sich nicht züchten.', offspring: [] };
  if (a.level < 5 || b.level < 5) return { ok: false, reason: 'Beide Eltern brauchen mindestens Stufe 5.', offspring: [] };
  if (sa.family !== sb.family && sa.element !== sb.element) return { ok: false, reason: `Nicht verwandt: Gleiche Familie oder gleiches Element nötig (${ELEMENT_INFO[sa.element].name} ≠ ${ELEMENT_INFO[sb.element].name}).`, offspring: [] };
  const offspring = [...new Set([baseOfFamily(sa.family).id, baseOfFamily(sb.family).id])];
  return { ok: true, offspring };
}

export function onCooldown(_g: Game, c: Creature): number {
  const last = c.history.filter(h => h.type === 'bred' && h.note === 'parent').pop();
  if (!last) return 0;
  return Math.max(0, last.at + BALANCE.breeding.cooldown * 1000 - Date.now());
}

export function breedCost() {
  return { samples: BALANCE.breeding.samples, credits: BALANCE.breeding.credits };
}

export function startBreeding(g: Game, uidA: number, uidB: number): ActionResult {
  const s = g.state;
  if (!s.research.includes('breed_lab')) return { ok: false, msg: 'Erforsche zuerst das Zuchtlabor.' };
  const a = s.creatures.find(x => x.uid === uidA), b = s.creatures.find(x => x.uid === uidB);
  if (!a || !b) return { ok: false, msg: 'Wähle zwei Eltern.' };
  const c = compatibility(a, b);
  if (!c.ok) return { ok: false, msg: c.reason };
  if (s.incubators.length >= lab.incubators(s)) return { ok: false, msg: 'Alle Brutkammern sind belegt.' };
  if (onCooldown(g, a) || onCooldown(g, b)) return { ok: false, msg: 'Ein Elternteil braucht noch Erholung.' };
  if (s.incubators.some(i => [i.parentA, i.parentB].some(p => p === uidA || p === uidB))) return { ok: false, msg: 'Ein Elternteil brütet bereits.' };
  const cost = breedCost();
  if (s.resources.samples < cost.samples || s.resources.credits < cost.credits) return { ok: false, msg: `Zucht kostet ${cost.samples} Genproben und ${cost.credits} Credits.` };
  s.resources.samples -= cost.samples;
  s.resources.credits -= cost.credits;
  const species = c.offspring[Math.floor(g.rng() * c.offspring.length)];
  const { genes, notes } = inherit(a.genes, b.genes, g.rng, {
    selective: s.research.includes('breed_select'),
    spontaneous: BALANCE.breeding.spontaneous * lab.mutationMult(s),
  });
  const egg = makeCreature(g, species, 1, { genes, mutation: expressedMutation(genes), origin: 'bred', generation: Math.max(a.generation, b.generation) + 1, parents: [a.uid, b.uid] });
  egg.history.push({ type: 'bred', at: Date.now(), note: notes.join(',') || undefined });
  const now = Date.now();
  for (const p of [a, b]) p.history.push({ type: 'bred', at: now, note: 'parent' });
  s.incubators.push({ parentA: a.uid, parentB: b.uid, readyAt: now + lab.breedTime(s) * 1000, egg });
  g.bus.emit('breedStart');
  return { ok: true, msg: 'Das Ei liegt in der Brutkammer!' };
}

/** Hatches every ready egg. Returns hatched creatures. */
export function hatchReady(g: Game, now = Date.now()): Creature[] {
  const s = g.state;
  const out: Creature[] = [];
  for (const inc of [...s.incubators]) {
    if (inc.readyAt > now) continue;
    if (s.creatures.length >= lab.storage(s)) continue; // wait until there is room
    s.incubators = s.incubators.filter(x => x !== inc);
    const c = inc.egg;
    c.caughtAt = now;
    const r = addCreature(g, c);
    if (!r.ok) { s.incubators.push(inc); continue; }
    s.stats.bred++;
    g.addResearcherXp(50);
    g.addRp(6);
    out.push(c);
    g.bus.emit('hatched', c);
  }
  return out;
}
