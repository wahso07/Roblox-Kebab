export interface UpgradeDef {
  id: string;
  name: string;
  desc: (lvl: number) => string;
  max: number;
  cost: (lvl: number) => number; // credits for the next level
}

export const UPGRADES: UpgradeDef[] = [
  { id: 'capture', name: 'Fang-Kalibrierung', max: 5, cost: l => 150 * Math.pow(2, l), desc: l => `+${l * 6} % Fangchance` },
  { id: 'storage', name: 'Kreaturen-Lager', max: 6, cost: l => 200 * Math.pow(1.9, l), desc: l => `${30 + l * 10} Plätze` },
  { id: 'research', name: 'Forschungsrechner', max: 5, cost: l => 250 * Math.pow(2, l), desc: l => `+${l * 20} % Forschungspunkte` },
  { id: 'incubators', name: 'Brutkammern', max: 3, cost: l => 400 * Math.pow(2.5, l), desc: l => `${1 + l} Brutkammer${l ? 'n' : ''}` },
  { id: 'analysis', name: 'Gen-Analyse', max: 2, cost: l => 300 * Math.pow(3, l), desc: l => (l === 0 ? 'Gene verborgen' : l === 1 ? 'Genwerte sichtbar' : 'Alle Allele sichtbar') },
  { id: 'boots', name: 'Forscherstiefel', max: 3, cost: l => 120 * Math.pow(2.2, l), desc: l => `+${l * 12} % Laufgeschwindigkeit` },
  { id: 'scanner', name: 'Kreaturen-Scanner', max: 2, cost: l => 250 * Math.pow(2.5, l), desc: l => (l === 0 ? 'Kein Scanner' : l === 1 ? 'Zeigt Seltenheit wilder Kreaturen' : 'Zeigt auch Mutationen aus der Ferne') },
  { id: 'training', name: 'Trainingsraum', max: 4, cost: l => 200 * Math.pow(2.2, l), desc: l => `Training gibt ${40 + l * 30} EP` },
];
export const UPGRADE_MAP: Record<string, UpgradeDef> = Object.fromEntries(UPGRADES.map(u => [u.id, u]));
