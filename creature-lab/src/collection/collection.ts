import { BALANCE } from '../config/balance';
import { RARITY_INFO } from '../config/rarity';
import { SPECIES, SPECIES_MAP, familyOf } from '../config/species';
import type { Game } from '../game/Game';
import type { ActionResult, BiomeId, Creature, GameState } from '../game/types';
import { lab } from '../laboratory/lab';
import { maxHp } from '../creatures/creatures';

export function markSeen(g: Game, species: string, mutation: Creature['mutation'] = null) {
  const d = (g.state.dex[species] ??= { seen: 0, caught: 0, mutations: [] });
  if (!d.seen) { d.firstSeen = Date.now(); g.bus.emit('discover', species); }
  d.seen++;
  if (mutation && !d.mutations.includes(mutation)) d.mutations.push(mutation);
}

export function markCaught(g: Game, c: Creature) {
  const d = (g.state.dex[c.species] ??= { seen: 1, caught: 0, mutations: [] });
  if (!d.caught) d.firstCaught = Date.now();
  d.caught++;
  if (c.mutation && !d.mutations.includes(c.mutation)) d.mutations.push(c.mutation);
}

export const speciesCaught = (s: GameState) => SPECIES.filter(x => (s.dex[x.id]?.caught ?? 0) > 0).length;
export const speciesSeen = (s: GameState) => SPECIES.filter(x => (s.dex[x.id]?.seen ?? 0) > 0).length;
export const biomeSpeciesCaught = (s: GameState, b: BiomeId) => SPECIES.filter(x => x.biome === b && (s.dex[x.id]?.caught ?? 0) > 0).length;

export function familiesComplete(s: GameState): number {
  const fams = [...new Set(SPECIES.map(x => x.family))];
  return fams.filter(f => { const m = familyOf(f); return m.length > 1 && m.every(x => (s.dex[x.id]?.caught ?? 0) > 0); }).length;
}

/** Adds a creature to the collection (and to the team if there is room). */
export function addCreature(g: Game, c: Creature): ActionResult {
  const s = g.state;
  if (s.creatures.length >= lab.storage(s)) return { ok: false, msg: 'Dein Kreaturen-Lager ist voll. Lass Kreaturen frei oder baue das Lager aus.' };
  s.creatures.push(c);
  if (s.team.length < lab.teamSize(s)) s.team.push(c.uid);
  markCaught(g, c);
  if (c.mutation) s.stats.mutations++;
  return { ok: true };
}

export function release(g: Game, uid: number): ActionResult {
  const s = g.state;
  const c = s.creatures.find(x => x.uid === uid);
  if (!c) return { ok: false };
  if (s.creatures.length <= 1) return { ok: false, msg: 'Deine letzte Kreatur kannst du nicht freilassen.' };
  if (s.incubators.some(i => i.parentA === uid || i.parentB === uid)) return { ok: false, msg: 'Diese Kreatur ist gerade in der Brutkammer.' };
  const r = RARITY_INFO[SPECIES_MAP[c.species].rarity];
  s.creatures = s.creatures.filter(x => x.uid !== uid);
  s.team = s.team.filter(x => x !== uid);
  if (!s.team.length && s.creatures.length) s.team.push(s.creatures[0].uid);
  const credits = BALANCE.rewards.releaseCredits * (1 + c.level / 10);
  const samples = BALANCE.rewards.releaseSamples * r.samples + (c.mutation ? 5 : 0);
  s.resources.credits += Math.round(credits);
  s.resources.samples += samples;
  s.stats.released++;
  return { ok: true, msg: `Freigelassen. +${Math.round(credits)} Credits, +${samples} Genproben.` };
}

export function toggleTeam(g: Game, uid: number): ActionResult {
  const s = g.state;
  if (s.team.includes(uid)) {
    if (s.team.length <= 1) return { ok: false, msg: 'Mindestens eine Kreatur muss im Team sein.' };
    s.team = s.team.filter(x => x !== uid);
    return { ok: true, msg: 'Aus dem Team genommen.' };
  }
  if (s.team.length >= lab.teamSize(s)) return { ok: false, msg: `Dein Team ist voll (${lab.teamSize(s)}). Forschung erweitert es.` };
  s.team.push(uid);
  return { ok: true, msg: 'Ins Team aufgenommen.' };
}

export function makeLeader(g: Game, uid: number): ActionResult {
  const s = g.state;
  if (!s.team.includes(uid)) return { ok: false };
  s.team = [uid, ...s.team.filter(x => x !== uid)];
  return { ok: true, msg: 'Ist jetzt Anführer und kämpft zuerst.' };
}

export function healAll(g: Game) {
  for (const c of g.state.creatures) c.hp = maxHp(c);
}
