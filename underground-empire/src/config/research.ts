import type { Amounts, BuildingCategory, ResearchBranch } from '../game/types';

export type ResearchEffect =
  | { kind: 'prod'; cat: BuildingCategory | 'all'; v: number }
  | { kind: 'power'; v: number }
  | { kind: 'fuelEff'; v: number }
  | { kind: 'storage'; v: number }
  | { kind: 'elevator'; v: number }
  | { kind: 'autoBase'; v: number }
  | { kind: 'autoSell' }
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
  energy: 'Energy', mining: 'Mining', manufacturing: 'Manufacturing', automation: 'Automation',
  logistics: 'Logistics', management: 'Management', advanced: 'Advanced Technology',
};

export const RESEARCH: ResearchDef[] = [
  // Energy
  { id: 'e1', name: 'Efficient Turbines', branch: 'energy', tier: 1, cost: { rp: 15, money: 2000 }, requires: [],
    effects: [{ kind: 'power', v: 0.2 }], desc: '+20% electricity from all power producers.' },
  { id: 'e2', name: 'Combustion Tuning', branch: 'energy', tier: 2, cost: { rp: 60, money: 20000 }, requires: ['e1'],
    effects: [{ kind: 'fuelEff', v: 0.3 }, { kind: 'power', v: 0.15 }], desc: '-30% fuel burned, +15% electricity.' },
  { id: 'e3', name: 'Fusion Containment', branch: 'energy', tier: 3, cost: { rp: 400, money: 250000 }, requires: ['e2'],
    effects: [], desc: 'Unlocks the Fusion Reactor (floor -5).' },
  { id: 'e4', name: 'Smart Grid', branch: 'energy', tier: 3, cost: { rp: 1500, money: 2000000 }, requires: ['e3'],
    effects: [{ kind: 'power', v: 0.3 }], desc: '+30% electricity.' },
  // Mining
  { id: 'm1', name: 'Hardened Drill Bits', branch: 'mining', tier: 1, cost: { rp: 10, money: 1000 }, requires: [],
    effects: [{ kind: 'prod', cat: 'resource', v: 0.25 }], desc: '+25% resource production speed.' },
  { id: 'm2', name: 'Deep Drilling', branch: 'mining', tier: 1, cost: { rp: 30, money: 5000 }, requires: ['m1'],
    effects: [], desc: 'Unlocks the Advanced Mine (fuel-powered bulk ore).' },
  { id: 'm3', name: 'Ore Flotation', branch: 'mining', tier: 2, cost: { rp: 150, money: 40000 }, requires: ['m2'],
    effects: [{ kind: 'prod', cat: 'resource', v: 0.3 }], desc: '+30% resource production speed.' },
  { id: 'm4', name: 'Seismic Mapping', branch: 'mining', tier: 3, cost: { rp: 1200, money: 1500000 }, requires: ['m3'],
    effects: [{ kind: 'prod', cat: 'resource', v: 0.5 }], desc: '+50% resource production speed.' },
  // Manufacturing
  { id: 'f1', name: 'Lean Production', branch: 'manufacturing', tier: 1, cost: { rp: 20, money: 5000 }, requires: [],
    effects: [{ kind: 'prod', cat: 'manufacturing', v: 0.15 }], desc: '+15% manufacturing speed.' },
  { id: 'f2', name: 'Precision Tooling', branch: 'manufacturing', tier: 2, cost: { rp: 120, money: 60000 }, requires: ['f1'],
    effects: [{ kind: 'prod', cat: 'manufacturing', v: 0.25 }], desc: '+25% manufacturing speed.' },
  { id: 'f3', name: 'Microfabrication', branch: 'manufacturing', tier: 2, cost: { rp: 350, money: 300000 }, requires: ['f2'],
    effects: [], desc: 'Unlocks Advanced Manufacturing (tech modules).' },
  { id: 'f4', name: 'Nano Assembly', branch: 'manufacturing', tier: 3, cost: { rp: 2500, money: 5000000 }, requires: ['f3'],
    effects: [{ kind: 'prod', cat: 'manufacturing', v: 0.4 }], desc: '+40% manufacturing speed.' },
  // Automation
  { id: 'a1', name: 'Basic Automation', branch: 'automation', tier: 1, cost: { rp: 25, money: 4000 }, requires: [],
    effects: [{ kind: 'autoBase', v: 0.45 }], desc: 'Unstaffed buildings run at 45% instead of 30%.' },
  { id: 'a2', name: 'Market Automation', branch: 'automation', tier: 1, cost: { rp: 40, money: 8000 }, requires: [],
    effects: [{ kind: 'autoSell' }], desc: 'Unlocks automatic selling with stock limits in the Market.' },
  { id: 'a3', name: 'Self-Diagnostics', branch: 'automation', tier: 2, cost: { rp: 120, money: 50000 }, requires: ['a1'],
    effects: [{ kind: 'autoRepair' }], desc: 'Broken machines are repaired after 25 s instead of 90 s.' },
  { id: 'a4', name: 'Robotic Workforce', branch: 'automation', tier: 2, cost: { rp: 500, money: 400000 }, requires: ['a3'],
    effects: [{ kind: 'autoBase', v: 0.65 }], desc: 'Unstaffed buildings run at 65%.' },
  { id: 'a5', name: 'Full Autonomy', branch: 'automation', tier: 3, cost: { rp: 3000, money: 8000000 }, requires: ['a4'],
    effects: [{ kind: 'autoBase', v: 0.85 }], desc: 'Unstaffed buildings run at 85%.' },
  // Logistics
  { id: 'l1', name: 'Heavy Elevators', branch: 'logistics', tier: 1, cost: { rp: 15, money: 3000 }, requires: [],
    effects: [{ kind: 'elevator', v: 0.5 }], desc: '+50% elevator transport capacity.' },
  { id: 'l2', name: 'Smart Warehousing', branch: 'logistics', tier: 1, cost: { rp: 40, money: 10000 }, requires: [],
    effects: [{ kind: 'storage', v: 0.5 }], desc: '+50% storage limits.' },
  { id: 'l3', name: 'Automated Transport', branch: 'logistics', tier: 2, cost: { rp: 200, money: 120000 }, requires: ['l1'],
    effects: [{ kind: 'elevator', v: 1 }], desc: '+100% elevator transport capacity.' },
  { id: 'l4', name: 'Vacuum Tube Network', branch: 'logistics', tier: 3, cost: { rp: 1500, money: 2000000 }, requires: ['l3', 'l2'],
    effects: [{ kind: 'elevator', v: 1.5 }, { kind: 'storage', v: 0.5 }], desc: '+150% transport capacity, +50% storage.' },
  // Management
  { id: 'g1', name: 'HR Systems', branch: 'management', tier: 1, cost: { rp: 20, money: 5000 }, requires: [],
    effects: [{ kind: 'salary', v: 0.15 }], desc: '-15% salaries.' },
  { id: 'g2', name: 'Mentoring', branch: 'management', tier: 1, cost: { rp: 50, money: 15000 }, requires: [],
    effects: [{ kind: 'xp', v: 0.5 }], desc: '+50% employee experience gain.' },
  { id: 'g3', name: 'Lean Administration', branch: 'management', tier: 2, cost: { rp: 200, money: 100000 }, requires: ['g1'],
    effects: [{ kind: 'salary', v: 0.15 }, { kind: 'buildTime', v: 0.3 }], desc: '-15% salaries, -30% construction time.' },
  { id: 'g4', name: 'Corporate Culture', branch: 'management', tier: 3, cost: { rp: 1000, money: 1000000 }, requires: ['g3', 'g2'],
    effects: [{ kind: 'prod', cat: 'all', v: 0.1 }], desc: '+10% speed for every building.' },
  // Advanced
  { id: 'x1', name: 'Data Analytics', branch: 'advanced', tier: 2, cost: { rp: 80, money: 50000 }, requires: [],
    effects: [{ kind: 'research', v: 0.3 }], desc: '+30% data and research output.' },
  { id: 'x4', name: 'Remote Operations', branch: 'advanced', tier: 2, cost: { rp: 150, money: 80000 }, requires: [],
    effects: [{ kind: 'offline', v: 4 }], desc: '+4 h offline production limit.' },
  { id: 'x5', name: 'Predictive Maintenance', branch: 'advanced', tier: 2, cost: { rp: 300, money: 200000 }, requires: ['x1'],
    effects: [{ kind: 'breakdown', v: 0.5 }], desc: '-50% machine breakdowns.' },
  { id: 'x2', name: 'Geothermal Survey', branch: 'advanced', tier: 3, cost: { rp: 800, money: 1500000 }, requires: ['x1'],
    effects: [], desc: 'Unlocks floor -6 and the Geothermal Plant.' },
  { id: 'x3', name: 'Quantum Theory', branch: 'advanced', tier: 3, cost: { rp: 5000, money: 20000000 }, requires: ['x2'],
    effects: [], desc: 'Unlocks floor -7 and the Quantum Foundry.' },
];

export const RESEARCH_MAP: Record<string, ResearchDef> = Object.fromEntries(RESEARCH.map(r => [r.id, r]));
