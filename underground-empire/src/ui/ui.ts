import { BUILDING_MAP } from '../config/buildings';
import { EVENT_MAP } from '../config/events';
import { RESOURCES } from '../config/resources';
import { audio } from '../audio/audio';
import { upgradeConveyor, upgradeElevator, setAutoSell } from '../automation/automation';
import { checkPlacement, checkSlot, demolish, place, repair, togglePause, upgrade } from '../buildings/buildings';
import { buildCost } from '../economy/costs';
import { assign, autoAssign, dismiss, hire, paidRefresh, train } from '../employees/employees';
import { resolveEvent } from '../events/events';
import type { Game, OfflineReport } from '../game/Game';
import type { ActionResult, ActiveEvent, Building, ItemId, ResourceId } from '../game/types';
import { claimDaily, claimMain, currentMain, mainProgress } from '../missions/missions';
import { buyPerk, expandFloor, reconstruct, unlockFloor } from '../progression/progression';
import { doResearch } from '../research/research';
import { fmt, fmtMoney, fmtRate, fmtTime, escapeHtml } from '../utils/format';
import { PAL, hex } from '../world/palette';
import { bridge, type Hit } from './bridge';
import { icon } from './icons';
import { morphHTML } from './morph';
import { costHtml, panelTitle, renderPanel, resIcon, thumb, type SheetKind, type UIState } from './panels';

export interface UIHooks {
  save(): boolean;
  exportCode(): string;
  importCode(code: string): string | null; // returns error
  reset(): void;
}

const NAV: [SheetKind, string, string][] = [
  ['build', 'Build', 'build'], ['staff', 'Staff', 'staff'], ['research', 'Research', 'research'],
  ['production', 'Production', 'production'], ['market', 'Market', 'market'], ['missions', 'Missions', 'missions'], ['stats', 'Stats', 'stats'],
];

export class UI {
  private root: HTMLElement;
  private top!: HTMLElement;
  private objective!: HTMLElement;
  private floorNav!: HTMLElement;
  private sheet!: HTMLElement;
  private sheetBody!: HTMLElement;
  private sheetTitle!: HTMLElement;
  private nav!: HTMLElement;
  private placeBar!: HTMLElement;
  private toasts!: HTMLElement;
  private modal!: HTMLElement;
  st: UIState = {
    sheet: null, arg: 0, buildCat: 'all', staffTab: 'team', branch: 'energy', confirm: null, assignFor: null,
    exportCode: '', importError: '', placeTarget: null,
  };
  private lastTick = 0;

  constructor(private g: Game, private hooks: UIHooks) {
    this.root = document.getElementById('ui')!;
    this.build();
    bridge.onTap = h => this.onTap(h);
    this.wireBus();
    document.addEventListener('click', e => this.onClick(e));
    window.addEventListener('resize', () => this.measure());
    this.measure();
    this.render(true);
  }

  // ------------------------------------------------------------------ DOM
  private build() {
    this.root.innerHTML = `
      <div id="topwrap"><header id="top"></header>
      <button id="objective" data-act="open" data-arg="missions"></button></div>
      <nav id="floornav" aria-label="Floors"></nav>
      <div id="toasts" aria-live="polite"></div>
      <div id="placebar" hidden></div>
      <section id="sheet" hidden>
        <div class="sheet-head"><h2 id="sheetTitle"></h2><button class="iconbtn" data-act="close" aria-label="Close">${icon('close', 14)}</button></div>
        <div class="sheet-body" id="sheetBody"></div>
      </section>
      <nav id="nav">${NAV.map(([id, label, ic]) => `<button class="navbtn" data-act="open" data-arg="${id}" id="nav-${id}">${icon(ic, 20)}<span>${label}</span><b class="badge" hidden></b></button>`).join('')}</nav>
      <div id="modal" hidden></div>`;
    this.top = document.getElementById('top')!;
    this.objective = document.getElementById('objective')!;
    this.floorNav = document.getElementById('floornav')!;
    this.sheet = document.getElementById('sheet')!;
    this.sheetBody = document.getElementById('sheetBody')!;
    this.sheetTitle = document.getElementById('sheetTitle')!;
    this.nav = document.getElementById('nav')!;
    this.placeBar = document.getElementById('placebar')!;
    this.toasts = document.getElementById('toasts')!;
    this.modal = document.getElementById('modal')!;
  }

  /** Tell the camera which parts of the screen are covered by UI. */
  measure() {
    const topH = this.objective.getBoundingClientRect().bottom + 4;
    const navH = window.innerHeight - this.nav.getBoundingClientRect().top;
    const side = window.matchMedia('(min-width: 900px), (orientation: landscape) and (max-height: 540px)').matches;
    const sheetH = !side && !this.sheet.hidden ? this.sheet.getBoundingClientRect().height : 0;
    bridge.insets = {
      top: Math.max(0, topH),
      bottom: Math.max(0, navH + sheetH),
      right: side && !this.sheet.hidden ? this.sheet.getBoundingClientRect().width : 0,
    };
  }

  // ------------------------------------------------------------------ rendering
  tick(now: number) {
    if (now - this.lastTick < 250) return;
    this.lastTick = now;
    this.render(false);
  }

  render(_force: boolean) {
    const g = this.g, s = g.state;
    // top bar
    const chip = (r: ResourceId, act: string, arg: string) => {
      const full = r !== 'money' && r !== 'rp' && s.resources[r] >= g.storageCap - 0.5;
      return `<button class="res${full ? ' full' : ''}" data-act="${act}" data-arg="${arg}" data-key="r${r}">${resIcon(r, 16)}<span><b>${r === 'money' ? fmtMoney(s.resources[r]) : fmt(s.resources[r])}</b><small class="${g.rates[r] < -0.01 ? 'neg' : ''}">${fmtRate(g.rates[r])}</small></span></button>`;
    };
    const items: ResourceId[] = ['ore', 'metal', 'fuel', 'electronics'];
    for (const r of ['components', 'machinery', 'modules', 'cores', 'data', 'rp'] as ResourceId[]) {
      if ((s.stats.produced[r] ?? 0) > 0 || s.resources[r] >= 1) items.push(r);
    }
    const p = g.power;
    const pw = `<button class="res power${p.ratio < 1 ? ' full' : ''}" data-act="open" data-arg="production" data-key="rpw">${icon('power', 16)}<span><b>${fmt(p.demand)}/${fmt(p.supply)}</b><small>${p.ratio < 1 ? 'shortage ' + Math.round(p.ratio * 100) + '%' : 'power'}</small></span></button>`;
    morphHTML(this.top, `<div class="reslist">${chip('money', 'open', 'market')}${pw}${items.map(r => chip(r, 'open', r === 'rp' ? 'research' : 'market')).join('')}</div>
      <button class="iconbtn gear" data-act="open" data-arg="settings" aria-label="Settings">${icon('gear', 18)}</button>`);

    // objective
    const m = currentMain(s);
    const pr = mainProgress(s);
    morphHTML(this.objective, `${icon('missions', 14)}<span class="otext">${s.mainClaimable ? '<b class="good">Objective complete!</b> ' : ''}${m.text}</span>
      ${s.mainClaimable ? '<span class="pill good">Claim</span>' : `<span class="oprog"><i style="width:${(pr.value / pr.target) * 100}%"></i></span>`}`);
    this.objective.classList.toggle('ready', s.mainClaimable);

    // floor navigation
    const n = s.floors.length;
    let fn = '';
    for (let d = 1; d <= n; d++) fn += `<button data-act="floor" data-arg="${d}">-${d}</button>`;
    if (n < 7) fn += `<button class="locked" data-act="openlocked" data-arg="">${icon('lock', 10)}</button>`;
    morphHTML(this.floorNav, fn);

    // nav badges
    const badge = (id: SheetKind, v: number | string | null) => {
      const el = document.querySelector(`#nav-${id} .badge`) as HTMLElement | null;
      if (!el) return;
      el.hidden = !v;
      el.textContent = v ? String(v) : '';
    };
    const claimable = (s.mainClaimable ? 1 : 0) + s.daily.list.filter(d => !d.claimed && d.goal.count <= Math.max(0, this.dailyVal(d))).length;
    badge('missions', claimable + s.events.length || null);
    const idle = s.employees.filter(e => e.assigned == null).length;
    badge('staff', idle || null);
    document.querySelectorAll('.navbtn').forEach(el => el.classList.toggle('on', el.id === `nav-${this.st.sheet}`));

    // sheet
    if (this.st.sheet) {
      this.sheetTitle.textContent = panelTitle(g, this.st);
      morphHTML(this.sheetBody, renderPanel(g, this.st));
    }
    this.renderPlaceBar();
  }

  private dailyVal(d: (typeof this.g.state.daily.list)[number]) {
    // mirror of dailyProgress without importing it twice
    const s = this.g.state;
    const v = (() => {
      switch (d.goal.kind) {
        case 'produce': return s.stats.produced[d.goal.target as ResourceId] ?? 0;
        case 'money': return s.stats.totalEarned;
        case 'upgrades': return s.stats.upgrades;
        case 'build': return s.stats.built;
        case 'orders': return s.stats.ordersDone;
        default: return 0;
      }
    })();
    return v - d.baseline;
  }

  private renderPlaceBar() {
    const pl = bridge.placement;
    this.placeBar.hidden = !pl;
    if (!pl) return;
    const d = BUILDING_MAP[pl.type];
    const cost = buildCost(this.g.state, pl.type);
    let status = 'Tap a highlighted slot to place it.';
    let ok = false;
    if (pl.floor !== undefined && pl.slot !== undefined) {
      const chk = checkPlacement(this.g, pl.type, pl.floor, pl.slot);
      ok = chk.ok;
      status = chk.ok ? `Floor -${pl.floor}, slot ${pl.slot + 1}` : chk.reason ?? '';
    }
    morphHTML(this.placeBar, `<img class="thumb mini s${d.size}" src="${thumb(pl.type)}" alt="">
      <span class="grow"><b>${d.name}</b><br><span class="small ${pl.floor !== undefined && !ok ? 'warn' : ''}">${status}</span><br>${costHtml(this.g, cost)}</span>
      <span class="btncol"><button class="btn primary" data-act="confirmplace"${ok ? '' : ' disabled'}>Build</button><button class="btn ghost" data-act="cancelplace">Cancel</button></span>`);
  }

  // ------------------------------------------------------------------ sheets
  open(kind: SheetKind, arg = 0) {
    if (this.st.sheet !== kind || this.st.arg !== arg) { this.st.confirm = null; this.sheetBody.scrollTop = 0; }
    if (kind !== 'staff') this.st.assignFor = null;
    this.st.sheet = kind;
    this.st.arg = arg;
    bridge.selected = kind === 'building' ? arg : null;
    bridge.elevatorSelected = kind === 'elevator';
    this.sheet.hidden = false;
    this.sheet.dataset.kind = kind;
    this.root.classList.add('sheet-open');
    if (kind !== 'build') this.st.placeTarget = null;
    const fresh = this.sheet.dataset.open !== `${kind}:${arg}`;
    this.sheet.dataset.open = `${kind}:${arg}`;
    this.render(true);
    if (fresh) this.sheetBody.scrollTop = 0;
    this.measure();
    if (kind === 'building') bridge.focusBuilding(arg);
  }

  close() {
    this.st.sheet = null;
    this.st.confirm = null;
    this.st.assignFor = null;
    this.st.placeTarget = null;
    bridge.selected = null;
    bridge.elevatorSelected = false;
    this.sheet.hidden = true;
    this.sheet.dataset.open = '';
    this.root.classList.remove('sheet-open');
    this.render(true);
    this.measure();
  }

  // ------------------------------------------------------------------ feedback
  toast(text: string, kind: 'good' | 'warn' | 'info' = 'info', action?: { label: string; act: string; arg: string }) {
    const el = document.createElement('div');
    el.className = `toast ${kind}`;
    el.innerHTML = `<span>${escapeHtml(text)}</span>${action ? `<button class="btn ghost sm" data-act="${action.act}" data-arg="${action.arg}">${action.label}</button>` : ''}`;
    this.toasts.appendChild(el);
    while (this.toasts.children.length > 3) this.toasts.firstElementChild?.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 300); }, action ? 5000 : 2800);
  }

  private result(r: ActionResult, good?: string) {
    if (r.ok) { if (r.msg || good) this.toast(r.msg ?? good!, 'good'); }
    else { if (r.msg) this.toast(r.msg, 'warn'); audio.play('error'); }
    this.render(true);
    return r.ok;
  }

  showModal(html: string) {
    this.modal.innerHTML = `<div class="mbox">${html}</div>`;
    this.modal.hidden = false;
  }
  hideModal() { this.modal.hidden = true; this.modal.innerHTML = ''; }

  showOffline(rep: OfflineReport) {
    const rows = (Object.entries(rep.gained) as [ResourceId, number][])
      .filter(([r]) => r !== 'money')
      .map(([r, v]) => `<div class="rrow">${resIcon(r)}<span class="grow">${RESOURCES[r].name}</span><b class="${v < 0 ? 'warn' : 'good'}">${v > 0 ? '+' : ''}${fmt(v)}</b></div>`).join('');
    const notes: string[] = [];
    if (rep.requested > rep.seconds + 1) notes.push(`Offline limit reached: only ${fmtTime(rep.seconds)} of ${fmtTime(rep.requested)} were simulated. Research Remote Operations or buy the Offline Vault perk to raise it.`);
    if (rep.storageFull.length) notes.push(`Storage was full for: ${rep.storageFull.map(i => RESOURCES[i].name).join(', ')}. Production stopped there.`);
    if (rep.powerShort) notes.push('Electricity was insufficient for part of the time.');
    if (rep.breakdowns) notes.push(`${rep.breakdowns} machine breakdown(s) interrupted production until the crew repaired them.`);
    if (rep.unpaid) notes.push('You ran out of money for salaries at some point.');
    this.showModal(`<h2>Welcome back</h2><p>Your facility ran for <b>${fmtTime(rep.seconds)}</b> while you were away.</p>
      <div class="rtable"><div class="rrow">${resIcon('money')}<span class="grow">Money</span><b class="${(rep.gained.money ?? 0) < 0 ? 'warn' : 'good'}">${fmtMoney(rep.gained.money ?? 0)}</b></div>${rows}</div>
      ${rep.earned > 0 ? `<p class="small">Including ${fmtMoney(rep.earned)} from automatic sales.</p>` : ''}
      ${notes.map(n => `<p class="hint warn">${n}</p>`).join('')}
      <button class="btn primary wide" data-act="modalclose">Continue</button>`);
  }

  // ------------------------------------------------------------------ input
  private onTap(h: Hit) {
    audio.unlock();
    const pl = bridge.placement;
    if (pl) {
      if (h.kind === 'slot' || h.kind === 'building') {
        if (h.kind === 'slot') {
          // snap 2-wide buildings to a valid start slot when tapping their right half
          let slot = h.slot;
          if (!checkSlot(this.g, pl.type, h.floor, slot).ok && BUILDING_MAP[pl.type].size === 2 && checkSlot(this.g, pl.type, h.floor, slot - 1).ok) slot--;
          bridge.placement = { type: pl.type, floor: h.floor, slot };
          audio.play('click');
        }
        this.renderPlaceBar();
        return;
      }
      return;
    }
    switch (h.kind) {
      case 'building': audio.play('click'); this.open('building', h.uid); break;
      case 'slot':
        audio.play('click');
        this.st.placeTarget = { floor: h.floor, slot: h.slot };
        this.st.sheet = null;
        this.open('build');
        this.st.placeTarget = { floor: h.floor, slot: h.slot };
        this.render(true);
        break;
      case 'elevator': audio.play('click'); this.open('elevator'); break;
      case 'locked': audio.play('click'); this.open('floor'); break;
      case 'expand': audio.play('click'); this.open('expand', h.floor); break;
      case 'rock': {
        const got = this.g.manualDig();
        audio.play('dig');
        bridge.digFx(h.x, h.y, got);
        if (got <= 0) this.toast('Ore storage is full. Sell ore or build storage.', 'warn');
        break;
      }
      case 'none': if (this.st.sheet) this.close(); break;
    }
  }

  private startPlacement(type: string) {
    const target = this.st.placeTarget;
    this.close();
    if (target) {
      bridge.placement = { type, floor: target.floor, slot: target.slot };
      if (!checkSlot(this.g, type, target.floor, target.slot).ok && BUILDING_MAP[type].size === 2 && checkSlot(this.g, type, target.floor, target.slot - 1).ok) {
        bridge.placement.slot = target.slot - 1;
      }
    } else {
      bridge.placement = { type };
      // jump to the first floor with a valid slot
      const s = this.g.state;
      outer: for (let d = 1; d <= s.floors.length; d++) {
        for (let i = 0; i < s.floors[d - 1].slots; i++) {
          if (checkSlot(this.g, type, d, i).ok) { bridge.focusFloor(d); break outer; }
        }
      }
    }
    this.render(true);
  }

  private onClick(e: MouseEvent) {
    const el = (e.target as HTMLElement).closest('[data-act]') as HTMLElement | null;
    if (!el || (el as HTMLButtonElement).disabled) return;
    audio.unlock();
    const act = el.dataset.act!;
    const arg = el.dataset.arg ?? '';
    if (act !== 'dismiss' && act !== 'demolish' && act !== 'reset' && act !== 'prestige') this.st.confirm = null;
    this.act(act, arg);
  }

  act(act: string, arg: string) {
    const g = this.g;
    switch (act) {
      case 'open': {
        audio.play('click');
        if (this.st.sheet === arg && ['build', 'staff', 'research', 'production', 'market', 'missions', 'stats'].includes(arg)) { this.close(); return; }
        if (arg === 'build') this.st.placeTarget = null;
        this.open(arg as SheetKind);
        return;
      }
      case 'openlocked': audio.play('click'); this.open('floor'); bridge.focusFloor(g.state.floors.length); return;
      case 'close': this.close(); return;
      case 'modalclose': this.hideModal(); return;
      case 'reload': location.reload(); return;
      case 'floor': bridge.focusFloor(Number(arg)); return;
      case 'buildcat': this.st.buildCat = arg as UIState['buildCat']; this.render(true); return;
      case 'stafftab': this.st.staffTab = arg as UIState['staffTab']; this.render(true); return;
      case 'branch': this.st.branch = arg as UIState['branch']; this.render(true); return;
      case 'pick': audio.play('click'); this.startPlacement(arg); return;
      case 'confirmplace': {
        const pl = bridge.placement;
        if (!pl || pl.floor === undefined || pl.slot === undefined) return;
        if (this.result(place(g, pl.type, pl.floor, pl.slot))) { audio.play('build'); bridge.placement = null; }
        this.render(true);
        return;
      }
      case 'cancelplace': bridge.placement = null; this.render(true); return;
      case 'upgrade': if (this.result(upgrade(g, Number(arg)))) audio.play('upgrade'); return;
      case 'pause': this.result(togglePause(g, Number(arg))); return;
      case 'repair': if (this.result(repair(g, Number(arg)))) audio.play('built'); return;
      case 'demolish': {
        const key = `demolish:${arg}`;
        if (this.st.confirm !== key) { this.st.confirm = key; this.render(true); return; }
        this.st.confirm = null;
        if (this.result(demolish(g, Number(arg)))) this.close();
        return;
      }
      case 'locate': {
        const b = g.state.buildings.find(x => x.uid === Number(arg));
        if (b) { bridge.focusBuilding(b.uid); this.open('building', b.uid); }
        return;
      }
      case 'hire': if (this.result(hire(g, Number(arg)))) audio.play('complete'); return;
      case 'refreshcand': this.result(paidRefresh(g)); return;
      case 'assignpick': this.st.assignFor = Number(arg); this.st.sheet = 'staff'; this.open('staff'); return;
      case 'assigncancel': this.st.assignFor = null; this.render(true); return;
      case 'assignto': {
        const [eid, uid] = arg.split(':').map(Number);
        if (this.result(assign(g, eid, uid))) { this.st.assignFor = null; audio.play('click'); }
        return;
      }
      case 'autoassign': this.result(autoAssign(g, Number(arg))); return;
      case 'unassign': this.result(assign(g, Number(arg), null)); return;
      case 'train': if (this.result(train(g, Number(arg)))) audio.play('levelup'); return;
      case 'dismiss': {
        const key = `dismiss:${arg}`;
        if (this.st.confirm !== key) { this.st.confirm = key; this.render(true); return; }
        this.st.confirm = null;
        this.result(dismiss(g, Number(arg)));
        return;
      }
      case 'research': if (this.result(doResearch(g, arg))) audio.play('complete'); return;
      case 'elevator': if (this.result(upgradeElevator(g))) audio.play('upgrade'); return;
      case 'conveyor': if (this.result(upgradeConveyor(g))) audio.play('upgrade'); return;
      case 'sell': {
        const [item, q] = arg.split(':');
        const amount = q === 'all' ? g.state.resources[item as ItemId] : Number(q);
        if (this.result(g.sellItem(item as ItemId, amount))) audio.play('sell');
        return;
      }
      case 'buy': { const [item, q] = arg.split(':'); if (this.result(g.buyItem(item as ItemId, Number(q)))) audio.play('click'); return; }
      case 'autosell': { const rule = g.state.autoSell[arg as ItemId]; this.result(setAutoSell(g, arg as ItemId, !rule.on)); return; }
      case 'keep': {
        const [item, dir] = arg.split(':');
        const rule = g.state.autoSell[item as ItemId];
        const step = rule.keep >= 1000 ? 500 : rule.keep >= 200 ? 100 : rule.keep >= 50 ? 25 : 10;
        setAutoSell(g, item as ItemId, rule.on, Math.max(0, rule.keep + Number(dir) * step));
        this.render(true);
        return;
      }
      case 'event': {
        const [id, a] = arg.split(':');
        if (this.result(resolveEvent(g, Number(id), a))) audio.play(a === 'dismiss' ? 'click' : 'complete');
        return;
      }
      case 'claimmain': if (this.result(claimMain(g))) audio.play('complete'); return;
      case 'claimdaily': if (this.result(claimDaily(g, Number(arg)))) audio.play('complete'); return;
      case 'unlockfloor': {
        if (this.result(unlockFloor(g))) {
          audio.play('unlock');
          this.close();
          setTimeout(() => bridge.focusFloor(g.state.floors.length), 50);
        }
        return;
      }
      case 'expand': if (this.result(expandFloor(g, Number(arg)))) audio.play('build'); return;
      case 'prestige': {
        if (this.st.confirm !== 'prestige') { this.st.confirm = 'prestige'; this.render(true); return; }
        this.st.confirm = null;
        if (this.result(reconstruct(g))) { audio.play('unlock'); this.hooks.save(); this.open('prestige'); }
        return;
      }
      case 'perk': if (this.result(buyPerk(g, arg))) audio.play('upgrade'); return;
      case 'setting': {
        const st = g.state.settings as unknown as Record<string, boolean>;
        st[arg] = !st[arg];
        this.applySettings();
        this.render(true);
        return;
      }
      case 'savenow': {
        const ok = this.hooks.save();
        this.toast(ok ? 'Game saved.' : 'Saving failed: browser storage is unavailable.', ok ? 'good' : 'warn');
        return;
      }
      case 'export': this.st.exportCode = this.hooks.exportCode(); this.render(true); return;
      case 'copyexport': {
        const box = document.getElementById('exportBox') as HTMLTextAreaElement | null;
        navigator.clipboard?.writeText(this.st.exportCode).then(() => this.toast('Save code copied.', 'good'), () => { box?.select(); this.toast('Select the code and copy it manually.', 'info'); });
        if (!navigator.clipboard) { box?.select(); this.toast('Select the code and copy it manually.', 'info'); }
        return;
      }
      case 'import': {
        const box = document.getElementById('importBox') as HTMLTextAreaElement | null;
        const err = this.hooks.importCode(box?.value ?? '');
        this.st.importError = err ?? '';
        if (!err) { this.toast('Save imported.', 'good'); this.close(); }
        else this.render(true);
        return;
      }
      case 'reset': {
        if (this.st.confirm !== 'reset') { this.st.confirm = 'reset'; this.render(true); return; }
        this.st.confirm = null;
        this.hooks.reset();
        this.close();
        this.toast('New game started.', 'info');
        return;
      }
    }
  }

  applySettings() {
    const st = this.g.state.settings;
    audio.sfxOn = st.sfx;
    audio.setAmbient(st.ambient);
  }

  // ------------------------------------------------------------------ simulation events
  private wireBus() {
    const bus = this.g.bus;
    bus.on('toast', (t: { text: string; kind: 'warn' | 'good' | 'info' }) => this.toast(t.text, t.kind));
    bus.on('built', (b: Building) => { audio.play('built'); if (this.st.sheet === 'building' && this.st.arg === b.uid) this.render(true); });
    bus.on('event', (ev: ActiveEvent) => {
      const def = EVENT_MAP[ev.type];
      audio.play('event');
      this.toast(def.name, def.positive ? 'good' : 'warn', { label: 'View', act: 'open', arg: 'missions' });
    });
    bus.on('mainReady', () => { audio.play('complete'); this.toast('Objective complete! Tap the objective bar to claim.', 'good'); });
    bus.on('achievement', (a: { name: string }) => { audio.play('complete'); this.toast(`Achievement: ${a.name} (+1% production)`, 'good'); });
    bus.on('levelup', (e: { name: string; level: number }) => { audio.play('levelup'); this.toast(`${e.name} reached level ${e.level}.`, 'info'); });
    bus.on('broken', (b: Building) => this.toast(`${BUILDING_MAP[b.type].name} on floor -${b.floor} broke down.`, 'warn', { label: 'Show', act: 'locate', arg: String(b.uid) }));
    bus.on('cycle', () => audio.play('machine'));
    bus.on('dig', () => {});
    bus.on('loaded', () => { bridge.placement = null; this.applySettings(); this.render(true); });
    bus.on('sold', (ev: { money: number }) => {
      if (ev.money > 0) bridge.popText(`+${fmtMoney(ev.money)}`, 120, -10, hex(PAL.green2));
    });
  }
}
