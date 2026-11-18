import { BUILDING_MAP } from '../config/buildings';
import { JOB_IDS } from '../config/employees';
import { FLOORS } from '../config/floors';
import { RESEARCH_MAP } from '../config/research';
import { ITEM_IDS, RESOURCE_IDS } from '../config/resources';
import { SAVE_VERSION, createState } from '../game/state';
import type { GameState } from '../game/types';

export const SAVE_KEY = 'underground_empire_save';
export const BACKUP_KEY = 'underground_empire_backup';
const LOCK_KEY = 'underground_empire_session';
const EXPORT_PREFIX = 'UE2:';

interface Envelope {
  v: number;
  t: number;
  sum: string;
  data: unknown;
}

/** Minimal storage interface so tests can inject an in-memory store. */
export interface KV {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
  removeItem(k: string): void;
}

export function browserStorage(): KV | null {
  try {
    const ls = window.localStorage;
    const probe = '__ue_probe__';
    ls.setItem(probe, '1');
    ls.removeItem(probe);
    return ls;
  } catch {
    return null;
  }
}

export function checksum(str: string): string {
  let h = 2166136261;
  for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); }
  return (h >>> 0).toString(16);
}

const isNum = (v: unknown): v is number => typeof v === 'number' && isFinite(v);
const isObj = (v: unknown): v is Record<string, any> => typeof v === 'object' && v !== null && !Array.isArray(v);

/** Upgrades older save formats to the current one. */
export function migrate(data: any, fromVersion: number): any {
  let v = fromVersion;
  if (v < 2) {
    // v1 had no conveyors, auto-sell rules or daily missions.
    data.conveyorLevel = data.conveyorLevel ?? 0;
    data.autoSell = data.autoSell ?? undefined;
    data.daily = { date: '', list: [] };
    v = 2;
  }
  data.version = SAVE_VERSION;
  return data;
}

/**
 * Validates and repairs a parsed save. Fills missing fields with defaults and
 * rejects structurally corrupted data. Returns the state or throws.
 */
export function sanitize(raw: unknown): GameState {
  if (!isObj(raw)) throw new Error('Save data is not an object');
  const def = createState(isNum(raw.createdAt) ? raw.createdAt : Date.now());
  const s: any = { ...def, ...raw };

  // Resources
  if (!isObj(raw.resources)) throw new Error('Missing resources');
  s.resources = { ...def.resources };
  for (const r of RESOURCE_IDS) {
    const v = raw.resources[r];
    if (v !== undefined && !isNum(v)) throw new Error(`Invalid resource ${r}`);
    s.resources[r] = Math.max(0, v ?? 0);
  }

  // Floors
  if (!Array.isArray(raw.floors) || raw.floors.length < 1 || raw.floors.length > FLOORS.length) throw new Error('Invalid floors');
  s.floors = raw.floors.map((f: any, i: number) => {
    if (!isObj(f) || !isNum(f.slots)) throw new Error('Invalid floor');
    return { slots: Math.max(FLOORS[i].slots, Math.min(FLOORS[i].maxSlots, Math.floor(f.slots))) };
  });

  // Buildings
  if (!Array.isArray(raw.buildings)) throw new Error('Invalid buildings');
  const taken = new Set<string>();
  s.buildings = [];
  for (const b of raw.buildings) {
    if (!isObj(b) || !BUILDING_MAP[b.type] || !isNum(b.uid) || !isNum(b.floor) || !isNum(b.slot) || !isNum(b.level)) {
      throw new Error('Invalid building entry');
    }
    const d = BUILDING_MAP[b.type];
    if (b.floor < 1 || b.floor > s.floors.length) continue; // drop out-of-range
    if (b.slot < 0 || b.slot + d.size > s.floors[b.floor - 1].slots) continue;
    let clash = false;
    for (let i = 0; i < d.size; i++) if (taken.has(`${b.floor}:${b.slot + i}`)) clash = true;
    if (clash) continue;
    for (let i = 0; i < d.size; i++) taken.add(`${b.floor}:${b.slot + i}`);
    s.buildings.push({
      uid: b.uid, type: b.type, floor: b.floor, slot: b.slot,
      level: Math.max(1, Math.min(d.maxLevel, Math.floor(b.level))),
      progress: isNum(b.progress) ? Math.max(0, Math.min(1, b.progress)) : 0,
      buildLeft: isNum(b.buildLeft) ? Math.max(0, b.buildLeft) : 0,
      buildTotal: isNum(b.buildTotal) ? b.buildTotal : d.buildTime,
      broken: !!b.broken, repairLeft: isNum(b.repairLeft) ? b.repairLeft : 0, paused: !!b.paused,
      status: 'ok', efficiency: 0, produced: isNum(b.produced) ? b.produced : 0, cycles: isNum(b.cycles) ? b.cycles : 0,
    });
  }

  // Employees
  const okEmp = (e: any) => isObj(e) && isNum(e.id) && typeof e.name === 'string' && JOB_IDS.includes(e.job) && isNum(e.level);
  s.employees = (Array.isArray(raw.employees) ? raw.employees : []).filter(okEmp).map((e: any) => ({
    id: e.id, name: String(e.name).slice(0, 40), job: e.job, level: Math.max(1, Math.min(10, Math.floor(e.level))),
    xp: isNum(e.xp) ? Math.max(0, e.xp) : 0,
    assigned: isNum(e.assigned) && s.buildings.some((b: any) => b.uid === e.assigned) ? e.assigned : null,
  }));
  s.candidates = (Array.isArray(raw.candidates) ? raw.candidates : []).filter(okEmp);

  s.research = (Array.isArray(raw.research) ? raw.research : []).filter((id: unknown) => typeof id === 'string' && RESEARCH_MAP[id]);
  s.research = [...new Set(s.research)];

  // Unique id counter must exceed every id in use.
  const maxId = Math.max(0, ...s.buildings.map((b: any) => b.uid), ...s.employees.map((e: any) => e.id), ...s.candidates.map((e: any) => e.id));
  s.nextUid = Math.max(isNum(raw.nextUid) ? raw.nextUid : 1, maxId + 1);

  s.elevatorLevel = isNum(raw.elevatorLevel) ? Math.max(1, Math.min(20, Math.floor(raw.elevatorLevel))) : 1;
  s.conveyorLevel = isNum(raw.conveyorLevel) ? Math.max(0, Math.min(15, Math.floor(raw.conveyorLevel))) : 0;

  s.autoSell = { ...def.autoSell };
  s.market = { ...def.market };
  for (const i of ITEM_IDS) {
    const a = isObj(raw.autoSell) ? raw.autoSell[i] : undefined;
    if (isObj(a)) s.autoSell[i] = { on: !!a.on, keep: isNum(a.keep) ? Math.max(0, a.keep) : 50 };
    const m = isObj(raw.market) ? raw.market[i] : undefined;
    if (isObj(m) && isNum(m.trend) && isNum(m.pressure)) s.market[i] = { trend: m.trend, pressure: Math.max(0, m.pressure) };
  }

  s.events = Array.isArray(raw.events) ? raw.events.filter((e: any) => isObj(e) && isNum(e.id) && typeof e.type === 'string' && isNum(e.timeLeft)) : [];
  s.stats = { ...def.stats, ...(isObj(raw.stats) ? raw.stats : {}) };
  for (const k of ['totalEarned', 'runEarned', 'manualOre', 'built', 'upgrades', 'researchDone', 'ordersDone', 'eventsSeen', 'playTime', 'runTime', 'historyClock', 'historyAcc']) {
    if (!isNum(s.stats[k])) s.stats[k] = 0;
  }
  if (!isObj(s.stats.produced)) s.stats.produced = {};
  if (!isObj(s.stats.sold)) s.stats.sold = {};
  if (!Array.isArray(s.stats.history)) s.stats.history = [];
  s.prestige = { ...def.prestige, ...(isObj(raw.prestige) ? raw.prestige : {}) };
  if (!isObj(s.prestige.perks)) s.prestige.perks = {};
  for (const k of ['blueprints', 'totalBlueprints', 'count']) if (!isNum(s.prestige[k])) s.prestige[k] = 0;
  s.settings = { ...def.settings, ...(isObj(raw.settings) ? raw.settings : {}) };
  const tut = isObj(raw.tutorial) ? raw.tutorial : {};
  // Saves from before the tutorial existed belong to experienced players: skip it.
  s.tutorial = { step: isNum(tut.step) ? tut.step : 0, done: typeof tut.done === 'boolean' ? tut.done : !isObj(raw.tutorial),
    tips: Array.isArray(tut.tips) ? tut.tips.filter((t: unknown) => typeof t === 'string') : [] };
  s.achievements = Array.isArray(raw.achievements) ? raw.achievements.filter((a: unknown) => typeof a === 'string') : [];
  if (!isObj(raw.daily) || !Array.isArray(raw.daily.list)) s.daily = { date: '', list: [] };
  s.mainMission = isNum(raw.mainMission) ? Math.max(0, Math.floor(raw.mainMission)) : 0;
  s.lastTick = isNum(raw.lastTick) ? raw.lastTick : Date.now();
  s.version = SAVE_VERSION;
  return s as GameState;
}

export function serialize(state: GameState): string {
  const data = JSON.stringify(state);
  const env: Envelope = { v: SAVE_VERSION, t: Date.now(), sum: checksum(data), data: state };
  return JSON.stringify(env);
}

export function parseEnvelope(text: string): GameState {
  const env = JSON.parse(text) as Envelope;
  if (!isObj(env) || !isNum(env.v) || !isObj(env.data)) throw new Error('Kein Spielstand');
  if (env.v > SAVE_VERSION) throw new Error('Spielstand stammt aus einer neueren Version');
  if (env.v === SAVE_VERSION && checksum(JSON.stringify(env.data)) !== env.sum) throw new Error('Prüfsumme falsch (beschädigt)');
  const data = env.v < SAVE_VERSION ? migrate(env.data, env.v) : env.data;
  return sanitize(data);
}

export type LoadResult = { state: GameState; source: 'main' | 'backup' | 'new'; error?: string };

export function loadGame(kv: KV | null): LoadResult {
  if (!kv) return { state: createState(), source: 'new', error: 'Der Browser erlaubt kein Speichern: Dein Fortschritt geht beim Schließen verloren.' };
  const main = kv.getItem(SAVE_KEY);
  if (!main) return { state: createState(), source: 'new' };
  try {
    return { state: parseEnvelope(main), source: 'main' };
  } catch (e) {
    const backup = kv.getItem(BACKUP_KEY);
    if (backup) {
      try {
        return { state: parseEnvelope(backup), source: 'backup', error: `Der Spielstand war beschädigt (${(e as Error).message}). Die Sicherung wurde geladen.` };
      } catch { /* fall through */ }
    }
    // Keep the damaged data for manual recovery instead of overwriting it.
    try { kv.setItem(SAVE_KEY + '_damaged', main); } catch { /* ignore */ }
    return { state: createState(), source: 'new', error: 'Der Spielstand war beschädigt und keine Sicherung war nutzbar. Ein neues Spiel wurde gestartet.' };
  }
}

/** Writes the save; keeps the previous good save as backup. Returns false on failure. */
export function saveGame(kv: KV | null, state: GameState, now = Date.now()): boolean {
  if (!kv) return false;
  try {
    state.lastTick = now;
    const text = serialize(state);
    parseEnvelope(text); // verify before replacing anything
    const prev = kv.getItem(SAVE_KEY);
    if (prev) kv.setItem(BACKUP_KEY, prev);
    kv.setItem(SAVE_KEY, text);
    return true;
  } catch {
    return false;
  }
}

export function exportSave(state: GameState): string {
  const text = serialize(state);
  const bytes = new TextEncoder().encode(text);
  let bin = '';
  bytes.forEach(b => (bin += String.fromCharCode(b)));
  return EXPORT_PREFIX + btoa(bin);
}

export function importSave(code: string): GameState {
  const trimmed = code.trim();
  if (!trimmed.startsWith(EXPORT_PREFIX)) throw new Error('Das ist kein gültiger Underground-Empire-Code.');
  const bin = atob(trimmed.slice(EXPORT_PREFIX.length));
  const bytes = Uint8Array.from(bin, c => c.charCodeAt(0));
  return parseEnvelope(new TextDecoder().decode(bytes));
}

export function wipeSave(kv: KV | null): void {
  if (!kv) return;
  kv.removeItem(SAVE_KEY);
  kv.removeItem(BACKUP_KEY);
}

// ---------- Single-tab lock: prevents two tabs from saving over each other (duplicate earnings) ----------

export function claimSession(kv: KV | null, id: string, now = Date.now()): void {
  try { kv?.setItem(LOCK_KEY, JSON.stringify({ id, t: now })); } catch { /* ignore */ }
}

export function sessionOwner(kv: KV | null): { id: string; t: number } | null {
  try {
    const v = kv?.getItem(LOCK_KEY);
    return v ? JSON.parse(v) : null;
  } catch {
    return null;
  }
}
