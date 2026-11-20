import type { MutationId } from '../game/types';

export interface MutationDef {
  id: MutationId;
  name: string;
  color: string;
  desc: string;
  /** stat multiplier applied on top of genes */
  stats: { hp: number; atk: number; def: number; spd: number };
  /** particle colour in the world */
  particle: string;
}

export const MUTATIONS: Record<MutationId, MutationDef> = {
  crystal: { id: 'crystal', name: 'Kristall', color: '#86e3ff', particle: '#c8f4ff', desc: 'Kristallsplitter wachsen aus dem Rücken. Deutlich mehr Verteidigung.', stats: { hp: 1.05, atk: 1, def: 1.25, spd: 1 } },
  shadow: { id: 'shadow', name: 'Schatten', color: '#b77cff', particle: '#7a3cff', desc: 'Leuchtende Augen und dunkle Schwaden. Mehr Angriff und Tempo.', stats: { hp: 1, atk: 1.2, def: 0.95, spd: 1.15 } },
  golden: { id: 'golden', name: 'Golden', color: '#ffd24a', particle: '#fff2a8', desc: 'Goldener Glanz und eine kleine Krone. Ausgeglichen stärker, sehr begehrt.', stats: { hp: 1.1, atk: 1.1, def: 1.1, spd: 1.1 } },
  ancient: { id: 'ancient', name: 'Uralt', color: '#5fffc1', particle: '#5fffc1', desc: 'Steinhaut mit Moos und leuchtenden Runen. Viel Lebenskraft.', stats: { hp: 1.3, atk: 1.05, def: 1.1, spd: 0.9 } },
  radiant: { id: 'radiant', name: 'Strahlend', color: '#fff3a0', particle: '#fffbe0', desc: 'Ein Lichtkranz über dem Kopf. Schneller und kräftiger.', stats: { hp: 1.05, atk: 1.15, def: 1, spd: 1.2 } },
};

export const MUTATION_IDS = Object.keys(MUTATIONS) as MutationId[];
