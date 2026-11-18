import { BALANCE } from '../config/balance';
import { FLOORS, expandCost } from '../config/floors';
import { PERKS } from '../config/prestige';
import { RESEARCH_MAP } from '../config/research';
import type { Game } from '../game/Game';
import type { ActionResult, Amounts } from '../game/types';
import { createState } from '../game/state';
import { canAfford, pay } from '../economy/costs';
import { rebaseDaily } from '../missions/missions';

export function canUnlockFloor(g: Game): { ok: boolean; reason?: string; cost?: Amounts } {
  const depth = g.state.floors.length + 1;
  const f = FLOORS[depth - 1];
  if (!f) return { ok: false, reason: 'Tiefste Etage erreicht.' };
  if (f.research && !g.state.research.includes(f.research)) {
    return { ok: false, reason: `Braucht die Forschung: ${RESEARCH_MAP[f.research].name}.`, cost: f.unlockCost };
  }
  if (!canAfford(g.state, f.unlockCost)) return { ok: false, reason: 'Nicht genug Ressourcen.', cost: f.unlockCost };
  return { ok: true, cost: f.unlockCost };
}

export function unlockFloor(g: Game): ActionResult {
  const chk = canUnlockFloor(g);
  if (!chk.ok) return { ok: false, msg: chk.reason };
  const depth = g.state.floors.length + 1;
  const f = FLOORS[depth - 1];
  pay(g.state, f.unlockCost);
  g.state.floors.push({ slots: f.slots });
  g.bus.emit('floor', depth);
  return { ok: true, msg: `Etage -${depth} „${f.name}“ freigegraben!` };
}

export function canExpand(g: Game, depth: number): { ok: boolean; reason?: string; cost?: Amounts } {
  const fs = g.state.floors[depth - 1];
  const f = FLOORS[depth - 1];
  if (!fs) return { ok: false, reason: 'Etage gesperrt.' };
  if (fs.slots >= f.maxSlots) return { ok: false, reason: 'Etage vollständig ausgegraben.' };
  const cost = expandCost(depth, fs.slots);
  if (!canAfford(g.state, cost)) return { ok: false, reason: 'Nicht genug Ressourcen.', cost };
  return { ok: true, cost };
}

export function expandFloor(g: Game, depth: number): ActionResult {
  const chk = canExpand(g, depth);
  if (!chk.ok) return { ok: false, msg: chk.reason };
  pay(g.state, chk.cost!);
  g.state.floors[depth - 1].slots++;
  g.bus.emit('expand', depth);
  return { ok: true, msg: `Etage -${depth} erweitert.` };
}

// ---------------- RECONSTRUCTION (prestige) ----------------

export function prestigeGain(g: Game): number {
  const e = g.state.stats.runEarned;
  if (e < BALANCE.prestige.minRunEarned) return 0;
  return Math.floor(BALANCE.prestige.factor * Math.sqrt(e / BALANCE.prestige.minRunEarned));
}

export function canPrestige(g: Game): { ok: boolean; reason?: string } {
  if (g.state.stats.runEarned < BALANCE.prestige.minRunEarned) {
    return { ok: false, reason: `Verdiene ${BALANCE.prestige.minRunEarned.toLocaleString('de-DE')} $ in diesem Durchlauf.` };
  }
  return { ok: true };
}

export function reconstruct(g: Game): ActionResult {
  const chk = canPrestige(g);
  if (!chk.ok) return { ok: false, msg: chk.reason };
  const old = g.state;
  const gain = prestigeGain(g);
  const prestige = { ...old.prestige, perks: { ...old.prestige.perks } };
  prestige.blueprints += gain;
  prestige.totalBlueprints += gain;
  prestige.count++;
  const archive = prestige.perks.archives ?? 0;
  const keptResearch = old.research.filter(id => (RESEARCH_MAP[id]?.tier ?? 9) <= archive);
  const fresh = createState(Date.now(), {
    prestige, settings: old.settings, achievements: old.achievements, tutorial: old.tutorial,
    totalEarned: old.stats.totalEarned, playTime: old.stats.playTime, research: keptResearch,
  });
  fresh.stats.researchDone = keptResearch.length;
  fresh.mainMission = old.mainMission;
  fresh.mainClaimable = false;
  fresh.daily = old.daily;
  g.load(fresh);
  rebaseDaily(g.state);
  g.bus.emit('prestige', gain);
  return { ok: true, msg: `Neuaufbau abgeschlossen! +${gain} Baupläne.` };
}

export function buyPerk(g: Game, id: string): ActionResult {
  const p = PERKS.find(x => x.id === id);
  if (!p) return { ok: false };
  const pr = g.state.prestige;
  const lvl = pr.perks[id] ?? 0;
  if (lvl >= p.maxLevel) return { ok: false, msg: 'Höchststufe.' };
  const cost = p.cost(lvl);
  if (pr.blueprints < cost) return { ok: false, msg: `Braucht ${cost} Baupläne.` };
  pr.blueprints -= cost;
  pr.perks[id] = lvl + 1;
  // Immediate effects for perks that act on the current run.
  if (id === 'lift') g.state.elevatorLevel++;
  g.refreshMods();
  return { ok: true, msg: `${p.name} auf Stufe ${lvl + 1}.` };
}
