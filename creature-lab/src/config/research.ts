export interface ResearchDef {
  id: string;
  name: string;
  desc: string;
  section: 'expedition' | 'capture' | 'breeding' | 'evolution' | 'mutation' | 'team';
  rp: number;
  level: number; // researcher level needed
  requires?: string;
}

export const RESEARCH: ResearchDef[] = [
  { id: 'cap_plus', section: 'capture', name: 'Plus-Kapsel', desc: 'Bessere Kapseln (×1,5 Fangchance) im Laden.', rp: 20, level: 2 },
  { id: 'breed_lab', section: 'breeding', name: 'Zuchtlabor', desc: 'Schaltet die Zucht frei.', rp: 30, level: 3 },
  { id: 'biome_ember', section: 'expedition', name: 'Expedition: Glutberge', desc: 'Öffnet das Tor zu den Glutbergen.', rp: 50, level: 4 },
  { id: 'team_4', section: 'team', name: 'Teamausbau I', desc: '+1 Platz im aktiven Team (4).', rp: 60, level: 5 },
  { id: 'mut_scan', section: 'mutation', name: 'Mutationsscanner', desc: 'Zeigt verdeckte Mutations-Gene und verdoppelt Mutationen in der Zucht.', rp: 90, level: 6, requires: 'breed_lab' },
  { id: 'evo_adv', section: 'evolution', name: 'Fortgeschrittene Evolution', desc: 'Erlaubt Entwicklungen zur dritten Stufe.', rp: 120, level: 7 },
  { id: 'breed_fast', section: 'breeding', name: 'Brutoptimierung', desc: 'Eier schlüpfen 40 % schneller.', rp: 120, level: 7, requires: 'breed_lab' },
  { id: 'biome_frost', section: 'expedition', name: 'Expedition: Frostgipfel', desc: 'Öffnet das Tor zu den Frostgipfeln.', rp: 150, level: 8, requires: 'biome_ember' },
  { id: 'cap_pro', section: 'capture', name: 'Pro-Kapsel', desc: 'Profikapseln (×2,2 Fangchance) im Laden.', rp: 150, level: 9, requires: 'cap_plus' },
  { id: 'evo_eff', section: 'evolution', name: 'Effiziente Evolution', desc: '-30 % Evolutionsmaterial.', rp: 220, level: 10, requires: 'evo_adv' },
  { id: 'breed_select', section: 'breeding', name: 'Selektive Zucht', desc: 'Nachwuchs erbt öfter das bessere Allel und kann es verbessern.', rp: 250, level: 11, requires: 'breed_fast' },
  { id: 'team_5', section: 'team', name: 'Teamausbau II', desc: '+1 Platz im aktiven Team (5).', rp: 250, level: 11, requires: 'team_4' },
  { id: 'biome_crystal', section: 'expedition', name: 'Expedition: Kristallhöhlen', desc: 'Öffnet das Tor zu den Kristallhöhlen.', rp: 320, level: 12, requires: 'biome_frost' },
  { id: 'mut_boost', section: 'mutation', name: 'Mutagen-Labor', desc: 'Ermöglicht Mutagen-Experimente an Trägern verdeckter Mutationen.', rp: 350, level: 13, requires: 'mut_scan' },
  { id: 'cap_quantum', section: 'capture', name: 'Quantenkapsel', desc: 'Quantenkapseln (×3,5 Fangchance) im Laden.', rp: 500, level: 15, requires: 'cap_pro' },
  { id: 'biome_shadow', section: 'expedition', name: 'Expedition: Schattenwald', desc: 'Öffnet das Tor zum Schattenwald.', rp: 600, level: 16, requires: 'biome_crystal' },
  { id: 'team_6', section: 'team', name: 'Teamausbau III', desc: '+1 Platz im aktiven Team (6).', rp: 600, level: 17, requires: 'team_5' },
];
export const RESEARCH_MAP: Record<string, ResearchDef> = Object.fromEntries(RESEARCH.map(r => [r.id, r]));
