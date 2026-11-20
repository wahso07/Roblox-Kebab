/** Central balancing values. */
export const BALANCE = {
  tile: 16,
  mapW: 72,
  mapH: 54,
  start: { credits: 300, capsules: 8, samples: 4, materials: 1 },
  maxLevel: 50,
  xpForLevel: (lvl: number) => Math.round(20 * Math.pow(lvl, 1.55)),
  researcherXp: (lvl: number) => Math.round(80 * Math.pow(lvl, 1.45)),
  researcherMax: 30,
  baseStorage: 30,
  baseTeam: 3,
  playerSpeed: 72, // px/s
  interactRadius: 26,
  wildPerBiome: 14,
  wildRespawn: 6, // seconds between spawn attempts
  catch: { hpWeight: 0.65, levelPenalty: 0.012, min: 0.02, max: 0.95, capturePerLevel: 0.06 },
  genes: { max: 15, carrierChance: 0.07, wildMutation: 1 / 160 },
  breeding: { baseSeconds: 75, samples: 4, credits: 80, spontaneous: 0.015, cooldown: 120, improveChance: 0.12 },
  evolution: { matsDiscount: 0.3 },
  regenPerSec: 0.02, // fraction of max HP regenerated per second while exploring
  dayLength: 360, // real seconds per in-game day
  nodeRespawn: 180, // seconds
  rewards: { battleCredits: 12, releaseCredits: 15, releaseSamples: 1, discoveryXp: 25, hiddenCredits: 120 },
  trainingCost: 60,
  mutagen: { samples: 25, materials: 3, chance: 0.5 },
};
