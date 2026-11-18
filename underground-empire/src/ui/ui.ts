import { BUILDING_MAP } from '../config/buildings';
import { EVENT_MAP } from '../config/events';
import { RESOURCES, ITEM_IDS } from '../config/resources';
import { audio } from '../audio/audio';
import { upgradeConveyor, upgradeElevator, setAutoSell } from '../automation/automation';
import { checkPlacement, checkSlot, demolish, place, repair, togglePause, upgrade } from '../buildings/buildings';
import { buildCost } from '../economy/costs';
import { assign, autoAssign, dismiss, hire, hireFor, paidRefresh, train } from '../employees/employees';
import { resolveEvent } from '../events/events';
import type { Game, OfflineReport } from '../game/Game';
import type { ActionResult, ActiveEvent, Building, ItemId, ResourceId } from '../game/types';
import { claimDaily, claimMain, currentMain, dailyProgress, mainProgress } from '../missions/missions';
import { buyPerk, expandFloor, reconstruct, unlockFloor } from '../progression/progression';
import { doResearch } from '../research/research';
import { fmt, fmtMoney, fmtRate, fmtTime, escapeHtml } from '../utils/format';
import { bridge, type Hit } from './bridge';
import { icon } from './icons';
import { morphHTML } from './morph';
import { costHtml, finalProducts, panelTitle, renderPanel, resIcon, stockHtml, thumb, type SheetKind, type UIState } from './panels';
import { Coach } from './tutorial';

export interface UIHooks {
  save(): boolean;
  exportCode(): string;
  importCode(code: string): string | null; // returns error
  reset(): void;
}

const NAV: [SheetKind, string, string][] = [
  ['build', 'Bauen', 'build'], ['staff', 'Team', 'staff'], ['research', 'Forschung', 'research'],
  ['market', 'Markt', 'market'], ['missions', 'Aufträge', 'missions'],
];
const NAV_IDS = NAV.map(n => n[0]) as string[];

export class UI {
  private root: HTMLElement;
  private goal!: HTMLElement;
  private stockPop!: HTMLElement;
  private floorNav!: HTMLElement;
  private sheet!: HTMLElement;
  private sheetBody!: HTMLElement;
  private sheetTitle!: HTMLElement;
  private placeBar!: HTMLElement;
  private toasts!: HTMLElement;
  private modal!: HTMLElement;
  private coach: Coach;
  st: UIState = {
    sheet: null, arg: 0, buildCat: 'all', staffTab: 'team', branch: 'energy', confirm: null, assignFor: null,
    exportCode: '', importError: '', placeTarget: null, helpTopic: 0,
  };
  private lastRender = 0;
  private shownMoney = 0;
  private stockOpen = false;

  constructor(private g: Game, private hooks: UIHooks) {
    this.root = document.getElementById('ui')!;
    this.build();
    this.shownMoney = g.state.resources.money;
    this.coach = new Coach({ g, ui: this.st, close: () => this.close() }, a => { audio.play('click'); this.coach.action(a); });
    bridge.onTap = h => this.onTap(h);
    this.wireBus();
    document.addEventListener('click', e => this.onClick(e));
    window.addEventListener('resize', () => this.measure());
    this.measure();
    this.render();
  }

  // ------------------------------------------------------------------ DOM
  private build() {
    this.root.innerHTML = `
      <div id="topwrap">
        <header id="hud">
          <button class="hud-pill money" id="hud-money" data-act="open" data-arg="market">${icon('money', 22)}<span><b id="money-val">0 $</b><small id="money-rate"></small></span></button>
          <button class="hud-pill power" id="hud-power" data-act="open" data-arg="overview">${icon('power', 18)}<span><b id="power-val"></b><span class="pmeter"><i id="power-bar"></i></span></span></button>
          <span class="grow"></span>
          <button class="hud-btn" id="hud-stock" data-act="stock" aria-label="Lager">${icon('box', 20)}<i class="hud-dot" hidden></i></button>
          <button class="hud-btn" id="hud-menu" data-act="open" data-arg="menu" aria-label="Menü">${icon('menu', 20)}<i class="hud-dot" hidden></i></button>
        </header>
        <div id="goal"></div>
      </div>
      <div id="stockpop" hidden></div>
      <nav id="floornav" aria-label="Etagen"></nav>
      <div id="toasts" aria-live="polite"></div>
      <div id="placebar" hidden></div>
      <section id="sheet" hidden>
        <div class="sheet-head"><span class="grip"></span><h2 id="sheetTitle"></h2><button class="iconbtn" data-act="close" aria-label="Schließen">${icon('close', 14)}</button></div>
        <div class="sheet-body" id="sheetBody"></div>
      </section>
      <nav id="nav">${NAV.map(([id, label, ic]) => `<button class="navbtn" data-act="open" data-arg="${id}" id="nav-${id}">${icon(ic, 22)}<span>${label}</span><b class="badge" hidden></b></button>`).join('')}</nav>
      <div id="modal" hidden></div>`;
    this.goal = document.getElementById('goal')!;
    this.stockPop = document.getElementById('stockpop')!;
    this.floorNav = document.getElementById('floornav')!;
    this.sheet = document.getElementById('sheet')!;
    this.sheetBody = document.getElementById('sheetBody')!;
    this.sheetTitle = document.getElementById('sheetTitle')!;
    this.placeBar = document.getElementById('placebar')!;
    this.toasts = document.getElementById('toasts')!;
    this.modal = document.getElementById('modal')!;
  }

  private isSide(): boolean {
    return window.matchMedia('(min-width: 900px), (orientation: landscape) and (max-height: 540px)').matches;
  }

  /** Tell the camera which parts of the screen are covered by UI. */
  measure() {
    const top = document.getElementById('topwrap')!.getBoundingClientRect().bottom + 6;
    const navH = window.innerHeight - document.getElementById('nav')!.getBoundingClientRect().top;
    const side = this.isSide();
    const sheetH = !side && !this.sheet.hidden ? this.sheet.getBoundingClientRect().height : 0;
    bridge.insets = {
      top: Math.max(0, top),
      bottom: Math.max(0, navH + sheetH),
      right: side && !this.sheet.hidden ? this.sheet.getBoundingClientRect().width : this.sheet.hidden ? this.floorNav.getBoundingClientRect().width + 12 : 0,
    };
  }

  // ------------------------------------------------------------------ per frame
  tick(now: number) {
    const target = this.g.state.resources.money;
    const diff = target - this.shownMoney;
    this.shownMoney = Math.abs(diff) < 0.5 ? target : this.shownMoney + diff * 0.18;
    const mv = document.getElementById('money-val');
    if (mv) mv.textContent = fmtMoney(this.shownMoney);
    this.coach.update(now);
    if (now - this.lastRender < 200) return;
    this.lastRender = now;
    this.render();
  }

  render() {
    const g = this.g, s = g.state;
    const rate = document.getElementById('money-rate')!;
    rate.textContent = fmtRate(g.rates.money);
    rate.className = g.rates.money < -0.01 ? 'neg' : '';
    const p = g.power;
    document.getElementById('power-val')!.textContent = `${fmt(p.demand)}/${fmt(p.supply)}`;
    (document.getElementById('power-bar') as HTMLElement).style.width = `${p.supply > 0 ? Math.min(100, (p.demand / p.supply) * 100) : p.demand > 0 ? 100 : 0}%`;
    document.getElementById('hud-power')!.classList.toggle('alert', p.ratio < 0.999 && p.demand > 0);
    const anyFull = ITEM_IDS.some(i => s.resources[i] >= g.storageCap - 0.5);
    (document.querySelector('#hud-stock .hud-dot') as HTMLElement).hidden = !anyFull;
    (document.querySelector('#hud-menu .hud-dot') as HTMLElement).hidden = !(s.stats.runEarned >= 1e6);

    // goal card (hidden while the tutorial coach is talking)
    const m = currentMain(s);
    const pr = mainProgress(s);
    this.goal.hidden = this.coach.active;
    morphHTML(this.goal, `<button class="goal-main" data-act="open" data-arg="missions"><span class="goal-ic">${icon(s.mainClaimable ? 'check' : 'missions', 18)}</span>
      <span class="goal-txt"><small>${s.mainClaimable ? 'Ziel erreicht!' : 'Nächstes Ziel'}</small><b>${m.text}</b></span>
      ${s.mainClaimable ? '' : `<span class="goal-prog"><i style="width:${(pr.value / pr.target) * 100}%"></i></span>`}</button>
      ${s.mainClaimable ? '<button class="btn primary sm glow" data-act="claimmain">Abholen</button>' : ''}`);
    this.goal.classList.toggle('ready', s.mainClaimable);

    if (this.stockOpen) morphHTML(this.stockPop, stockHtml(g));

    const n = s.floors.length;
    let fn = '';
    for (let d = 1; d <= n; d++) fn += `<button data-act="floor" data-arg="${d}">-${d}</button>`;
    if (n < 7) fn += `<button class="locked" data-act="openlocked" data-arg="" aria-label="Neue Etage">${icon('lock', 12)}</button>`;
    morphHTML(this.floorNav, fn);

    const badge = (id: string, v: number) => {
      const el = document.querySelector(`#nav-${id} .badge`) as HTMLElement | null;
      if (!el) return;
      el.hidden = !v;
      el.textContent = v ? String(v) : '';
    };
    const claimable = (s.mainClaimable ? 1 : 0) + s.daily.list.filter(d => !d.claimed && dailyProgress(s, d) >= d.goal.count).length;
    badge('missions', claimable + s.events.length);
    badge('staff', s.employees.filter(e => e.assigned == null).length);
    document.querySelectorAll('.navbtn').forEach(el => el.classList.toggle('on', el.id === `nav-${this.st.sheet}`));

    if (this.st.sheet) {
      this.sheetTitle.textContent = panelTitle(g, this.st);
      morphHTML(this.sheetBody, renderPanel(g, this.st));
    }
    this.renderPlaceBar();
  }

  private renderPlaceBar() {
    const pl = bridge.placement;
    this.placeBar.hidden = !pl;
    if (!pl) return;
    const d = BUILDING_MAP[pl.type];
    const cost = buildCost(this.g.state, pl.type);
    let status = 'Tippe auf ein grünes Feld.';
    let ok = false;
    if (pl.floor !== undefined && pl.slot !== undefined) {
      const chk = checkPlacement(this.g, pl.type, pl.floor, pl.slot);
      ok = chk.ok;
      status = chk.ok ? `Etage -${pl.floor}, Feld ${pl.slot + 1}` : chk.reason ?? '';
    }
    morphHTML(this.placeBar, `<img class="pix mini s${d.size}" src="${thumb(pl.type)}" alt="">
      <span class="grow"><b>${d.name}</b><span class="small ${pl.floor !== undefined && !ok ? 'warn' : 'muted'}">${status}</span>${costHtml(this.g, cost)}</span>
      <button class="btn ghost sm" data-act="cancelplace">Abbrechen</button><button class="btn primary" data-act="confirmplace"${ok ? '' : ' disabled'}>Bauen</button>`);
  }

  // ------------------------------------------------------------------ sheets
  open(kind: SheetKind, arg = 0) {
    this.toggleStock(false);
    if (this.st.sheet !== kind || this.st.arg !== arg) this.st.confirm = null;
    if (kind !== 'staff') this.st.assignFor = null;
    if (kind !== 'build') this.st.placeTarget = null;
    this.st.sheet = kind;
    this.st.arg = arg;
    bridge.selected = kind === 'building' ? arg : null;
    bridge.elevatorSelected = kind === 'elevator';
    this.sheet.hidden = false;
    this.sheet.dataset.kind = kind;
    this.root.classList.add('sheet-open');
    const fresh = this.sheet.dataset.open !== `${kind}:${arg}`;
    this.sheet.dataset.open = `${kind}:${arg}`;
    if (fresh) { this.sheet.classList.remove('enter'); void this.sheet.offsetWidth; this.sheet.classList.add('enter'); }
    this.render();
    if (fresh) this.sheetBody.scrollTop = 0;
    this.measure();
    if (kind === 'building') bridge.focusBuilding(arg);
  }

  close() {
    if (!this.st.sheet) return;
    this.st.sheet = null;
    this.st.confirm = null;
    this.st.assignFor = null;
    this.st.placeTarget = null;
    bridge.selected = null;
    bridge.elevatorSelected = false;
    this.sheet.hidden = true;
    this.sheet.dataset.open = '';
    this.root.classList.remove('sheet-open');
    this.render();
    this.measure();
  }

  private toggleStock(on = !this.stockOpen) {
    this.stockOpen = on;
    this.stockPop.hidden = !on;
    document.getElementById('hud-stock')?.classList.toggle('on', on);
    if (on) morphHTML(this.stockPop, stockHtml(this.g));
  }

  // ------------------------------------------------------------------ feedback
  toast(text: string, kind: 'good' | 'warn' | 'info' = 'info', action?: { label: string; act: string; arg: string }) {
    const el = document.createElement('div');
    el.className = `toast ${kind}`;
    el.innerHTML = `<span>${escapeHtml(text)}</span>${action ? `<button class="btn ghost sm" data-act="${action.act}" data-arg="${action.arg}">${action.label}</button>` : ''}`;
    this.toasts.appendChild(el);
    while (this.toasts.children.length > 3) this.toasts.firstElementChild?.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 300); }, action ? 4500 : 2600);
  }

  private result(r: ActionResult, quiet = false) {
    if (r.ok) { if (r.msg && !quiet) this.toast(r.msg, 'good'); }
    else { if (r.msg) this.toast(r.msg, 'warn'); audio.play('error'); }
    this.render();
    return r.ok;
  }

  /** Little coins fly from a button to the money counter. */
  private flyCoins(from: Element | null, n = 7) {
    const to = document.getElementById('hud-money')?.getBoundingClientRect();
    const fr = from?.getBoundingClientRect();
    if (!to || !fr || !fr.width || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    for (let i = 0; i < n; i++) {
      const c = document.createElement('span');
      c.className = 'coin';
      c.innerHTML = icon('money', 16);
      const sx = fr.left + fr.width / 2 + (Math.random() - 0.5) * 40, sy = fr.top + fr.height / 2 + (Math.random() - 0.5) * 20;
      c.style.left = `${sx}px`;
      c.style.top = `${sy}px`;
      document.body.appendChild(c);
      const dx = to.left + 18 - sx, dy = to.top + 14 - sy;
      const anim = c.animate([{ transform: 'translate(0,0) scale(1)', opacity: 1 }, { transform: `translate(${dx * 0.5}px, ${dy * 0.5 - 40}px) scale(1.2)`, opacity: 1, offset: 0.5 },
        { transform: `translate(${dx}px, ${dy}px) scale(0.6)`, opacity: 0.4 }], { duration: 650 + i * 60, easing: 'cubic-bezier(.5,0,.6,1)' });
      anim.onfinish = () => c.remove();
    }
    const pill = document.getElementById('hud-money');
    setTimeout(() => { pill?.classList.remove('bump'); void pill?.offsetWidth; pill?.classList.add('bump'); }, 650);
  }

  showModal(html: string) {
    this.modal.innerHTML = `<div class="mbox">${html}</div>`;
    this.modal.hidden = false;
  }
  hideModal() { this.modal.hidden = true; this.modal.innerHTML = ''; }

  showOffline(rep: OfflineReport) {
    const rows = (Object.entries(rep.gained) as [ResourceId, number][])
      .filter(([r]) => r !== 'money')
      .map(([r, v]) => `<div class="rl">${resIcon(r, 16)}<span class="grow">${RESOURCES[r].name}</span><b class="${v < 0 ? 'warn' : 'good'}">${v > 0 ? '+' : ''}${fmt(v)}</b></div>`).join('');
    const notes: string[] = [];
    if (rep.requested > rep.seconds + 1) notes.push(`Nur ${fmtTime(rep.seconds)} von ${fmtTime(rep.requested)} wurden produziert (Offline-Limit). Die Forschung „Fernsteuerung“ erhöht es.`);
    if (rep.storageFull.length) notes.push(`Lager voll bei: ${rep.storageFull.map(i => RESOURCES[i].name).join(', ')}. Dort stand die Produktion still.`);
    if (rep.powerShort) notes.push('Zeitweise gab es zu wenig Strom.');
    if (rep.breakdowns) notes.push(`${rep.breakdowns}× Maschinenausfall, inzwischen von der Crew repariert.`);
    if (rep.unpaid) notes.push('Zwischendurch war kein Geld für Gehälter da.');
    const money = rep.gained.money ?? 0;
    this.showModal(`<div class="mb-head">${icon('rita', 40)}<div><h2>Willkommen zurück!</h2><p class="small muted">Deine Fabrik lief ${fmtTime(rep.seconds)} ohne dich weiter.</p></div></div>
      <div class="bigmoney ${money < 0 ? 'warn' : 'good'}">${money >= 0 ? '+' : ''}${fmtMoney(money)}</div>
      ${rows ? `<div class="rlist card">${rows}</div>` : ''}
      ${notes.map(n => `<div class="note warn">${n}</div>`).join('')}
      <button class="btn primary wide" data-act="modalclose">Weiter</button>`);
  }

  // ------------------------------------------------------------------ input
  private onTap(h: Hit) {
    audio.unlock();
    this.toggleStock(false);
    const pl = bridge.placement;
    if (pl) {
      if (h.kind === 'slot') {
        let slot = h.slot;
        if (!checkSlot(this.g, pl.type, h.floor, slot).ok && BUILDING_MAP[pl.type].size === 2 && checkSlot(this.g, pl.type, h.floor, slot - 1).ok) slot--;
        bridge.placement = { type: pl.type, floor: h.floor, slot };
        audio.play('click');
        this.renderPlaceBar();
      }
      return;
    }
    switch (h.kind) {
      case 'building': audio.play('click'); this.open('building', h.uid); break;
      case 'slot':
        audio.play('click');
        this.open('build');
        this.st.placeTarget = { floor: h.floor, slot: h.slot };
        this.render();
        break;
      case 'elevator': audio.play('click'); this.open('elevator'); break;
      case 'locked': audio.play('click'); this.open('floor'); break;
      case 'expand': audio.play('click'); this.open('expand', h.floor); break;
      case 'rock': {
        const got = this.g.manualDig();
        audio.play('dig');
        bridge.digFx(h.x, h.y, got);
        if (got <= 0) this.toast('Das Erzlager ist voll. Verkaufe Erz im Markt.', 'warn');
        break;
      }
      case 'none': this.close(); break;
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
      const s = this.g.state;
      outer: for (let d = 1; d <= s.floors.length; d++) {
        for (let i = 0; i < s.floors[d - 1].slots; i++) {
          if (checkSlot(this.g, type, d, i).ok) { bridge.focusFloor(d); break outer; }
        }
      }
    }
    this.render();
  }

  private onClick(e: MouseEvent) {
    const el = (e.target as HTMLElement).closest('[data-act]') as HTMLElement | null;
    if (!el) {
      if (this.stockOpen && !(e.target as HTMLElement).closest('#stockpop')) this.toggleStock(false);
      return;
    }
    if ((el as HTMLButtonElement).disabled) return;
    audio.unlock();
    const act = el.dataset.act!;
    const arg = el.dataset.arg ?? '';
    if (!['dismiss', 'demolish', 'reset', 'prestige'].includes(act)) this.st.confirm = null;
    this.act(act, arg, el);
  }

  act(act: string, arg: string, el?: Element) {
    const g = this.g;
    switch (act) {
      case 'open': {
        audio.play('click');
        if (this.st.sheet === arg && (NAV_IDS.includes(arg) || arg === 'menu')) { this.close(); return; }
        if (arg === 'build') this.st.placeTarget = null;
        bridge.placement = null;
        this.open(arg as SheetKind);
        return;
      }
      case 'stock': audio.play('click'); this.toggleStock(); return;
      case 'openlocked': audio.play('click'); this.open('floor'); bridge.focusFloor(g.state.floors.length); return;
      case 'close': this.close(); return;
      case 'modalclose': this.hideModal(); return;
      case 'reload': location.reload(); return;
      case 'floor': bridge.focusFloor(Number(arg)); return;
      case 'buildcat': this.st.buildCat = arg as UIState['buildCat']; this.render(); return;
      case 'stafftab': this.st.staffTab = arg as UIState['staffTab']; this.render(); return;
      case 'branch': this.st.branch = arg as UIState['branch']; this.render(); return;
      case 'helptopic': this.st.helpTopic = this.st.helpTopic === Number(arg) ? -1 : Number(arg); this.render(); return;
      case 'tutorialrestart': this.coach.restart(); this.close(); bridge.focusFloor(1); return;
      case 'pick': audio.play('click'); this.startPlacement(arg); return;
      case 'confirmplace': {
        const pl = bridge.placement;
        if (!pl || pl.floor === undefined || pl.slot === undefined) return;
        if (this.result(place(g, pl.type, pl.floor, pl.slot), true)) { audio.play('build'); bridge.placement = null; }
        this.render();
        return;
      }
      case 'cancelplace': bridge.placement = null; this.render(); return;
      case 'upgrade': if (this.result(upgrade(g, Number(arg)), true)) audio.play('upgrade'); return;
      case 'pause': this.result(togglePause(g, Number(arg))); return;
      case 'repair': if (this.result(repair(g, Number(arg)))) audio.play('built'); return;
      case 'demolish': {
        const key = `demolish:${arg}`;
        if (this.st.confirm !== key) { this.st.confirm = key; this.render(); return; }
        this.st.confirm = null;
        if (this.result(demolish(g, Number(arg)))) this.close();
        return;
      }
      case 'locate': {
        const b = g.state.buildings.find(x => x.uid === Number(arg));
        if (b) this.open('building', b.uid);
        return;
      }
      case 'hirefor': if (this.result(hireFor(g, Number(arg)))) audio.play('complete'); return;
      case 'hire': if (this.result(hire(g, Number(arg)))) audio.play('complete'); return;
      case 'refreshcand': this.result(paidRefresh(g)); return;
      case 'assignpick': this.st.assignFor = Number(arg); this.open('staff'); return;
      case 'assigncancel': this.st.assignFor = null; this.render(); return;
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
        if (this.st.confirm !== key) { this.st.confirm = key; this.render(); return; }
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
        if (this.result(g.sellItem(item as ItemId, amount), true)) { audio.play('sell'); this.flyCoins(el ?? null); }
        return;
      }
      case 'sellfinal': {
        let total = 0;
        for (const r of finalProducts(g)) { const before = g.state.resources.money; g.sellItem(r, g.state.resources[r]); total += g.state.resources.money - before; }
        if (total > 0) { audio.play('sell'); this.flyCoins(el ?? null, 10); this.toast(`Verkauft für ${fmtMoney(total)}`, 'good'); }
        this.render();
        return;
      }
      case 'buy': { const [item, q] = arg.split(':'); if (this.result(g.buyItem(item as ItemId, Number(q)))) audio.play('click'); return; }
      case 'autosell': { const rule = g.state.autoSell[arg as ItemId]; audio.play('click'); this.result(setAutoSell(g, arg as ItemId, !rule.on)); return; }
      case 'keep': {
        const [item, dir] = arg.split(':');
        const rule = g.state.autoSell[item as ItemId];
        const step = rule.keep >= 1000 ? 500 : rule.keep >= 200 ? 100 : rule.keep >= 50 ? 25 : 10;
        setAutoSell(g, item as ItemId, rule.on, Math.max(0, rule.keep + Number(dir) * step));
        this.render();
        return;
      }
      case 'event': {
        const [id, a] = arg.split(':');
        if (this.result(resolveEvent(g, Number(id), a))) audio.play(a === 'dismiss' ? 'click' : 'complete');
        return;
      }
      case 'claimmain': {
        const reward = currentMain(g.state).reward;
        if (this.result(claimMain(g))) { audio.play('complete'); if (reward.money) this.flyCoins(el ?? null); }
        return;
      }
      case 'claimdaily': if (this.result(claimDaily(g, Number(arg)))) { audio.play('complete'); this.flyCoins(el ?? null); } return;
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
        if (this.st.confirm !== 'prestige') { this.st.confirm = 'prestige'; this.render(); return; }
        this.st.confirm = null;
        if (this.result(reconstruct(g))) { audio.play('unlock'); this.hooks.save(); this.open('prestige'); }
        return;
      }
      case 'perk': if (this.result(buyPerk(g, arg))) audio.play('upgrade'); return;
      case 'setting': {
        const st = g.state.settings as unknown as Record<string, boolean>;
        st[arg] = !st[arg];
        this.applySettings();
        this.render();
        return;
      }
      case 'savenow': {
        const ok = this.hooks.save();
        this.toast(ok ? 'Gespeichert.' : 'Speichern nicht möglich: Der Browser blockiert den Speicher.', ok ? 'good' : 'warn');
        return;
      }
      case 'export': this.st.exportCode = this.hooks.exportCode(); this.render(); return;
      case 'copyexport': {
        const box = document.getElementById('exportBox') as HTMLTextAreaElement | null;
        const manual = () => { box?.select(); this.toast('Markiere den Code und kopiere ihn von Hand.', 'info'); };
        if (navigator.clipboard) navigator.clipboard.writeText(this.st.exportCode).then(() => this.toast('Code kopiert.', 'good'), manual);
        else manual();
        return;
      }
      case 'import': {
        const box = document.getElementById('importBox') as HTMLTextAreaElement | null;
        const err = this.hooks.importCode(box?.value ?? '');
        this.st.importError = err ?? '';
        if (!err) { this.toast('Spielstand geladen.', 'good'); this.close(); }
        else this.render();
        return;
      }
      case 'reset': {
        if (this.st.confirm !== 'reset') { this.st.confirm = 'reset'; this.render(); return; }
        this.st.confirm = null;
        this.hooks.reset();
        this.close();
        this.toast('Neues Spiel gestartet.', 'info');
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
    bus.on('built', (b: Building) => { audio.play('built'); this.toast(`${BUILDING_MAP[b.type].name} ist fertig!`, 'good'); });
    bus.on('event', (ev: ActiveEvent) => {
      const def = EVENT_MAP[ev.type];
      audio.play('event');
      this.toast(def.name, def.positive ? 'good' : 'warn', { label: 'Ansehen', act: 'open', arg: 'missions' });
    });
    bus.on('mainReady', () => audio.play('complete'));
    bus.on('achievement', (a: { name: string }) => { audio.play('complete'); this.toast(`Erfolg: ${a.name} (+1 % Tempo)`, 'good'); });
    bus.on('levelup', (e: { name: string; level: number }) => { audio.play('levelup'); this.toast(`${e.name} ist jetzt Stufe ${e.level}.`, 'info'); });
    bus.on('cycle', () => audio.play('machine'));
    bus.on('loaded', () => { bridge.placement = null; this.shownMoney = this.g.state.resources.money; this.applySettings(); this.render(); });
  }
}
