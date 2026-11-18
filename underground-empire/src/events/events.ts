import { BALANCE } from '../config/balance';
import { BUILDING_MAP } from '../config/buildings';
import { EVENTS, EVENT_MAP } from '../config/events';
import { RESOURCES } from '../config/resources';
import type { Game } from '../game/Game';
import type { ActionResult, ActiveEvent, ItemId } from '../game/types';
import { breakBuilding } from '../buildings/buildings';
import { isActive } from '../production/production';

const TIER: ItemId[] = ['ore', 'metal', 'fuel', 'components', 'electronics', 'machinery', 'modules', 'cores'];

/** Highest-tier items the player has actually produced. */
function producedItems(g: Game): ItemId[] {
  const list = TIER.filter(i => (g.state.stats.produced[i] ?? 0) > 0);
  return list.length ? list : ['ore'];
}

function scaleByFloors(g: Game, v: number) {
  return Math.round(v * Math.pow(4, g.state.floors.length - 1));
}

export function outageFixCost(g: Game) {
  return scaleByFloors(g, 60);
}

export function spawnEvent(g: Game, forceType?: string): ActiveEvent | null {
  const s = g.state;
  const pool = EVENTS.filter(e => e.minFloors <= s.floors.length && !s.events.some(a => a.type === e.id));
  if (!pool.length) return null;
  let def = forceType ? EVENT_MAP[forceType] : undefined;
  if (!def) {
    const total = pool.reduce((a, e) => a + e.weight, 0);
    let r = g.rng() * total;
    for (const e of pool) { r -= e.weight; if (r <= 0) { def = e; break; } }
    def = def ?? pool[0];
  }
  const ev: ActiveEvent = { id: s.eventSeq++, type: def.id, timeLeft: def.duration };
  const items = producedItems(g);
  const top = items.slice(-2);
  switch (def.id) {
    case 'malfunction': {
      const c = s.buildings.filter(b => isActive(b) && BUILDING_MAP[b.type].canBreak && BUILDING_MAP[b.type].recipe);
      if (!c.length) return null;
      const b = c[Math.floor(g.rng() * c.length)];
      breakBuilding(g, b);
      ev.target = b.uid;
      ev.timeLeft = 12;
      break;
    }
    case 'equipment_failure': {
      const c = s.buildings.filter(b => isActive(b) && BUILDING_MAP[b.type].power > 0);
      if (!c.length) return null;
      const b = c[Math.floor(g.rng() * c.length)];
      breakBuilding(g, b);
      ev.target = b.uid;
      ev.timeLeft = 12;
      break;
    }
    case 'delivery': {
      ev.item = top[Math.floor(g.rng() * top.length)];
      ev.amount = Math.max(5, Math.round((scaleByFloors(g, 40) / RESOURCES[ev.item].base) * (0.6 + g.rng() * 0.8)));
      break;
    }
    case 'special_order': {
      ev.item = top[Math.floor(g.rng() * top.length)];
      const unitValue = RESOURCES[ev.item].base;
      ev.amount = Math.max(5, Math.round((scaleByFloors(g, 90) / unitValue) * (0.7 + g.rng() * 0.6)));
      ev.reward = Math.round(ev.amount * unitValue * 2.5);
      ev.delivered = 0;
      break;
    }
    case 'shortage': {
      ev.item = items[Math.floor(g.rng() * items.length)];
      break;
    }
  }
  s.events.push(ev);
  s.stats.eventsSeen++;
  g.refreshMods();
  g.bus.emit('event', ev);
  return ev;
}

export function resolveEvent(g: Game, id: number, action: string): ActionResult {
  const s = g.state;
  const ev = s.events.find(e => e.id === id);
  if (!ev) return { ok: false, msg: 'Das Ereignis ist vorbei.' };
  const remove = () => { s.events = s.events.filter(e => e.id !== id); g.refreshMods(); };
  if (action === 'dismiss') { remove(); return { ok: true }; }
  switch (ev.type) {
    case 'power_outage': {
      const cost = outageFixCost(g);
      if (s.resources.money < cost) return { ok: false, msg: `Die Notreparatur kostet ${cost} $.` };
      s.resources.money -= cost;
      remove();
      return { ok: true, msg: 'Strom wiederhergestellt.' };
    }
    case 'delivery': {
      const item = ev.item!;
      const space = Math.max(0, g.storageCap - s.resources[item]);
      const got = Math.min(space, ev.amount ?? 0);
      s.resources[item] += got;
      remove();
      return { ok: true, msg: got < (ev.amount ?? 0) ? `${Math.floor(got)} ${RESOURCES[item].name} eingelagert, das Lager ist voll.` : `${got} ${RESOURCES[item].name} erhalten.` };
    }
    case 'special_order': {
      const item = ev.item!;
      const need = (ev.amount ?? 0) - (ev.delivered ?? 0);
      const give = Math.min(need, Math.floor(s.resources[item]));
      if (give <= 0) return { ok: false, msg: `Du hast kein ${RESOURCES[item].name} auf Lager.` };
      s.resources[item] -= give;
      ev.delivered = (ev.delivered ?? 0) + give;
      if (ev.delivered >= (ev.amount ?? 0)) {
        const reward = ev.reward ?? 0;
        s.resources.money += reward;
        s.stats.runEarned += reward;
        s.stats.totalEarned += reward;
        s.stats.historyAcc += reward;
        s.stats.ordersDone++;
        remove();
        g.bus.emit('order', reward);
        return { ok: true, msg: `Auftrag erfüllt! +${reward.toLocaleString('de-DE')} $` };
      }
      return { ok: true, msg: `${give} geliefert, noch ${(ev.amount ?? 0) - ev.delivered}.` };
    }
  }
  remove();
  return { ok: true };
}

export function tickEvents(g: Game, dt: number): void {
  const s = g.state;
  let changed = false;
  for (const ev of s.events) {
    ev.timeLeft -= dt;
    if (ev.timeLeft <= 0) {
      changed = true;
      if (ev.type === 'special_order') g.bus.emit('toast', { text: 'Sonderauftrag abgelaufen.', kind: 'warn' });
    }
  }
  if (changed) { s.events = s.events.filter(e => e.timeLeft > 0); g.refreshMods(); }
  s.nextEventIn -= dt;
  if (s.nextEventIn <= 0) {
    const { minInterval, maxInterval } = BALANCE.events;
    s.nextEventIn = minInterval + g.rng() * (maxInterval - minInterval);
    if (s.buildings.length >= 2) spawnEvent(g);
  }
}
