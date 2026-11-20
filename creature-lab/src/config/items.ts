import type { CapsuleId } from '../game/types';

export interface CapsuleDef { id: CapsuleId; name: string; mult: number; price: number; research?: string; color: string }

export const CAPSULES: Record<CapsuleId, CapsuleDef> = {
  basic: { id: 'basic', name: 'Standardkapsel', mult: 1, price: 20, color: '#e8574a' },
  plus: { id: 'plus', name: 'Plus-Kapsel', mult: 1.5, price: 60, research: 'cap_plus', color: '#4fb3ff' },
  pro: { id: 'pro', name: 'Pro-Kapsel', mult: 2.2, price: 150, research: 'cap_pro', color: '#ffd24a' },
  quantum: { id: 'quantum', name: 'Quantenkapsel', mult: 3.5, price: 400, research: 'cap_quantum', color: '#b77cff' },
};
export const CAPSULE_IDS: CapsuleId[] = ['basic', 'plus', 'pro', 'quantum'];

export const RESOURCE_INFO = {
  credits: { name: 'Credits', desc: 'Für Ausrüstung, Kapseln und Labor-Upgrades.' },
  rp: { name: 'Forschungspunkte', desc: 'Für Forschung im Labor.' },
  samples: { name: 'Genproben', desc: 'Für Zucht und Gen-Experimente.' },
  materials: { name: 'Evolutionsmaterial', desc: 'Wird für Entwicklungen gebraucht.' },
} as const;
