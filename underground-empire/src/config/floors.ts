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
  { depth: 1, name: 'Fundament', description: 'Generatoren, Minen und die erste Erzschmelze.',
    slots: 6, maxSlots: 12, unlockCost: {} },
  { depth: 2, name: 'Verarbeitung', description: 'Treibstoff, Metallwerke, Kraftwerke und Wartung.',
    slots: 6, maxSlots: 12, unlockCost: { money: 1200, metal: 30 } },
  { depth: 3, name: 'Fertigung', description: 'Elektronikwerke und Montagewerke.',
    slots: 6, maxSlots: 13, unlockCost: { money: 7000, metal: 130, components: 45 } },
  { depth: 4, name: 'Verwaltung', description: 'Büros, Unterkünfte, Schulung und Forschungslabore.',
    slots: 7, maxSlots: 13, unlockCost: { money: 45000, electronics: 60, components: 120 } },
  { depth: 5, name: 'Hightech', description: 'Hightech-Fabriken, Technologiezentren und Fusionsstrom.',
    slots: 7, maxSlots: 14, unlockCost: { money: 300000, machinery: 60, rp: 150 } },
  { depth: 6, name: 'Erdkern', description: 'Erdwärme für gewaltige Mengen sauberen Strom.',
    slots: 7, maxSlots: 14, unlockCost: { money: 4000000, modules: 40, rp: 1500 }, research: 'x2' },
  { depth: 7, name: 'Quantentresor', description: 'Quantengießereien: das wertvollste Produkt der Welt.',
    slots: 8, maxSlots: 15, unlockCost: { money: 30000000, modules: 150, rp: 6000 }, research: 'x3' },
];

export function expandCost(depth: number, slots: number): Amounts {
  const f = FLOORS[depth - 1];
  const extra = slots - f.slots;
  const money = Math.round(250 * Math.pow(depth, 2.2) * Math.pow(1.75, extra));
  return depth === 1 ? { money } : { money, metal: Math.round(20 * depth * Math.pow(1.5, extra)) };
}
