import { CAPSULES } from '../config/items';
import type { Reward } from '../config/missions';
import type { Game } from '../game/Game';
import type { ActionResult, CapsuleId } from '../game/types';
import { lab } from '../laboratory/lab';

export function buyCapsules(g: Game, id: CapsuleId, n: number): ActionResult {
  const c = CAPSULES[id];
  if (!lab.capsuleUnlocked(g.state, id)) return { ok: false, msg: 'Diese Kapsel ist noch nicht erforscht.' };
  const cost = c.price * n;
  if (g.state.resources.credits < cost) return { ok: false, msg: `Du brauchst ${cost} Credits.` };
  g.state.resources.credits -= cost;
  g.state.capsules[id] += n;
  return { ok: true, msg: `${n}× ${c.name} gekauft.` };
}

export function grant(g: Game, r: Reward) {
  const s = g.state;
  if (r.credits) s.resources.credits += r.credits;
  if (r.rp) s.resources.rp += r.rp;
  if (r.samples) s.resources.samples += r.samples;
  if (r.materials) s.resources.materials += r.materials;
  if (r.capsules) s.capsules.basic += r.capsules;
  if (r.xp) g.addResearcherXp(r.xp);
}
