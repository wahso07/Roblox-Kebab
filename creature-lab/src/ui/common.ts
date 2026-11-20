import { ELEMENT_INFO } from '../config/elements';
import { MUTATIONS } from '../config/mutations';
import { RARITY_INFO } from '../config/rarity';
import { SPECIES_MAP } from '../config/species';
import { creatureURL } from '../creatures/art';
import type { Creature, Element, MutationId, Rarity, Stats } from '../game/types';
import { fmt } from '../utils/format';
import { icon } from './icons';

export function btn(label: string, act: string, arg: string | number = '', o: { disabled?: boolean; cls?: string } = {}): string {
  return `<button class="btn ${o.cls ?? ''}" data-act="${act}" data-arg="${arg}"${o.disabled ? ' disabled' : ''}>${label}</button>`;
}
export function bar(v: number, cls = ''): string {
  return `<div class="bar ${cls}"><i style="width:${Math.max(0, Math.min(100, v * 100)).toFixed(1)}%"></i></div>`;
}
export function tabs<T extends string>(items: [T, string][], cur: T, act: string): string {
  return `<div class="tabs">${items.map(([id, l]) => `<button class="tab${id === cur ? ' on' : ''}" data-act="${act}" data-arg="${id}">${l}</button>`).join('')}</div>`;
}
export function tile(label: string, value: string, cls = ''): string {
  return `<div class="stat ${cls}"><span>${label}</span><b>${value}</b></div>`;
}
export function el(e: Element, small = false): string {
  const i = ELEMENT_INFO[e];
  return `<span class="elem" style="--c:${i.color}">${icon(i.icon, small ? 10 : 12)}${small ? '' : i.name}</span>`;
}
export function rar(r: Rarity): string {
  const i = RARITY_INFO[r];
  return `<span class="rar" style="--c:${i.color}">${i.name}</span>`;
}
export function mut(m: MutationId | null): string {
  return m ? `<span class="mutb" style="--c:${MUTATIONS[m].color}">✦ ${MUTATIONS[m].name}</span>` : '';
}
export function img(species: string, mutation: MutationId | null = null, scale = 3, opts: { sil?: boolean; cls?: string; anim?: boolean } = {}): string {
  const s = SPECIES_MAP[species];
  const a = creatureURL(s.art, s.id, s.stage, mutation, scale, 0, opts.sil);
  if (opts.anim && !opts.sil) {
    const b = creatureURL(s.art, s.id, s.stage, mutation, scale, 1, false);
    return `<span class="cimg anim ${opts.cls ?? ''}"><img src="${a}" alt=""><img src="${b}" alt=""></span>`;
  }
  return `<img class="cimg ${opts.cls ?? ''}" src="${a}" alt="">`;
}
export const cimg = (c: Creature, scale = 3, anim = false, cls = '') => img(c.species, c.mutation, scale, { anim, cls });

export function statBars(st: Stats): string {
  const max = { hp: 260, atk: 160, def: 160, spd: 160 };
  const row = (k: keyof Stats, l: string) => `<div class="srow"><span>${l}</span><b>${fmt(st[k])}</b>${bar(st[k] / max[k], `st-${k}`)}</div>`;
  return `<div class="sbars">${row('hp', 'KP')}${row('atk', 'Angriff')}${row('def', 'Abwehr')}${row('spd', 'Tempo')}</div>`;
}

export const resIcon = (r: string, size = 14) => icon(r, size);
