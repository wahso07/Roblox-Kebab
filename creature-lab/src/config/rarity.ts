import type { Rarity } from '../game/types';

export const RARITIES: Rarity[] = ['common', 'uncommon', 'rare', 'epic', 'legendary', 'mythic'];

export const RARITY_INFO: Record<Rarity, { name: string; color: string; encounter: number; catchMult: number; xp: number; samples: number }> = {
  common: { name: 'Gewöhnlich', color: '#b8c0cc', encounter: 50, catchMult: 1, xp: 20, samples: 1 },
  uncommon: { name: 'Ungewöhnlich', color: '#6fd06a', encounter: 25, catchMult: 0.8, xp: 35, samples: 2 },
  rare: { name: 'Selten', color: '#4fb3ff', encounter: 15, catchMult: 0.55, xp: 60, samples: 3 },
  epic: { name: 'Episch', color: '#b77cff', encounter: 7, catchMult: 0.35, xp: 100, samples: 5 },
  legendary: { name: 'Legendär', color: '#ffb547', encounter: 2.5, catchMult: 0.15, xp: 200, samples: 10 },
  mythic: { name: 'Mythisch', color: '#ff5fa2', encounter: 0.5, catchMult: 0.08, xp: 400, samples: 20 },
};
