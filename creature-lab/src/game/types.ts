// Core data model shared by simulation, rendering and UI.

export type Element = 'flame' | 'aqua' | 'nature' | 'volt' | 'frost' | 'shadow';
export type Rarity = 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary' | 'mythic';
export type MutationId = 'crystal' | 'shadow' | 'golden' | 'ancient' | 'radiant';
export type BiomeId = 'valley' | 'ember' | 'frost' | 'crystal' | 'shadow';
export type StatId = 'hp' | 'atk' | 'def' | 'spd';
export type Zone = 'grass' | 'water' | 'cave' | 'any';
export type TimeOfDay = 'day' | 'night';
export type ResourceId = 'credits' | 'rp' | 'samples' | 'materials';
export type CapsuleId = 'basic' | 'plus' | 'pro' | 'quantum';

export interface Stats { hp: number; atk: number; def: number; spd: number }

/** Diploid genes: two alleles per gene. Numeric alleles range 0..15. */
export interface Genes {
  power: [number, number];
  speed: [number, number];
  defense: [number, number];
  element: [Element, Element];
  mutation: [MutationId | null, MutationId | null];
}

export interface EvolutionReq {
  to: string;
  level: number;
  materials: number;
  research?: string;
  gene?: { gene: 'power' | 'speed' | 'defense'; min: number };
  biome?: BiomeId;
  time?: TimeOfDay;
}

export interface SpeciesDef {
  id: string;
  num: number;
  name: string;
  family: string;
  stage: 1 | 2 | 3;
  element: Element;
  rarity: Rarity;
  biome: BiomeId;
  base: Stats;
  growth: Stats; // per-stat growth multiplier (~0.8 .. 1.25)
  desc: string;
  habitat: string;
  zone: Zone;
  time?: TimeOfDay;
  catchRate: number; // 0..1 base catch chance at full HP with a basic capsule
  evolves?: EvolutionReq;
  abilities: string[];
  art: import('../creatures/art').ArtSpec;
}

export interface HistoryEntry {
  type: 'caught' | 'evolved' | 'bred' | 'mutated' | 'starter';
  at: number;
  from?: string;
  to?: string;
  note?: string;
}

export interface Creature {
  uid: number;
  species: string;
  nickname?: string;
  level: number;
  xp: number;
  hp: number; // current HP
  genes: Genes;
  mutation: MutationId | null;
  origin: 'wild' | 'bred' | 'starter';
  generation: number;
  parents?: [number, number];
  caughtAt: number;
  caughtIn?: BiomeId;
  history: HistoryEntry[];
  favorite?: boolean;
}

export interface Incubator {
  parentA: number;
  parentB: number;
  readyAt: number; // epoch ms
  egg: Creature; // pre-rolled offspring, revealed when hatched
}

export interface DexEntry {
  seen: number;
  caught: number;
  firstSeen?: number;
  firstCaught?: number;
  mutations: MutationId[];
}

export interface MissionProgress {
  id: string;
  baseline: number;
  claimed: boolean;
}

export interface Settings {
  sfx: boolean;
  music: boolean;
  autosave: boolean;
  joystickLeft: boolean;
}

export interface GameState {
  version: number;
  createdAt: number;
  lastTick: number;
  started: boolean;
  player: { biome: BiomeId; x: number; y: number; dir: number };
  researcher: { level: number; xp: number };
  resources: Record<ResourceId, number>;
  capsules: Record<CapsuleId, number>;
  creatures: Creature[];
  team: number[]; // creature uids
  nextUid: number;
  dex: Record<string, DexEntry>;
  incubators: Incubator[];
  research: string[];
  upgrades: Record<string, number>;
  unlockedBiomes: BiomeId[];
  discovered: string[]; // area ids and hidden spots
  nodes: Record<string, number>; // resource node id -> respawn time (epoch ms)
  talked: string[]; // npc ids that gave their gift / defeated trainers
  mainMission: number;
  daily: { date: string; list: MissionProgress[] };
  claimed: string[]; // claimed side missions and milestones
  achievements: string[];
  stats: {
    caught: number; bred: number; evolved: number; mutations: number; battlesWon: number;
    released: number; steps: number; playTime: number; encounters: number; rareCaught: number;
    nodesCollected: number; failedCatches: number;
  };
  tutorial: { step: number; done: boolean; tips: string[] };
  settings: Settings;
  clock: number; // in-game minutes (0..1440) for day/night
}

export interface ActionResult { ok: boolean; msg?: string }
