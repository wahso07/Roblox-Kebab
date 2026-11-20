import { BALANCE } from '../config/balance';
import type { GameState } from './types';

export const SAVE_VERSION = 1;

export function createState(now = Date.now()): GameState {
  return {
    version: SAVE_VERSION,
    createdAt: now,
    lastTick: now,
    started: false,
    player: { biome: 'valley', x: -1, y: -1, dir: 0 },
    researcher: { level: 1, xp: 0 },
    resources: { credits: BALANCE.start.credits, rp: 0, samples: BALANCE.start.samples, materials: BALANCE.start.materials },
    capsules: { basic: BALANCE.start.capsules, plus: 0, pro: 0, quantum: 0 },
    creatures: [],
    team: [],
    nextUid: 1,
    dex: {},
    incubators: [],
    research: [],
    upgrades: {},
    unlockedBiomes: ['valley'],
    discovered: [],
    nodes: {},
    talked: [],
    mainMission: 0,
    daily: { date: '', list: [] },
    claimed: [],
    achievements: [],
    stats: { caught: 0, bred: 0, evolved: 0, mutations: 0, battlesWon: 0, released: 0, steps: 0, playTime: 0, encounters: 0, rareCaught: 0, nodesCollected: 0, failedCatches: 0 },
    tutorial: { step: 0, done: false, tips: [] },
    settings: { sfx: true, music: true, autosave: true, joystickLeft: true },
    clock: 8 * 60,
  };
}
