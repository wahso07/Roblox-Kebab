import type { BiomeId } from '../game/types';

export type GoalKind =
  | 'caught' | 'species' | 'team' | 'battles' | 'nodes' | 'level' | 'research' | 'bred' | 'evolved'
  | 'hidden' | 'biome' | 'biomeSpecies' | 'rare' | 'mutations' | 'family' | 'legendary' | 'researcher' | 'areas' | 'generation';

export interface Goal { kind: GoalKind; count: number; target?: string; biome?: BiomeId }
export interface Reward { credits?: number; rp?: number; samples?: number; materials?: number; capsules?: number; xp?: number }
export interface MissionDef { id: string; text: string; hint: string; goal: Goal; reward: Reward }

/** Main research missions: always one clear next objective. */
export const MAIN_MISSIONS: MissionDef[] = [
  { id: 'm1', text: 'Fange deine erste Kreatur', hint: 'Lauf zu einer wilden Kreatur und tippe auf „Begegnen“.', goal: { kind: 'caught', count: 1 }, reward: { credits: 100, capsules: 3, xp: 40 } },
  { id: 'm2', text: 'Fange 3 verschiedene Arten', hint: 'Im hohen Gras, am Wasser und in der Höhle leben verschiedene Arten.', goal: { kind: 'species', count: 3 }, reward: { credits: 120, rp: 10, xp: 50 } },
  { id: 'm3', text: 'Stelle ein Team aus 2 Kreaturen auf', hint: 'Menü „Kreaturen“ → „Ins Team“.', goal: { kind: 'team', count: 2 }, reward: { credits: 80, xp: 30 } },
  { id: 'm4', text: 'Gewinne einen Kampf', hint: 'Bei einer Begegnung „Kämpfen“ wählen. Geschwächte Kreaturen fängt man leichter.', goal: { kind: 'battles', count: 1 }, reward: { credits: 120, materials: 1, xp: 50 } },
  { id: 'm5', text: 'Sammle 5 Ressourcen', hint: 'Leuchtende Kräuter und Erze in der Welt einsammeln.', goal: { kind: 'nodes', count: 5 }, reward: { samples: 5, xp: 40 } },
  { id: 'm6', text: 'Bringe eine Kreatur auf Stufe 8', hint: 'Kämpfe, Training im Labor und Entdeckungen geben Erfahrung.', goal: { kind: 'level', count: 8 }, reward: { credits: 150, rp: 15, xp: 60 } },
  { id: 'm7', text: 'Erforsche das Zuchtlabor', hint: 'Labor → Forschung.', goal: { kind: 'research', target: 'breed_lab', count: 1 }, reward: { samples: 8, xp: 60 } },
  { id: 'm8', text: 'Züchte deine erste Kreatur', hint: 'Labor → Zucht: zwei passende Eltern wählen.', goal: { kind: 'bred', count: 1 }, reward: { credits: 200, materials: 2, xp: 80 } },
  { id: 'm9', text: 'Entwickle eine Kreatur', hint: 'Labor → Evolution. Braucht Stufe und Material.', goal: { kind: 'evolved', count: 1 }, reward: { credits: 200, rp: 20, xp: 90 } },
  { id: 'm10', text: 'Entdecke 3 versteckte Orte im Grünen Tal', hint: 'Halte Ausschau nach Lücken in Wäldern und Felsen.', goal: { kind: 'hidden', biome: 'valley', count: 3 }, reward: { credits: 250, materials: 2, xp: 100 } },
  { id: 'm11', text: 'Schalte die Glutberge frei', hint: 'Labor → Forschung → Expedition. Das Tor liegt im Osten des Tals.', goal: { kind: 'biome', target: 'ember', count: 1 }, reward: { credits: 300, capsules: 5, xp: 100 } },
  { id: 'm12', text: 'Fange 3 Arten aus den Glutbergen', hint: 'Feuer-Kreaturen mögen Asche und Höhlen.', goal: { kind: 'biomeSpecies', biome: 'ember', count: 3 }, reward: { credits: 300, rp: 30, xp: 120 } },
  { id: 'm13', text: 'Fange eine seltene Kreatur', hint: 'Seltene Arten sind schwerer zu fangen: erst schwächen!', goal: { kind: 'rare', count: 1 }, reward: { credits: 300, materials: 3, xp: 120 } },
  { id: 'm14', text: 'Fange 15 verschiedene Arten', hint: 'Der Dex zeigt, was dir noch fehlt.', goal: { kind: 'species', count: 15 }, reward: { credits: 400, rp: 40, xp: 150 } },
  { id: 'm15', text: 'Schalte die Frostgipfel frei', hint: 'Forschung → Expedition: Frostgipfel.', goal: { kind: 'biome', target: 'frost', count: 1 }, reward: { credits: 400, capsules: 5, xp: 150 } },
  { id: 'm16', text: 'Erzeuge eine Mutation', hint: 'Züchte Träger desselben Mutations-Gens oder hoffe auf Glück.', goal: { kind: 'mutations', count: 1 }, reward: { credits: 500, samples: 15, xp: 200 } },
  { id: 'm17', text: 'Vervollständige eine Evolutionsfamilie', hint: 'Besitze alle Stufen einer Familie.', goal: { kind: 'family', count: 1 }, reward: { credits: 500, materials: 5, xp: 200 } },
  { id: 'm18', text: 'Schalte die Kristallhöhlen frei', hint: 'Forschung → Expedition: Kristallhöhlen.', goal: { kind: 'biome', target: 'crystal', count: 1 }, reward: { credits: 600, capsules: 5, xp: 200 } },
  { id: 'm19', text: 'Fange 30 verschiedene Arten', hint: 'Manche Arten erscheinen nur nachts.', goal: { kind: 'species', count: 30 }, reward: { credits: 800, rp: 80, xp: 250 } },
  { id: 'm20', text: 'Schalte den Schattenwald frei', hint: 'Forschung → Expedition: Schattenwald.', goal: { kind: 'biome', target: 'shadow', count: 1 }, reward: { credits: 800, capsules: 5, xp: 250 } },
  { id: 'm21', text: 'Fange eine legendäre Kreatur', hint: 'Legendäre erscheinen sehr selten, oft nur nachts.', goal: { kind: 'legendary', count: 1 }, reward: { credits: 1500, materials: 10, xp: 400 } },
  { id: 'm22', text: 'Fange alle 50 Arten', hint: 'Die Krönung deiner Forschung.', goal: { kind: 'species', count: 50 }, reward: { credits: 5000, rp: 500, xp: 1000 } },
];

/** One-time challenges (biome exploration, collection, evolution, breeding, rare discoveries). */
export const CHALLENGES: MissionDef[] = [
  ...(['valley', 'ember', 'frost', 'crystal', 'shadow'] as BiomeId[]).flatMap(b => [
    { id: `explore_${b}`, text: `Erkunde alle Gebiete: ${{ valley: 'Grünes Tal', ember: 'Glutberge', frost: 'Frostgipfel', crystal: 'Kristallhöhlen', shadow: 'Schattenwald' }[b]}`, hint: 'Jedes Gebiet und jeden versteckten Ort betreten.', goal: { kind: 'areas' as const, biome: b, count: 9 }, reward: { credits: 300, rp: 30, xp: 120 } },
    { id: `collect_${b}`, text: `Alle 10 Arten: ${{ valley: 'Grünes Tal', ember: 'Glutberge', frost: 'Frostgipfel', crystal: 'Kristallhöhlen', shadow: 'Schattenwald' }[b]}`, hint: 'Fange jede Art dieses Gebiets.', goal: { kind: 'biomeSpecies' as const, biome: b, count: 10 }, reward: { credits: 800, materials: 5, xp: 300 } },
  ]),
  { id: 'evo5', text: 'Entwickle 5 Kreaturen', hint: 'Evolution im Labor.', goal: { kind: 'evolved', count: 5 }, reward: { materials: 6, xp: 150 } },
  { id: 'evo15', text: 'Entwickle 15 Kreaturen', hint: 'Evolution im Labor.', goal: { kind: 'evolved', count: 15 }, reward: { materials: 15, rp: 60, xp: 300 } },
  { id: 'breed5', text: 'Züchte 5 Kreaturen', hint: 'Zucht im Labor.', goal: { kind: 'bred', count: 5 }, reward: { samples: 20, xp: 150 } },
  { id: 'gen3', text: 'Züchte eine Kreatur der 3. Generation', hint: 'Züchte mit bereits gezüchteten Eltern.', goal: { kind: 'generation', count: 3 }, reward: { samples: 30, rp: 50, xp: 250 } },
  { id: 'mut3', text: 'Besitze 3 mutierte Kreaturen', hint: 'Mutationen vererben sich über verdeckte Gene.', goal: { kind: 'mutations', count: 3 }, reward: { credits: 1000, xp: 300 } },
  { id: 'rare5', text: 'Fange 5 seltene oder bessere Kreaturen', hint: 'Mit guten Kapseln und geschwächten Gegnern.', goal: { kind: 'rare', count: 5 }, reward: { capsules: 8, xp: 200 } },
  { id: 'win20', text: 'Gewinne 20 Kämpfe', hint: 'Kämpfe gegen wilde Kreaturen und Forscher.', goal: { kind: 'battles', count: 20 }, reward: { credits: 600, materials: 4, xp: 200 } },
  { id: 'lvl30', text: 'Bringe eine Kreatur auf Stufe 30', hint: 'Training und Kämpfe.', goal: { kind: 'level', count: 30 }, reward: { credits: 1000, rp: 80, xp: 300 } },
];

/** Dex milestones. */
export const DEX_MILESTONES = [5, 10, 20, 30, 40, 50].map(n => ({ id: `dex${n}`, count: n, reward: { credits: n * 40, rp: n * 2, capsules: Math.ceil(n / 5) } as Reward }));

export interface DailyTemplate { id: string; text: (n: number) => string; goal: GoalKind; count: number; reward: Reward }
export const DAILY: DailyTemplate[] = [
  { id: 'd_catch', text: n => `Fange ${n} Kreaturen`, goal: 'caught', count: 4, reward: { credits: 150, capsules: 3 } },
  { id: 'd_battle', text: n => `Gewinne ${n} Kämpfe`, goal: 'battles', count: 3, reward: { credits: 150, materials: 1 } },
  { id: 'd_nodes', text: n => `Sammle ${n} Ressourcen`, goal: 'nodes', count: 6, reward: { samples: 6 } },
  { id: 'd_breed', text: () => 'Züchte 1 Kreatur', goal: 'bred', count: 1, reward: { samples: 8, rp: 10 } },
  { id: 'd_evolve', text: () => 'Entwickle 1 Kreatur', goal: 'evolved', count: 1, reward: { materials: 2, credits: 100 } },
];

export interface AchievementDef { id: string; name: string; desc: string; goal: Goal }
export const ACHIEVEMENTS: AchievementDef[] = [
  { id: 'a_first', name: 'Erster Fang', desc: 'Fange eine Kreatur.', goal: { kind: 'caught', count: 1 } },
  { id: 'a_50', name: 'Sammelleidenschaft', desc: 'Fange 50 Kreaturen.', goal: { kind: 'caught', count: 50 } },
  { id: 'a_dex25', name: 'Halbe Enzyklopädie', desc: 'Fange 25 Arten.', goal: { kind: 'species', count: 25 } },
  { id: 'a_dex50', name: 'Meisterforscher', desc: 'Fange alle 50 Arten.', goal: { kind: 'species', count: 50 } },
  { id: 'a_evo', name: 'Metamorphose', desc: 'Entwickle eine Kreatur.', goal: { kind: 'evolved', count: 1 } },
  { id: 'a_breed', name: 'Neues Leben', desc: 'Züchte eine Kreatur.', goal: { kind: 'bred', count: 1 } },
  { id: 'a_mut', name: 'Anomalie', desc: 'Besitze eine mutierte Kreatur.', goal: { kind: 'mutations', count: 1 } },
  { id: 'a_rare', name: 'Glücksgriff', desc: 'Fange eine seltene Kreatur.', goal: { kind: 'rare', count: 1 } },
  { id: 'a_legend', name: 'Legende', desc: 'Fange eine legendäre Kreatur.', goal: { kind: 'legendary', count: 1 } },
  { id: 'a_family', name: 'Stammbaum', desc: 'Vervollständige eine Evolutionsfamilie.', goal: { kind: 'family', count: 1 } },
  { id: 'a_world', name: 'Weltenbummler', desc: 'Schalte alle 5 Gebiete frei.', goal: { kind: 'biome', target: 'shadow', count: 1 } },
  { id: 'a_lvl10', name: 'Erfahrene Forscherin', desc: 'Erreiche Forscherstufe 10.', goal: { kind: 'researcher', count: 10 } },
  { id: 'a_win50', name: 'Arena-Champion', desc: 'Gewinne 50 Kämpfe.', goal: { kind: 'battles', count: 50 } },
  { id: 'a_hidden', name: 'Spurensucher', desc: 'Finde 3 versteckte Orte.', goal: { kind: 'hidden', count: 3 } },
];
