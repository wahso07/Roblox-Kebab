import type { ArtSpec } from '../creatures/art';
import type { BiomeId, Element, EvolutionReq, Rarity, SpeciesDef, Stats, TimeOfDay, Zone } from '../game/types';
import { ELEMENT_MOVES } from './abilities';

/**
 * The creature database: 50 original species, 10 per biome.
 * Per biome: two 3-stage families, one 2-stage family, one rare single species and
 * one legendary (mythic in the Shadow Forest).
 */
type Arch = 'balanced' | 'tank' | 'striker' | 'speedy' | 'mystic';
const GROWTH: Record<Arch, Stats> = {
  balanced: { hp: 1, atk: 1, def: 1, spd: 1 },
  tank: { hp: 1.15, atk: 0.9, def: 1.25, spd: 0.8 },
  striker: { hp: 0.95, atk: 1.25, def: 0.9, spd: 1.05 },
  speedy: { hp: 0.9, atk: 1.05, def: 0.85, spd: 1.3 },
  mystic: { hp: 1.05, atk: 1.1, def: 1, spd: 1.05 },
};
const SHAPE: Record<Arch, Stats> = {
  balanced: { hp: 1, atk: 1, def: 1, spd: 1 },
  tank: { hp: 1.2, atk: 0.85, def: 1.35, spd: 0.65 },
  striker: { hp: 0.95, atk: 1.35, def: 0.85, spd: 1.05 },
  speedy: { hp: 0.85, atk: 1.05, def: 0.8, spd: 1.4 },
  mystic: { hp: 1, atk: 1.15, def: 0.95, spd: 1.1 },
};
const TOTAL: Record<number, number> = { 1: 190, 2: 270, 3: 350 };
const CATCH: Record<Rarity, number> = { common: 0.6, uncommon: 0.45, rare: 0.3, epic: 0.18, legendary: 0.2, mythic: 0.12 };

let num = 0;
interface Def {
  id: string; name: string; family: string; stage: 1 | 2 | 3; element: Element; rarity: Rarity; biome: BiomeId;
  arch: Arch; desc: string; habitat: string; zone: Zone; time?: TimeOfDay; evolves?: EvolutionReq; art: ArtSpec; total?: number;
}
function sp(d: Def): SpeciesDef {
  const total = d.total ?? TOTAL[d.stage];
  const sh = SHAPE[d.arch];
  const sum = sh.hp + sh.atk + sh.def + sh.spd;
  const base: Stats = {
    hp: Math.round((total * sh.hp) / sum), atk: Math.round((total * sh.atk) / sum),
    def: Math.round((total * sh.def) / sum), spd: Math.round((total * sh.spd) / sum),
  };
  const moves = ELEMENT_MOVES[d.element];
  const abilities = d.stage === 1 ? ['rempler', moves[0]] : d.stage === 2 ? ['rempler', moves[0], moves[1], d.arch === 'tank' ? 'abwehr' : 'fokus']
    : [moves[0], moves[1], moves[2], d.arch === 'tank' ? 'abwehr' : 'fokus'];
  num++;
  return { id: d.id, num, name: d.name, family: d.family, stage: d.stage, element: d.element, rarity: d.rarity, biome: d.biome, base,
    growth: GROWTH[d.arch], desc: d.desc, habitat: d.habitat, zone: d.zone, time: d.time, catchRate: CATCH[d.rarity],
    evolves: d.evolves, abilities, art: d.art };
}
const evo = (to: string, level: number, materials: number, extra: Partial<EvolutionReq> = {}): EvolutionReq => ({ to, level, materials, ...extra });

export const SPECIES: SpeciesDef[] = [
  // ========================= GREEN VALLEY =========================
  sp({ id: 'sprossel', name: 'Sprossel', family: 'sprossel', stage: 1, element: 'nature', rarity: 'common', biome: 'valley', arch: 'balanced', zone: 'grass',
    desc: 'Ein runder Wiesenhüpfer. Seine langen Ohren drehen sich immer zur Sonne.', habitat: 'Hohes Gras im Grünen Tal',
    evolves: evo('blattrix', 12, 2), art: { body: 'blob', pal: ['#7cc85a', '#f2d16b', '#3f8f3a'], eye: 'big', ears: 'long', tail: 'leaf', pattern: 'belly', extra: ['cheeks'] } }),
  sp({ id: 'blattrix', name: 'Blattrix', family: 'sprossel', stage: 2, element: 'nature', rarity: 'uncommon', biome: 'valley', arch: 'balanced', zone: 'grass',
    desc: 'Ein flinker Läufer mit Blättern auf dem Rücken, die bei Gefahr rascheln.', habitat: 'Waldränder im Grünen Tal',
    evolves: evo('hainwacht', 25, 5, { research: 'evo_adv', gene: { gene: 'defense', min: 6 } }), art: { body: 'quad', pal: ['#5fb04a', '#9be36e', '#e8d27a'], eye: 'dot', ears: 'pointy', horns: 'small', back: 'leaves', tail: 'leaf' } }),
  sp({ id: 'hainwacht', name: 'Hainwacht', family: 'sprossel', stage: 3, element: 'nature', rarity: 'rare', biome: 'valley', arch: 'tank', zone: 'grass',
    desc: 'Der Wächter alter Haine. Auf seinem Geweih wachsen Blüten.', habitat: 'Tiefe Wälder',
    art: { body: 'quad', pal: ['#4d9a45', '#7fd36a', '#f4e3a1'], eye: 'dot', horns: 'antlers', back: 'mane', tail: 'fluffy', extra: ['flower'] } }),

  sp({ id: 'tropfi', name: 'Tropfi', family: 'tropfi', stage: 1, element: 'aqua', rarity: 'common', biome: 'valley', arch: 'balanced', zone: 'water',
    desc: 'Ein Wassertropfen mit Flossen. Kichert, wenn es regnet.', habitat: 'Ufer von Bächen und Seen',
    evolves: evo('bachwiesel', 12, 2), art: { body: 'blob', pal: ['#59b4e8', '#bfeaff', '#2f78b8'], eye: 'big', ears: 'fins', pattern: 'belly' } }),
  sp({ id: 'bachwiesel', name: 'Bachwiesel', family: 'tropfi', stage: 2, element: 'aqua', rarity: 'uncommon', biome: 'valley', arch: 'speedy', zone: 'water',
    desc: 'Taucht blitzschnell durch Stromschnellen und fängt Kiesel als Spielzeug.', habitat: 'Flüsse',
    evolves: evo('gischtdrache', 25, 5, { research: 'evo_adv' }), art: { body: 'quad', pal: ['#4a9fd8', '#d6f2ff', '#2b5f9c'], eye: 'dot', ears: 'round', tail: 'fin', pattern: 'belly', extra: ['whiskers'] } }),
  sp({ id: 'gischtdrache', name: 'Gischtdrache', family: 'tropfi', stage: 3, element: 'aqua', rarity: 'rare', biome: 'valley', arch: 'striker', zone: 'water',
    desc: 'Ein Wasserdrache, der ganze Wasserfälle hinaufschwimmt.', habitat: 'Wasserfälle und tiefe Seen',
    art: { body: 'serpent', pal: ['#3d8fd1', '#9fe1ff', '#e8fbff'], eye: 'slit', ears: 'fins', back: 'spikes', pattern: 'stripes', horns: 'small' } }),

  sp({ id: 'funkling', name: 'Funkling', family: 'funkling', stage: 1, element: 'flame', rarity: 'uncommon', biome: 'valley', arch: 'striker', zone: 'grass', time: 'day',
    desc: 'Ein kleiner Glutwicht. Seine Schwanzflamme verrät seine Laune.', habitat: 'Sonnige Lichtungen (nur am Tag)',
    evolves: evo('glutwicht', 14, 3, { time: 'day' }), art: { body: 'biped', pal: ['#ef7a3a', '#ffd25a', '#fff1b0'], eye: 'big', ears: 'pointy', tail: 'flame', pattern: 'belly' } }),
  sp({ id: 'glutwicht', name: 'Glutwicht', family: 'funkling', stage: 2, element: 'flame', rarity: 'rare', biome: 'valley', arch: 'striker', zone: 'grass', time: 'day',
    desc: 'Lodert am Rücken wie ein Lagerfeuer. Entwickelt sich nur im Tageslicht.', habitat: 'Sonnige Hügel',
    art: { body: 'biped', pal: ['#e0602c', '#ffc24a', '#fff0a0'], eye: 'slit', ears: 'pointy', back: 'flames', tail: 'flame', extra: ['fangs'] } }),

  sp({ id: 'moosbrocken', name: 'Moosbrocken', family: 'moosbrocken', stage: 2, element: 'nature', rarity: 'rare', biome: 'valley', arch: 'tank', zone: 'cave',
    desc: 'Ein bemooster Steinkoloss, der jahrelang reglos schläft.', habitat: 'Höhlen im Grünen Tal',
    art: { body: 'golem', pal: ['#8a9a7a', '#5fae4a', '#c9e09a'], eye: 'sleepy', back: 'leaves', pattern: 'spots' } }),
  sp({ id: 'taukrone', name: 'Taukrone', family: 'taukrone', stage: 3, element: 'aqua', rarity: 'legendary', biome: 'valley', arch: 'mystic', zone: 'water', time: 'night', total: 390,
    desc: 'Ein Geist aus Morgentau. Nur in klaren Nächten über Seen zu sehen.', habitat: 'Seen bei Nacht',
    art: { body: 'floater', pal: ['#8fd6ff', '#e8fbff', '#c9f0ff'], eye: 'big', horns: 'crown', extra: ['halo', 'orbs'], pattern: 'belly' } }),

  // ========================= EMBER MOUNTAINS =========================
  sp({ id: 'kohlkaefer', name: 'Kohlkäfer', family: 'kohlkaefer', stage: 1, element: 'flame', rarity: 'common', biome: 'ember', arch: 'tank', zone: 'grass',
    desc: 'Frisst Holzkohle und glüht von innen.', habitat: 'Ascheflächen',
    evolves: evo('glutpanzer', 14, 2), art: { body: 'bug', pal: ['#4a3a3a', '#ff7a3a', '#ffd25a'], eye: 'dot', pattern: 'stripes' } }),
  sp({ id: 'glutpanzer', name: 'Glutpanzer', family: 'kohlkaefer', stage: 2, element: 'flame', rarity: 'uncommon', biome: 'ember', arch: 'tank', zone: 'grass',
    desc: 'Sein Panzer ist so heiß, dass Regen zischend verdampft.', habitat: 'Lavafelder',
    evolves: evo('vulkarnis', 27, 5, { research: 'evo_adv' }), art: { body: 'bug', pal: ['#5a3b33', '#ff8a3d', '#ffe07a'], eye: 'dot', back: 'shell', pattern: 'stripes', horns: 'small' } }),
  sp({ id: 'vulkarnis', name: 'Vulkarnis', family: 'kohlkaefer', stage: 3, element: 'flame', rarity: 'rare', biome: 'ember', arch: 'tank', zone: 'cave',
    desc: 'Ein lebender Vulkan auf zwei Beinen.', habitat: 'Heiße Höhlen',
    art: { body: 'golem', pal: ['#4f3530', '#ff6a2a', '#ffd04a'], eye: 'visor', back: 'flames', pattern: 'spots', horns: 'curved' } }),

  sp({ id: 'zundfuchs', name: 'Zündfuchs', family: 'zundfuchs', stage: 1, element: 'flame', rarity: 'common', biome: 'ember', arch: 'speedy', zone: 'grass',
    desc: 'Ein neugieriger Fuchs, dessen Schwanz Funken sprüht.', habitat: 'Vulkanhänge',
    evolves: evo('feuerluchs', 14, 2), art: { body: 'quad', pal: ['#e8742e', '#fff0d0', '#ffcf4a'], eye: 'dot', ears: 'pointy', tail: 'flame', pattern: 'belly' } }),
  sp({ id: 'feuerluchs', name: 'Feuerluchs', family: 'zundfuchs', stage: 2, element: 'flame', rarity: 'uncommon', biome: 'ember', arch: 'speedy', zone: 'grass',
    desc: 'Springt über Lavaströme, ohne sich die Pfoten zu verbrennen.', habitat: 'Felsplateaus',
    evolves: evo('infernoluchs', 27, 5, { research: 'evo_adv', biome: 'ember' }), art: { body: 'quad', pal: ['#d9622a', '#ffe0b0', '#ffc23a'], eye: 'slit', ears: 'tufts', back: 'mane', tail: 'flame' } }),
  sp({ id: 'infernoluchs', name: 'Infernoluchs', family: 'zundfuchs', stage: 3, element: 'flame', rarity: 'epic', biome: 'ember', arch: 'striker', zone: 'grass',
    desc: 'Eine lebende Flamme mit Hörnern. Entwickelt sich nur in den Glutbergen.', habitat: 'Krater',
    art: { body: 'quad', pal: ['#c84a24', '#ffb02a', '#fff2a0'], eye: 'slit', ears: 'tufts', horns: 'curved', back: 'flames', tail: 'flame', extra: ['fangs'] } }),

  sp({ id: 'lavawurm', name: 'Lavawurm', family: 'lavawurm', stage: 1, element: 'flame', rarity: 'uncommon', biome: 'ember', arch: 'striker', zone: 'cave',
    desc: 'Schwimmt durch flüssiges Gestein wie durch Wasser.', habitat: 'Lavaseen in Höhlen',
    evolves: evo('schlotdrache', 18, 3), art: { body: 'serpent', pal: ['#b8402a', '#ffb02a', '#3a2622'], eye: 'dot', back: 'spikes', pattern: 'stripes' } }),
  sp({ id: 'schlotdrache', name: 'Schlotdrache', family: 'lavawurm', stage: 2, element: 'flame', rarity: 'rare', biome: 'ember', arch: 'striker', zone: 'cave',
    desc: 'Atmet Rauchsäulen aus, die man kilometerweit sieht.', habitat: 'Schlote und Krater',
    art: { body: 'serpent', pal: ['#9c3424', '#ff8a2a', '#2e1f1c'], eye: 'slit', horns: 'curved', back: 'sail', pattern: 'stripes' } }),

  sp({ id: 'russflatter', name: 'Rußflatter', family: 'russflatter', stage: 2, element: 'flame', rarity: 'rare', biome: 'ember', arch: 'speedy', zone: 'cave', time: 'night',
    desc: 'Eine Fledermaus aus Rauch und Glut. Nur nachts unterwegs.', habitat: 'Höhlen bei Nacht',
    art: { body: 'bat', pal: ['#3d302e', '#ff7a2a', '#ffd25a'], eye: 'slit', ears: 'pointy', extra: ['fangs'] } }),
  sp({ id: 'pyrophoenix', name: 'Pyrophönix', family: 'pyrophoenix', stage: 3, element: 'flame', rarity: 'legendary', biome: 'ember', arch: 'mystic', zone: 'grass', total: 395,
    desc: 'Ein Vogel aus ewigem Feuer. Wer ihn sieht, vergisst es nie.', habitat: 'Vulkangipfel',
    art: { body: 'bird', pal: ['#ff7a2a', '#ffd04a', '#fff3b0'], eye: 'slit', wings: 'big', horns: 'crown', pattern: 'belly' } }),

  // ========================= FROZEN PEAKS =========================
  sp({ id: 'floeckli', name: 'Flöckli', family: 'floeckli', stage: 1, element: 'frost', rarity: 'common', biome: 'frost', arch: 'balanced', zone: 'grass',
    desc: 'Ein Schneeball mit Gesicht. Rollt lieber, als zu laufen.', habitat: 'Verschneite Wiesen',
    evolves: evo('frostpelz', 15, 2), art: { body: 'blob', pal: ['#d8f0ff', '#8fc8f0', '#ffffff'], eye: 'big', ears: 'round', extra: ['snowcap', 'cheeks'] } }),
  sp({ id: 'frostpelz', name: 'Frostpelz', family: 'floeckli', stage: 2, element: 'frost', rarity: 'uncommon', biome: 'frost', arch: 'tank', zone: 'grass',
    desc: 'Sein dickes Fell speichert Kälte statt Wärme.', habitat: 'Schneewälder',
    evolves: evo('gletscherbaer', 28, 5, { research: 'evo_adv', gene: { gene: 'defense', min: 7 } }), art: { body: 'quad', pal: ['#c8e6f7', '#ffffff', '#7fb6dd'], eye: 'dot', ears: 'round', tail: 'fluffy', back: 'mane' } }),
  sp({ id: 'gletscherbaer', name: 'Gletscherbär', family: 'floeckli', stage: 3, element: 'frost', rarity: 'rare', biome: 'frost', arch: 'tank', zone: 'cave',
    desc: 'Riesig und gutmütig. Eiszapfen wachsen auf seinem Rücken.', habitat: 'Eishöhlen',
    art: { body: 'golem', pal: ['#bfe0f4', '#ffffff', '#8cd0ff'], eye: 'sleepy', ears: 'round', back: 'icicles' } }),

  sp({ id: 'eisflosse', name: 'Eisflosse', family: 'eisflosse', stage: 1, element: 'aqua', rarity: 'common', biome: 'frost', arch: 'speedy', zone: 'water',
    desc: 'Schwimmt unter dem Eis und klopft von unten an.', habitat: 'Gefrorene Seen',
    evolves: evo('polarhai', 15, 2), art: { body: 'fish', pal: ['#7fc0e8', '#e8f8ff', '#ffffff'], eye: 'dot', pattern: 'belly' } }),
  sp({ id: 'polarhai', name: 'Polarhai', family: 'eisflosse', stage: 2, element: 'aqua', rarity: 'uncommon', biome: 'frost', arch: 'striker', zone: 'water',
    desc: 'Seine Rückenflosse zerschneidet Eisschollen.', habitat: 'Eisiges Meer',
    evolves: evo('frostleviathan', 30, 6, { research: 'evo_adv', biome: 'frost', time: 'night' }), art: { body: 'fish', pal: ['#5c9fcc', '#dff4ff', '#ffffff'], eye: 'slit', back: 'icicles', pattern: 'belly', extra: ['fangs'] } }),
  sp({ id: 'frostleviathan', name: 'Frostleviathan', family: 'eisflosse', stage: 3, element: 'frost', rarity: 'epic', biome: 'frost', arch: 'tank', zone: 'water',
    desc: 'Eine Seeschlange aus Eis. Entwickelt sich nur in Frostnächten.', habitat: 'Tiefe Eisseen',
    art: { body: 'serpent', pal: ['#8cc8ec', '#ffffff', '#c8f0ff'], eye: 'slit', horns: 'crown', back: 'icicles', ears: 'fins' } }),

  sp({ id: 'schneespatz', name: 'Schneespatz', family: 'schneespatz', stage: 1, element: 'frost', rarity: 'uncommon', biome: 'frost', arch: 'speedy', zone: 'grass',
    desc: 'Plustert sich bei Kälte zu einer Kugel auf.', habitat: 'Tannenwälder',
    evolves: evo('firnfalke', 16, 3), art: { body: 'bird', pal: ['#e6f4ff', '#8fb8d8', '#ffb547'], eye: 'dot', wings: 'small', pattern: 'belly' } }),
  sp({ id: 'firnfalke', name: 'Firnfalke', family: 'schneespatz', stage: 2, element: 'frost', rarity: 'rare', biome: 'frost', arch: 'speedy', zone: 'grass',
    desc: 'Jagt im Sturzflug durch Schneestürme.', habitat: 'Gipfel',
    art: { body: 'bird', pal: ['#c8e4f8', '#6f9cc4', '#ffcf4a'], eye: 'slit', wings: 'big', horns: 'small', pattern: 'belly' } }),

  sp({ id: 'reifgeist', name: 'Reifgeist', family: 'reifgeist', stage: 2, element: 'frost', rarity: 'epic', biome: 'frost', arch: 'mystic', zone: 'cave', time: 'night',
    desc: 'Ein frostiger Geist, der Fenster mit Eisblumen bemalt.', habitat: 'Eishöhlen bei Nacht',
    art: { body: 'floater', pal: ['#d0f0ff', '#8fd0ff', '#ffffff'], eye: 'slit', extra: ['orbs'], pattern: 'belly' } }),
  sp({ id: 'aurorahirsch', name: 'Aurorahirsch', family: 'aurorahirsch', stage: 3, element: 'frost', rarity: 'legendary', biome: 'frost', arch: 'mystic', zone: 'grass', time: 'night', total: 395,
    desc: 'Sein Geweih leuchtet in den Farben des Polarlichts.', habitat: 'Gipfel bei Nacht',
    art: { body: 'quad', pal: ['#e8f6ff', '#7fffd2', '#b98cff'], eye: 'big', horns: 'antlers', back: 'mane', tail: 'fluffy', extra: ['halo'] } }),

  // ========================= CRYSTAL CAVERNS =========================
  sp({ id: 'funkmilbe', name: 'Funkmilbe', family: 'funkmilbe', stage: 1, element: 'volt', rarity: 'common', biome: 'crystal', arch: 'speedy', zone: 'cave',
    desc: 'Klein, flink und elektrisch geladen. Kribbelt beim Anfassen.', habitat: 'Kristallgänge',
    evolves: evo('voltkrabbler', 15, 2), art: { body: 'bug', pal: ['#f2d33a', '#5ad1ff', '#3a3f8f'], eye: 'big', pattern: 'stripes', extra: ['bolt'] } }),
  sp({ id: 'voltkrabbler', name: 'Voltkrabbler', family: 'funkmilbe', stage: 2, element: 'volt', rarity: 'uncommon', biome: 'crystal', arch: 'striker', zone: 'cave',
    desc: 'Lädt Kristalle auf seinem Rücken mit Strom auf.', habitat: 'Leuchtende Höhlen',
    evolves: evo('blitzskorpion', 30, 6, { research: 'evo_adv', gene: { gene: 'power', min: 8 } }), art: { body: 'bug', pal: ['#e8c42e', '#6fd8ff', '#c8f0ff'], eye: 'dot', back: 'crystals', pattern: 'stripes', tail: 'bolt' } }),
  sp({ id: 'blitzskorpion', name: 'Blitzskorpion', family: 'funkmilbe', stage: 3, element: 'volt', rarity: 'epic', biome: 'crystal', arch: 'striker', zone: 'cave',
    desc: 'Sein Stachel entlädt 10.000 Volt. Braucht starke Kraft-Gene.', habitat: 'Tiefe Kristallkammern',
    art: { body: 'bug', pal: ['#d9b22a', '#5ad1ff', '#ffffff'], eye: 'slit', back: 'crystals', tail: 'club', horns: 'curved', pattern: 'stripes' } }),

  sp({ id: 'quarzling', name: 'Quarzling', family: 'quarzling', stage: 1, element: 'volt', rarity: 'common', biome: 'crystal', arch: 'tank', zone: 'cave',
    desc: 'Ein Kieselkind mit einem leuchtenden Edelstein auf der Stirn.', habitat: 'Mineraladern',
    evolves: evo('prismagolem', 16, 3), art: { body: 'blob', pal: ['#9aa6c8', '#b78cff', '#e6f2ff'], eye: 'dot', back: 'crystals', extra: ['gem'] } }),
  sp({ id: 'prismagolem', name: 'Prismagolem', family: 'quarzling', stage: 2, element: 'volt', rarity: 'uncommon', biome: 'crystal', arch: 'tank', zone: 'cave',
    desc: 'Bricht Licht in alle Farben und blendet Angreifer.', habitat: 'Prismenhallen',
    evolves: evo('geodenkoloss', 30, 6, { research: 'evo_adv' }), art: { body: 'golem', pal: ['#8a92b8', '#c39bff', '#eaf6ff'], eye: 'visor', back: 'crystals', extra: ['gem'] } }),
  sp({ id: 'geodenkoloss', name: 'Geodenkoloss', family: 'quarzling', stage: 3, element: 'volt', rarity: 'rare', biome: 'crystal', arch: 'tank', zone: 'cave',
    desc: 'Ein uralter Riese, in dessen Brust ein ganzer Kristallgarten wächst.', habitat: 'Uralte Kammern',
    art: { body: 'golem', pal: ['#7a82a8', '#d7a8ff', '#ffffff'], eye: 'visor', horns: 'crown', back: 'crystals', pattern: 'spots', extra: ['gem'] } }),

  sp({ id: 'glimmaal', name: 'Glimmaal', family: 'glimmaal', stage: 1, element: 'volt', rarity: 'uncommon', biome: 'crystal', arch: 'speedy', zone: 'water',
    desc: 'Leuchtet im dunklen Höhlenwasser wie eine Lichterkette.', habitat: 'Unterirdische Seen',
    evolves: evo('donneraal', 18, 3), art: { body: 'serpent', pal: ['#3a5fa8', '#f2d33a', '#bfefff'], eye: 'dot', pattern: 'stripes', tail: 'bolt' } }),
  sp({ id: 'donneraal', name: 'Donneraal', family: 'glimmaal', stage: 2, element: 'volt', rarity: 'rare', biome: 'crystal', arch: 'striker', zone: 'water',
    desc: 'Ein Gewitter in Aalform.', habitat: 'Tiefe Höhlenseen',
    art: { body: 'serpent', pal: ['#2f4f96', '#ffe04a', '#c8f4ff'], eye: 'slit', back: 'sail', pattern: 'stripes', horns: 'small', tail: 'bolt' } }),

  sp({ id: 'hoehlenauge', name: 'Höhlenauge', family: 'hoehlenauge', stage: 2, element: 'volt', rarity: 'epic', biome: 'crystal', arch: 'mystic', zone: 'cave', time: 'night',
    desc: 'Eine genetische Anomalie mit drei Augen. Sieht in völliger Dunkelheit.', habitat: 'Verborgene Kammern bei Nacht',
    art: { body: 'floater', pal: ['#5a4f8f', '#f2d33a', '#9be8ff'], eye: 'three', extra: ['eyestalk'], pattern: 'belly' } }),
  sp({ id: 'resonax', name: 'Resonax', family: 'resonax', stage: 3, element: 'volt', rarity: 'legendary', biome: 'crystal', arch: 'mystic', zone: 'cave', total: 395,
    desc: 'Ein schwebender Kristall, der in reinen Tönen singt.', habitat: 'Herz der Kristallhöhlen',
    art: { body: 'floater', pal: ['#c8b8ff', '#ffffff', '#ffe04a'], eye: 'visor', horns: 'crown', back: 'crystals', extra: ['orbs', 'halo'] } }),

  // ========================= SHADOW FOREST =========================
  sp({ id: 'schattenmaus', name: 'Schattenmaus', family: 'schattenmaus', stage: 1, element: 'shadow', rarity: 'common', biome: 'shadow', arch: 'speedy', zone: 'grass',
    desc: 'Huscht von Schatten zu Schatten und ist kaum zu sehen.', habitat: 'Dunkles Unterholz',
    evolves: evo('daemmerling', 16, 3), art: { body: 'blob', pal: ['#4f4370', '#b77cff', '#ff6fb0'], eye: 'big', ears: 'long', tail: 'thin', extra: ['cheeks'] } }),
  sp({ id: 'daemmerling', name: 'Dämmerling', family: 'schattenmaus', stage: 2, element: 'shadow', rarity: 'uncommon', biome: 'shadow', arch: 'speedy', zone: 'grass',
    desc: 'Erscheint in der Dämmerung und trägt eine natürliche Maske.', habitat: 'Waldpfade',
    evolves: evo('nachtpanther', 30, 6, { research: 'evo_adv', time: 'night' }), art: { body: 'quad', pal: ['#463a66', '#a46bff', '#ffcf6a'], eye: 'slit', ears: 'pointy', tail: 'thin', pattern: 'mask' } }),
  sp({ id: 'nachtpanther', name: 'Nachtpanther', family: 'schattenmaus', stage: 3, element: 'shadow', rarity: 'epic', biome: 'shadow', arch: 'striker', zone: 'grass',
    desc: 'Lautlos und tödlich. Entwickelt sich nur bei Nacht.', habitat: 'Tiefster Wald',
    art: { body: 'quad', pal: ['#2f2648', '#9a5cff', '#ffd84a'], eye: 'slit', ears: 'pointy', back: 'mane', tail: 'thin', pattern: 'mask', extra: ['fangs'] } }),

  sp({ id: 'irrlicht', name: 'Irrlicht', family: 'irrlicht', stage: 1, element: 'shadow', rarity: 'common', biome: 'shadow', arch: 'mystic', zone: 'grass', time: 'night',
    desc: 'Ein schwebendes Licht, das Wanderer in die Irre führt.', habitat: 'Nebelwiesen bei Nacht',
    evolves: evo('spukschleier', 16, 3), art: { body: 'floater', pal: ['#6a5aa8', '#c8b0ff', '#7fffd2'], eye: 'big', extra: ['orbs'] } }),
  sp({ id: 'spukschleier', name: 'Spukschleier', family: 'irrlicht', stage: 2, element: 'shadow', rarity: 'uncommon', biome: 'shadow', arch: 'mystic', zone: 'grass',
    desc: 'Ein wehender Schleier mit glühenden Augen.', habitat: 'Ruinen',
    evolves: evo('seelenwaechter', 30, 6, { research: 'evo_adv', biome: 'shadow' }), art: { body: 'floater', pal: ['#54468a', '#b08cff', '#ff6fb0'], eye: 'slit', horns: 'small', pattern: 'belly' } }),
  sp({ id: 'seelenwaechter', name: 'Seelenwächter', family: 'irrlicht', stage: 3, element: 'shadow', rarity: 'rare', biome: 'shadow', arch: 'tank', zone: 'cave',
    desc: 'Bewacht uralte Ruinen. Entwickelt sich nur im Schattenwald.', habitat: 'Alte Kammern',
    art: { body: 'golem', pal: ['#3f3466', '#b77cff', '#7fffd2'], eye: 'visor', horns: 'crown', back: 'spikes', extra: ['orbs'] } }),

  sp({ id: 'moderkroete', name: 'Moderkröte', family: 'moderkroete', stage: 1, element: 'nature', rarity: 'uncommon', biome: 'shadow', arch: 'tank', zone: 'water',
    desc: 'Lebt im Sumpf und quakt in tiefen Bässen.', habitat: 'Sümpfe',
    evolves: evo('sumpfmonarch', 20, 3), art: { body: 'blob', pal: ['#5a7a4a', '#c8a84a', '#2f4a2a'], eye: 'sleepy', pattern: 'spots', ears: 'tufts' } }),
  sp({ id: 'sumpfmonarch', name: 'Sumpfmonarch', family: 'moderkroete', stage: 2, element: 'nature', rarity: 'rare', biome: 'shadow', arch: 'tank', zone: 'water',
    desc: 'Der König der Sümpfe trägt eine Krone aus Wurzeln.', habitat: 'Tiefe Sümpfe',
    art: { body: 'biped', pal: ['#4f6d42', '#d8b84a', '#9fd06a'], eye: 'sleepy', horns: 'crown', pattern: 'belly', back: 'leaves' } }),

  sp({ id: 'nebelflatter', name: 'Nebelflatter', family: 'nebelflatter', stage: 2, element: 'shadow', rarity: 'epic', biome: 'shadow', arch: 'speedy', zone: 'cave', time: 'night',
    desc: 'Eine riesige Fledermaus, die sich in Nebel auflösen kann.', habitat: 'Ruinen bei Nacht',
    art: { body: 'bat', pal: ['#3a3058', '#8a6cff', '#ff6fb0'], eye: 'big', ears: 'pointy', horns: 'small', extra: ['fangs'] } }),
  sp({ id: 'nyxaris', name: 'Nyxaris', family: 'nyxaris', stage: 3, element: 'shadow', rarity: 'mythic', biome: 'shadow', arch: 'mystic', zone: 'grass', time: 'night', total: 420,
    desc: 'Ein Drache aus Sternenlicht und Schatten. Kaum jemand hat ihn je gesehen.', habitat: 'Unbekannt',
    art: { body: 'serpent', pal: ['#2a2048', '#ff6fb0', '#c8b0ff'], eye: 'slit', horns: 'crown', wings: 'big', back: 'spikes', extra: ['orbs'] } }),
];

export const SPECIES_MAP: Record<string, SpeciesDef> = Object.fromEntries(SPECIES.map(s => [s.id, s]));

/** All species of one evolution family, ordered by stage. */
export function familyOf(family: string): SpeciesDef[] {
  return SPECIES.filter(s => s.family === family).sort((a, b) => a.stage - b.stage);
}
export function baseOfFamily(family: string): SpeciesDef {
  return familyOf(family)[0];
}
