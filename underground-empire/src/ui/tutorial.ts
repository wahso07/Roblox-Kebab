import { BUILDING_MAP } from '../config/buildings';
import { ITEM_IDS } from '../config/resources';
import { checkSlot, occupied } from '../buildings/buildings';
import type { Game } from '../game/Game';
import type { Building } from '../game/types';
import { claimMain } from '../missions/missions';
import { canPrestige } from '../progression/progression';
import { L, floorBottom, floorTop, rockX, slotX } from '../world/layout';
import { BUILD_H, buildW } from '../world/textures';
import { bridge } from './bridge';
import { icon } from './icons';
import type { UIState } from './panels';

interface WorldRect { x: number; y: number; w: number; h: number }
type Target = { el?: Element | null; world?: WorldRect | null } | null;

interface Ctx { g: Game; ui: UIState; close(): void }

interface Step {
  id: string;
  text: (c: Ctx) => string;
  target?: (c: Ctx) => Target;
  /** returns true once the step is satisfied (re-evaluated every frame, so steps can "go back") */
  done: (c: Ctx) => boolean;
  /** manual step: shows a button instead of waiting for an action */
  button?: string;
  /** world steps: make sure no sheet hides the world */
  world?: boolean;
}

interface Tip {
  id: string;
  when: (g: Game) => boolean;
  text: string;
  target?: (c: Ctx) => Target;
}

// ------------------------------------------------------------------ helpers
const count = (g: Game, t: string) => g.state.buildings.filter(b => b.type === t).length;
const first = (g: Game, t: string): Building | undefined => g.state.buildings.find(b => b.type === t);
const staffed = (g: Game, t: string) => g.state.buildings.some(b => b.type === t && (g.staffMap.get(b.uid)?.length ?? 0) > 0);
const $ = (sel: string) => document.querySelector(sel);

function buildingRect(b: Building | undefined): WorldRect | null {
  if (!b) return null;
  const w = buildW(BUILDING_MAP[b.type].size);
  return { x: slotX(b.slot) + 2, y: floorBottom(b.floor) - BUILD_H, w, h: BUILD_H };
}
function slotRect(floor: number, slot: number, size = 1): WorldRect {
  return { x: slotX(slot) + 2, y: floorBottom(floor) - BUILD_H, w: size * L.SLOT_W - 4, h: BUILD_H };
}
function firstValidSlot(g: Game, type: string): WorldRect | null {
  for (let d = 1; d <= g.state.floors.length; d++) {
    for (let i = 0; i < g.state.floors[d - 1].slots; i++) if (checkSlot(g, type, d, i).ok) return slotRect(d, i, BUILDING_MAP[type].size);
  }
  return null;
}
function firstEmptySlot(g: Game): WorldRect | null {
  const f = g.state.floors[0];
  for (let i = 0; i < f.slots; i++) if (!occupied(g, 1, i)) return slotRect(1, i);
  return null;
}
const rockRect = (g: Game): WorldRect => ({ x: rockX(g.state.floors[0].slots), y: floorTop(1) + 4, w: L.ROCKFACE_W, h: L.FLOOR_H - L.SLAB_H - 4 });
const elevatorRect = (g: Game): WorldRect => ({ x: L.SHAFT_X, y: floorTop(1), w: L.SHAFT_W, h: floorBottom(Math.min(2, g.state.floors.length)) - floorTop(1) });

// ------------------------------------------------------------------ guided first session
const STEPS: Step[] = [
  { id: 'welcome', button: 'Los geht\'s!', done: () => false,
    text: () => 'Hallo Chef! Ich bin <b>Rita</b>, deine Vorarbeiterin. In ein paar Schritten zeige ich dir, wie dein Untergrund-Imperium funktioniert.' },
  { id: 'dig', world: true, done: c => c.g.state.stats.manualOre >= 5 || count(c.g, 'generator') > 0,
    text: c => `Zuerst brauchen wir Rohstoffe. <b>Tippe auf die Felswand</b>, um Erz abzubauen. <span class="cnt">${Math.min(5, c.g.state.stats.manualOre)}/5</span>`,
    target: c => ({ world: rockRect(c.g) }) },
  { id: 'open-build', done: c => c.ui.sheet === 'build' || bridge.placement?.type === 'generator' || count(c.g, 'generator') > 0,
    text: () => 'Klasse! Maschinen brauchen <b>Strom</b>. Öffne „<b>Bauen</b>“.', target: () => ({ el: $('#nav-build') }) },
  { id: 'pick-gen', done: c => bridge.placement?.type === 'generator' || count(c.g, 'generator') > 0,
    text: () => 'Wähle den <b>Generator</b>.', target: () => ({ el: $('.btile[data-arg="generator"]') }) },
  { id: 'place-gen', world: true, done: c => bridge.placement?.floor !== undefined || count(c.g, 'generator') > 0,
    text: () => 'Tippe auf ein <b class="good">grün markiertes Feld</b>.', target: c => ({ world: firstValidSlot(c.g, 'generator') }) },
  { id: 'confirm-gen', done: c => count(c.g, 'generator') > 0,
    text: () => 'Perfekt! Tippe auf „<b>Bauen</b>“.', target: () => ({ el: $('#placebar [data-act="confirmplace"]') }) },
  { id: 'slot-mine', world: true,
    done: c => (c.ui.sheet === 'build' && !!c.ui.placeTarget) || bridge.placement?.type === 'mine' || count(c.g, 'mine') > 0,
    text: () => 'Jetzt fehlt eine <b>Mine</b>. Tippe auf das <b>freie Feld (+)</b> neben dem Generator.', target: c => ({ world: firstEmptySlot(c.g) }) },
  { id: 'pick-mine', done: c => bridge.placement?.type === 'mine' || count(c.g, 'mine') > 0,
    text: () => 'Wähle die <b>Mine</b>.', target: () => ({ el: $('.btile[data-arg="mine"]') }) },
  { id: 'confirm-mine', done: c => count(c.g, 'mine') > 0,
    text: () => 'Bestätige mit „<b>Bauen</b>“.',
    target: c => (bridge.placement?.floor !== undefined ? { el: $('#placebar [data-act="confirmplace"]') } : { world: firstValidSlot(c.g, 'mine') }) },
  { id: 'wait-mine', world: true, done: c => (first(c.g, 'mine')?.buildLeft ?? 1) <= 0,
    text: () => 'Die Mine wird gebaut … Gleich bohrt sie ganz von allein Erz.', target: c => ({ world: buildingRect(first(c.g, 'mine')) }) },
  { id: 'tap-mine', world: true,
    done: c => staffed(c.g, 'mine') || (c.ui.sheet === 'building' && c.g.state.buildings.find(b => b.uid === c.ui.arg)?.type === 'mine'),
    text: () => 'Ohne Personal schafft die Mine nur 35 %. <b>Tippe auf die Mine</b>.', target: c => ({ world: buildingRect(first(c.g, 'mine')) }) },
  { id: 'hire', done: c => staffed(c.g, 'mine'),
    text: () => 'Tippe auf „<b>Personal einstellen</b>“. Die passende Person fängt sofort an.', target: () => ({ el: $('[data-act="hirefor"]') }) },
  { id: 'market', done: c => c.ui.sheet === 'market' || ITEM_IDS.some(i => c.g.state.autoSell[i].on),
    text: () => 'Läuft! Jetzt machen wir Geld. Öffne den „<b>Markt</b>“.', target: () => ({ el: $('#nav-market') }) },
  { id: 'auto', done: c => ITEM_IDS.some(i => c.g.state.autoSell[i].on),
    text: () => 'Schalte bei Erz „<b>Auto</b>“ ein. Dann wird alles über dem Vorrat automatisch verkauft.', target: () => ({ el: $('[data-act="autosell"][data-arg="ore"]') }) },
  { id: 'finish', button: 'Alles klar!', done: () => false,
    text: () => 'Super gemacht! Oben steht ab jetzt immer dein <b>nächstes Ziel</b>. Wenn du nicht weiterweißt: <b>Menü → Anleitung</b>. Viel Erfolg!',
    target: () => ({ el: $('#goal') }) },
];

// ------------------------------------------------------------------ one-time tips later in the game
const TIPS: Tip[] = [
  { id: 'claim', when: g => g.state.mainClaimable, text: 'Ziel erreicht! Tippe oben auf „<b>Abholen</b>“ für deine Belohnung.', target: () => ({ el: $('#goal') }) },
  { id: 'power', when: g => g.power.ratio < 0.98 && g.power.demand > 0, text: '<b>Zu wenig Strom!</b> Alle Maschinen werden langsamer. Baue einen Generator oder verbessere einen.', target: () => ({ el: $('#hud-power') }) },
  { id: 'smelter', when: g => count(g, 'ore_processing') > 0 && g.state.autoSell.ore.on, text: 'Deine Erzschmelze braucht Erz! Schalte im Markt „Auto“ bei <b>Erz aus</b> und verkaufe lieber <b>Metall</b>, das bringt viel mehr.', target: () => ({ el: $('#nav-market') }) },
  { id: 'storage', when: g => ITEM_IDS.some(i => g.state.resources[i] >= g.storageCap - 0.5), text: 'Ein <b>Lager ist voll</b>, dort stoppt die Produktion. Verkaufe (Auto im Markt) oder baue eine Lagerhalle.', target: () => ({ el: $('#hud-stock') }) },
  { id: 'idle', when: g => g.state.employees.some(e => e.assigned == null), text: 'Jemand hat <b>keinen Arbeitsplatz</b>. Unter „Team“ kannst du die Person zuweisen.', target: () => ({ el: $('#nav-staff') }) },
  { id: 'floor2', when: g => g.state.floors.length >= 2, text: 'Neue Etage! Alles von hier unten fährt mit dem <b>Aufzug</b> nach oben. Tippe auf den Schacht, um ihn zu verbessern.', target: c => ({ world: elevatorRect(c.g) }) },
  { id: 'elevator', when: g => g.logistics.ratio < 0.95, text: 'Der <b>Aufzug ist überlastet</b>: Tiefe Etagen arbeiten langsamer. Verbessere ihn!', target: c => ({ world: elevatorRect(c.g) }) },
  { id: 'broken', when: g => g.state.buildings.some(b => b.broken), text: 'Eine Maschine ist <b>kaputt</b>. Die Crew repariert sie kostenlos in 90 s, oder du zahlst für sofort.', target: c => ({ world: buildingRect(c.g.state.buildings.find(b => b.broken)) }) },
  { id: 'event', when: g => g.state.events.length > 0, text: 'Ein <b>Ereignis</b>! Unter „Aufträge“ kannst du reagieren, oft gibt es Bonusgeld.', target: () => ({ el: $('#nav-missions') }) },
  { id: 'research', when: g => g.state.resources.rp >= 10, text: 'Du hast <b>Forschungspunkte</b>! Unter „Forschung“ schaltest du Verbesserungen frei.', target: () => ({ el: $('#nav-research') }) },
  { id: 'unpaid', when: g => g.state.unpaid, text: '<b>Kein Geld für Gehälter!</b> Die Produktion halbiert sich. Verkaufe Waren im Markt.', target: () => ({ el: $('#nav-market') }) },
  { id: 'prestige', when: g => canPrestige(g).ok, text: '<b>Neuaufbau</b> ist verfügbar! Unter Menü → Neuaufbau bekommst du dauerhafte Boni.', target: () => ({ el: $('#hud-menu') }) },
];

/** Renders the coach (Rita), a highlight ring and a pointing hand over DOM or world targets. */
export class Coach {
  private layer: HTMLElement;
  private ring: HTMLElement;
  private hand: HTMLElement;
  private bubble: HTMLElement;
  private shownKey = '';
  private tip: Tip | null = null;
  private tipShownAt = 0;
  private nextTipCheck = 0;
  private lastTipClosed = 0;
  private scrolledFor = '';

  constructor(private ctx: Ctx, onAction: (act: string) => void) {
    this.layer = document.createElement('div');
    this.layer.id = 'coach';
    this.layer.innerHTML = '<div class="c-ring"></div><div class="c-hand"></div><div class="c-bubble"></div>';
    document.getElementById('ui')!.appendChild(this.layer);
    this.ring = this.layer.querySelector('.c-ring')!;
    this.hand = this.layer.querySelector('.c-hand')!;
    this.hand.innerHTML = icon('hand', 30);
    this.bubble = this.layer.querySelector('.c-bubble')!;
    this.bubble.addEventListener('click', e => {
      const a = (e.target as HTMLElement).closest('[data-coach]') as HTMLElement | null;
      if (a) onAction(a.dataset.coach!);
    });
  }

  get active(): boolean {
    return !this.ctx.g.state.tutorial.done;
  }

  private current(): { step: Step; index: number } | null {
    const t = this.ctx.g.state.tutorial;
    if (t.done) return null;
    for (let i = 0; i < STEPS.length; i++) {
      const s = STEPS[i];
      if (s.button) { if (t.step <= i) return { step: s, index: i }; continue; }
      if (!s.done(this.ctx)) return { step: s, index: i };
    }
    return null;
  }

  /** Button inside the bubble. */
  action(act: string) {
    const t = this.ctx.g.state.tutorial;
    if (act === 'skip') { t.done = true; this.hide(); return; }
    if (act === 'next') {
      const cur = this.current();
      if (cur) t.step = cur.index + 1;
      if (!this.current()) { t.done = true; this.hide(); this.ctx.close(); bridge.focusFloor(1); }
      return;
    }
    if (act === 'tipok') this.closeTip();
  }

  restart() {
    const t = this.ctx.g.state.tutorial;
    t.done = false;
    t.step = 0;
    this.shownKey = '';
  }

  private closeTip() {
    if (this.tip) this.ctx.g.state.tutorial.tips.push(this.tip.id);
    this.tip = null;
    this.lastTipClosed = performance.now();
    this.hide();
  }

  private hide() {
    this.layer.classList.remove('show', 'has-target');
    this.shownKey = '';
  }

  update(now: number) {
    const g = this.ctx.g;
    if (this.active) {
      // During the guided intro, rewards are collected automatically.
      if (g.state.mainClaimable) claimMain(g);
      const cur = this.current();
      if (!cur) { g.state.tutorial.done = true; this.hide(); return; }
      if (cur.step.world && this.ctx.ui.sheet && this.ctx.ui.sheet !== 'build') this.ctx.close();
      if (cur.step.world && this.ctx.ui.sheet === 'build' && cur.step.id !== 'slot-mine') this.ctx.close();
      const n = STEPS.filter(s => s.id !== 'welcome' && s.id !== 'finish').length;
      const pos = Math.max(0, Math.min(n, cur.index));
      this.show(`s:${cur.step.id}`, cur.step.text(this.ctx), cur.step.target?.(this.ctx) ?? null,
        cur.step.button
          ? `<button class="btn primary sm" data-coach="next">${cur.step.button}</button>${cur.index === 0 ? '<button class="btn ghost sm" data-coach="skip">Überspringen</button>' : ''}`
          : `<span class="c-prog">Schritt ${pos}/${n}</span><button class="linkbtn" data-coach="skip">Tutorial beenden</button>`);
      return;
    }
    // tips
    if (this.tip) {
      if (now - this.tipShownAt > 14000) { this.closeTip(); return; }
      this.show(`t:${this.tip.id}`, this.tip.text, this.tip.target?.(this.ctx) ?? null, '<button class="btn primary sm" data-coach="tipok">Verstanden</button>');
      return;
    }
    if (this.layer.classList.contains('show')) this.hide();
    if (now < this.nextTipCheck || now - this.lastTipClosed < 20000) return;
    this.nextTipCheck = now + 1000;
    const seen = g.state.tutorial.tips;
    const tip = TIPS.find(t => !seen.includes(t.id) && t.when(g));
    if (tip) { this.tip = tip; this.tipShownAt = now; }
  }

  private show(key: string, text: string, target: Target, buttons: string) {
    this.layer.classList.add('show');
    const html = `<span class="c-face">${icon('rita', 34)}</span><div class="c-txt"><span class="c-name">Rita · Vorarbeiterin</span><p>${text}</p><div class="c-btns">${buttons}</div></div>`;
    if (this.bubble.dataset.html !== html) { this.bubble.innerHTML = html; this.bubble.dataset.html = html; }
    if (key !== this.shownKey) {
      this.shownKey = key;
      this.bubble.classList.remove('pop');
      void this.bubble.offsetWidth;
      this.bubble.classList.add('pop');
    }
    // target rectangle in CSS px
    let r: { x: number; y: number; w: number; h: number } | null = null;
    if (target?.el && this.scrolledFor !== key) {
      this.scrolledFor = key;
      const body = target.el.closest('.sheet-body');
      if (body) {
        const er = target.el.getBoundingClientRect(), br = body.getBoundingClientRect();
        if (er.top < br.top || er.bottom > br.bottom) target.el.scrollIntoView({ block: 'center', behavior: 'smooth' });
      }
    }
    if (target?.el) {
      const b = target.el.getBoundingClientRect();
      if (b.width > 0 && b.height > 0) r = { x: b.left, y: b.top, w: b.width, h: b.height };
    } else if (target?.world) r = bridge.worldRectToScreen(target.world);
    const H = window.innerHeight;
    if (r) {
      const pad = 6;
      this.layer.classList.add('has-target');
      Object.assign(this.ring.style, { left: `${r.x - pad}px`, top: `${r.y - pad}px`, width: `${r.w + pad * 2}px`, height: `${r.h + pad * 2}px` });
      const hx = Math.min(window.innerWidth - 36, r.x + r.w * 0.6);
      const hy = Math.min(H - 40, r.y + r.h * 0.55);
      Object.assign(this.hand.style, { left: `${hx}px`, top: `${hy}px` });
      const cy = r.y + r.h / 2;
      this.layer.classList.toggle('top', cy > H * 0.5);
    } else {
      this.layer.classList.remove('has-target');
      this.layer.classList.add('top');
    }
  }
}
