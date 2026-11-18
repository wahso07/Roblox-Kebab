/** Central balancing values. Tune the economy here. */
export const BALANCE = {
  startMoney: 250,
  baseStorage: 120,
  baseEmployeeCap: 8,
  employeeCapPerFloor: 3,
  maxBuildingLevel: 15,
  /** visual stage thresholds (level >= value) */
  stages: [1, 5, 10] as const,

  level: {
    speed: 0.35, // +35% speed per level
    power: 0.22, // +22% power use per level
    producerPower: 0.5, // +50% power output per level for generators
    upkeep: 0.25,
    costGrowth: 1.55, // upgrade cost multiplier per level
  },

  staffing: {
    autoBase: 0.35, // efficiency of an unstaffed building
    overstaffBonus: 0.5, // max extra efficiency from overstaffing / skilled staff
    unpaidMult: 0.5,
    extraSlots: 1, // employees allowed beyond `staff`
  },

  breakdown: {
    chancePerSec: 1 / 3600,
    offlineFactor: 0.5,
    repairCostFactor: 0.25, // fraction of building base money cost
    technicianRepairTime: 15,
    autoRepairTime: 25,
    crewRepairTime: 90,
  },

  elevator: {
    baseCap: 3, // items / second between floors (floors below -1)
    capGrowth: 1.6,
    cost: { money: 300, metal: 15 },
    costGrowth: 2.0, // money growth per level
    materialGrowth: 1.55, // material growth per level
    maxLevel: 20,
  },

  conveyor: {
    logisticsBonus: 0.2, // +20% logistics capacity per level
    speedBonus: 0.04, // +4% production speed per level
    cost: { money: 2500, components: 15 },
    costGrowth: 2.2,
    materialGrowth: 1.6,
    maxLevel: 15,
  },

  market: {
    decaySeconds: 45,
    buyMarkup: 1.6,
    trendVolatility: 0.035,
    trendRevert: 1 / 300,
    trendMin: 0.6,
    trendMax: 1.6,
  },

  offline: {
    baseCapHours: 4,
    step: 10, // seconds per simulation step
    minSeconds: 60,
  },

  events: { minInterval: 110, maxInterval: 220, firstDelay: 150 },

  hiring: { candidates: 4, refresh: 90, refreshCost: 50, feeSeconds: 150 },

  xp: { base: 60, exponent: 1.6, maxLevel: 10, perSecond: 1 },

  employee: { salaryPerLevel: 0.15, productivityPerLevel: 0.12, trainCost: 120 },

  prestige: { minRunEarned: 1_000_000, factor: 10, bonusPerBlueprint: 0.03 },

  achievementBonus: 0.01,
  autosaveSeconds: 15,
  manualOrePerTap: 1,
};
