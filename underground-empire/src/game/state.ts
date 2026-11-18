import { BALANCE } from '../config/balance';
import { FLOORS } from '../config/floors';
import { ITEM_IDS, RESOURCE_IDS } from '../config/resources';
import type { GameState, ItemId, MarketEntry, AutoSellRule, ResourceId, PrestigeState, Settings } from './types';

export const SAVE_VERSION = 2;

export function emptyResources(): Record<ResourceId, number> {
  return Object.fromEntries(RESOURCE_IDS.map(r => [r, 0])) as Record<ResourceId, number>;
}

export function defaultSettings(): Settings {
  return { sfx: true, ambient: true, autosave: true };
}

export function defaultPrestige(): PrestigeState {
  return { blueprints: 0, totalBlueprints: 0, count: 0, perks: {} };
}

/** Creates a brand-new facility. Prestige data / settings can be carried over. */
export function createState(now = Date.now(), carry?: Partial<Pick<GameState, 'prestige' | 'settings' | 'achievements' | 'tutorial'>> & { totalEarned?: number; playTime?: number; research?: string[] }): GameState {
  const resources = emptyResources();
  const prestige = carry?.prestige ?? defaultPrestige();
  resources.money = BALANCE.startMoney + (prestige.perks.seed ?? 0) * 1500;
  const market = Object.fromEntries(ITEM_IDS.map(i => [i, { trend: 1, pressure: 0 } as MarketEntry])) as Record<ItemId, MarketEntry>;
  const autoSell = Object.fromEntries(ITEM_IDS.map(i => [i, { on: false, keep: 50 } as AutoSellRule])) as Record<ItemId, AutoSellRule>;
  return {
    version: SAVE_VERSION,
    createdAt: now,
    lastTick: now,
    resources,
    floors: [{ slots: FLOORS[0].slots }],
    buildings: [],
    nextUid: 1,
    employees: [],
    candidates: [],
    candidateTimer: 0,
    research: carry?.research ?? [],
    elevatorLevel: 1 + (prestige.perks.lift ?? 0),
    conveyorLevel: 0,
    autoSell,
    market,
    events: [],
    nextEventIn: BALANCE.events.firstDelay,
    eventSeq: 1,
    mainMission: 0,
    mainClaimable: false,
    daily: { date: '', list: [] },
    achievements: carry?.achievements ?? [],
    stats: {
      totalEarned: carry?.totalEarned ?? 0,
      runEarned: 0,
      produced: {},
      sold: {},
      manualOre: 0,
      built: 0,
      upgrades: 0,
      researchDone: 0,
      ordersDone: 0,
      eventsSeen: 0,
      playTime: carry?.playTime ?? 0,
      runTime: 0,
      history: [],
      historyClock: 0,
      historyAcc: 0,
    },
    prestige,
    settings: carry?.settings ?? defaultSettings(),
    tutorial: carry?.tutorial ?? { step: 0, done: false, tips: [] },
    unpaid: false,
  };
}
