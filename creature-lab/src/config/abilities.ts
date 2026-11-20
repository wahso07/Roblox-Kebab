import type { Element } from '../game/types';

export interface AbilityDef {
  id: string;
  name: string;
  element: Element | 'neutral';
  power: number; // 0 = status move
  acc: number;
  effect?: 'heal' | 'guard' | 'focus' | 'weaken';
  desc: string;
}

export const ABILITIES: Record<string, AbilityDef> = {
  rempler: { id: 'rempler', name: 'Rempler', element: 'neutral', power: 35, acc: 1, desc: 'Ein einfacher Körperstoß.' },
  abwehr: { id: 'abwehr', name: 'Abwehr', element: 'neutral', power: 0, acc: 1, effect: 'guard', desc: 'Verteidigung +50 % für 3 Züge.' },
  fokus: { id: 'fokus', name: 'Fokus', element: 'neutral', power: 0, acc: 1, effect: 'focus', desc: 'Angriff +50 % für 3 Züge.' },
  glut: { id: 'glut', name: 'Glut', element: 'flame', power: 40, acc: 1, desc: 'Kleine Flammen.' },
  flammenwelle: { id: 'flammenwelle', name: 'Flammenwelle', element: 'flame', power: 70, acc: 0.9, desc: 'Eine heiße Welle.' },
  inferno: { id: 'inferno', name: 'Inferno', element: 'flame', power: 100, acc: 0.75, desc: 'Gewaltige Feuersbrunst.' },
  spritzer: { id: 'spritzer', name: 'Spritzer', element: 'aqua', power: 40, acc: 1, desc: 'Ein Wasserspritzer.' },
  wasserstrahl: { id: 'wasserstrahl', name: 'Wasserstrahl', element: 'aqua', power: 70, acc: 0.9, desc: 'Gebündelter Strahl.' },
  flutwelle: { id: 'flutwelle', name: 'Flutwelle', element: 'aqua', power: 95, acc: 0.8, desc: 'Eine riesige Welle.' },
  rankenhieb: { id: 'rankenhieb', name: 'Rankenhieb', element: 'nature', power: 40, acc: 1, desc: 'Peitschende Ranken.' },
  blattsturm: { id: 'blattsturm', name: 'Blattsturm', element: 'nature', power: 70, acc: 0.9, desc: 'Scharfe Blätter.' },
  wurzelkraft: { id: 'wurzelkraft', name: 'Wurzelkraft', element: 'nature', power: 0, acc: 1, effect: 'heal', desc: 'Heilt 35 % der Lebenspunkte.' },
  funke: { id: 'funke', name: 'Funke', element: 'volt', power: 40, acc: 1, desc: 'Ein kleiner Stromschlag.' },
  blitzschlag: { id: 'blitzschlag', name: 'Blitzschlag', element: 'volt', power: 75, acc: 0.9, desc: 'Ein greller Blitz.' },
  ueberladung: { id: 'ueberladung', name: 'Überladung', element: 'volt', power: 100, acc: 0.7, desc: 'Entlädt alle Energie.' },
  frosthauch: { id: 'frosthauch', name: 'Frosthauch', element: 'frost', power: 40, acc: 1, desc: 'Eisiger Atem.' },
  eissplitter: { id: 'eissplitter', name: 'Eissplitter', element: 'frost', power: 70, acc: 0.9, desc: 'Fliegende Eiskristalle.' },
  blizzard: { id: 'blizzard', name: 'Blizzard', element: 'frost', power: 95, acc: 0.75, desc: 'Ein Schneesturm.' },
  schattenbiss: { id: 'schattenbiss', name: 'Schattenbiss', element: 'shadow', power: 45, acc: 1, desc: 'Ein Biss aus dem Dunkel.' },
  albtraum: { id: 'albtraum', name: 'Albtraum', element: 'shadow', power: 60, acc: 0.9, effect: 'weaken', desc: 'Senkt die Verteidigung des Ziels.' },
  finsternis: { id: 'finsternis', name: 'Finsternis', element: 'shadow', power: 100, acc: 0.7, desc: 'Verschlingende Dunkelheit.' },
};

/** Ability sets by element and stage (index 0 = learned first). */
export const ELEMENT_MOVES: Record<Element, [string, string, string]> = {
  flame: ['glut', 'flammenwelle', 'inferno'],
  aqua: ['spritzer', 'wasserstrahl', 'flutwelle'],
  nature: ['rankenhieb', 'blattsturm', 'wurzelkraft'],
  volt: ['funke', 'blitzschlag', 'ueberladung'],
  frost: ['frosthauch', 'eissplitter', 'blizzard'],
  shadow: ['schattenbiss', 'albtraum', 'finsternis'],
};
