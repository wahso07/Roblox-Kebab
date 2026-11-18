import { BALANCE } from '../config/balance';
import { BUILDINGS, BUILDING_MAP, CATEGORY_NAMES } from '../config/buildings';
import { JOBS } from '../config/employees';
import { EVENT_MAP } from '../config/events';
import { FLOORS, expandCost } from '../config/floors';
import { ACHIEVEMENTS } from '../config/missions';
import { PERKS } from '../config/prestige';
import { BRANCH_NAMES, RESEARCH, RESEARCH_MAP } from '../config/research';
import { ITEM_IDS, RESOURCES } from '../config/resources';
import type { Game } from '../game/Game';
import type { Amounts, Building, BuildingCategory, ItemId, ResearchBranch, ResourceId } from '../game/types';
import { canUpgrade, isUnlocked } from '../buildings/buildings';
import { buildCost, canAfford, conveyorCost, elevatorCost, repairCost, upgradeCost } from '../economy/costs';
import { buyPrice, quoteSell, sellPrice } from '../economy/market';
import { hasTraining, hireCostFor, hireFee, isGoodFit, salaryOf, slotsFor, trainCost, xpForLevel, employeeProductivity } from '../employees/employees';
import { outageFixCost } from '../events/events';
import { currentMain, dailyProgress, mainProgress } from '../missions/missions';
import { fuelUse, powerOut, powerUse, speedMult, upkeepOf, visualStage } from '../production/levels';
import { elevatorCapacity, staffMult } from '../production/production';
import { canExpand, canPrestige, canUnlockFloor, prestigeGain } from '../progression/progression';
import { researchState } from '../research/research';
import { escapeHtml, fmt, fmtMoney, fmtRate, fmtTime, pct } from '../utils/format';
import { buildingThumb } from '../world/textures';
import { icon } from './icons';
import { HELP_TOPICS } from './help';

export type SheetKind = 'build' | 'staff' | 'research' | 'market' | 'missions' | 'menu' | 'overview' | 'stats'
  | 'building' | 'elevator' | 'floor' | 'expand' | 'settings' | 'prestige' | 'help';

export interface UIState {
  sheet: SheetKind | null;
  arg: number;
  buildCat: BuildingCategory | 'all';
  staffTab: 'team' | 'hire';
  branch: ResearchBranch;
  confirm: string | null;
  assignFor: number | null;
  exportCode: string;
  importError: string;
  placeTarget: { floor: number; slot: number } | null;
  helpTopic: number;
}

// ------------------------------------------------------------------ helpers
const thumbs = new Map<string, string>();
export function thumb(type: string, stage = 0): string {
  const k = type + stage;
  if (!thumbs.has(k)) thumbs.set(k, buildingThumb(type, stage, 2));
  return thumbs.get(k)!;
}

export const resIcon = (r: ResourceId, size = 14) => icon(r, size);
export const resName = (r: ResourceId) => RESOURCES[r].name;
const amount = (r: ResourceId, v: number) => (r === 'money' ? fmtMoney(v) : fmt(v));

export function costHtml(g: Game, cost: Amounts): string {
  const parts = (Object.entries(cost) as [ResourceId, number][]).filter(([, v]) => v > 0).map(([r, v]) => {
    const lack = (g.state.resources[r] ?? 0) < v;
    return `<span class="cost${lack ? ' lack' : ''}">${resIcon(r, 12)}${amount(r, v)}</span>`;
  });
  return parts.length ? `<span class="costs">${parts.join('')}</span>` : '<span class="costs muted">kostenlos</span>';
}

function btn(label: string, act: string, arg: string | number = '', opts: { disabled?: boolean; cls?: string } = {}): string {
  return `<button class="btn ${opts.cls ?? ''}" data-act="${act}" data-arg="${arg}"${opts.disabled ? ' disabled' : ''}>${label}</button>`;
}

function bar(v: number, cls = ''): string {
  return `<div class="bar ${cls}"><i style="width:${Math.max(0, Math.min(100, v * 100)).toFixed(1)}%"></i></div>`;
}

function tabs<T extends string>(items: [T, string][], current: T, act: string): string {
  return `<div class="tabs" role="tablist">${items.map(([id, label]) => `<button class="tab${id === current ? ' on' : ''}" data-act="${act}" data-arg="${id}">${label}</button>`).join('')}</div>`;
}

function tile(label: string, value: string, cls = ''): string {
  return `<div class="stat ${cls}"><span>${label}</span><b>${value}</b></div>`;
}

/** Visual recipe: [2 ore] → [1 metal] */
export function flowHtml(type: string, perSecond?: number): string {
  const d = BUILDING_MAP[type];
  if (!d.recipe) return '';
  const k = perSecond ?? 0;
  const side = (a: Amounts) => (Object.entries(a) as [ResourceId, number][])
    .map(([r, v]) => `<span class="fl-item" title="${resName(r)}">${resIcon(r, 18)}<b>${perSecond !== undefined ? fmt(v * k) : v}</b><small>${resName(r)}</small></span>`).join('');
  const inp = side(d.recipe.in);
  return `<div class="flow">${inp ? `${inp}<span class="fl-arrow">➜</span>` : ''}${side(d.recipe.out)}</div>${perSecond !== undefined ? '<p class="small muted center">pro Sekunde</p>' : ''}`;
}

const STATUS: Record<string, [string, string]> = {
  ok: ['Läuft', 'good'], constructing: ['Wird gebaut', 'info'], no_power: ['Braucht mehr Strom', 'warn'],
  no_input: ['Material fehlt', 'warn'], storage_full: ['Lager ist voll', 'warn'], broken: ['Kaputt', 'warn'],
  paused: ['Pausiert', 'info'], no_fuel: ['Kein Treibstoff', 'warn'], idle: ['Wartet', 'info'],
};
const STATUS_HELP: Record<string, string> = {
  no_power: 'Baue oder verbessere Generatoren, dann läuft alles wieder schnell.',
  no_input: 'Hier fehlen Rohstoffe. Baue mehr Zulieferer (z. B. Minen) oder kaufe im Markt.',
  storage_full: 'Verkaufe Waren (im Markt „Auto“ einschalten) oder baue eine Lagerhalle.',
  no_fuel: 'Baue eine Raffinerie für Treibstoff.',
  broken: 'Die Crew repariert es kostenlos, oder du zahlst für sofort.',
};

export function statusPill(b: Building): string {
  const [t, c] = STATUS[b.status] ?? ['?', 'info'];
  return `<span class="pill ${c}"><i class="dot"></i>${t}</span>`;
}

// ------------------------------------------------------------------ BUILD
function buildPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const cats: [BuildingCategory | 'all', string][] = [['all', 'Alle'], ...Object.entries(CATEGORY_NAMES) as [BuildingCategory, string][]];
  const target = ui.placeTarget;
  let html = `<p class="lead">${target ? `Was soll auf <b>Etage -${target.floor}</b> entstehen?` : 'Wähle ein Gebäude und tippe dann auf ein <b class="good">grünes Feld</b>.'}</p>`;
  html += tabs(cats, ui.buildCat, 'buildcat');
  html += '<div class="bgrid">';
  const locked = (id: string, min: number) => s.floors.length < min || !isUnlocked(g, id);
  const list = BUILDINGS.filter(b => ui.buildCat === 'all' || b.category === ui.buildCat)
    .sort((a, b) => Number(locked(a.id, a.minFloor)) - Number(locked(b.id, b.minFloor)) || a.minFloor - b.minFloor);
  for (const d of list) {
    const floorOk = s.floors.length >= d.minFloor;
    const resOk = isUnlocked(g, d.id);
    const cost = buildCost(s, d.id);
    const afford = canAfford(s, cost);
    const lock = !floorOk ? `ab Etage -${d.minFloor}` : !resOk ? `Forschung: ${RESEARCH_MAP[d.research!].name}` : '';
    const owned = s.buildings.filter(b => b.type === d.id).length;
    html += `<button class="btile${lock ? ' locked' : ''}${!lock && !afford ? ' poor' : ''}" data-act="pick" data-arg="${d.id}"${lock ? ' disabled' : ''}>
      ${owned ? `<span class="owned">${owned}×</span>` : ''}
      <span class="bt-img"><img class="pix s${d.size}" src="${thumb(d.id)}" alt=""></span>
      <span class="bt-name">${d.name}</span>
      <span class="bt-desc">${d.description}</span>
      ${lock ? `<span class="bt-lock">${icon('lock', 12)} ${lock}</span>` : `<span class="bt-cost">${costHtml(g, cost)}</span>`}
    </button>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ BUILDING
function buildingPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const b = s.buildings.find(x => x.uid === ui.arg);
  if (!b) return '<p class="empty">Dieses Gebäude gibt es nicht mehr.</p>';
  const d = BUILDING_MAP[b.type];
  const staff = g.staffMap.get(b.uid) ?? [];
  const slots = slotsFor(b.type);
  const maxLv = Math.min(d.maxLevel, BALANCE.maxBuildingLevel);
  let html = `<div class="hero">
      <div class="hero-img"><img class="pix s${d.size}" src="${thumb(b.type, visualStage(b.level))}" alt=""></div>
      <div class="hero-txt">${statusPill(b)}
        <div class="lvl">Stufe <b>${b.level}</b><span class="muted">/${maxLv}</span> · Etage -${b.floor}</div>
        ${b.buildLeft > 0 ? `${bar(1 - b.buildLeft / b.buildTotal)}<span class="small muted">noch ${fmtTime(b.buildLeft)}</span>`
          : d.recipe ? `<div class="small">Tempo <b>${pct(b.efficiency)}</b></div>${bar(b.progress, 'thin')}` : `<p class="small muted">${d.description}</p>`}
      </div></div>`;
  if (STATUS_HELP[b.status]) html += `<div class="note warn">${icon('warn', 14)}<span>${STATUS_HELP[b.status]}</span></div>`;

  if (b.broken) {
    html += `<div class="card row"><div class="grow"><b>Reparatur läuft</b><span class="small muted">Kostenlos fertig in ${fmtTime(b.repairLeft)}</span></div>
      ${btn(`Sofort<small>${fmtMoney(repairCost(b))}</small>`, 'repair', b.uid, { cls: 'sm', disabled: s.resources.money < repairCost(b) })}</div>`;
  }

  const staffHtml = (() => {
    let html = '';
  if (slots > 0) {
      html += `<h3>Personal <span class="muted">${staff.length}/${slots}</span></h3>`;
      if (!staff.length && b.buildLeft <= 0) html += `<p class="small muted">Ohne Personal läuft dieses Gebäude nur mit ${pct(g.mods.autoBase)}.</p>`;
      html += '<div class="people">';
      for (const e of staff) {
        html += `<div class="person"><span class="avatar" style="--c:${JOBS[e.job].color}"></span><span class="grow"><b>${escapeHtml(e.name)}</b>
          <span class="small muted">${JOBS[e.job].name} · Stufe ${e.level}${isGoodFit(e, b.type) ? '' : ' · <span class="warn">falscher Beruf</span>'}</span></span>
          <button class="iconbtn sm" data-act="unassign" data-arg="${e.id}" aria-label="Abziehen">${icon('close', 10)}</button></div>`;
      }
      html += '</div>';
      if (staff.length < slots) {
        const idle = s.employees.some(e => e.assigned == null && isGoodFit(e, b.type));
        const fee = hireCostFor(g, b.type);
        html += btn(idle ? `${icon('staff', 14)} Freie Person zuweisen` : `${icon('staff', 14)} Personal einstellen · ${fmtMoney(fee)}`, 'hirefor', b.uid,
          { cls: staff.length ? 'wide' : 'wide primary', disabled: !idle && (s.resources.money < fee || s.employees.length >= g.employeeCap) });
        if (!idle && s.employees.length >= g.employeeCap) html += '<p class="small warn">Kein Platz für mehr Personal: Grabe tiefer oder baue eine Personalunterkunft.</p>';
      }
    }

    return html;
  })();
  const needStaff = slots > 0 && staff.length < d.staff && b.buildLeft <= 0;
  if (needStaff) html += staffHtml;
  if (d.recipe) {
    const k = b.buildLeft > 0 ? undefined : (b.efficiency * speedMult(b.level)) / d.recipe.time;
    html += `<h3>Produktion</h3>${flowHtml(b.type, k)}`;
  }
  const facts: string[] = [];
  if (d.power > 0) facts.push(tile('Strom', `+${fmt(powerOut(d, b.level) * g.mods.power * staffMult(d, staff, g.mods.autoBase))}`, 'good'));
  if (d.power < 0) facts.push(tile('Strom', `-${fmt(powerUse(d, b.level))}`));
  if (d.fuel) facts.push(tile('Treibstoff', `-${fmt(fuelUse(d, b.level) * g.mods.fuelUse)}/s`));
  if (d.storage) facts.push(tile('Lager', `+${fmt(d.storage * b.level * g.mods.storage)}`, 'good'));
  if (d.employeeCap) facts.push(tile('Personal', `+${d.employeeCap * b.level}`, 'good'));
  if (d.xpBonus) facts.push(tile('Lerntempo', `+${pct(d.xpBonus * b.level)}`, 'good'));
  if (d.maintenance) facts.push(tile('Tempo Etage', `+${pct(Math.min(0.4, d.maintenance * b.level))}`, 'good'));
  facts.push(tile('Unterhalt', `${fmtMoney(upkeepOf(d, b.level))}/s`));
  html += `<div class="stats">${facts.join('')}</div>`;

  if (b.level < maxLv) {
    const up = canUpgrade(g, b);
    const next = b.level + 1;
    const gains: string[] = [];
    if (d.recipe) gains.push(`Tempo ${pct(speedMult(b.level))} → <b>${pct(speedMult(next))}</b>`);
    if (d.power > 0) gains.push(`Strom +${fmt(powerOut(d, b.level))} → <b>+${fmt(powerOut(d, next))}</b>`);
    if (d.storage) gains.push(`Lager <b>+${fmt(d.storage * g.mods.storage)}</b>`);
    if (d.employeeCap) gains.push(`<b>+${d.employeeCap}</b> Personalplätze`);
    if (next === 5 || next === 10) gains.push('<span class="good">neues Aussehen!</span>');
    html += `<div class="card upg"><div class="grow"><b>Auf Stufe ${next} verbessern</b><span class="small">${gains.join(' · ')}</span>${costHtml(g, upgradeCost(b))}</div>
      ${btn('Verbessern', 'upgrade', b.uid, { disabled: !up.ok, cls: 'primary' })}</div>`;
  } else html += '<div class="note good">Höchststufe erreicht.</div>';

  if (!needStaff) html += staffHtml;
  const conf = ui.confirm === `demolish:${b.uid}`;
  html += `<div class="actions">${b.buildLeft > 0 ? '' : btn(b.paused ? 'Fortsetzen' : 'Pausieren', 'pause', b.uid, { cls: 'ghost sm' })}
    ${btn(conf ? 'Wirklich abreißen?' : 'Abreißen', 'demolish', b.uid, { cls: conf ? 'danger sm' : 'ghost sm' })}</div>`;
  return html;
}

// ------------------------------------------------------------------ STAFF
function staffPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const salaries = s.employees.reduce((a, e) => a + salaryOf(e), 0) * g.mods.salary;
  const idle = s.employees.filter(e => e.assigned == null).length;
  let html = `<div class="stats">${tile('Personal', `${s.employees.length}/${g.employeeCap}`)}${tile('Ohne Job', String(idle), idle ? 'warn' : '')}${tile('Gehälter', `${fmtMoney(salaries)}/s`)}</div>`;
  if (ui.assignFor != null) {
    const e = s.employees.find(x => x.id === ui.assignFor);
    if (e) {
      html += `<h3>Wohin soll ${escapeHtml(e.name)}?</h3><div class="list">`;
      const options = s.buildings.filter(b => slotsFor(b.type) > 0).map(b => {
        const used = s.employees.filter(x => x.assigned === b.uid && x.id !== e.id).length;
        return { b, used, cap: slotsFor(b.type), fit: isGoodFit(e, b.type) };
      }).sort((a, c) => Number(c.fit) - Number(a.fit) || (a.used / a.cap) - (c.used / c.cap));
      if (!options.length) html += '<p class="empty">Noch kein Gebäude braucht Personal.</p>';
      for (const o of options) {
        const d = BUILDING_MAP[o.b.type];
        html += `<button class="card row pick" data-act="assignto" data-arg="${e.id}:${o.b.uid}"${o.used >= o.cap || e.assigned === o.b.uid ? ' disabled' : ''}>
          <img class="pix mini s${d.size}" src="${thumb(o.b.type)}" alt=""><span class="grow"><b>${d.name}</b><span class="small muted">Etage -${o.b.floor} · ${o.used}/${o.cap} besetzt</span>
          <span class="small">${o.fit ? '<span class="good">passt perfekt</span>' : '<span class="muted">nur halbe Wirkung</span>'}</span></span></button>`;
      }
      return html + `</div>${btn('Abbrechen', 'assigncancel', '', { cls: 'ghost wide' })}`;
    }
  }
  html += tabs<'team' | 'hire'>([['team', `Mein Team (${s.employees.length})`], ['hire', 'Bewerbungen']], ui.staffTab, 'stafftab');
  if (ui.staffTab === 'hire') {
    html += `<p class="lead small">Tipp: Am schnellsten geht's direkt im Gebäude mit „Personal einstellen“. Neue Bewerbungen in ${fmtTime(s.candidateTimer)}.</p><div class="list">`;
    for (const c of s.candidates) {
      const fee = hireFee(c);
      html += `<div class="card row"><span class="avatar" style="--c:${JOBS[c.job].color}"></span>
        <span class="grow"><b>${escapeHtml(c.name)}</b><span class="small muted">${JOBS[c.job].name} · Stufe ${c.level} · ${fmtMoney(salaryOf(c))}/s</span>
        <span class="small">${JOBS[c.job].desc}</span></span>
        ${btn(`Einstellen<small>${fmtMoney(fee)}</small>`, 'hire', c.id, { cls: 'sm', disabled: s.resources.money < fee || s.employees.length >= g.employeeCap })}</div>`;
    }
    return html + `</div>${btn(`Neue Bewerbungen · ${fmtMoney(BALANCE.hiring.refreshCost)}`, 'refreshcand', '', { cls: 'ghost wide', disabled: s.resources.money < BALANCE.hiring.refreshCost })}`;
  }
  if (!s.employees.length) return html + `<div class="empty">${icon('staff', 32)}<p>Noch niemand angestellt.</p><p class="small">Tippe auf ein Gebäude und dann auf <b>Personal einstellen</b>.</p></div>`;
  html += '<div class="list">';
  const training = hasTraining(g);
  for (const e of [...s.employees].sort((a, c) => Number(a.assigned != null) - Number(c.assigned != null))) {
    const b = e.assigned != null ? s.buildings.find(x => x.uid === e.assigned) : undefined;
    const maxed = e.level >= BALANCE.xp.maxLevel;
    const conf = ui.confirm === `dismiss:${e.id}`;
    html += `<div class="card row" data-key="e${e.id}"><span class="avatar" style="--c:${JOBS[e.job].color}"></span>
      <span class="grow"><b>${escapeHtml(e.name)}</b><span class="small muted">${JOBS[e.job].name} · Stufe ${e.level} · ${pct(employeeProductivity(e))} Leistung</span>
      <span class="small">${b ? `${BUILDING_MAP[b.type].name} <span class="muted">(Etage -${b.floor})</span>` : '<span class="warn">ohne Arbeitsplatz</span>'}</span>
      ${maxed ? '' : bar(e.xp / xpForLevel(e.level), 'xp thin')}</span>
      <span class="btncol">${btn(b ? 'Versetzen' : 'Zuweisen', 'assignpick', e.id, { cls: b ? 'ghost sm' : 'primary sm' })}
      ${training && !maxed ? btn(`Schulen<small>${fmtMoney(trainCost(e))}</small>`, 'train', e.id, { cls: 'ghost sm', disabled: s.resources.money < trainCost(e) }) : ''}
      ${btn(conf ? 'Sicher?' : 'Entlassen', 'dismiss', e.id, { cls: conf ? 'danger sm' : 'ghost sm' })}</span></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ RESEARCH
function researchPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const branches = Object.entries(BRANCH_NAMES) as [ResearchBranch, string][];
  let html = `<div class="rp-head card">${icon('rp', 28)}<div class="grow"><b class="big">${fmt(s.resources.rp)}</b><span class="small muted">Forschungspunkte${g.rates.rp > 0.005 ? ` · ${fmtRate(g.rates.rp)}` : ''}</span></div>
    <span class="small muted">${s.research.length}/${RESEARCH.length} erforscht</span></div>`;
  if (!s.buildings.some(b => b.type === 'research_lab')) html += '<div class="note">Forschungspunkte gibt es als Belohnung für Ziele. Ab Etage -4 erzeugen Forschungslabore sie dauerhaft.</div>';
  html += tabs(branches.map(([b, n]) => {
    const avail = RESEARCH.some(r => r.branch === b && researchState(g, r.id) === 'available' && canAfford(s, r.cost));
    return [b, `${n}${avail ? ' ●' : ''}`] as [ResearchBranch, string];
  }), ui.branch, 'branch');
  html += '<div class="tree">';
  for (const r of RESEARCH.filter(x => x.branch === ui.branch)) {
    const st = researchState(g, r.id);
    const afford = canAfford(s, r.cost);
    html += `<div class="node ${st}"><span class="node-dot">${st === 'done' ? icon('check', 14) : `T${r.tier}`}</span>
      <div class="card row grow"><span class="grow"><b>${r.name}</b><span class="small">${r.desc}</span>
      ${st === 'locked' ? `<span class="small muted">${icon('lock', 10)} Erst: ${r.requires.map(q => RESEARCH_MAP[q].name).join(', ')}</span>` : st === 'done' ? '<span class="small good">erforscht</span>' : costHtml(g, r.cost)}</span>
      ${st === 'available' ? btn('Erforschen', 'research', r.id, { disabled: !afford, cls: afford ? 'primary sm' : 'sm' }) : ''}</div></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ MARKET
export function finalProducts(g: Game): ItemId[] {
  const inputs = new Set<string>();
  for (const b of g.state.buildings) {
    const d = BUILDING_MAP[b.type];
    Object.keys(d.recipe?.in ?? {}).forEach(r => inputs.add(r));
    if (d.fuel) inputs.add('fuel');
  }
  return ITEM_IDS.filter(i => !inputs.has(i) && g.state.resources[i] >= 1);
}

function marketPanel(g: Game): string {
  const s = g.state;
  const finals = finalProducts(g);
  const finalValue = finals.reduce((a, r) => a + quoteSell(s, r, Math.floor(s.resources[r]), g.mods.sellPrice), 0);
  let html = `<div class="card sellall"><div class="grow"><b>Endprodukte verkaufen</b><span class="small muted">Verkauft alles, was keine deiner Maschinen weiterverarbeitet.</span></div>
    ${btn(`Verkaufen<small>${fmtMoney(finalValue)}</small>`, 'sellfinal', '', { cls: 'primary', disabled: finalValue < 1 })}</div>
    <p class="lead small">Mit <b>Auto</b> wird laufend alles über dem Vorrat verkauft. Viel auf einmal verkaufen drückt den Preis.</p><div class="list">`;
  let any = false;
  for (const r of ITEM_IDS) {
    const known = (s.stats.produced[r] ?? 0) > 0 || s.resources[r] >= 1;
    if (!known) continue;
    any = true;
    const price = sellPrice(s, r, g.mods.sellPrice);
    const trend = s.market[r].trend;
    const arrow = trend > 1.05 ? '<span class="good">▲</span>' : trend < 0.95 ? '<span class="warn">▼</span>' : '';
    const stock = Math.floor(s.resources[r]);
    const short = s.events.some(e => e.type === 'shortage' && e.item === r);
    const rule = s.autoSell[r];
    html += `<div class="mrow card${short ? ' hot' : ''}" data-key="m${r}">
      <div class="m-top">${resIcon(r, 22)}<span class="grow"><b>${resName(r)}</b>${short ? ' <span class="pill warn">Knapp: hoher Preis</span>' : ''}
        <span class="small muted">${fmt(stock)} / ${fmt(g.storageCap)} auf Lager</span></span>
        <span class="price">${fmtMoney(price)} ${arrow}</span></div>
      <div class="m-actions">
        <button class="switch${rule.on ? ' on' : ''}" data-act="autosell" data-arg="${r}" aria-pressed="${rule.on}"><i></i>Auto</button>
        ${rule.on ? `<span class="keep"><span class="small muted">Vorrat</span>${btn('−', 'keep', `${r}:-1`, { cls: 'ghost sq' })}<b>${fmt(rule.keep)}</b>${btn('+', 'keep', `${r}:1`, { cls: 'ghost sq' })}</span>` : '<span class="grow"></span>'}
        ${btn(`Verkaufen<small>${fmtMoney(quoteSell(s, r, stock, g.mods.sellPrice))}</small>`, 'sell', `${r}:all`, { cls: 'sm', disabled: stock < 1 })}
        ${RESOURCES[r].buyable && s.floors.length >= 2 ? btn(`10 kaufen<small>${fmtMoney(buyPrice(s, r) * 10)}</small>`, 'buy', `${r}:10`, { cls: 'ghost sm', disabled: s.resources.money < buyPrice(s, r) * 10 }) : ''}
      </div></div>`;
  }
  if (!any) html += `<div class="empty">${icon('market', 32)}<p>Noch nichts zu verkaufen.</p><p class="small">Baue eine Mine oder tippe auf die Felswand.</p></div>`;
  return html + '</div>';
}

// ------------------------------------------------------------------ MISSIONS
function eventCard(g: Game, ev: (typeof g.state.events)[number]): string {
  const def = EVENT_MAP[ev.type];
  const s = g.state;
  const item = ev.item as ItemId | undefined;
  let body = '';
  let action = '';
  switch (ev.type) {
    case 'power_outage': action = btn(`Reparieren<small>${fmtMoney(outageFixCost(g))}</small>`, 'event', `${ev.id}:fix`, { cls: 'sm', disabled: s.resources.money < outageFixCost(g) }); break;
    case 'delivery': body = `<b>${fmt(ev.amount ?? 0)} ${resIcon(item!, 12)} ${resName(item!)}</b>`; action = btn('Annehmen', 'event', `${ev.id}:accept`, { cls: 'primary sm' }); break;
    case 'special_order':
      body = `Liefere <b>${fmt(ev.amount ?? 0)} ${resIcon(item!, 12)} ${resName(item!)}</b> für <b class="good">${fmtMoney(ev.reward ?? 0)}</b>
        ${bar((ev.delivered ?? 0) / (ev.amount ?? 1))}<span class="small muted">${fmt(ev.delivered ?? 0)}/${fmt(ev.amount ?? 0)} geliefert · du hast ${fmt(s.resources[item!])}</span>`;
      action = btn('Liefern', 'event', `${ev.id}:deliver`, { cls: 'primary sm', disabled: s.resources[item!] < 1 });
      break;
    case 'shortage': body = `<b>${resName(item!)}</b> verkauft sich gerade 1,8× teurer.`; action = btn('Zum Markt', 'open', 'market', { cls: 'sm' }); break;
    case 'malfunction': case 'equipment_failure': {
      const b = s.buildings.find(x => x.uid === ev.target);
      if (b) { body = `<b>${BUILDING_MAP[b.type].name}</b> auf Etage -${b.floor}`; action = btn('Zeigen', 'locate', b.uid, { cls: 'sm' }); }
      break;
    }
  }
  return `<div class="card row event ${def.positive ? 'pos' : 'neg'}" data-key="ev${ev.id}"><div class="grow"><b>${def.name}</b>${ev.timeLeft > 0 && def.duration > 0 ? ` <span class="pill info">${fmtTime(ev.timeLeft)}</span>` : ''}
    <span class="small muted">${def.desc}</span>${body ? `<span class="small">${body}</span>` : ''}</div>
    <span class="btncol">${action}<button class="iconbtn sm" data-act="event" data-arg="${ev.id}:dismiss" aria-label="Schließen">${icon('close', 10)}</button></span></div>`;
}

function missionsPanel(g: Game): string {
  const s = g.state;
  const m = currentMain(s);
  const pr = mainProgress(s);
  let html = `<div class="card goal${s.mainClaimable ? ' ready' : ''}"><span class="goal-ic">${icon('missions', 22)}</span><div class="grow"><span class="label">Aktuelles Ziel</span><b>${m.text}</b>
    <span class="small muted">${m.hint}</span>${bar(pr.value / pr.target)}<span class="small">${fmt(pr.value)}/${fmt(pr.target)} · Belohnung ${costHtml(g, m.reward)}</span></div>
    ${btn('Abholen', 'claimmain', '', { disabled: !s.mainClaimable, cls: s.mainClaimable ? 'primary glow' : 'sm' })}</div>`;
  if (s.events.length) html += `<h3>Ereignisse</h3><div class="list">${s.events.map(e => eventCard(g, e)).join('')}</div>`;
  html += '<h3>Tagesaufträge</h3><div class="list">';
  s.daily.list.forEach((d, i) => {
    const prog = Math.min(d.goal.count, dailyProgress(s, d));
    const done = prog >= d.goal.count;
    html += `<div class="card row"><div class="grow"><b>${d.text}</b>${bar(prog / d.goal.count)}<span class="small">${fmt(prog)}/${fmt(d.goal.count)} · ${costHtml(g, d.reward)}</span></div>
      ${d.claimed ? `<span class="pill good">${icon('check', 12)} erledigt</span>` : btn('Abholen', 'claimdaily', i, { disabled: !done, cls: done ? 'primary sm' : 'sm' })}</div>`;
  });
  html += '</div>';
  if (!s.events.length) html += `<p class="small muted">Nächstes Ereignis in etwa ${fmtTime(s.nextEventIn)}.</p>`;
  html += `<h3>Erfolge <span class="muted">${s.achievements.length}/${ACHIEVEMENTS.length}</span></h3><p class="small muted">Jeder Erfolg gibt dauerhaft +1 % Tempo.</p><div class="ach">`;
  for (const a of ACHIEVEMENTS) {
    const got = s.achievements.includes(a.id);
    html += `<div class="achi${got ? ' got' : ''}">${icon('star', 16)}<span><b>${a.name}</b><span class="small">${a.desc}</span></span></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ MENU & OVERVIEW
function menuPanel(g: Game): string {
  const pr = canPrestige(g).ok;
  const t = (arg: string, ic: string, title: string, sub: string, hot = false) =>
    `<button class="mtile${hot ? ' hot' : ''}" data-act="open" data-arg="${arg}">${icon(ic, 26)}<b>${title}</b><span class="small muted">${sub}</span></button>`;
  return `<div class="mgrid">
    ${t('overview', 'overview', 'Fabrik-Übersicht', 'Strom, Aufzug, Probleme')}
    ${t('help', 'help', 'Anleitung', 'So funktioniert das Spiel')}
    ${t('stats', 'stats', 'Statistik', 'Einnahmen & Rekorde')}
    ${t('prestige', 'prestige', 'Neuaufbau', pr ? 'Jetzt verfügbar!' : 'Dauerhafte Boni', pr)}
    ${t('settings', 'gear', 'Einstellungen', 'Ton, Speichern, Export')}
  </div>`;
}

function overviewPanel(g: Game): string {
  const s = g.state;
  const p = g.power, l = g.logistics;
  let html = `<div class="card meter-card"><div class="mc-head">${icon('power', 18)}<b>Strom</b><span class="grow"></span><b class="${p.ratio < 1 ? 'warn' : 'good'}">${fmt(p.demand)} / ${fmt(p.supply)}</b></div>
    ${bar(p.supply > 0 ? Math.min(1, p.demand / Math.max(1e-9, p.supply)) : p.demand > 0 ? 1 : 0, p.ratio < 1 ? 'warn' : '')}
    <span class="small muted">${p.ratio < 1 ? `Zu wenig Strom: Maschinen laufen mit ${pct(p.ratio)}. Baue Generatoren!` : 'Genug Strom vorhanden.'}</span></div>
    <div class="card meter-card"><div class="mc-head">${icon('elevator', 18)}<b>Aufzug</b><span class="pill info">Stufe ${s.elevatorLevel}</span><span class="grow"></span><b class="${l.ratio < 1 ? 'warn' : 'good'}">${fmt(l.demand)} / ${fmt(l.cap)}/s</b></div>
    ${bar(l.cap > 0 ? Math.min(1, l.demand / l.cap) : 0, l.ratio < 1 ? 'warn' : '')}
    <span class="small muted">${s.floors.length < 2 ? 'Wichtig ab Etage -2: Alles von unten fährt mit dem Aufzug.' : l.ratio < 1 ? `Überlastet: Tiefe Etagen laufen mit ${pct(l.ratio)}.` : 'Der Aufzug schafft alles.'}</span>
    <div class="actions">${btn('Aufzug verbessern', 'open', 'elevator', { cls: 'sm' })}</div></div>`;
  const problems = s.buildings.filter(b => ['no_power', 'no_input', 'storage_full', 'broken', 'no_fuel'].includes(b.status));
  html += `<h3>Probleme ${problems.length ? `<span class="pill warn">${problems.length}</span>` : ''}</h3>`;
  if (problems.length) {
    html += '<div class="list">';
    for (const b of problems.slice(0, 10)) html += `<button class="card row pick" data-act="locate" data-arg="${b.uid}"><img class="pix mini s${BUILDING_MAP[b.type].size}" src="${thumb(b.type)}" alt=""><span class="grow"><b>${BUILDING_MAP[b.type].name}</b><span class="small muted">Etage -${b.floor}</span></span>${statusPill(b)}</button>`;
    html += '</div>';
  } else html += `<div class="note good">${icon('check', 14)}<span>Alles läuft rund.</span></div>`;
  html += `<h3>Automatisierung</h3><div class="stats">${tile('Ohne Personal', pct(g.mods.autoBase))}${tile('Reparatur', g.mods.autoRepair ? '25 s' : '90 s')}${tile('Förderband', `Stufe ${s.conveyorLevel}`)}</div>`;
  return html;
}

function statsPanel(g: Game): string {
  const s = g.state;
  const st = s.stats;
  const hist = st.history.length ? st.history : [0];
  const max = Math.max(1, ...hist);
  let html = `<h3>Einnahmen pro Minute</h3><div class="chart">${hist.map(v => `<i style="height:${Math.max(3, (v / max) * 100)}%"></i>`).join('')}</div>
    <div class="stats">${tile('Dieser Lauf', fmtMoney(st.runEarned))}${tile('Insgesamt', fmtMoney(st.totalEarned))}${tile('Spielzeit', fmtTime(st.playTime))}</div>
    <div class="stats">${tile('Etagen', `${s.floors.length}/${FLOORS.length}`)}${tile('Gebäude', String(s.buildings.length))}${tile('Personal', String(s.employees.length))}</div>
    <div class="stats">${tile('Forschung', `${s.research.length}/${RESEARCH.length}`)}${tile('Aufträge', String(st.ordersDone))}${tile('Tempo-Bonus', pct(g.mods.global))}</div><h3>Produziert</h3><div class="rlist card">`;
  for (const r of [...ITEM_IDS, 'rp'] as ResourceId[]) {
    const v = st.produced[r] ?? 0;
    if (v > 0) html += `<div class="rl">${resIcon(r, 16)}<span class="grow">${resName(r)}</span><b>${fmt(v)}</b><span class="small muted">${fmt(st.sold[r] ?? 0)} verkauft</span></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ small panels
function elevatorPanel(g: Game): string {
  const s = g.state;
  const l = g.logistics;
  return `<p class="lead">Alles, was unter Etage -1 hergestellt oder gebraucht wird, fährt mit dem Aufzug. Ist er überlastet, werden alle tiefen Etagen langsamer.</p>
    <div class="stats">${tile('Stufe', String(s.elevatorLevel))}${tile('Kapazität', `${fmt(l.cap)}/s`)}${tile('Bedarf', `${fmt(l.demand)}/s`, l.ratio < 1 ? 'warn' : '')}</div>
    ${bar(l.cap > 0 ? Math.min(1, l.demand / l.cap) : 0, l.ratio < 1 ? 'warn' : '')}
    <div class="card upg"><div class="grow"><b>Aufzug verbessern</b><span class="small">+${pct(BALANCE.elevator.capGrowth - 1)} Kapazität und schnellere Kabine</span>${costHtml(g, elevatorCost(s.elevatorLevel))}</div>
      ${btn('Verbessern', 'elevator', '', { cls: 'primary', disabled: !canAfford(s, elevatorCost(s.elevatorLevel)) || s.elevatorLevel >= BALANCE.elevator.maxLevel })}</div>
    <div class="card upg"><div class="grow"><b>Förderbänder · Stufe ${s.conveyorLevel}</b><span class="small">+20 % Transport und +4 % Tempo pro Stufe</span>
      ${s.floors.length < 2 ? '<span class="small muted">ab Etage -2</span>' : costHtml(g, conveyorCost(s.conveyorLevel))}</div>
      ${btn('Verbessern', 'conveyor', '', { disabled: s.floors.length < 2 || !canAfford(s, conveyorCost(s.conveyorLevel)) })}</div>
    <p class="small muted">Gesamtkapazität: ${fmt(elevatorCapacity(g))} Waren pro Sekunde.</p>`;
}

function floorPanel(g: Game): string {
  const s = g.state;
  const depth = s.floors.length + 1;
  const f = FLOORS[depth - 1];
  if (!f) return '<p class="empty">Du hast die tiefste Etage erreicht!</p>';
  const chk = canUnlockFloor(g);
  const news = BUILDINGS.filter(b => b.minFloor === depth);
  return `<p class="lead">${f.description}</p><h3>Neu auf dieser Etage</h3><div class="newrow">${news.map(b => `<span class="nb"><img class="pix s${b.size}" src="${thumb(b.id)}" alt=""><span class="small">${b.name}</span></span>`).join('') || '<span class="muted small">Mehr Platz für Produktion</span>'}</div>
    <div class="card upg"><div class="grow"><b>Etage -${depth} freigraben</b>${costHtml(g, f.unlockCost)}
    ${f.research && !s.research.includes(f.research) ? `<span class="small warn">${icon('lock', 10)} Braucht Forschung: ${RESEARCH_MAP[f.research].name}</span>` : ''}</div>
    ${btn('Graben', 'unlockfloor', '', { cls: 'primary', disabled: !chk.ok })}</div>`;
}

function expandPanel(g: Game, ui: UIState): string {
  const d = ui.arg;
  const fs = g.state.floors[d - 1];
  const f = FLOORS[d - 1];
  if (!fs) return '';
  const chk = canExpand(g, d);
  return `<p class="lead">Grabe weiter in den Fels, um mehr Bauplatz zu bekommen.</p>
    <div class="stats">${tile('Etage', `-${d}`)}${tile('Bauplätze', `${fs.slots}/${f.maxSlots}`)}</div>
    ${fs.slots < f.maxSlots ? `<div class="card upg"><div class="grow"><b>+1 Bauplatz</b>${costHtml(g, expandCost(d, fs.slots))}</div>${btn('Graben', 'expand', d, { cls: 'primary', disabled: !chk.ok })}</div>` : '<div class="note good">Vollständig ausgegraben.</div>'}
    <p class="small muted">Tipp: Ein Tipp auf die Felswand baut auch ein bisschen Erz ab.</p>`;
}

function settingsPanel(g: Game, ui: UIState): string {
  const st = g.state.settings;
  const sw = (key: string, label: string, on: boolean) => `<button class="switch big${on ? ' on' : ''}" data-act="setting" data-arg="${key}" aria-pressed="${on}"><i></i>${label}</button>`;
  const conf = ui.confirm === 'reset';
  return `<div class="list">${sw('sfx', 'Soundeffekte', st.sfx)}${sw('ambient', 'Hintergrund-Ambiente', st.ambient)}${sw('autosave', 'Automatisch speichern', st.autosave)}</div>
    <div class="actions">${btn('Jetzt speichern', 'savenow', '', { cls: 'primary sm' })}${btn('Tutorial neu starten', 'tutorialrestart', '', { cls: 'ghost sm' })}</div>
    <h3>Spielstand sichern</h3><p class="small muted">Kopiere den Code, um deinen Spielstand zu sichern oder auf ein anderes Gerät zu übertragen.</p>
    <textarea id="exportBox" readonly rows="3">${ui.exportCode}</textarea>
    <div class="actions">${btn('Code erstellen', 'export', '', { cls: 'ghost sm' })}${btn('Kopieren', 'copyexport', '', { cls: 'ghost sm', disabled: !ui.exportCode })}</div>
    <textarea id="importBox" rows="3" placeholder="Code hier einfügen (UE2:…)"></textarea>
    ${ui.importError ? `<div class="note warn">${escapeHtml(ui.importError)}</div>` : ''}
    <div class="actions">${btn('Spielstand laden', 'import', '', { cls: 'ghost sm' })}</div>
    <h3>Neu anfangen</h3><div class="actions">${btn(conf ? 'Wirklich alles löschen?' : 'Spiel zurücksetzen', 'reset', '', { cls: conf ? 'danger sm' : 'ghost sm' })}</div>
    <p class="small muted">Underground Empire v2.0</p>`;
}

function prestigePanel(g: Game, ui: UIState): string {
  const s = g.state;
  const pr = s.prestige;
  const gain = prestigeGain(g);
  const chk = canPrestige(g);
  const conf = ui.confirm === 'prestige';
  let html = `<p class="lead">Reiß alles ab und bau es stärker wieder auf. Du behältst <b>Baupläne</b>, dauerhafte Upgrades und Erfolge. Jeder Bauplan gibt für immer <b>+${pct(BALANCE.prestige.bonusPerBlueprint)} Tempo</b>.</p>
    <div class="stats">${tile('Baupläne', String(pr.blueprints))}${tile('Bonus', `+${pct(pr.totalBlueprints * BALANCE.prestige.bonusPerBlueprint)}`, 'good')}${tile('Neuaufbauten', String(pr.count))}</div>
    <div class="card upg"><div class="grow"><b>Jetzt neu aufbauen: +${gain} Baupläne</b><span class="small">${chk.ok ? 'Bereit!' : chk.reason}</span>${bar(Math.min(1, s.stats.runEarned / BALANCE.prestige.minRunEarned))}</div>
      ${btn(conf ? 'Wirklich?' : 'Neuaufbau', 'prestige', '', { cls: conf ? 'danger' : 'primary', disabled: !chk.ok })}</div>
    <h3>Dauerhafte Upgrades</h3><div class="list">`;
  for (const p of PERKS) {
    const lvl = pr.perks[p.id] ?? 0;
    const cost = p.cost(lvl);
    html += `<div class="card row"><div class="grow"><b>${p.name}</b> <span class="small muted">${lvl}/${p.maxLevel}</span><span class="small">${p.desc}</span></div>
      ${lvl >= p.maxLevel ? '<span class="pill good">max</span>' : btn(`${cost} BP`, 'perk', p.id, { cls: 'sm', disabled: pr.blueprints < cost })}</div>`;
  }
  return html + '</div>';
}

function helpPanel(_g: Game, ui: UIState): string {
  let html = '<p class="lead">Alles Wichtige auf einen Blick. Tippe auf ein Thema.</p><div class="list">';
  HELP_TOPICS.forEach((t, i) => {
    const open = ui.helpTopic === i;
    html += `<div class="hcard card${open ? ' open' : ''}"><button class="h-head" data-act="helptopic" data-arg="${i}">${icon(t.icon, 20)}<b class="grow">${t.title}</b><span class="chev">${open ? '−' : '+'}</span></button>
      ${open ? `<div class="h-body">${t.body}</div>` : ''}</div>`;
  });
  return html + `</div>${btn('Tutorial neu starten', 'tutorialrestart', '', { cls: 'ghost wide' })}`;
}

export const PANEL_TITLES: Record<SheetKind, string> = {
  build: 'Bauen', staff: 'Team', research: 'Forschung', market: 'Markt', missions: 'Aufträge', menu: 'Menü',
  overview: 'Fabrik-Übersicht', stats: 'Statistik', building: 'Gebäude', elevator: 'Aufzug & Transport',
  floor: 'Neue Etage', expand: 'Etage erweitern', settings: 'Einstellungen', prestige: 'Neuaufbau', help: 'Anleitung',
};

export function panelTitle(g: Game, ui: UIState): string {
  if (ui.sheet === 'building') {
    const b = g.state.buildings.find(x => x.uid === ui.arg);
    return b ? BUILDING_MAP[b.type].name : 'Gebäude';
  }
  if (ui.sheet === 'floor') {
    const f = FLOORS[g.state.floors.length];
    return f ? `Etage -${f.depth}: ${f.name}` : 'Neue Etage';
  }
  return ui.sheet ? PANEL_TITLES[ui.sheet] : '';
}

export function renderPanel(g: Game, ui: UIState): string {
  switch (ui.sheet) {
    case 'build': return buildPanel(g, ui);
    case 'staff': return staffPanel(g, ui);
    case 'research': return researchPanel(g, ui);
    case 'market': return marketPanel(g);
    case 'missions': return missionsPanel(g);
    case 'menu': return menuPanel(g);
    case 'overview': return overviewPanel(g);
    case 'stats': return statsPanel(g);
    case 'building': return buildingPanel(g, ui);
    case 'elevator': return elevatorPanel(g);
    case 'floor': return floorPanel(g);
    case 'expand': return expandPanel(g, ui);
    case 'settings': return settingsPanel(g, ui);
    case 'prestige': return prestigePanel(g, ui);
    case 'help': return helpPanel(g, ui);
    default: return '';
  }
}

/** Popover listing every stocked resource. */
export function stockHtml(g: Game): string {
  const s = g.state;
  const rows = ITEM_IDS.filter(r => (s.stats.produced[r] ?? 0) > 0 || s.resources[r] >= 1);
  if (!rows.length) return '<div class="pop-head"><b>Lager</b></div><p class="small muted">Dein Lager ist noch leer. Tippe auf die Felswand oder baue eine Mine.</p>';
  return `<div class="pop-head"><b>Lager</b><span class="small muted">max. ${fmt(g.storageCap)} je Ware</span></div>` + rows.map(r => {
    const v = s.resources[r];
    const full = v >= g.storageCap - 0.5;
    return `<div class="stock">${resIcon(r, 18)}<span class="grow"><span class="st-top"><span>${resName(r)}</span><b class="${full ? 'warn' : ''}">${fmt(v)}</b></span>${bar(v / g.storageCap, full ? 'warn thin' : 'thin')}</span>
      <span class="small rate ${g.rates[r] < -0.01 ? 'neg' : ''}">${fmtRate(g.rates[r])}</span></div>`;
  }).join('') + `<div class="actions">${btn('Zum Markt', 'open', 'market', { cls: 'sm wide' })}</div>`;
}
