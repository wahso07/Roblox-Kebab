import type { Amounts } from '../game/types';

export interface FloorDef {
  depth: number;
  name: string;
  description: string;
  slots: number;
  maxSlots: number;
  unlockCost: Amounts;
  research?: string;
}

/** Floor -1 is index 0. Every floor unlocks new buildings (see minFloor in buildings.ts). */
export const FLOORS: FloorDef[] = [
  { depth: 1, name: 'Foundation', description: 'Generators, mines and the first processing workshop.',
    slots: 6, maxSlots: 12, unlockCost: {} },
  { depth: 2, name: 'Resource Processing', description: 'Fuel, metal factories, power stations and maintenance.',
    slots: 6, maxSlots: 12, unlockCost: { money: 1200, metal: 30 } },
  { depth: 3, name: 'Manufacturing', description: 'Electronics factories and industrial assembly plants.',
    slots: 6, maxSlots: 13, unlockCost: { money: 8000, metal: 150, components: 50 } },
  { depth: 4, name: 'Management', description: 'Offices, quarters, training and research laboratories.',
    slots: 7, maxSlots: 13, unlockCost: { money: 45000, electronics: 60, components: 120 } },
  { depth: 5, name: 'Advanced Industry', description: 'High-tech manufacturing, technology centers and fusion power.',
    slots: 7, maxSlots: 14, unlockCost: { money: 300000, machinery: 60, rp: 150 } },
  { depth: 6, name: 'Deep Core', description: 'Geothermal heat for massive clean power.',
    slots: 7, maxSlots: 14, unlockCost: { money: 4000000, modules: 40, rp: 1500 }, research: 'x2' },
  { depth: 7, name: 'Quantum Vault', description: 'Quantum foundries: the most valuable product in the world.',
    slots: 8, maxSlots: 15, unlockCost: { money: 30000000, modules: 150, rp: 6000 }, research: 'x3' },
];

export function expandCost(depth: number, slots: number): Amounts {
  const f = FLOORS[depth - 1];
  const extra = slots - f.slots;
  const money = Math.round(250 * Math.pow(depth, 2.2) * Math.pow(1.75, extra));
  return depth === 1 ? { money } : { money, metal: Math.round(20 * depth * Math.pow(1.5, extra)) };
}
