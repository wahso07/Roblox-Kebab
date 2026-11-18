import type { Amounts, BuildingCategory, ResearchBranch } from '../game/types';

export type ResearchEffect =
  | { kind: 'prod'; cat: BuildingCategory | 'all'; v: number }
  | { kind: 'power'; v: number }
  | { kind: 'fuelEff'; v: number }
  | { kind: 'storage'; v: number }
  | { kind: 'elevator'; v: number }
  | { kind: 'autoBase'; v: number }
  | { kind: 'sellPrice'; v: number }
  | { kind: 'autoRepair' }
  | { kind: 'salary'; v: number }
  | { kind: 'xp'; v: number }
  | { kind: 'research'; v: number }
  | { kind: 'breakdown'; v: number }
  | { kind: 'offline'; v: number }
  | { kind: 'buildTime'; v: number };

export interface ResearchDef {
  id: string;
  name: string;
  branch: ResearchBranch;
  tier: 1 | 2 | 3;
  cost: Amounts;
  requires: string[];
  effects: ResearchEffect[];
  desc: string;
}

export const BRANCH_NAMES: Record<ResearchBranch, string> = {
  energy: 'Energie', mining: 'Bergbau', manufacturing: 'Fertigung', automation: 'Automatisierung',
  logistics: 'Logistik', management: 'Management', advanced: 'Hochtechnologie',
};

export const RESEARCH: ResearchDef[] = [
  // Energy
  { id: 'e1', name: 'Effiziente Turbinen', branch: 'energy', tier: 1, cost: { rp: 15, money: 2000 }, requires: [],
    effects: [{ kind: 'power', v: 0.2 }], desc: '+20 % Strom aus allen Kraftwerken.' },
  { id: 'e2', name: 'Brennkammer-Tuning', branch: 'energy', tier: 2, cost: { rp: 60, money: 20000 }, requires: ['e1'],
    effects: [{ kind: 'fuelEff', v: 0.3 }, { kind: 'power', v: 0.15 }], desc: '-30 % Treibstoffverbrauch, +15 % Strom.' },
  { id: 'e3', name: 'Fusionstechnik', branch: 'energy', tier: 3, cost: { rp: 400, money: 250000 }, requires: ['e2'],
    effects: [], desc: 'Schaltet den Fusionsreaktor frei (Etage -5).' },
  { id: 'e4', name: 'Intelligentes Netz', branch: 'energy', tier: 3, cost: { rp: 1500, money: 2000000 }, requires: ['e3'],
    effects: [{ kind: 'power', v: 0.3 }], desc: '+30 % Strom.' },
  // Mining
  { id: 'm1', name: 'Gehärtete Bohrköpfe', branch: 'mining', tier: 1, cost: { rp: 10, money: 1000 }, requires: [],
    effects: [{ kind: 'prod', cat: 'resource', v: 0.25 }], desc: '+25 % Tempo für Rohstoffgebäude.' },
  { id: 'm2', name: 'Tiefbohrung', branch: 'mining', tier: 1, cost: { rp: 30, money: 5000 }, requires: ['m1'],
    effects: [], desc: 'Schaltet den Großbohrer frei.' },
  { id: 'm3', name: 'Erzflotation', branch: 'mining', tier: 2, cost: { rp: 150, money: 40000 }, requires: ['m2'],
    effects: [{ kind: 'prod', cat: 'resource', v: 0.3 }], desc: '+30 % Tempo für Rohstoffgebäude.' },
  { id: 'm4', name: 'Seismische Karten', branch: 'mining', tier: 3, cost: { rp: 1200, money: 1500000 }, requires: ['m3'],
    effects: [{ kind: 'prod', cat: 'resource', v: 0.5 }], desc: '+50 % Tempo für Rohstoffgebäude.' },
  // Manufacturing
  { id: 'f1', name: 'Schlanke Produktion', branch: 'manufacturing', tier: 1, cost: { rp: 20, money: 5000 }, requires: [],
    effects: [{ kind: 'prod', cat: 'manufacturing', v: 0.15 }], desc: '+15 % Tempo für Fabriken.' },
  { id: 'f2', name: 'Präzisionswerkzeug', branch: 'manufacturing', tier: 2, cost: { rp: 120, money: 60000 }, requires: ['f1'],
    effects: [{ kind: 'prod', cat: 'manufacturing', v: 0.25 }], desc: '+25 % Tempo für Fabriken.' },
  { id: 'f3', name: 'Mikrofertigung', branch: 'manufacturing', tier: 2, cost: { rp: 350, money: 300000 }, requires: ['f2'],
    effects: [], desc: 'Schaltet die Hightech-Fabrik frei.' },
  { id: 'f4', name: 'Nano-Montage', branch: 'manufacturing', tier: 3, cost: { rp: 2500, money: 5000000 }, requires: ['f3'],
    effects: [{ kind: 'prod', cat: 'manufacturing', v: 0.4 }], desc: '+40 % Tempo für Fabriken.' },
  // Automation
  { id: 'a1', name: 'Grundautomatik', branch: 'automation', tier: 1, cost: { rp: 25, money: 4000 }, requires: [],
    effects: [{ kind: 'autoBase', v: 0.45 }], desc: 'Gebäude ohne Personal laufen mit 45 % statt 35 %.' },
  { id: 'a2', name: 'Handelsnetz', branch: 'automation', tier: 1, cost: { rp: 40, money: 8000 }, requires: [],
    effects: [{ kind: 'sellPrice', v: 0.1 }], desc: '+10 % Verkaufspreise.' },
  { id: 'a3', name: 'Selbstdiagnose', branch: 'automation', tier: 2, cost: { rp: 120, money: 50000 }, requires: ['a1'],
    effects: [{ kind: 'autoRepair' }], desc: 'Defekte Maschinen sind nach 25 s statt 90 s repariert.' },
  { id: 'a4', name: 'Roboter-Belegschaft', branch: 'automation', tier: 2, cost: { rp: 500, money: 400000 }, requires: ['a3'],
    effects: [{ kind: 'autoBase', v: 0.65 }], desc: 'Gebäude ohne Personal laufen mit 65 %.' },
  { id: 'a5', name: 'Vollautomatik', branch: 'automation', tier: 3, cost: { rp: 3000, money: 8000000 }, requires: ['a4'],
    effects: [{ kind: 'autoBase', v: 0.85 }], desc: 'Gebäude ohne Personal laufen mit 85 %.' },
  // Logistics
  { id: 'l1', name: 'Schwerlastaufzug', branch: 'logistics', tier: 1, cost: { rp: 15, money: 3000 }, requires: [],
    effects: [{ kind: 'elevator', v: 0.5 }], desc: '+50 % Aufzugskapazität.' },
  { id: 'l2', name: 'Smartes Lager', branch: 'logistics', tier: 1, cost: { rp: 40, money: 10000 }, requires: [],
    effects: [{ kind: 'storage', v: 0.5 }], desc: '+50 % Lagerlimit.' },
  { id: 'l3', name: 'Automatischer Transport', branch: 'logistics', tier: 2, cost: { rp: 200, money: 120000 }, requires: ['l1'],
    effects: [{ kind: 'elevator', v: 1 }], desc: '+100 % Aufzugskapazität.' },
  { id: 'l4', name: 'Rohrpost-Netz', branch: 'logistics', tier: 3, cost: { rp: 1500, money: 2000000 }, requires: ['l3', 'l2'],
    effects: [{ kind: 'elevator', v: 1.5 }, { kind: 'storage', v: 0.5 }], desc: '+150 % Aufzugskapazität, +50 % Lager.' },
  // Management
  { id: 'g1', name: 'Personalsoftware', branch: 'management', tier: 1, cost: { rp: 20, money: 5000 }, requires: [],
    effects: [{ kind: 'salary', v: 0.15 }], desc: '-15 % Gehälter.' },
  { id: 'g2', name: 'Mentoring', branch: 'management', tier: 1, cost: { rp: 50, money: 15000 }, requires: [],
    effects: [{ kind: 'xp', v: 0.5 }], desc: '+50 % Erfahrung für Personal.' },
  { id: 'g3', name: 'Schlanke Verwaltung', branch: 'management', tier: 2, cost: { rp: 200, money: 100000 }, requires: ['g1'],
    effects: [{ kind: 'salary', v: 0.15 }, { kind: 'buildTime', v: 0.3 }], desc: '-15 % Gehälter, -30 % Bauzeit.' },
  { id: 'g4', name: 'Firmenkultur', branch: 'management', tier: 3, cost: { rp: 1000, money: 1000000 }, requires: ['g3', 'g2'],
    effects: [{ kind: 'prod', cat: 'all', v: 0.1 }], desc: '+10 % Tempo für alle Gebäude.' },
  // Advanced
  { id: 'x1', name: 'Datenanalyse', branch: 'advanced', tier: 2, cost: { rp: 80, money: 50000 }, requires: [],
    effects: [{ kind: 'research', v: 0.3 }], desc: '+30 % Daten und Forschung.' },
  { id: 'x4', name: 'Fernsteuerung', branch: 'advanced', tier: 2, cost: { rp: 150, money: 80000 }, requires: [],
    effects: [{ kind: 'offline', v: 4 }], desc: '+4 Std. Produktion während du offline bist.' },
  { id: 'x5', name: 'Vorausschauende Wartung', branch: 'advanced', tier: 2, cost: { rp: 300, money: 200000 }, requires: ['x1'],
    effects: [{ kind: 'breakdown', v: 0.5 }], desc: '-50 % Maschinenausfälle.' },
  { id: 'x2', name: 'Erdwärme-Erkundung', branch: 'advanced', tier: 3, cost: { rp: 800, money: 1500000 }, requires: ['x1'],
    effects: [], desc: 'Schaltet Etage -6 und das Erdwärmewerk frei.' },
  { id: 'x3', name: 'Quantentheorie', branch: 'advanced', tier: 3, cost: { rp: 5000, money: 20000000 }, requires: ['x2'],
    effects: [], desc: 'Schaltet Etage -7 und die Quantengießerei frei.' },
];

export const RESEARCH_MAP: Record<string, ResearchDef> = Object.fromEntries(RESEARCH.map(r => [r.id, r]));
