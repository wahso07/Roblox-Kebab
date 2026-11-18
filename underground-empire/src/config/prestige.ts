export interface PerkDef {
  id: string;
  name: string;
  desc: string;
  maxLevel: number;
  cost(level: number): number; // blueprints for next level
}

/** Permanent upgrades bought with Blueprints (RECONSTRUCTION currency). */
export const PERKS: PerkDef[] = [
  { id: 'seed', name: 'Startkapital', desc: '+1.500 $ Startgeld pro Stufe.', maxLevel: 10, cost: l => 1 + l },
  { id: 'archives', name: 'Forschungsarchiv', desc: 'Behalte Forschung bis Stufe T(Level) beim Neuaufbau.', maxLevel: 3, cost: l => 4 + l * 6 },
  { id: 'grid', name: 'Erbstrom-Netz', desc: '+10 % Strom pro Stufe.', maxLevel: 10, cost: l => 2 + l * 2 },
  { id: 'lift', name: 'Expressschacht', desc: 'Start mit +1 Aufzugsstufe pro Stufe.', maxLevel: 5, cost: l => 2 + l * 2 },
  { id: 'vault', name: 'Offline-Tresor', desc: '+2 Std. Offline-Produktion pro Stufe.', maxLevel: 6, cost: l => 2 + l * 2 },
  { id: 'builders', name: 'Schnellbau-Trupp', desc: '-15 % Bauzeit pro Stufe.', maxLevel: 4, cost: l => 2 + l * 3 },
  { id: 'brokers', name: 'Handelsimperium', desc: '+5 % Verkaufspreise pro Stufe.', maxLevel: 8, cost: l => 3 + l * 3 },
];
