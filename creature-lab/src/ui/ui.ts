import { BALANCE } from '../config/balance';
import { MUTATIONS } from '../config/mutations';
import { SPECIES_MAP } from '../config/species';
import { audio } from '../audio/audio';
import { startBreeding, compatibility } from '../breeding/breeding';
import { healAll, makeLeader, release, toggleTeam } from '../collection/collection';
import { displayName } from '../creatures/creatures';
import { evolve } from '../evolution/evolution';
import type { Game } from '../game/Game';
import type { ActionResult, BiomeId, CapsuleId, Creature } from '../game/types';
import { buyCapsules } from '../inventory/inventory';
import { buyUpgrade, train } from '../laboratory/lab';
import { claimChallenge, claimDaily, claimMain, claimMilestone, currentMain, dailyProgress, goalValue, mainDone } from '../missions/missions';
import { mutagen } from '../mutations/mutations';
import { doResearch } from '../research/research';
import { escapeHtml, fmt } from '../utils/format';
import type { NpcSpot } from '../world/mapgen';
import { bridge } from './bridge';
import { cimg } from './common';
import { EncounterUI } from './encounter';
import { icon } from './icons';
import { morphHTML } from './morph';
import { TITLES, renderPanel, type SheetKind, type UIState } from './panels';
import { starterHtml, talk, titleHtml } from './screens';
import { Coach } from './tutorial';

export interface UIHooks {
  save(): boolean;
  exportCode(): string;
  importCode(code: string): string | null;
  reset(): void;
  hasSave(): boolean;
  startWorld(): void;
}

const NAV: [SheetKind, string, string][] = [
  ['creatures', 'Kreaturen', 'creatures'], ['dex', 'Dex', 'dex'], ['lab', 'Labor', 'lab'],
  ['inventory', 'Inventar', 'inventory'], ['missions', 'Missionen', 'missions'], ['settings', 'Optionen', 'settings'],
];

export class UI {
  private root: HTMLElement;
  private sheet!: HTMLElement;
  private body!: HTMLElement;
  private modal!: HTMLElement;
  private toasts!: HTMLElement;
  private enc: EncounterUI;
  private coach: Coach;
  private lastRender = 0;
  private pendingTrainer: { foe: Creature; queue: Creature[]; name: string; npcId: string } | null = null;
  st: UIState = {
    sheet: null, creature: null, dexSpecies: null, dexBiome: 'all', dexElement: 'all', dexStatus: 'all', dexSort: 'num', dexSearch: '',
    labTab: 'research', breedA: null, breedB: null, pickFor: null, evoSel: null, confirm: null, exportCode: '', importError: '', sort: 'level',
  };

  constructor(private g: Game, private hooks: UIHooks) {
    this.root = document.getElementById('ui')!;
    this.build();
    this.enc = new EncounterUI(g, (t, k) => this.toast(t, k));
    this.coach = new Coach({ g, sheet: () => this.st.sheet, encounterOpen: () => this.enc.open });
    bridge.onEncounter = (w, id) => { this.close(); this.enc.start(w, id); };
    bridge.onNpc = n => this.npc(n);
    bridge.toast = (t, k) => this.toast(t, k ?? 'info');
    document.addEventListener('click', e => this.onClick(e));
    document.addEventListener('input', e => {
      const t = e.target as HTMLInputElement;
      if (t.id === 'dexSearch') { this.st.dexSearch = t.value; this.render(); }
    });
    document.addEventListener('keydown', e => this.onKey(e));
    this.setupJoystick();
    this.wireBus();
  }

  // ------------------------------------------------------------------ DOM
  private build() {
    this.root.innerHTML = `
      <div id="topwrap">
        <header id="hud">
          <button class="rlevel" data-act="open" data-arg="missions" aria-label="Forscherstufe"><svg viewBox="0 0 36 36"><circle cx="18" cy="18" r="15" class="ring-bg"/><circle cx="18" cy="18" r="15" class="ring" id="xpRing"/></svg><b id="rlvl">1</b></button>
          <div class="hud-res" id="hudres"></div>
          <span class="grow"></span>
          <div class="clock" id="clock"></div>
        </header>
        <button id="goal" data-act="open" data-arg="missions"></button>
      </div>
      <div id="joystick" class="joy"><div class="joy-base"><div class="joy-knob"></div></div></div>
      <button id="action" data-act="interact" hidden></button>
      <div id="toasts" aria-live="polite"></div>
      <section id="sheet" hidden><div class="sheet-head"><span class="grip"></span><h2 id="sheetTitle"></h2><button class="iconbtn" data-act="close" aria-label="Schließen">${icon('close', 14)}</button></div><div class="sheet-body" id="sheetBody"></div></section>
      <nav id="nav">${NAV.map(([id, l, ic]) => `<button class="navbtn" id="nav-${id}" data-act="open" data-arg="${id}">${icon(ic, 22)}<span>${l}</span><b class="badge" hidden></b></button>`).join('')}</nav>
      <div id="modal" hidden></div>
      <div id="screen" hidden></div>`;
    this.sheet = document.getElementById('sheet')!;
    this.body = document.getElementById('sheetBody')!;
    this.modal = document.getElementById('modal')!;
    this.toasts = document.getElementById('toasts')!;
  }

  showTitle() {
    const sc = document.getElementById('screen')!;
    sc.innerHTML = titleHtml(this.hooks.hasSave());
    sc.hidden = false;
    this.root.classList.add('on-title');
  }
  private hideTitle() {
    const sc = document.getElementById('screen')!;
    sc.hidden = true; sc.innerHTML = '';
    this.root.classList.remove('on-title');
  }

  // ------------------------------------------------------------------ joystick
  private setupJoystick() {
    const joy = document.getElementById('joystick')!;
    const base = joy.querySelector('.joy-base') as HTMLElement;
    const knob = joy.querySelector('.joy-knob') as HTMLElement;
    let id: number | null = null, cx = 0, cy = 0;
    const R = 46;
    const end = () => { id = null; bridge.move = { x: 0, y: 0 }; knob.style.transform = ''; base.classList.remove('on'); };
    joy.addEventListener('pointerdown', e => {
      id = e.pointerId; joy.setPointerCapture(id);
      const r = base.getBoundingClientRect(); cx = r.left + r.width / 2; cy = r.top + r.height / 2;
      base.classList.add('on'); audio.unlock();
      move(e);
    });
    const move = (e: PointerEvent) => {
      if (e.pointerId !== id) return;
      let dx = e.clientX - cx, dy = e.clientY - cy;
      const l = Math.hypot(dx, dy);
      if (l > R) { dx = (dx / l) * R; dy = (dy / l) * R; }
      knob.style.transform = `translate(${dx}px, ${dy}px)`;
      bridge.move = { x: dx / R, y: dy / R };
    };
    joy.addEventListener('pointermove', move);
    joy.addEventListener('pointerup', end);
    joy.addEventListener('pointercancel', end);
  }

  // ------------------------------------------------------------------ rendering
  tick(now: number) {
    this.coach.update(now);
    // action button follows the nearest interactable every frame
    const a = document.getElementById('action')!;
    const ctx = bridge.paused || this.st.sheet || this.enc.open || !this.g.state.started ? null : bridge.context;
    a.hidden = !ctx;
    if (ctx) {
      const ic = { creature: 'capsule', npc: 'lab', node: 'samples', gate: ctx.locked ? 'lock' : 'map', chest: 'star' }[ctx.kind];
      const html = `${icon(ic, 22)}<span>${escapeHtml(ctx.label)}</span>`;
      if (a.dataset.h !== html) { a.innerHTML = html; a.dataset.h = html; }
      a.classList.toggle('locked', !!ctx.locked);
    }
    if (now - this.lastRender < 220) return;
    this.lastRender = now;
    this.render();
  }

  render() {
    const g = this.g, s = g.state;
    const r = s.researcher;
    document.getElementById('rlvl')!.textContent = String(r.level);
    const ring = document.getElementById('xpRing') as unknown as SVGCircleElement;
    const C = 2 * Math.PI * 15;
    ring.style.strokeDasharray = `${C}`;
    ring.style.strokeDashoffset = `${C * (1 - r.xp / BALANCE.researcherXp(r.level))}`;
    morphHTML(document.getElementById('hudres')!, `<span class="pill-r" title="Credits">${icon('credits', 16)}<b>${fmt(s.resources.credits)}</b></span>
      <span class="pill-r" title="Forschungspunkte">${icon('rp', 16)}<b>${fmt(s.resources.rp)}</b></span>
      <span class="pill-r" title="Genproben">${icon('samples', 16)}<b>${fmt(s.resources.samples)}</b></span>`);
    const night = g.timeOfDay() === 'night';
    const h = Math.floor(s.clock / 60), m = Math.floor(s.clock % 60);
    morphHTML(document.getElementById('clock')!, `<span>${icon(night ? 'moon' : 'sun', 14)}${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}</span><small>${escapeHtml(bridge.areaName)}</small>`);

    const goal = document.getElementById('goal')!;
    const mm = currentMain(s);
    goal.hidden = !mm || this.coach.active || !s.started;
    if (mm) {
      const v = Math.min(goalValue(s, mm.goal), mm.goal.count);
      const done = mainDone(s);
      morphHTML(goal, `<span class="goal-ic">${icon(done ? 'check' : 'missions', 16)}</span><span class="goal-txt"><small>${done ? 'Mission erfüllt! Tippen zum Abholen' : 'Mission'}</small><b>${mm.text}</b></span>
        ${done ? '' : `<span class="goal-prog"><i style="width:${(v / mm.goal.count) * 100}%"></i></span><span class="small">${v}/${mm.goal.count}</span>`}`);
      goal.classList.toggle('ready', done);
      goal.dataset.act = done ? 'claimmain' : 'open';
    }
    // badges
    const badge = (id: string, v: number) => { const el = document.querySelector(`#nav-${id} .badge`) as HTMLElement; el.hidden = !v; el.textContent = String(v); };
    badge('missions', (mainDone(s) ? 1 : 0) + s.daily.list.filter((d, i) => !d.claimed && dailyProgress(s, i).value >= dailyProgress(s, i).target).length);
    const hatchReady = s.incubators.filter(i => i.readyAt <= Date.now()).length;
    badge('lab', hatchReady);
    document.querySelectorAll('.navbtn').forEach(el => el.classList.toggle('on', el.id === `nav-${this.st.sheet}`));
    if (this.st.sheet) {
      document.getElementById('sheetTitle')!.textContent = TITLES[this.st.sheet];
      morphHTML(this.body, renderPanel(g, this.st));
    }
  }

  open(kind: SheetKind) {
    if (this.enc.open) return;
    const fresh = this.st.sheet !== kind;
    this.st.sheet = kind;
    this.st.confirm = null;
    this.sheet.hidden = false;
    this.root.classList.add('sheet-open');
    if (fresh) { this.sheet.classList.remove('enter'); void this.sheet.offsetWidth; this.sheet.classList.add('enter'); }
    bridge.paused = true;
    this.render();
    if (fresh) this.body.scrollTop = 0;
  }
  close() {
    if (!this.st.sheet) return;
    this.st.sheet = null;
    this.st.creature = null;
    this.st.pickFor = null;
    this.st.confirm = null;
    this.sheet.hidden = true;
    this.root.classList.remove('sheet-open');
    if (!this.enc.open && this.modal.hidden) bridge.paused = false;
    this.render();
  }

  toast(text: string, kind: 'good' | 'warn' | 'info' = 'info') {
    const el = document.createElement('div');
    el.className = `toast ${kind}`;
    el.innerHTML = `<span>${escapeHtml(text)}</span>`;
    this.toasts.appendChild(el);
    while (this.toasts.children.length > 3) this.toasts.firstElementChild?.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 300); }, 2600);
  }

  showModal(html: string) { this.modal.innerHTML = `<div class="mbox">${html}</div>`; this.modal.hidden = false; bridge.paused = true; }
  hideModal() { this.modal.hidden = true; this.modal.innerHTML = ''; if (!this.st.sheet && !this.enc.open) bridge.paused = false; }

  private res(r: ActionResult, quiet = false) {
    if (r.ok) { if (r.msg && !quiet) this.toast(r.msg, 'good'); }
    else if (r.msg) { this.toast(r.msg, 'warn'); audio.play('error'); }
    this.render();
    return r.ok;
  }

  private npc(n: NpcSpot) {
    audio.play('click');
    const r = talk(this.g, n);
    this.pendingTrainer = r.trainerBattle ? { ...r.trainerBattle, npcId: n.id } : null;
    this.showModal(r.html);
  }

  // ------------------------------------------------------------------ input
  private onKey(e: KeyboardEvent) {
    if ((e.target as HTMLElement).tagName === 'INPUT' || (e.target as HTMLElement).tagName === 'TEXTAREA') return;
    if (e.key === 'Escape') { if (!this.modal.hidden) this.hideModal(); else this.close(); return; }
    if (!this.g.state.started || this.enc.open) return;
    const map: Record<string, SheetKind> = { '1': 'creatures', '2': 'dex', '3': 'lab', '4': 'inventory', '5': 'missions' };
    if (map[e.key]) { if (this.st.sheet === map[e.key]) this.close(); else this.open(map[e.key]); }
  }

  private onClick(e: MouseEvent) {
    const t = (e.target as HTMLElement).closest('[data-act]') as HTMLElement | null;
    if (!t || (t as HTMLButtonElement).disabled) return;
    audio.unlock();
    const act = t.dataset.act!, arg = t.dataset.arg ?? '';
    if (!['release', 'reset', 'evolve'].includes(act)) this.st.confirm = null;
    this.act(act, arg, t);
  }

  act(act: string, arg: string, _el?: Element) {
    const g = this.g, s = g.state;
    switch (act) {
      case 'open': audio.play('click'); if (this.st.sheet === arg) this.close(); else this.open(arg as SheetKind); return;
      case 'interact': bridge.interact(); return;
      case 'close': this.close(); return;
      case 'modalclose': this.hideModal(); return;
      case 'reload': location.reload(); return;
      case 'continue': audio.play('click'); this.hideTitle(); this.hooks.startWorld(); return;
      case 'newgame': {
        if (this.hooks.hasSave() && this.st.confirm !== 'newgame') { this.st.confirm = 'newgame'; this.toast('Tippe noch einmal: Der alte Spielstand wird überschrieben.', 'warn'); return; }
        this.hooks.reset();
        document.getElementById('screen')!.innerHTML = starterHtml();
        return;
      }
      case 'pickstarter': {
        audio.play('caught');
        g.startNew(arg);
        this.hooks.save();
        this.hideTitle();
        this.hooks.startWorld();
        this.toast(`${SPECIES_MAP[arg].name} ist jetzt dein Partner!`, 'good');
        return;
      }
      // creatures
      case 'creature': this.st.creature = arg ? Number(arg) : null; this.body.scrollTop = 0; this.render(); return;
      case 'csort': this.st.sort = arg as UIState['sort']; this.render(); return;
      case 'team': this.res(toggleTeam(g, Number(arg))); return;
      case 'leader': this.res(makeLeader(g, Number(arg))); return;
      case 'train': if (this.res(train(g, Number(arg)))) audio.play('levelup'); return;
      case 'healall': if (s.resources.credits >= 20) { s.resources.credits -= 20; healAll(g); this.toast('Alle Kreaturen sind geheilt.', 'good'); audio.play('heal'); this.render(); } return;
      case 'release': {
        const key = `release:${arg}`;
        if (this.st.confirm !== key) { this.st.confirm = key; this.render(); return; }
        this.st.confirm = null;
        if (this.res(release(g, Number(arg)))) { this.st.creature = null; this.render(); }
        return;
      }
      case 'goevo': this.st.labTab = 'evolution'; this.st.evoSel = Number(arg); this.st.creature = null; this.open('lab'); return;
      // dex
      case 'dexsp': this.st.dexSpecies = arg || null; this.body.scrollTop = 0; this.render(); return;
      case 'dexbiome': this.st.dexBiome = arg as UIState['dexBiome']; this.render(); return;
      case 'dexelem': this.st.dexElement = arg as UIState['dexElement']; this.render(); return;
      case 'dexstatus': this.st.dexStatus = arg as UIState['dexStatus']; this.render(); return;
      case 'dexsort': this.st.dexSort = arg as UIState['dexSort']; this.render(); return;
      case 'milestone': if (this.res(claimMilestone(g, arg))) audio.play('complete'); return;
      // lab
      case 'labtab': this.st.labTab = arg as UIState['labTab']; this.st.pickFor = null; this.render(); return;
      case 'research': if (this.res(doResearch(g, arg))) audio.play('complete'); return;
      case 'upgrade': if (this.res(buyUpgrade(g, arg))) audio.play('levelup'); return;
      case 'pickslot': this.st.pickFor = arg as 'A' | 'B'; this.body.scrollTop = 0; this.render(); return;
      case 'pickcancel': this.st.pickFor = null; this.render(); return;
      case 'pickparent': {
        const uid = Number(arg);
        if (this.st.pickFor === 'A') { this.st.breedA = uid; if (this.st.breedB === uid) this.st.breedB = null; }
        else { this.st.breedB = uid; if (this.st.breedA === uid) this.st.breedA = null; }
        this.st.pickFor = null;
        const a = s.creatures.find(c => c.uid === this.st.breedA), b = s.creatures.find(c => c.uid === this.st.breedB);
        if (a && b && !compatibility(a, b).ok) audio.play('error'); else audio.play('click');
        this.render();
        return;
      }
      case 'breed': {
        if (this.res(startBreeding(g, this.st.breedA ?? -1, this.st.breedB ?? -1))) { audio.play('complete'); this.st.breedA = this.st.breedB = null; }
        return;
      }
      case 'evosel': this.st.evoSel = Number(arg); this.render(); return;
      case 'evolve': {
        const key = `evolve:${arg}`;
        if (this.st.confirm !== key) { this.st.confirm = key; this.render(); return; }
        this.st.confirm = null;
        const c = s.creatures.find(x => x.uid === Number(arg));
        const before = c ? c.species : '';
        const r = evolve(g, Number(arg));
        if (r.ok && c) this.evolutionCutscene(c, before);
        else this.res(r);
        return;
      }
      case 'mutagen': {
        const r = mutagen(g, Number(arg));
        this.res(r);
        if (r.ok) audio.play('caught');
        return;
      }
      // inventory
      case 'buy': { const [id, n] = arg.split(':'); if (this.res(buyCapsules(g, id as CapsuleId, Number(n)))) audio.play('coin'); return; }
      case 'travel': this.close(); bridge.travel(arg as BiomeId); return;
      // missions
      case 'claimmain': if (this.res(claimMain(g))) audio.play('complete'); return;
      case 'claimdaily': if (this.res(claimDaily(g, Number(arg)))) audio.play('complete'); return;
      case 'challenge': if (this.res(claimChallenge(g, arg))) audio.play('complete'); return;
      // npc
      case 'trainerfight': {
        const t = this.pendingTrainer;
        this.hideModal();
        if (!t) return;
        if (!s.team.some(u => (s.creatures.find(c => c.uid === u)?.hp ?? 0) > 0)) { this.toast('Dein Team ist erschöpft. Heile es zuerst.', 'warn'); return; }
        bridge.paused = true;
        g.inBattle = true;
        this.enc.start(t.foe, `trainer:${t.npcId}`, { trainer: t.name, queue: t.queue, onWin: () => {
          if (!s.talked.includes(`beat:${t.npcId}`)) { s.talked.push(`beat:${t.npcId}`); s.resources.credits += 300; s.resources.materials += 3; g.addRp(25); this.toast(`${t.name}: „Beeindruckend!“ +300 Credits, +3 Material, +Forschungspunkte`, 'good'); }
        } });
        return;
      }
      // settings
      case 'setting': {
        const k = arg as keyof typeof s.settings;
        (s.settings as unknown as Record<string, boolean>)[k] = !s.settings[k];
        this.applySettings();
        this.render();
        return;
      }
      case 'savenow': { const ok = this.hooks.save(); this.toast(ok ? 'Gespeichert.' : 'Speichern nicht möglich.', ok ? 'good' : 'warn'); return; }
      case 'tutorialrestart': this.coach.restart(); this.close(); return;
      case 'export': this.st.exportCode = this.hooks.exportCode(); this.render(); return;
      case 'copyexport': {
        const box = document.getElementById('exportBox') as HTMLTextAreaElement | null;
        const manual = () => { box?.select(); this.toast('Markiere den Code und kopiere ihn.', 'info'); };
        if (navigator.clipboard) navigator.clipboard.writeText(this.st.exportCode).then(() => this.toast('Code kopiert.', 'good'), manual); else manual();
        return;
      }
      case 'import': {
        const box = document.getElementById('importBox') as HTMLTextAreaElement | null;
        const err = this.hooks.importCode(box?.value ?? '');
        this.st.importError = err ?? '';
        if (!err) { this.toast('Spielstand geladen.', 'good'); this.close(); } else this.render();
        return;
      }
      case 'reset': {
        if (this.st.confirm !== 'reset') { this.st.confirm = 'reset'; this.render(); return; }
        this.st.confirm = null;
        this.close();
        this.hooks.reset();
        this.showTitle();
        return;
      }
    }
  }

  private evolutionCutscene(c: Creature, before: string) {
    audio.play('evolve');
    const fromImg = cimg({ ...c, species: before }, 6, true);
    const toImg = cimg(c, 6, true);
    this.showModal(`<div class="evo-scene"><div class="evo-glow"></div><div class="evo-a">${fromImg}</div><div class="evo-b">${toImg}</div></div>
      <h2 class="center">${SPECIES_MAP[before].name} → ${SPECIES_MAP[c.species].name}</h2>
      <p class="center small muted">${c.nickname ? escapeHtml(c.nickname) : SPECIES_MAP[before].name} hat sich zu ${SPECIES_MAP[c.species].name} entwickelt${c.mutation ? ` und behält seine ${MUTATIONS[c.mutation].name}-Mutation` : ''}!</p>
      <button class="btn primary wide" data-act="modalclose">Wunderbar!</button>`);
    this.render();
  }

  applySettings() {
    const st = this.g.state.settings;
    audio.sfxOn = st.sfx;
    audio.setAmbient(st.music);
    this.root.classList.toggle('joy-right', !st.joystickLeft);
  }

  private wireBus() {
    const bus = this.g.bus;
    bus.on('levelup', (e: { c: Creature }) => { audio.play('levelup'); this.toast(`${displayName(e.c)} ist jetzt Stufe ${e.c.level}!`, 'good'); });
    bus.on('researcherLevel', (l: number) => { audio.play('complete'); this.toast(`Forscherstufe ${l} erreicht! +${50 * l} Credits`, 'good'); });
    bus.on('discover', (sp: string) => this.toast(`Neue Art gesichtet: ${SPECIES_MAP[sp].name}`, 'info'));
    bus.on('hatched', (c: Creature) => { audio.play('caught'); this.toast(`Ein ${SPECIES_MAP[c.species].name} ist geschlüpft!${c.mutation ? ` Mutation: ${MUTATIONS[c.mutation].name}!` : ''}`, 'good'); });
    bus.on('achievement', (a: { name: string }) => { audio.play('complete'); this.toast(`Erfolg: ${a.name}`, 'good'); });
    bus.on('mainReady', () => audio.play('complete'));
    bus.on('travel', () => this.render());
    bus.on('collect', () => audio.play('coin'));
    bus.on('loaded', () => this.render());
  }
}
