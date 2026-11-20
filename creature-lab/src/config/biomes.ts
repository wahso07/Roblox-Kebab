import type { BiomeId } from '../game/types';

export interface BiomeDef {
  id: BiomeId;
  name: string;
  desc: string;
  research?: string; // research needed to travel there
  levels: [number, number]; // wild creature level range
  next?: BiomeId;
  seed: number;
  particle: 'leaves' | 'embers' | 'snow' | 'sparkles' | 'fog';
  ground: { grass: string; grass2: string; tall: string; tall2: string; path: string; water: string; water2: string; deep: string; cave: string; wall: string; wall2: string; tree: string; tree2: string; trunk: string; rock: string; sand: string; accent: string };
}

export const BIOMES: Record<BiomeId, BiomeDef> = {
  valley: { id: 'valley', name: 'Grünes Tal', desc: 'Sanfte Wiesen, Wälder, Flüsse und eine Höhle. Hier beginnt deine Forschung.',
    levels: [2, 9], next: 'ember', seed: 101, particle: 'leaves',
    ground: { grass: '#5fae4c', grass2: '#55a046', tall: '#3f8f3a', tall2: '#4fa043', path: '#c9b07a', water: '#3f8fd1', water2: '#5aa8e6', deep: '#2c6fb0', cave: '#6b625a', wall: '#4a443e', wall2: '#5a534c', tree: '#2f7a3a', tree2: '#3f9447', trunk: '#6b4a32', rock: '#8a8c90', sand: '#e0cf98', accent: '#f2d16b' } },
  ember: { id: 'ember', name: 'Glutberge', desc: 'Vulkane, Lavaströme und heiße Höhlen.', research: 'biome_ember',
    levels: [10, 18], next: 'frost', seed: 202, particle: 'embers',
    ground: { grass: '#5a4038', grass2: '#4f3832', tall: '#7a3a2a', tall2: '#8f4630', path: '#3a302c', water: '#e8572a', water2: '#ff8a3a', deep: '#c23a1a', cave: '#3a2a26', wall: '#2a1e1c', wall2: '#3a2a26', tree: '#5a2a22', tree2: '#7a3a26', trunk: '#2a1c18', rock: '#4a3f3c', sand: '#6a4a3c', accent: '#ffb02a' } },
  frost: { id: 'frost', name: 'Frostgipfel', desc: 'Schnee, Eis, gefrorene Seen und Eishöhlen.', research: 'biome_frost',
    levels: [16, 24], next: 'crystal', seed: 303, particle: 'snow',
    ground: { grass: '#e6f0f8', grass2: '#d8e8f4', tall: '#b8d4e8', tall2: '#c8e0f0', path: '#a8b8c8', water: '#8cc8ec', water2: '#a8dcf8', deep: '#5c9fcc', cave: '#9ab8d0', wall: '#6a8aa8', wall2: '#7a9ab8', tree: '#2f5a4a', tree2: '#3f6f5a', trunk: '#4a3a32', rock: '#9aaab8', sand: '#f4f8fc', accent: '#ffffff' } },
  crystal: { id: 'crystal', name: 'Kristallhöhlen', desc: 'Leuchtende Kristalle, unterirdische Seen und uralte Kammern.', research: 'biome_crystal',
    levels: [22, 30], next: 'shadow', seed: 404, particle: 'sparkles',
    ground: { grass: '#2e2a44', grass2: '#34304e', tall: '#4a3f7a', tall2: '#5a4f8f', path: '#3c3858', water: '#2f6fa8', water2: '#4a8fd0', deep: '#1f4f88', cave: '#2a263e', wall: '#1a1830', wall2: '#24203a', tree: '#7a5fd0', tree2: '#9a7fff', trunk: '#3a3060', rock: '#4a4670', sand: '#3a3656', accent: '#7fe0ff' } },
  shadow: { id: 'shadow', name: 'Schattenwald', desc: 'Dunkle Wälder, Nebel, Sümpfe und alte Ruinen.', research: 'biome_shadow',
    levels: [28, 38], seed: 505, particle: 'fog',
    ground: { grass: '#2f3a34', grass2: '#2a342f', tall: '#243a2c', tall2: '#2c4634', path: '#3a3640', water: '#2a3f3a', water2: '#36504a', deep: '#1f2f2c', cave: '#2a2632', wall: '#1a1820', wall2: '#24222c', tree: '#1f2a24', tree2: '#2a3a30', trunk: '#2a2026', rock: '#4a4652', sand: '#3a3a3a', accent: '#b77cff' } },
};

export const BIOME_ORDER: BiomeId[] = ['valley', 'ember', 'frost', 'crystal', 'shadow'];
