// Core type definitions shared by simulation, rendering and UI.

export type ItemId =
  | 'ore' | 'metal' | 'fuel' | 'components' | 'electronics'
  | 'machinery' | 'modules' | 'cores' | 'data';
export type ResourceId = 'money' | 'rp' | ItemId;
export type Amounts = Partial<Record<ResourceId, number>>;

export type BuildingCategory = 'infrastructure' | 'resource' | 'manufacturing' | 'management' | 'research';
export type JobId = 'worker' | 'technician' | 'engineer' | 'manager' | 'scientist';
export type ResearchBranch = 'energy' | 'mining' | 'manufacturing' | 'automation' | 'logistics' | 'management' | 'advanced';

export interface ResourceDef {
  id: ResourceId;
  name: string;
  /** base market price (0 = not tradable) */
  base: number;
  /** market depth: how many units it takes to push the price down noticeably */
  depth: number;
  buyable: boolean;
}

export interface Recipe {
  in: Amounts;
  out: Amounts;
  /** seconds per cycle at level 1 and 100% efficiency */
  time: number;
}

export interface BuildingDef {
  id: string;
  name: string;
  category: BuildingCategory;
  description: string;
  size: 1 | 2;
  /** shallowest floor (1 = floor -1) where it can be built; deeper floors also allowed */
  minFloor: number;
  cost: Amounts;
  /** construction cost multiplier per existing building of this type */
  costGrowth: number;
  buildTime: number;
  maxLevel: number;
  /** >0 produces electricity, <0 consumes it (at level 1) */
  power: number;
  /** fuel per second burned by power producers at level 1 */
  fuel?: number;
  /** money per second at level 1 */
  upkeep: number;
  recipe?: Recipe;
  /** number of employees needed for 100% staffing */
  staff: number;
  jobs: JobId[];
  /** extra item storage per level */
  storage?: number;
  /** extra employee capacity per level */
  employeeCap?: number;
  /** XP multiplier bonus per level (training) */
  xpBonus?: number;
  /** maintenance: efficiency bonus per level on its floor & breakdown reduction */
  maintenance?: number;
  /** research id required before it can be built */
  research?: string;
  /** may break down randomly */
  canBreak: boolean;
}

export type BuildingStatus =
  | 'ok' | 'constructing' | 'no_power' | 'no_input' | 'storage_full'
  | 'broken' | 'paused' | 'no_fuel' | 'idle';

export interface Building {
  uid: number;
  type: string;
  floor: number; // 1-based depth
  slot: number;
  level: number;
  progress: number;
  buildLeft: number;
  buildTotal: number;
  broken: boolean;
  repairLeft: number;
  paused: boolean;
  status: BuildingStatus;
  efficiency: number;
  produced: number;
  cycles: number;
}

export interface Employee {
  id: number;
  name: string;
  job: JobId;
  level: number;
  xp: number;
  assigned: number | null; // building uid
}

export interface MarketEntry {
  trend: number;
  pressure: number;
}

export interface AutoSellRule {
  on: boolean;
  keep: number;
}

export interface ActiveEvent {
  id: number;
  type: string;
  timeLeft: number;
  /** target building uid / item etc. */
  target?: number;
  item?: ItemId;
  amount?: number;
  reward?: number;
  delivered?: number;
  accepted?: boolean;
}

export type MissionKind =
  | 'manual' | 'build' | 'produce' | 'sell' | 'earn' | 'hire' | 'assign' | 'level'
  | 'elevator' | 'floor' | 'research' | 'prestige' | 'upgrades' | 'orders' | 'money';

export interface MissionGoal {
  kind: MissionKind;
  target?: string;
  count: number;
}

export interface DailyMission {
  id: string;
  text: string;
  goal: MissionGoal;
  baseline: number;
  reward: Amounts;
  claimed: boolean;
}

export interface GameStats {
  totalEarned: number; // lifetime, survives prestige
  runEarned: number;
  produced: Partial<Record<ResourceId, number>>;
  sold: Partial<Record<ResourceId, number>>;
  manualOre: number;
  built: number;
  upgrades: number;
  researchDone: number;
  ordersDone: number;
  eventsSeen: number;
  playTime: number;
  runTime: number;
  history: number[]; // money per minute samples
  historyClock: number;
  historyAcc: number;
}

export interface PrestigeState {
  blueprints: number; // spendable
  totalBlueprints: number; // ever earned (passive bonus)
  count: number;
  perks: Record<string, number>;
}

export interface Settings {
  sfx: boolean;
  ambient: boolean;
  autosave: boolean;
}

export interface TutorialState {
  step: number;
  done: boolean;
  tips: string[];
}

export interface GameState {
  version: number;
  createdAt: number;
  lastTick: number;
  resources: Record<ResourceId, number>;
  floors: { slots: number }[];
  buildings: Building[];
  nextUid: number;
  employees: Employee[];
  candidates: Employee[];
  candidateTimer: number;
  research: string[];
  elevatorLevel: number;
  conveyorLevel: number;
  autoSell: Record<ItemId, AutoSellRule>;
  market: Record<ItemId, MarketEntry>;
  events: ActiveEvent[];
  nextEventIn: number;
  eventSeq: number;
  mainMission: number;
  mainClaimable: boolean;
  daily: { date: string; list: DailyMission[] };
  achievements: string[];
  stats: GameStats;
  prestige: PrestigeState;
  settings: Settings;
  tutorial: TutorialState;
  unpaid: boolean;
}

export interface ActionResult {
  ok: boolean;
  msg?: string;
}
