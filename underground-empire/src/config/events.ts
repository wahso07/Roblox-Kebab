export interface EventDef {
  id: string;
  name: string;
  desc: string;
  duration: number;
  weight: number;
  minFloors: number;
  positive: boolean;
}

/** Random events. Logic lives in src/events/events.ts. */
export const EVENTS: EventDef[] = [
  { id: 'power_outage', name: 'Power Outage', desc: 'A grid fault halves electricity output. Pay for an emergency fix or wait it out.',
    duration: 45, weight: 3, minFloors: 1, positive: false },
  { id: 'malfunction', name: 'Machine Malfunction', desc: 'A production machine broke down and must be repaired.',
    duration: 0, weight: 3, minFloors: 1, positive: false },
  { id: 'equipment_failure', name: 'Equipment Failure', desc: 'A power producer failed. Repair it to restore electricity.',
    duration: 0, weight: 2, minFloors: 1, positive: false },
  { id: 'delivery', name: 'Unexpected Delivery', desc: 'A supplier dropped off surplus material. Accept it before the truck leaves.',
    duration: 60, weight: 3, minFloors: 1, positive: true },
  { id: 'special_order', name: 'Special Production Order', desc: 'A client wants a batch delivered fast and pays a premium.',
    duration: 180, weight: 4, minFloors: 1, positive: true },
  { id: 'shortage', name: 'Resource Shortage', desc: 'Market shortage: this resource sells for much more, buying it is expensive.',
    duration: 90, weight: 2, minFloors: 1, positive: true },
  { id: 'bonus', name: 'Production Bonus', desc: 'The crew is in the zone: +50% production speed.',
    duration: 45, weight: 2, minFloors: 1, positive: true },
];

export const EVENT_MAP: Record<string, EventDef> = Object.fromEntries(EVENTS.map(e => [e.id, e]));
