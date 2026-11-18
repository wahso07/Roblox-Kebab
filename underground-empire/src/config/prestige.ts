export interface PerkDef {
  id: string;
  name: string;
  desc: string;
  maxLevel: number;
  cost(level: number): number; // blueprints for next level
}

/** Permanent upgrades bought with Blueprints (RECONSTRUCTION currency). */
export const PERKS: PerkDef[] = [
  { id: 'seed', name: 'Seed Capital', desc: 'Start every run with +$1,500 per level.', maxLevel: 10, cost: l => 1 + l },
  { id: 'archives', name: 'Research Archives', desc: 'Keep completed research up to tier = level after Reconstruction.', maxLevel: 3, cost: l => 4 + l * 6 },
  { id: 'grid', name: 'Legacy Grid', desc: '+10% electricity per level.', maxLevel: 10, cost: l => 2 + l * 2 },
  { id: 'lift', name: 'Express Shafts', desc: 'Start with +1 elevator level per level.', maxLevel: 5, cost: l => 2 + l * 2 },
  { id: 'vault', name: 'Offline Vault', desc: '+2 h offline production limit per level.', maxLevel: 6, cost: l => 2 + l * 2 },
  { id: 'builders', name: 'Rapid Builders', desc: '-15% construction time per level.', maxLevel: 4, cost: l => 2 + l * 3 },
  { id: 'brokers', name: 'Trade Network', desc: '+5% selling prices per level.', maxLevel: 8, cost: l => 3 + l * 3 },
];
