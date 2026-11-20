import { BALANCE } from '../config/balance';
import { ELEMENTS } from '../config/elements';
import { MUTATION_IDS } from '../config/mutations';
import type { Element, Genes, MutationId } from '../game/types';
import type { Rng } from '../utils/rng';

const MAX = BALANCE.genes.max;
const clampGene = (v: number) => Math.max(0, Math.min(MAX, Math.round(v)));
const pickOne = <T,>(pair: [T, T], rng: Rng): T => (rng() < 0.5 ? pair[0] : pair[1]);

/** Random genes for a wild creature. Rarer species tend to have better genes. */
export function randomGenes(rng: Rng, element: Element, quality = 0): Genes {
  const roll = () => clampGene(rng() * (MAX + 1) * (0.75 + 0.25 * rng()) + quality * 3);
  const elAllele = (): Element => (rng() < 0.85 ? element : ELEMENTS[Math.floor(rng() * ELEMENTS.length)]);
  const mutAllele = (): MutationId | null => (rng() < BALANCE.genes.carrierChance ? MUTATION_IDS[Math.floor(rng() * MUTATION_IDS.length)] : null);
  return {
    power: [roll(), roll()], speed: [roll(), roll()], defense: [roll(), roll()],
    element: [elAllele(), elAllele()], mutation: [mutAllele(), mutAllele()],
  };
}

/** Expressed value of a numeric gene (codominant: average of both alleles). */
export const geneValue = (pair: [number, number]) => (pair[0] + pair[1]) / 2;

/** Overall genetic quality 0..1 */
export function geneQuality(g: Genes): number {
  return (geneValue(g.power) + geneValue(g.speed) + geneValue(g.defense)) / (3 * MAX);
}

export function geneGrade(g: Genes): string {
  const q = geneQuality(g);
  return q >= 0.9 ? 'S' : q >= 0.75 ? 'A' : q >= 0.6 ? 'B' : q >= 0.45 ? 'C' : q >= 0.3 ? 'D' : 'E';
}

/** Secondary element: expressed when BOTH element alleles agree on a different element. */
export function secondaryElement(g: Genes, species: Element): Element | null {
  return g.element[0] === g.element[1] && g.element[0] !== species ? g.element[0] : null;
}

/** Recessive mutation: expressed only when both alleles carry the same mutation. */
export function expressedMutation(g: Genes): MutationId | null {
  return g.mutation[0] && g.mutation[0] === g.mutation[1] ? g.mutation[0] : null;
}

export function isCarrier(g: Genes): MutationId | null {
  return g.mutation[0] ?? g.mutation[1] ?? null;
}

export interface InheritOptions {
  selective?: boolean; // research: better allele more often + improvement chance
  spontaneous?: number; // chance of a spontaneous new mutation allele
}

/**
 * Mendelian inheritance: the child receives one allele of every gene from each parent.
 * Selective breeding biases numeric genes toward the better allele and may improve it by +1..2.
 */
export function inherit(a: Genes, b: Genes, rng: Rng, opt: InheritOptions = {}): { genes: Genes; notes: string[] } {
  const notes: string[] = [];
  const num = (pa: [number, number], pb: [number, number]): [number, number] => {
    const pick = (p: [number, number]) => (opt.selective && rng() < 0.65 ? Math.max(p[0], p[1]) : pickOne(p, rng));
    let x = pick(pa), y = pick(pb);
    if (rng() < (opt.selective ? BALANCE.breeding.improveChance * 2 : BALANCE.breeding.improveChance)) {
      if (x <= y) x = clampGene(x + 1 + Math.floor(rng() * 2)); else y = clampGene(y + 1 + Math.floor(rng() * 2));
      notes.push('improved');
    }
    return rng() < 0.5 ? [x, y] : [y, x];
  };
  const genes: Genes = {
    power: num(a.power, b.power), speed: num(a.speed, b.speed), defense: num(a.defense, b.defense),
    element: [pickOne(a.element, rng), pickOne(b.element, rng)],
    mutation: [pickOne(a.mutation, rng), pickOne(b.mutation, rng)],
  };
  if (opt.spontaneous && rng() < opt.spontaneous) {
    const m = MUTATION_IDS[Math.floor(rng() * MUTATION_IDS.length)];
    // a spontaneous mutation hits both alleles (expressed) or adds a hidden carrier allele
    if (rng() < 0.5) genes.mutation = [m, m]; else genes.mutation[Math.floor(rng() * 2)] = m;
    notes.push('spontaneous');
  }
  return { genes, notes };
}
