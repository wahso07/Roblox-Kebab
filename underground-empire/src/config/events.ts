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
  { id: 'power_outage', name: 'Stromausfall', desc: 'Ein Netzfehler halbiert den Strom. Bezahle eine Notreparatur oder warte ab.',
    duration: 45, weight: 3, minFloors: 1, positive: false },
  { id: 'malfunction', name: 'Maschinenschaden', desc: 'Eine Maschine ist ausgefallen. Die Crew repariert sie, oder du zahlst für sofort.',
    duration: 0, weight: 3, minFloors: 1, positive: false },
  { id: 'equipment_failure', name: 'Generator defekt', desc: 'Ein Stromerzeuger ist ausgefallen.',
    duration: 0, weight: 2, minFloors: 1, positive: false },
  { id: 'delivery', name: 'Gratis-Lieferung', desc: 'Ein Lieferant hat Material übrig. Nimm es an, bevor der Lkw wegfährt!',
    duration: 60, weight: 3, minFloors: 1, positive: true },
  { id: 'special_order', name: 'Sonderauftrag', desc: 'Ein Kunde zahlt das 2,5-Fache für eine schnelle Lieferung.',
    duration: 180, weight: 4, minFloors: 1, positive: true },
  { id: 'shortage', name: 'Rohstoffknappheit', desc: 'Dieser Rohstoff ist knapp: Er verkauft sich gerade zum 1,8-fachen Preis.',
    duration: 90, weight: 2, minFloors: 1, positive: true },
  { id: 'bonus', name: 'Produktionsrausch', desc: 'Die Crew ist motiviert: +50 % Tempo!',
    duration: 45, weight: 2, minFloors: 1, positive: true },
];

export const EVENT_MAP: Record<string, EventDef> = Object.fromEntries(EVENTS.map(e => [e.id, e]));
