import type { Element } from '../game/types';

export const ELEMENTS: Element[] = ['flame', 'aqua', 'nature', 'volt', 'frost', 'shadow'];

export const ELEMENT_INFO: Record<Element, { name: string; color: string; icon: string }> = {
  flame: { name: 'Feuer', color: '#ff8a3d', icon: 'flame' },
  aqua: { name: 'Wasser', color: '#4fb3ff', icon: 'aqua' },
  nature: { name: 'Natur', color: '#6fd06a', icon: 'nature' },
  volt: { name: 'Blitz', color: '#ffd84a', icon: 'volt' },
  frost: { name: 'Frost', color: '#a8e6ff', icon: 'frost' },
  shadow: { name: 'Schatten', color: '#b77cff', icon: 'shadow' },
};

/** attacker -> defender multiplier (missing = 1) */
export const TYPE_CHART: Record<Element, Partial<Record<Element, number>>> = {
  flame: { nature: 2, frost: 2, aqua: 0.5, flame: 0.5 },
  aqua: { flame: 2, nature: 0.5, aqua: 0.5 },
  nature: { aqua: 2, volt: 2, flame: 0.5, nature: 0.5 },
  volt: { aqua: 2, shadow: 2, nature: 0.5, volt: 0.5 },
  frost: { nature: 2, shadow: 2, flame: 0.5, frost: 0.5 },
  shadow: { frost: 2, shadow: 2, volt: 0.5 },
};

export const typeMult = (atk: Element, def: Element) => TYPE_CHART[atk][def] ?? 1;
