import { BIOME_ORDER } from '../config/biomes';
import { ELEMENTS } from '../config/elements';
import { CAPSULE_IDS } from '../config/items';
import { MUTATION_IDS } from '../config/mutations';
import { RESEARCH_MAP } from '../config/research';
import { SPECIES_MAP } from '../config/species';
import { SAVE_VERSION, createState } from '../game/state';
import type { Creature, GameState } from '../game/types';

export const SAVE_KEY = 'creature_lab_save';
export const BACKUP_KEY = 'creature_lab_backup';
const LOCK_KEY = 'creature_lab_session';
const PREFIX = 'CL1:';

export interface KV { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void }

export function browserStorage(): KV | null {
  try { const ls = window.localStorage; ls.setItem('__cl', '1'); ls.removeItem('__cl'); return ls; } catch { return null; }
}

export function checksum(str: string): string {
  let h = 2166136261;
  for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); }
  return (h >>> 0).toString(16);
}

const isNum = (v: unknown): v is number => typeof v === 'number' && isFinite(v);
const isObj = (v: unknown): v is Record<string, any> => typeof v === 'object' && v !== null && !Array.isArray(v);
const clamp = (v: number, a: number, b: number) => Math.max(a, Math.min(b, v));

/** Future format changes go here. */
export function migrate(data: any, from: number): any {
  let v = from;
  if (v < 1) v = 1;
  data.version = SAVE_VERSION;
  return data;
}

function sanitizeCreature(c: any): Creature | null {
  if (!isObj(c) || !isNum(c.uid) || !SPECIES_MAP[c.species] || !isNum(c.level) || !isObj(c.genes)) return null;
  const pair = (p: any) => (Array.isArray(p) && p.length === 2 && p.every(isNum) ? [clamp(Math.round(p[0]), 0, 15), clamp(Math.round(p[1]), 0, 15)] as [number, number] : [5, 5] as [number, number]);
  const el = (e: any) => (ELEMENTS.includes(e) ? e : SPECIES_MAP[c.species].element);
  const mu = (m: any) => (MUTATION_IDS.includes(m) ? m : null);
  const g = c.genes;
  return {
    uid: c.uid, species: c.species, nickname: typeof c.nickname === 'string' ? c.nickname.slice(0, 20) : undefined,
    level: clamp(Math.floor(c.level), 1, 50), xp: isNum(c.xp) ? Math.max(0, c.xp) : 0, hp: isNum(c.hp) ? Math.max(0, c.hp) : 1,
    genes: { power: pair(g.power), speed: pair(g.speed), defense: pair(g.defense),
      element: [el(g.element?.[0]), el(g.element?.[1])], mutation: [mu(g.mutation?.[0]), mu(g.mutation?.[1])] },
    mutation: mu(c.mutation), origin: ['wild', 'bred', 'starter'].includes(c.origin) ? c.origin : 'wild',
    generation: isNum(c.generation) ? c.generation : 1, parents: Array.isArray(c.parents) && c.parents.length === 2 ? [c.parents[0], c.parents[1]] : undefined,
    caughtAt: isNum(c.caughtAt) ? c.caughtAt : Date.now(), caughtIn: BIOME_ORDER.includes(c.caughtIn) ? c.caughtIn : undefined,
    history: Array.isArray(c.history) ? c.history.filter((h: any) => isObj(h) && typeof h.type === 'string').slice(-40) : [],
    favorite: !!c.favorite,
  };
}

/** Validates and repairs a parsed save. Throws on structural corruption. */
export function sanitize(raw: unknown): GameState {
  if (!isObj(raw)) throw new Error('Kein Spielstand');
  const def = createState(isNum(raw.createdAt) ? raw.createdAt : Date.now());
  if (!Array.isArray(raw.creatures)) throw new Error('Kreaturen fehlen');
  const s: any = { ...def, ...raw };
  s.creatures = raw.creatures.map(sanitizeCreature).filter(Boolean);
  const uids = new Set(s.creatures.map((c: Creature) => c.uid));
  s.team = (Array.isArray(raw.team) ? raw.team : []).filter((u: number) => uids.has(u));
  if (!s.team.length && s.creatures.length) s.team = [s.creatures[0].uid];
  s.resources = { ...def.resources };
  for (const k of Object.keys(def.resources)) s.resources[k] = isNum(raw.resources?.[k]) ? Math.max(0, raw.resources[k]) : 0;
  s.capsules = { ...def.capsules };
  for (const k of CAPSULE_IDS) s.capsules[k] = isNum(raw.capsules?.[k]) ? Math.max(0, Math.floor(raw.capsules[k])) : 0;
  s.player = { ...def.player, ...(isObj(raw.player) ? raw.player : {}) };
  if (!BIOME_ORDER.includes(s.player.biome)) s.player.biome = 'valley';
  s.researcher = { level: clamp(Math.floor(raw.researcher?.level ?? 1), 1, 30), xp: Math.max(0, raw.researcher?.xp ?? 0) };
  s.research = (Array.isArray(raw.research) ? raw.research : []).filter((r: string) => RESEARCH_MAP[r]);
  s.unlockedBiomes = (Array.isArray(raw.unlockedBiomes) ? raw.unlockedBiomes : ['valley']).filter((b: any) => BIOME_ORDER.includes(b));
  if (!s.unlockedBiomes.includes('valley')) s.unlockedBiomes.unshift('valley');
  s.dex = isObj(raw.dex) ? Object.fromEntries(Object.entries(raw.dex).filter(([k, v]) => SPECIES_MAP[k] && isObj(v))) : {};
  s.incubators = (Array.isArray(raw.incubators) ? raw.incubators : []).filter((i: any) => isObj(i) && isNum(i.readyAt) && sanitizeCreature(i.egg)).map((i: any) => ({ ...i, egg: sanitizeCreature(i.egg) }));
  for (const k of ['discovered', 'talked', 'claimed', 'achievements']) s[k] = Array.isArray(raw[k]) ? raw[k].filter((x: unknown) => typeof x === 'string') : [];
  s.upgrades = isObj(raw.upgrades) ? raw.upgrades : {};
  s.nodes = isObj(raw.nodes) ? raw.nodes : {};
  s.stats = { ...def.stats, ...(isObj(raw.stats) ? raw.stats : {}) };
  s.settings = { ...def.settings, ...(isObj(raw.settings) ? raw.settings : {}) };
  s.tutorial = { ...def.tutorial, ...(isObj(raw.tutorial) ? raw.tutorial : {}) };
  if (!isObj(raw.daily) || !Array.isArray(raw.daily.list)) s.daily = def.daily;
  const maxUid = Math.max(0, ...s.creatures.map((c: Creature) => c.uid), ...s.incubators.map((i: any) => i.egg.uid));
  s.nextUid = Math.max(isNum(raw.nextUid) ? raw.nextUid : 1, maxUid + 1);
  s.clock = isNum(raw.clock) ? ((raw.clock % 1440) + 1440) % 1440 : def.clock;
  s.version = SAVE_VERSION;
  return s as GameState;
}

export function serialize(state: GameState): string {
  const data = JSON.stringify(state);
  return JSON.stringify({ v: SAVE_VERSION, t: Date.now(), sum: checksum(data), data: state });
}

export function parseEnvelope(text: string): GameState {
  const env = JSON.parse(text);
  if (!isObj(env) || !isNum(env.v) || !isObj(env.data)) throw new Error('Kein Spielstand');
  if (env.v > SAVE_VERSION) throw new Error('Spielstand aus neuerer Version');
  if (env.v === SAVE_VERSION && checksum(JSON.stringify(env.data)) !== env.sum) throw new Error('Prüfsumme falsch');
  return sanitize(env.v < SAVE_VERSION ? migrate(env.data, env.v) : env.data);
}

export type LoadResult = { state: GameState; source: 'main' | 'backup' | 'new'; error?: string };

export function loadGame(kv: KV | null): LoadResult {
  if (!kv) return { state: createState(), source: 'new', error: 'Der Browser erlaubt kein Speichern: Fortschritt geht beim Schließen verloren.' };
  const main = kv.getItem(SAVE_KEY);
  if (!main) return { state: createState(), source: 'new' };
  try { return { state: parseEnvelope(main), source: 'main' }; } catch (e) {
    const backup = kv.getItem(BACKUP_KEY);
    if (backup) { try { return { state: parseEnvelope(backup), source: 'backup', error: `Spielstand beschädigt (${(e as Error).message}). Sicherung geladen.` }; } catch { /* fall through */ } }
    try { kv.setItem(SAVE_KEY + '_damaged', main); } catch { /* ignore */ }
    return { state: createState(), source: 'new', error: 'Spielstand beschädigt, keine Sicherung nutzbar. Neues Spiel gestartet.' };
  }
}

export function saveGame(kv: KV | null, state: GameState, now = Date.now()): boolean {
  if (!kv) return false;
  try {
    state.lastTick = now;
    const text = serialize(state);
    parseEnvelope(text);
    const prev = kv.getItem(SAVE_KEY);
    if (prev) kv.setItem(BACKUP_KEY, prev);
    kv.setItem(SAVE_KEY, text);
    return true;
  } catch { return false; }
}

export function exportSave(state: GameState): string {
  const bytes = new TextEncoder().encode(serialize(state));
  let bin = '';
  bytes.forEach(b => (bin += String.fromCharCode(b)));
  return PREFIX + btoa(bin);
}

export function importSave(code: string): GameState {
  const t = code.trim();
  if (!t.startsWith(PREFIX)) throw new Error('Das ist kein Creature-Lab-Code.');
  const bin = atob(t.slice(PREFIX.length));
  return parseEnvelope(new TextDecoder().decode(Uint8Array.from(bin, c => c.charCodeAt(0))));
}

export function wipeSave(kv: KV | null) { kv?.removeItem(SAVE_KEY); kv?.removeItem(BACKUP_KEY); }

export function claimSession(kv: KV | null, id: string) { try { kv?.setItem(LOCK_KEY, JSON.stringify({ id, t: Date.now() })); } catch { /* ignore */ } }
export function sessionOwner(kv: KV | null): { id: string } | null { try { const v = kv?.getItem(LOCK_KEY); return v ? JSON.parse(v) : null; } catch { return null; } }
