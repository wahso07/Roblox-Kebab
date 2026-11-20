import { BALANCE } from '../config/balance';
import { CAPSULES } from '../config/items';
import { UPGRADE_MAP } from '../config/upgrades';
import type { Game } from '../game/Game';
import type { ActionResult, CapsuleId, GameState } from '../game/types';
import { gainXp } from '../creatures/creatures';

const lvl = (s: GameState, id: string) => s.upgrades[id] ?? 0;
const has = (s: GameState, id: string) => s.research.includes(id);

/** All laboratory effects in one place. */
export const lab = {
  teamSize: (s: GameState) => BALANCE.baseTeam + ['team_4', 'team_5', 'team_6'].filter(r => has(s, r)).length,
  storage: (s: GameState) => BALANCE.baseStorage + lvl(s, 'storage') * 10,
  catchBonus: (s: GameState) => lvl(s, 'capture') * BALANCE.catch.capturePerLevel,
  rpMult: (s: GameState) => 1 + lvl(s, 'research') * 0.2,
  incubators: (s: GameState) => 1 + lvl(s, 'incubators'),
  analysis: (s: GameState) => lvl(s, 'analysis'),
  speed: (s: GameState) => 1 + lvl(s, 'boots') * 0.12,
  scanner: (s: GameState) => lvl(s, 'scanner'),
  trainingXp: (s: GameState) => 40 + lvl(s, 'training') * 30,
  breedTime: (s: GameState) => BALANCE.breeding.baseSeconds * (has(s, 'breed_fast') ? 0.6 : 1),
  mutationMult: (s: GameState) => (has(s, 'mut_scan') ? 2 : 1),
  matsMult: (s: GameState) => (has(s, 'evo_eff') ? 1 - BALANCE.evolution.matsDiscount : 1),
  capsuleUnlocked: (s: GameState, id: CapsuleId) => !CAPSULES[id].research || has(s, CAPSULES[id].research!),
};

export function buyUpgrade(g: Game, id: string): ActionResult {
  const u = UPGRADE_MAP[id];
  const l = lvl(g.state, id);
  if (l >= u.max) return { ok: false, msg: 'Bereits voll ausgebaut.' };
  const cost = Math.round(u.cost(l));
  if (g.state.resources.credits < cost) return { ok: false, msg: `Du brauchst ${cost} Credits.` };
  g.state.resources.credits -= cost;
  g.state.upgrades[id] = l + 1;
  g.bus.emit('upgrade', id);
  return { ok: true, msg: `${u.name} verbessert: ${u.desc(l + 1)}.` };
}

export function train(g: Game, uid: number): ActionResult {
  const c = g.state.creatures.find(x => x.uid === uid);
  if (!c) return { ok: false };
  if (c.level >= BALANCE.maxLevel) return { ok: false, msg: 'Schon auf Höchststufe.' };
  if (g.state.resources.credits < BALANCE.trainingCost) return { ok: false, msg: `Training kostet ${BALANCE.trainingCost} Credits.` };
  g.state.resources.credits -= BALANCE.trainingCost;
  const ups = gainXp(g, c, lab.trainingXp(g.state));
  return { ok: true, msg: ups ? `Training erfolgreich! Stufe ${c.level}.` : `+${lab.trainingXp(g.state)} EP.` };
}
