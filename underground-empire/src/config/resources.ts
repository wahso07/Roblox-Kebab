import type { ItemId, ResourceDef, ResourceId } from '../game/types';

/** Every tradable / storable resource. Prices are base values before market trend & pressure. */
export const RESOURCES: Record<ResourceId, ResourceDef & { name: string }> = {
  money: { id: 'money', name: 'Geld', base: 0, depth: 1, buyable: false },
  rp: { id: 'rp', name: 'Forschungspunkte', base: 0, depth: 1, buyable: false },
  ore: { id: 'ore', name: 'Erz', base: 1.5, depth: 500, buyable: true },
  metal: { id: 'metal', name: 'Metall', base: 8, depth: 260, buyable: true },
  fuel: { id: 'fuel', name: 'Treibstoff', base: 5, depth: 260, buyable: true },
  components: { id: 'components', name: 'Bauteile', base: 26, depth: 150, buyable: true },
  electronics: { id: 'electronics', name: 'Elektronik', base: 34, depth: 100, buyable: true },
  machinery: { id: 'machinery', name: 'Maschinen', base: 140, depth: 50, buyable: false },
  modules: { id: 'modules', name: 'Tech-Module', base: 420, depth: 18, buyable: false },
  cores: { id: 'cores', name: 'Quantenkerne', base: 2400, depth: 6, buyable: false },
  data: { id: 'data', name: 'Daten', base: 4, depth: 300, buyable: true },
};

export const ITEM_IDS: ItemId[] = ['ore', 'metal', 'fuel', 'components', 'electronics', 'machinery', 'modules', 'cores', 'data'];
export const RESOURCE_IDS: ResourceId[] = ['money', 'rp', ...ITEM_IDS];
