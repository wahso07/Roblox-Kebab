import { describe, expect, it } from 'vitest';
import { Game } from '../src/game/Game';
import { createState } from '../src/game/state';
import { seeded } from '../src/utils/rng';
import { makeCreature, statsOf, gainXp } from '../src/creatures/creatures';
import { inherit, expressedMutation, geneQuality, randomGenes } from '../src/genetics/genetics';
import { compatibility, startBreeding, hatchReady } from '../src/breeding/breeding';
import { catchChance, attemptCatch } from '../src/catching/catching';
import { checkEvolution, evolve } from '../src/evolution/evolution';
import { Battle } from '../src/battles/battle';
import { pickWildSpecies } from '../src/encounters/encounters';
import { doResearch } from '../src/research/research';
import { addCreature, release, toggleTeam } from '../src/collection/collection';
import { mutagen } from '../src/mutations/mutations';
import { claimMain, goalValue } from '../src/missions/missions';
import { saveGame, loadGame, exportSave, importSave, SAVE_KEY, type KV } from '../src/save/save';
import { SPECIES } from '../src/config/species';
import { typeMult } from '../src/config/elements';

const newGame = (seed = 1) => { const g = new Game(createState(0), seeded(seed)); g.startNew('sprossel'); return g; };
const mem = (): KV => { const m = new Map<string, string>(); return { getItem: k => m.get(k) ?? null, setItem: (k, v) => void m.set(k, v), removeItem: k => void m.delete(k) }; };

describe('database', () => {
  it('has 50 unique species, 10 per biome, valid evolutions', () => {
    expect(SPECIES.length).toBe(50);
    expect(new Set(SPECIES.map(s => s.id)).size).toBe(50);
    expect(new Set(SPECIES.map(s => s.name)).size).toBe(50);
    for (const b of ['valley', 'ember', 'frost', 'crystal', 'shadow']) expect(SPECIES.filter(s => s.biome === b).length).toBe(10);
    for (const s of SPECIES) if (s.evolves) {
      const t = SPECIES.find(x => x.id === s.evolves!.to)!;
      expect(t.family).toBe(s.family);
      expect(t.stage).toBe(s.stage + 1);
    }
  });
});

describe('genetics', () => {
  it('child alleles come from the parents', () => {
    const rng = seeded(4);
    const a = randomGenes(rng, 'nature'), b = randomGenes(rng, 'nature');
    for (let i = 0; i < 50; i++) {
      const { genes } = inherit(a, b, rng, {});
      // first allele from A, second from B (shuffled for numeric genes, +improvement possible)
      expect(a.element).toContain(genes.element[0]);
      expect(b.element).toContain(genes.element[1]);
      expect([...a.mutation, null]).toContain(genes.mutation[0]);
    }
  });
  it('mutations are recessive', () => {
    const g = randomGenes(seeded(2), 'aqua');
    g.mutation = ['golden', null];
    expect(expressedMutation(g)).toBeNull();
    g.mutation = ['golden', 'golden'];
    expect(expressedMutation(g)).toBe('golden');
  });
  it('two carriers produce ~25% mutated offspring', () => {
    const rng = seeded(9);
    const a = randomGenes(rng, 'aqua'), b = randomGenes(rng, 'aqua');
    a.mutation = ['crystal', null]; b.mutation = [null, 'crystal'];
    let n = 0;
    for (let i = 0; i < 2000; i++) if (expressedMutation(inherit(a, b, rng).genes) === 'crystal') n++;
    expect(n / 2000).toBeGreaterThan(0.2);
    expect(n / 2000).toBeLessThan(0.3);
  });
  it('selective breeding improves average quality', () => {
    const rng = seeded(5);
    const a = randomGenes(rng, 'flame'), b = randomGenes(rng, 'flame');
    let plain = 0, sel = 0;
    for (let i = 0; i < 500; i++) { plain += geneQuality(inherit(a, b, rng).genes); sel += geneQuality(inherit(a, b, rng, { selective: true }).genes); }
    expect(sel).toBeGreaterThan(plain);
  });
});

describe('creatures & evolution', () => {
  it('levels up and gets stronger', () => {
    const g = newGame();
    const c = g.state.creatures[0];
    const before = statsOf(c).atk;
    gainXp(g, c, 5000);
    expect(c.level).toBeGreaterThan(5);
    expect(statsOf(c).atk).toBeGreaterThan(before);
  });
  it('evolution needs level, materials and research; never automatic', () => {
    const g = newGame();
    const c = g.state.creatures[0];
    expect(checkEvolution(g, c)!.ok).toBe(false);
    expect(evolve(g, c.uid).ok).toBe(false);
    c.level = 12; g.state.resources.materials = 10;
    expect(checkEvolution(g, c)!.ok).toBe(true);
    expect(c.species).toBe('sprossel'); // only on explicit call
    expect(evolve(g, c.uid).ok).toBe(true);
    expect(c.species).toBe('blattrix');
    expect(c.history.some(h => h.type === 'evolved')).toBe(true);
    c.level = 30; c.genes.defense = [10, 10];
    expect(checkEvolution(g, c)!.ok).toBe(false); // needs research evo_adv
    g.state.research.push('evo_adv');
    expect(checkEvolution(g, c)!.ok).toBe(true);
    c.genes.defense = [1, 1];
    expect(checkEvolution(g, c)!.ok).toBe(false); // genetic condition
  });
});

describe('catching', () => {
  it('weakened creatures and better capsules raise the chance; never certain', () => {
    const g = newGame();
    const w = makeCreature(g, 'sprossel', 4);
    const full = catchChance(g, w, 'basic');
    w.hp = 1;
    const weak = catchChance(g, w, 'basic');
    expect(weak).toBeGreaterThan(full);
    expect(catchChance(g, w, 'pro')).toBeGreaterThanOrEqual(weak);
    expect(catchChance(g, w, 'quantum')).toBeLessThanOrEqual(0.95);
    const leg = makeCreature(g, 'taukrone', 15);
    expect(catchChance(g, leg, 'basic')).toBeLessThan(0.1);
  });
  it('uses capsules and can fail', () => {
    const g = newGame(3);
    let fails = 0;
    for (let i = 0; i < 40; i++) {
      g.state.capsules.basic = 1;
      const w = makeCreature(g, 'hainwacht', 20);
      const r = attemptCatch(g, w, 'basic')!;
      if (!r.success) fails++;
      expect(g.state.capsules.basic).toBe(0);
    }
    expect(fails).toBeGreaterThan(10);
  });
});

describe('breeding', () => {
  it('validates compatibility, costs resources, hatches after time', () => {
    const g = newGame(7);
    const a = g.state.creatures[0]; a.level = 6;
    const b = makeCreature(g, 'blattrix', 8); addCreature(g, b);
    const fire = makeCreature(g, 'funkling', 8); addCreature(g, fire);
    expect(compatibility(a, fire).ok).toBe(false);
    expect(compatibility(a, b).ok).toBe(true);
    expect(startBreeding(g, a.uid, b.uid).ok).toBe(false); // needs research
    g.state.research.push('breed_lab');
    g.state.resources.samples = 10; g.state.resources.credits = 1000;
    expect(startBreeding(g, a.uid, b.uid).ok).toBe(true);
    expect(g.state.incubators.length).toBe(1);
    expect(hatchReady(g, Date.now()).length).toBe(0);
    const hatched = hatchReady(g, Date.now() + 10 * 60 * 1000);
    expect(hatched.length).toBe(1);
    expect(hatched[0].species).toBe('sprossel');
    expect(hatched[0].generation).toBe(2);
    expect(hatched[0].origin).toBe('bred');
    expect(g.state.stats.bred).toBe(1);
  });
});

describe('battle', () => {
  it('type chart and a full battle', () => {
    expect(typeMult('aqua', 'flame')).toBe(2);
    expect(typeMult('flame', 'aqua')).toBe(0.5);
    const g = newGame(11);
    const c = g.state.creatures[0]; c.level = 20; c.hp = statsOf(c).hp;
    const wild = makeCreature(g, 'tropfi', 3);
    const b = new Battle(g, wild);
    for (let i = 0; i < 30 && !b.over; i++) b.turn('rankenhieb');
    expect(b.over).toBe('won');
    expect(g.state.stats.battlesWon).toBe(1);
  });
});

describe('encounters', () => {
  it('rarity distribution favours commons', () => {
    const rng = seeded(1);
    const counts: Record<string, number> = {};
    for (let i = 0; i < 4000; i++) { const s = pickWildSpecies('valley', 'grass', 'day', rng)!; counts[s.rarity] = (counts[s.rarity] ?? 0) + 1; }
    expect(counts.common).toBeGreaterThan(counts.uncommon ?? 0);
    expect(counts.rare ?? 0).toBeLessThan(counts.common);
    expect(pickWildSpecies('valley', 'grass', 'day', rng)!.time).not.toBe('night');
  });
});

describe('research, collection, mutation, missions', () => {
  it('research unlocks biomes', () => {
    const g = newGame();
    g.state.resources.rp = 1000; g.state.researcher.level = 30;
    expect(doResearch(g, 'biome_frost').ok).toBe(false); // needs ember first
    expect(doResearch(g, 'biome_ember').ok).toBe(true);
    expect(g.state.unlockedBiomes).toContain('ember');
  });
  it('team limits and release', () => {
    const g = newGame();
    for (let i = 0; i < 4; i++) addCreature(g, makeCreature(g, 'tropfi', 3));
    expect(g.state.team.length).toBe(3);
    expect(toggleTeam(g, g.state.creatures[4].uid).ok).toBe(false);
    expect(release(g, g.state.creatures[4].uid).ok).toBe(true);
    expect(g.state.creatures.length).toBe(4);
  });
  it('mutagen activates carriers', () => {
    const g = newGame(2);
    const c = g.state.creatures[0];
    c.genes.mutation = ['radiant', null]; c.mutation = null;
    g.state.research.push('mut_scan', 'mut_boost');
    g.state.resources.samples = 999; g.state.resources.materials = 99;
    for (let i = 0; i < 20 && !c.mutation; i++) mutagen(g, c.uid);
    expect(c.mutation).toBe('radiant');
  });
  it('main mission chain', () => {
    const g = newGame();
    expect(goalValue(g.state, { kind: 'caught', count: 1 })).toBe(0);
    const w = makeCreature(g, 'tropfi', 3);
    g.completeCatch(w, 'valley');
    expect(claimMain(g).ok).toBe(true);
    expect(g.state.mainMission).toBe(1);
  });
});

describe('save system', () => {
  it('round trip, export/import, corruption fallback', () => {
    const g = newGame();
    const kv = mem();
    expect(saveGame(kv, g.state)).toBe(true);
    const l = loadGame(kv);
    expect(l.source).toBe('main');
    expect(l.state.creatures[0].genes).toEqual(g.state.creatures[0].genes);
    expect(importSave(exportSave(g.state)).creatures.length).toBe(1);
    saveGame(kv, g.state);
    kv.setItem(SAVE_KEY, kv.getItem(SAVE_KEY)!.replace('"level":5', '"level":50'));
    expect(loadGame(kv).source).toBe('backup');
    expect(() => importSave('nope')).toThrow();
  });
});
