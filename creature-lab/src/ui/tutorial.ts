import type { Game } from '../game/Game';
import { lab } from '../laboratory/lab';
import { researchState } from '../research/research';
import { RESEARCH } from '../config/research';
import { checkEvolution } from '../evolution/evolution';
import { bridge } from './bridge';
import { icon } from './icons';

type Target = { el?: Element | null; world?: { x: number; y: number; w: number; h: number } | null } | null;
interface Ctx { g: Game; sheet: () => string | null; encounterOpen: () => boolean }
interface Step { id: string; text: (c: Ctx) => string; target?: (c: Ctx) => Target; done: (c: Ctx) => boolean; button?: string }
interface Tip { id: string; when: (g: Game) => boolean; text: string; target?: () => Target }

const $ = (s: string) => document.querySelector(s);

const STEPS: Step[] = [
  { id: 'welcome', button: 'Los geht\'s!', done: () => false,
    text: () => 'Willkommen im Feld! Ich bin <b>Professorin Ivy</b>. Unsere Mission: alle Kreaturen dieser Welt entdecken, erforschen und weiterentwickeln.' },
  { id: 'move', done: c => c.g.state.stats.steps >= 6 || c.g.state.stats.encounters > 0,
    text: () => 'Bewege dich mit dem <b>Joystick</b> unten links. Am Computer: <b>WASD</b>, Pfeiltasten oder Klicken.', target: () => ({ el: $('#joystick') }) },
  { id: 'find', done: c => c.g.state.stats.encounters > 0 || bridge.context?.kind === 'creature',
    text: () => 'Siehst du die Kreaturen im hohen Gras? <b>Lauf zu einer hin.</b>', target: () => ({ world: bridge.nearestCreatureRect() }) },
  { id: 'meet', done: c => c.g.state.stats.encounters > 0,
    text: () => 'Tippe auf <b>„Begegnen“</b> (oder drücke E).', target: () => ({ el: $('#action') }) },
  { id: 'catch', done: c => c.g.state.stats.caught > 0,
    text: c => c.encounterOpen() ? 'Wirf eine <b>Kapsel</b>! Geschwächte Kreaturen fängt man leichter.' : 'Versuch es noch einmal: Begegne einer Kreatur und fange sie mit einer Kapsel.',
    target: c => ({ el: c.encounterOpen() ? $('[data-enc="catchmenu"]') ?? $('[data-enc="throw"]') : $('#action') }) },
  { id: 'creatures', done: c => c.sheet() === 'creatures' || c.g.state.tutorial.step >= 6,
    text: () => 'Großartig, dein erster Fang! Öffne deine <b>Kreaturen</b>.', target: () => ({ el: $('#nav-creatures') }) },
  { id: 'dex', done: c => c.sheet() === 'dex' || c.g.state.tutorial.step >= 7,
    text: () => 'Im <b>Dex</b> siehst du alle 50 Arten. Unentdeckte erscheinen als Schatten.', target: () => ({ el: $('#nav-dex') }) },
  { id: 'lab', done: c => c.sheet() === 'lab' || c.g.state.tutorial.step >= 8,
    text: () => 'Im <b>Labor</b> forschst du, züchtest neue Kreaturen und löst Evolutionen aus.', target: () => ({ el: $('#nav-lab') }) },
  { id: 'closelab', done: c => c.sheet() === null && c.g.state.tutorial.step >= 8,
    text: () => 'Schließe das Menü mit dem <b>✕</b> oben rechts. Dann geht es zurück in die Welt.', target: () => ({ el: $('#sheet [data-act="close"]') }) },
  { id: 'finish', button: 'Auf zur Forschung!', done: () => false,
    text: () => 'Oben siehst du immer deine <b>nächste Mission</b>. Erkunde das Tal, finde versteckte Orte und sprich mit Leuten. Viel Erfolg!', target: () => ({ el: $('#goal') }) },
];

const TIPS: Tip[] = [
  { id: 'claim', when: g => { const m = g.state; return m.mainMission < 30 && document.querySelector('#goal.ready') !== null; }, text: 'Mission erfüllt! Tippe oben auf <b>„Abholen“</b>.', target: () => ({ el: $('#goal') }) },
  { id: 'research', when: g => RESEARCH.some(r => researchState(g, r.id) === 'available' && g.state.resources.rp >= r.rp), text: 'Du hast genug <b>Forschungspunkte</b> für eine Forschung im Labor!', target: () => ({ el: $('#nav-lab') }) },
  { id: 'night', when: g => g.timeOfDay() === 'night', text: 'Es wird <b>Nacht</b>. Jetzt erscheinen andere Kreaturen, manche nur im Dunkeln!' },
  { id: 'evolve', when: g => g.state.creatures.some(c => checkEvolution(g, c)?.ok), text: 'Eine deiner Kreaturen kann sich <b>entwickeln</b>! Labor → Evolution.', target: () => ({ el: $('#nav-lab') }) },
  { id: 'hurt', when: g => g.state.team.every(u => (g.state.creatures.find(c => c.uid === u)?.hp ?? 1) <= 1), text: 'Dein Team ist erschöpft. Sprich mit Professorin Ivy oder heile im Kreaturen-Menü.' },
  { id: 'storage', when: g => g.state.creatures.length >= lab.storage(g.state) - 2, text: 'Dein <b>Lager</b> ist fast voll. Lass Kreaturen frei (gibt Genproben) oder baue das Lager aus.' },
  { id: 'breed', when: g => g.state.research.includes('breed_lab'), text: 'Das <b>Zuchtlabor</b> ist bereit! Kreuze Kreaturen derselben Familie oder desselben Elements.', target: () => ({ el: $('#nav-lab') }) },
];

/** Professor Ivy guides the first session and gives one-time tips afterwards. */
export class Coach {
  private layer: HTMLElement;
  private ring: HTMLElement;
  private hand: HTMLElement;
  private bubble: HTMLElement;
  private key = '';
  private tip: Tip | null = null;
  private tipAt = 0;
  private nextCheck = 0;
  private lastClosed = 0;

  constructor(private c: Ctx) {
    this.layer = document.createElement('div');
    this.layer.id = 'coach';
    this.layer.innerHTML = '<div class="c-ring"></div><div class="c-hand"></div><div class="c-bubble"></div>';
    document.getElementById('ui')!.appendChild(this.layer);
    this.ring = this.layer.querySelector('.c-ring')!;
    this.hand = this.layer.querySelector('.c-hand')!;
    this.hand.innerHTML = '☝';
    this.bubble = this.layer.querySelector('.c-bubble')!;
    this.bubble.addEventListener('click', e => {
      const a = (e.target as HTMLElement).closest('[data-coach]') as HTMLElement | null;
      if (a) this.action(a.dataset.coach!);
    });
  }

  get active() { return this.c.g.state.started && !this.c.g.state.tutorial.done; }

  private current(): { s: Step; i: number } | null {
    const t = this.c.g.state.tutorial;
    for (let i = 0; i < STEPS.length; i++) {
      const s = STEPS[i];
      if (s.button) { if (t.step <= i) return { s, i }; continue; }
      if (!s.done(this.c)) return { s, i };
    }
    return null;
  }

  action(a: string) {
    const t = this.c.g.state.tutorial;
    if (a === 'skip') { t.done = true; this.hide(); return; }
    if (a === 'next') { const cur = this.current(); if (cur) t.step = cur.i + 1; if (!this.current()) { t.done = true; this.hide(); } return; }
    if (a === 'tipok') { if (this.tip) t.tips.push(this.tip.id); this.tip = null; this.lastClosed = performance.now(); this.hide(); }
  }

  restart() { const t = this.c.g.state.tutorial; t.done = false; t.step = 0; this.key = ''; }
  private hide() { this.layer.classList.remove('show', 'has-target'); document.getElementById('ui')?.classList.remove('coach-on'); this.key = ''; }

  update(now: number) {
    const g = this.c.g;
    if (!g.state.started) { this.hide(); return; }
    if (this.active) {
      const cur = this.current();
      if (!cur) { g.state.tutorial.done = true; this.hide(); return; }
      if (cur.i >= 5 && g.state.tutorial.step < cur.i) g.state.tutorial.step = cur.i;
      if (cur.s.id === 'lab' && this.c.sheet() === 'lab') g.state.tutorial.step = 8;
      const n = STEPS.length - 2;
      this.show(`s:${cur.s.id}`, cur.s.text(this.c), cur.s.target?.(this.c) ?? null,
        cur.s.button ? `<button class="btn primary sm" data-coach="next">${cur.s.button}</button>${cur.i === 0 ? '<button class="btn ghost sm" data-coach="skip">Überspringen</button>' : ''}`
          : `<span class="c-prog">Schritt ${Math.min(cur.i, n)}/${n}</span><button class="linkbtn" data-coach="skip">Tutorial beenden</button>`);
      return;
    }
    if (this.tip && this.c.sheet()) { this.tipAt = now; if (this.layer.classList.contains('show')) this.hide(); return; }
    if (this.tip) {
      if (now - this.tipAt > 12000 || this.c.encounterOpen()) { this.action('tipok'); return; }
      this.show(`t:${this.tip.id}`, this.tip.text, this.tip.target?.() ?? null, '<button class="btn primary sm" data-coach="tipok">Verstanden</button>');
      return;
    }
    if (this.layer.classList.contains('show')) this.hide();
    if (now < this.nextCheck || now - this.lastClosed < 25000 || this.c.encounterOpen() || this.c.sheet()) return;
    this.nextCheck = now + 1500;
    const tip = TIPS.find(t => !g.state.tutorial.tips.includes(t.id) && t.when(g));
    if (tip) { this.tip = tip; this.tipAt = now; }
  }

  private show(key: string, text: string, target: Target, buttons: string) {
    this.layer.classList.add('show');
    document.getElementById('ui')!.classList.add('coach-on');
    const html = `<span class="c-face">${icon('lab', 30)}</span><div class="c-txt"><span class="c-name">Professorin Ivy</span><p>${text}</p><div class="c-btns">${buttons}</div></div>`;
    if (this.bubble.dataset.html !== html) { this.bubble.innerHTML = html; this.bubble.dataset.html = html; }
    if (key !== this.key) { this.key = key; this.bubble.classList.remove('pop'); void this.bubble.offsetWidth; this.bubble.classList.add('pop'); }
    let r: { x: number; y: number; w: number; h: number } | null = null;
    if (target?.el) { const b = target.el.getBoundingClientRect(); if (b.width) r = { x: b.left, y: b.top, w: b.width, h: b.height }; }
    else if (target?.world) r = bridge.worldRectToScreen(target.world);
    if (r) {
      this.layer.classList.add('has-target');
      Object.assign(this.ring.style, { left: `${r.x - 6}px`, top: `${r.y - 6}px`, width: `${r.w + 12}px`, height: `${r.h + 12}px` });
      Object.assign(this.hand.style, { left: `${Math.min(innerWidth - 40, r.x + r.w * 0.6)}px`, top: `${Math.min(innerHeight - 50, r.y + r.h * 0.6)}px` });
      this.layer.classList.toggle('top', r.y + r.h / 2 > innerHeight * 0.5);
    } else { this.layer.classList.remove('has-target'); this.layer.classList.add('top'); }
    this.layer.classList.toggle('in-enc', this.c.encounterOpen());
  }
}
