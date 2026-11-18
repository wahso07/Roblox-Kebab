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
import { canUpgrade, demolishRefund, isUnlocked } from '../buildings/buildings';
import { buildCost, canAfford, conveyorCost, elevatorCost, repairCost, upgradeCost } from '../economy/costs';
import { buyPrice, quoteSell, sellPrice } from '../economy/market';
import { hasTraining, hireFee, isGoodFit, salaryOf, slotsFor, trainCost, xpForLevel, employeeProductivity } from '../employees/employees';
import { outageFixCost } from '../events/events';
import { currentMain, dailyProgress, mainProgress } from '../missions/missions';
import { fuelUse, powerOut, powerUse, speedMult, upkeepOf } from '../production/levels';
import { elevatorCapacity, staffMult } from '../production/production';
import { canExpand, canPrestige, canUnlockFloor, prestigeGain } from '../progression/progression';
import { researchState } from '../research/research';
import { escapeHtml, fmt, fmtMoney, fmtRate, fmtTime, pct } from '../utils/format';
import { buildingThumb } from '../world/textures';
import { icon } from './icons';

export type SheetKind = 'build' | 'staff' | 'research' | 'production' | 'market' | 'missions' | 'stats'
  | 'building' | 'elevator' | 'floor' | 'expand' | 'settings' | 'prestige';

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

function amount(r: ResourceId, v: number): string {
  return r === 'money' ? fmtMoney(v) : fmt(v);
}

export function costHtml(g: Game, cost: Amounts): string {
  const parts = (Object.entries(cost) as [ResourceId, number][]).filter(([, v]) => v > 0).map(([r, v]) => {
    const lack = (g.state.resources[r] ?? 0) < v;
    return `<span class="cost${lack ? ' lack' : ''}">${resIcon(r, 12)}${amount(r, v)}</span>`;
  });
  return parts.length ? `<span class="costs">${parts.join('')}</span>` : '<span class="costs muted">Free</span>';
}

function btn(label: string, act: string, arg: string | number = '', opts: { disabled?: boolean; cls?: string } = {}): string {
  return `<button class="btn ${opts.cls ?? ''}" data-act="${act}" data-arg="${arg}"${opts.disabled ? ' disabled' : ''}>${label}</button>`;
}

function bar(v: number, cls = ''): string {
  return `<div class="bar ${cls}"><i style="width:${Math.max(0, Math.min(100, v * 100)).toFixed(1)}%"></i></div>`;
}

function chips<T extends string>(items: [T, string][], current: T, act: string): string {
  return `<div class="chips">${items.map(([id, label]) => `<button class="chip${id === current ? ' on' : ''}" data-act="${act}" data-arg="${id}">${label}</button>`).join('')}</div>`;
}

function recipeText(type: string): string {
  const d = BUILDING_MAP[type];
  if (!d.recipe) return '';
  const side = (a: Amounts) => (Object.entries(a) as [ResourceId, number][]).map(([r, v]) => `${v}${resIcon(r, 12)}`).join(' ');
  const inp = side(d.recipe.in);
  return `<span class="recipe">${inp ? inp + ' → ' : ''}${side(d.recipe.out)} <span class="muted">/ ${d.recipe.time}s</span></span>`;
}

function powerText(type: string, level = 1): string {
  const d = BUILDING_MAP[type];
  if (d.power > 0) return `<span class="pw plus">${icon('power', 12)}+${fmt(powerOut(d, level))}</span>`;
  if (d.power < 0) return `<span class="pw">${icon('power', 12)}-${fmt(powerUse(d, level))}</span>`;
  return '';
}

const STATUS_TEXT: Record<string, [string, string]> = {
  ok: ['Running', 'good'], constructing: ['Under construction', 'info'], no_power: ['Not enough electricity', 'warn'],
  no_input: ['Missing input materials', 'warn'], storage_full: ['Storage full', 'warn'], broken: ['Broken down', 'warn'],
  paused: ['Paused', 'info'], no_fuel: ['Out of fuel', 'warn'], idle: ['Idle', 'info'],
};

export function statusPill(b: Building): string {
  const [t, c] = STATUS_TEXT[b.status] ?? ['?', 'info'];
  return `<span class="pill ${c}">${t}</span>`;
}

// ------------------------------------------------------------------ BUILD
function buildPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const cats: [BuildingCategory | 'all', string][] = [['all', 'All'], ...Object.entries(CATEGORY_NAMES) as [BuildingCategory, string][]];
  const target = ui.placeTarget;
  let html = '';
  if (target) html += `<p class="hint">Choose a building for floor -${target.floor}, slot ${target.slot + 1}.</p>`;
  html += chips(cats, ui.buildCat, 'buildcat');
  html += '<div class="cards">';
  const list = BUILDINGS.filter(b => ui.buildCat === 'all' || b.category === ui.buildCat);
  for (const d of list) {
    const unlockedR = isUnlocked(g, d.id);
    const floorOk = s.floors.length >= d.minFloor;
    const cost = buildCost(s, d.id);
    const afford = canAfford(s, cost);
    let lock = '';
    if (!floorOk) lock = `Unlock floor -${d.minFloor}`;
    else if (!unlockedR) lock = `Research: ${RESEARCH_MAP[d.research!].name}`;
    const owned = s.buildings.filter(b => b.type === d.id).length;
    html += `<button class="card bcard${lock ? ' locked' : ''}" data-act="pick" data-arg="${d.id}"${lock ? ' disabled' : ''}>
      <img class="thumb s${d.size}" src="${thumb(d.id)}" alt="">
      <span class="cbody">
        <span class="ctitle">${d.name}${owned ? ` <span class="muted">×${owned}</span>` : ''}</span>
        <span class="cdesc">${d.description}</span>
        <span class="cmeta">${powerText(d.id)} ${recipeText(d.id)} <span class="tag">Floor -${d.minFloor}+</span>${d.size === 2 ? '<span class="tag">2 slots</span>' : ''}</span>
        ${lock ? `<span class="lockline">${icon('lock', 12)} ${lock}</span>` : `<span class="cmeta">${costHtml(g, cost)}${afford ? '' : '<span class="muted small"> not enough</span>'}</span>`}
      </span></button>`;
  }
  html += '</div>';
  return html;
}

// ------------------------------------------------------------------ STAFF
function staffPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const salaries = s.employees.reduce((a, e) => a + salaryOf(e), 0) * g.mods.salary;
  const idle = s.employees.filter(e => e.assigned == null).length;
  let html = `<div class="kv3">
    <div><span>Employees</span><b>${s.employees.length}/${g.employeeCap}</b></div>
    <div><span>Idle</span><b>${idle}</b></div>
    <div><span>Salaries</span><b>${fmtMoney(salaries)}/s</b></div></div>`;
  if (ui.assignFor != null) {
    const e = s.employees.find(x => x.id === ui.assignFor);
    if (e) {
      html += `<h3>Assign ${escapeHtml(e.name)} (${JOBS[e.job].name})</h3><div class="list">`;
      const options = s.buildings.filter(b => slotsFor(b.type) > 0).map(b => {
        const used = s.employees.filter(x => x.assigned === b.uid && x.id !== e.id).length;
        return { b, used, cap: slotsFor(b.type), fit: isGoodFit(e, b.type) };
      }).sort((a, c) => Number(c.fit) - Number(a.fit) || (a.used / a.cap) - (c.used / c.cap));
      if (!options.length) html += '<p class="muted">No buildings need staff yet.</p>';
      for (const o of options) {
        const d = BUILDING_MAP[o.b.type];
        html += `<div class="row"><img class="thumb mini s${d.size}" src="${thumb(o.b.type)}" alt="">
          <span class="grow"><b>${d.name}</b> <span class="muted">-${o.b.floor} · Lv ${o.b.level}</span><br>
          <span class="small">${o.used}/${o.cap} staff ${o.fit ? '<span class="good">· good fit</span>' : '<span class="muted">· 50% effect</span>'}</span></span>
          ${btn(e.assigned === o.b.uid ? 'Here' : 'Assign', 'assignto', `${e.id}:${o.b.uid}`, { disabled: o.used >= o.cap || e.assigned === o.b.uid })}</div>`;
      }
      html += `</div>${btn('Cancel', 'assigncancel', '', { cls: 'ghost wide' })}`;
      return html;
    }
  }
  html += chips<'team' | 'hire'>([['team', `Team (${s.employees.length})`], ['hire', 'Hire']], ui.staffTab, 'stafftab');
  if (ui.staffTab === 'hire') {
    html += `<p class="hint">Unstaffed buildings run at ${pct(g.mods.autoBase)}. Matching jobs give full effect; other jobs give 50%. New candidates in ${fmtTime(s.candidateTimer)}.</p><div class="list">`;
    for (const c of s.candidates) {
      const fee = hireFee(c);
      html += `<div class="row emp"><span class="avatar" style="--c:${JOBS[c.job].color}"></span>
        <span class="grow"><b>${escapeHtml(c.name)}</b> <span class="muted">${JOBS[c.job].name} · Lv ${c.level}</span><br>
        <span class="small">${fmtMoney(salaryOf(c))}/s salary · ${pct(employeeProductivity(c))} productivity</span><br>
        <span class="small muted">${JOBS[c.job].desc}</span></span>
        ${btn(`Hire<br><small>${fmtMoney(fee)}</small>`, 'hire', c.id, { disabled: s.resources.money < fee || s.employees.length >= g.employeeCap })}</div>`;
    }
    html += `</div>${btn(`New candidates now · ${fmtMoney(BALANCE.hiring.refreshCost)}`, 'refreshcand', '', { cls: 'ghost wide', disabled: s.resources.money < BALANCE.hiring.refreshCost })}`;
    if (s.employees.length >= g.employeeCap) html += '<p class="hint warn">Capacity reached. Build Employee Quarters on floor -4 to hire more.</p>';
    return html;
  }
  if (!s.employees.length) return html + '<p class="empty">No employees yet. Open <b>Hire</b> to recruit your first worker.</p>';
  html += '<div class="list">';
  const training = hasTraining(g);
  for (const e of s.employees) {
    const b = e.assigned != null ? s.buildings.find(x => x.uid === e.assigned) : undefined;
    const where = b ? `${BUILDING_MAP[b.type].name} <span class="muted">-${b.floor}</span>` : '<span class="warn">Idle</span>';
    const maxed = e.level >= BALANCE.xp.maxLevel;
    const conf = ui.confirm === `dismiss:${e.id}`;
    html += `<div class="row emp" data-key="e${e.id}"><span class="avatar" style="--c:${JOBS[e.job].color}"></span>
      <span class="grow"><b>${escapeHtml(e.name)}</b> <span class="muted">${JOBS[e.job].name} · Lv ${e.level}</span><br>
      <span class="small">${where} · ${fmtMoney(salaryOf(e) * g.mods.salary)}/s</span>
      ${maxed ? '<span class="small good"> · max level</span>' : bar(e.xp / xpForLevel(e.level), 'xp')}</span>
      <span class="btncol">${btn(b ? 'Move' : 'Assign', 'assignpick', e.id, { cls: b ? 'ghost' : '' })}
      ${training && !maxed ? btn(`Train ${fmtMoney(trainCost(e))}`, 'train', e.id, { cls: 'ghost', disabled: s.resources.money < trainCost(e) }) : ''}
      ${b ? btn('Unassign', 'unassign', e.id, { cls: 'ghost' }) : ''}
      ${btn(conf ? 'Confirm' : 'Dismiss', 'dismiss', e.id, { cls: conf ? 'danger' : 'ghost' })}</span></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ RESEARCH
function researchPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const branches = Object.entries(BRANCH_NAMES) as [ResearchBranch, string][];
  const done = (b: ResearchBranch) => RESEARCH.filter(r => r.branch === b && s.research.includes(r.id)).length;
  let html = `<div class="kv3"><div><span>Research points</span><b>${icon('rp', 12)} ${fmt(s.resources.rp)}</b></div>
    <div><span>Rate</span><b>${fmtRate(g.rates.rp)}</b></div><div><span>Completed</span><b>${s.research.length}/${RESEARCH.length}</b></div></div>`;
  if (!s.buildings.some(b => b.type === 'research_lab')) {
    html += '<p class="hint">Research points come from mission rewards and, later, Research Laboratories on floor -4 (data from Offices).</p>';
  }
  html += chips(branches.map(([b, n]) => [b, `${n} ${done(b)}/${RESEARCH.filter(r => r.branch === b).length}`] as [ResearchBranch, string]), ui.branch, 'branch');
  html += '<div class="list">';
  for (const r of RESEARCH.filter(x => x.branch === ui.branch)) {
    const st = researchState(g, r.id);
    const afford = canAfford(s, r.cost);
    html += `<div class="row research ${st}"><span class="tier">T${r.tier}</span><span class="grow"><b>${r.name}</b><br>
      <span class="small">${r.desc}</span><br>
      ${st === 'locked' ? `<span class="small muted">Requires: ${r.requires.map(q => RESEARCH_MAP[q].name).join(', ')}</span>` : st === 'done' ? '<span class="small good">Completed</span>' : costHtml(g, r.cost)}</span>
      ${st === 'available' ? btn('Research', 'research', r.id, { disabled: !afford }) : ''}</div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ PRODUCTION
function productionPanel(g: Game): string {
  const s = g.state;
  const p = g.power, l = g.logistics;
  let html = `<h3>${icon('power', 14)} Electricity</h3>
    <div class="meter"><span>${fmt(p.demand)} used / ${fmt(p.supply)} available</span>${bar(p.supply > 0 ? Math.min(1, p.demand / Math.max(1e-9, p.supply)) : p.demand > 0 ? 1 : 0, p.ratio < 1 ? 'warn' : 'good')}</div>
    ${p.ratio < 1 ? `<p class="hint warn">Machines run at ${pct(p.ratio)} speed. Build or upgrade generators.</p>` : ''}
    <h3>${icon('elevator', 14)} Logistics</h3>
    <div class="meter"><span>Elevator ${fmt(l.demand)}/s needed · ${fmt(l.cap)}/s capacity</span>${bar(l.cap > 0 ? Math.min(1, l.demand / l.cap) : 0, l.ratio < 1 ? 'warn' : 'good')}</div>
    ${l.ratio < 1 ? `<p class="hint warn">Floors below -1 run at ${pct(l.ratio)}: transport is the bottleneck.</p>` : ''}
    <div class="row"><span class="grow"><b>Elevator Lv ${s.elevatorLevel}</b><br><span class="small">${fmt(elevatorCapacity(g))} items/s between floors</span><br>${costHtml(g, elevatorCost(s.elevatorLevel))}</span>
      ${btn('Upgrade', 'elevator', '', { disabled: !canAfford(s, elevatorCost(s.elevatorLevel)) || s.elevatorLevel >= BALANCE.elevator.maxLevel })}</div>
    <div class="row"><span class="grow"><b>Conveyor belts Lv ${s.conveyorLevel}</b><br><span class="small">+${pct(BALANCE.conveyor.logisticsBonus)} transport and +${pct(BALANCE.conveyor.speedBonus)} speed per level</span><br>
      ${s.floors.length < 2 ? '<span class="small muted">Requires floor -2</span>' : costHtml(g, conveyorCost(s.conveyorLevel))}</span>
      ${btn('Upgrade', 'conveyor', '', { disabled: s.floors.length < 2 || !canAfford(s, conveyorCost(s.conveyorLevel)) || s.conveyorLevel >= BALANCE.conveyor.maxLevel })}</div>
    <h3>Automation</h3>
    <div class="kv3"><div><span>Unstaffed machines</span><b>${pct(g.mods.autoBase)}</b></div>
      <div><span>Auto-sell</span><b class="${g.mods.autoSell ? 'good' : 'muted'}">${g.mods.autoSell ? 'Ready' : 'Locked'}</b></div>
      <div><span>Self-repair</span><b class="${g.mods.autoRepair ? 'good' : 'muted'}">${g.mods.autoRepair ? 'On' : 'Locked'}</b></div></div>
    <p class="hint">Automation research raises unstaffed efficiency, sells surplus automatically and repairs machines on its own.</p>
    <h3>Resources <span class="muted small">storage limit ${fmt(g.storageCap)} each</span></h3><div class="rtable">`;
  for (const r of ITEM_IDS) {
    if ((s.stats.produced[r] ?? 0) === 0 && s.resources[r] < 1) continue;
    const full = s.resources[r] >= g.storageCap - 0.5;
    html += `<div class="rrow">${resIcon(r)}<span class="grow">${resName(r)}</span><span class="${full ? 'warn' : ''}">${fmt(s.resources[r])}</span><span class="rate ${g.rates[r] < -0.01 ? 'neg' : ''}">${fmtRate(g.rates[r])}</span></div>`;
  }
  html += '</div><h3>Facilities</h3><div class="list">';
  const problems = s.buildings.filter(b => ['no_power', 'no_input', 'storage_full', 'broken', 'no_fuel'].includes(b.status));
  if (problems.length) {
    for (const b of problems.slice(0, 12)) {
      html += `<div class="row"><img class="thumb mini s${BUILDING_MAP[b.type].size}" src="${thumb(b.type)}" alt=""><span class="grow"><b>${BUILDING_MAP[b.type].name}</b> <span class="muted">-${b.floor}</span><br>${statusPill(b)}</span>${btn('Show', 'locate', b.uid, { cls: 'ghost' })}</div>`;
    }
  } else html += '<p class="muted small">All facilities are running without problems.</p>';
  const groups = new Map<string, Building[]>();
  for (const b of s.buildings) groups.set(b.type, [...(groups.get(b.type) ?? []), b]);
  html += '</div><div class="rtable">';
  for (const [type, list] of groups) {
    const eff = list.reduce((a, b) => a + (b.buildLeft > 0 ? 0 : b.efficiency), 0) / list.length;
    html += `<div class="rrow"><img class="thumb tiny s${BUILDING_MAP[type].size}" src="${thumb(type)}" alt=""><span class="grow">${BUILDING_MAP[type].name} ×${list.length}</span><span class="muted">${BUILDING_MAP[type].recipe ? 'eff ' + pct(eff) : ''}</span></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ MARKET
function marketPanel(g: Game): string {
  const s = g.state;
  let html = `<p class="hint">Prices drop when you sell a lot at once and recover over time. Watch the trend.</p>`;
  if (!g.mods.autoSell) html += `<p class="hint">Research <b>Market Automation</b> to sell surplus automatically.</p>`;
  html += '<div class="list">';
  for (const r of ITEM_IDS) {
    const known = (s.stats.produced[r] ?? 0) > 0 || s.resources[r] >= 1;
    if (!known && !(RESOURCES[r].buyable && s.floors.length >= 2)) continue;
    const price = sellPrice(s, r, g.mods.sellPrice);
    const trend = s.market[r].trend;
    const arrow = trend > 1.05 ? '<span class="good">▲</span>' : trend < 0.95 ? '<span class="warn">▼</span>' : '<span class="muted">■</span>';
    const stock = Math.floor(s.resources[r]);
    const short = s.events.some(e => e.type === 'shortage' && e.item === r);
    const rule = s.autoSell[r];
    html += `<div class="mrow${short ? ' hot' : ''}" data-key="m${r}">
      <div class="mhead">${resIcon(r, 16)}<b>${resName(r)}</b>${short ? '<span class="pill warn">Shortage!</span>' : ''}<span class="grow"></span>
        <span class="price">${fmtMoney(price)} ${arrow}</span></div>
      <div class="msub"><span>Stock ${fmt(stock)}/${fmt(g.storageCap)}</span><span class="muted">${fmtRate(g.rates[r])}</span></div>
      <div class="mbtns">
        ${btn('Sell 10', 'sell', `${r}:10`, { disabled: stock < 10 })}
        ${btn(`Sell all<br><small>${fmtMoney(quoteSell(s, r, stock, g.mods.sellPrice))}</small>`, 'sell', `${r}:all`, { disabled: stock < 1 })}
        ${RESOURCES[r].buyable ? btn(`Buy 10<br><small>${fmtMoney(buyPrice(s, r) * 10)}</small>`, 'buy', `${r}:10`, { cls: 'ghost', disabled: s.resources.money < buyPrice(s, r) * 10 }) : ''}
      </div>
      ${g.mods.autoSell ? `<div class="auto"><button class="toggle${rule.on ? ' on' : ''}" data-act="autosell" data-arg="${r}">Auto-sell ${rule.on ? 'ON' : 'OFF'}</button>
        <span class="small">keep</span>${btn('−', 'keep', `${r}:-1`, { cls: 'ghost sq' })}<b class="keep">${fmt(rule.keep)}</b>${btn('+', 'keep', `${r}:1`, { cls: 'ghost sq' })}</div>` : ''}
    </div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ MISSIONS
function eventCard(g: Game, ev: (typeof g.state.events)[number]): string {
  const def = EVENT_MAP[ev.type];
  const s = g.state;
  let body = `<span class="small">${def.desc}</span>`;
  let action = '';
  const item = ev.item as ItemId | undefined;
  switch (ev.type) {
    case 'power_outage': action = btn(`Emergency fix<br><small>${fmtMoney(outageFixCost(g))}</small>`, 'event', `${ev.id}:fix`, { disabled: s.resources.money < outageFixCost(g) }); break;
    case 'delivery': body += `<br><b>${fmt(ev.amount ?? 0)} ${resIcon(item!, 12)} ${resName(item!)}</b>`; action = btn('Accept', 'event', `${ev.id}:accept`); break;
    case 'special_order':
      body += `<br><b>Deliver ${fmt(ev.amount ?? 0)} ${resIcon(item!, 12)} ${resName(item!)}</b> for <b class="good">${fmtMoney(ev.reward ?? 0)}</b>
        ${bar((ev.delivered ?? 0) / (ev.amount ?? 1))}<span class="small">${fmt(ev.delivered ?? 0)}/${fmt(ev.amount ?? 0)} delivered · you have ${fmt(s.resources[item!])}</span>`;
      action = btn('Deliver', 'event', `${ev.id}:deliver`, { disabled: s.resources[item!] < 1 });
      break;
    case 'shortage': body += `<br><b>${resName(item!)}</b> sells for 1.8× the price.`; action = btn('Market', 'open', 'market', { cls: 'ghost' }); break;
    case 'malfunction': case 'equipment_failure': {
      const b = s.buildings.find(x => x.uid === ev.target);
      if (b) { body += `<br><b>${BUILDING_MAP[b.type].name}</b> on floor -${b.floor}`; action = btn('Show', 'locate', b.uid, { cls: 'ghost' }); }
      break;
    }
  }
  return `<div class="row event ${def.positive ? 'pos' : 'neg'}" data-key="ev${ev.id}"><span class="grow"><b>${def.name}</b>${ev.timeLeft > 0 && def.duration > 0 ? ` <span class="muted small">${fmtTime(ev.timeLeft)}</span>` : ''}<br>${body}</span>
    <span class="btncol">${action}${btn('Dismiss', 'event', `${ev.id}:dismiss`, { cls: 'ghost' })}</span></div>`;
}

function missionsPanel(g: Game): string {
  const s = g.state;
  const m = currentMain(s);
  const pr = mainProgress(s);
  let html = `<h3>${icon('missions', 14)} Current objective</h3><div class="row main"><span class="grow"><b>${m.text}</b><br><span class="small">${m.hint}</span>
    ${bar(pr.value / pr.target)}<span class="small">${fmt(pr.value)}/${fmt(pr.target)} · Reward ${costHtml(g, m.reward)}</span></span>
    ${btn('Claim', 'claimmain', '', { disabled: !s.mainClaimable, cls: s.mainClaimable ? 'glow' : '' })}</div>`;
  html += `<h3>Events</h3>`;
  html += s.events.length ? s.events.map(e => eventCard(g, e)).join('') : `<p class="muted small">No active events. Next one in about ${fmtTime(s.nextEventIn)}.</p>`;
  html += '<h3>Daily missions</h3>';
  s.daily.list.forEach((d, i) => {
    const prog = Math.min(d.goal.count, dailyProgress(s, d));
    const done = prog >= d.goal.count;
    html += `<div class="row"><span class="grow"><b>${d.text}</b>${bar(prog / d.goal.count)}<span class="small">${fmt(prog)}/${fmt(d.goal.count)} · ${costHtml(g, d.reward)}</span></span>
      ${d.claimed ? '<span class="pill good">Done</span>' : btn('Claim', 'claimdaily', i, { disabled: !done })}</div>`;
  });
  html += `<h3>Achievements <span class="muted small">${s.achievements.length}/${ACHIEVEMENTS.length} · each +1% production, kept forever</span></h3><div class="ach">`;
  for (const a of ACHIEVEMENTS) {
    const got = s.achievements.includes(a.id);
    html += `<div class="achi${got ? ' got' : ''}">${icon('star', 14)}<span><b>${a.name}</b><br><span class="small">${a.desc}</span></span></div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ STATS
function statsPanel(g: Game): string {
  const s = g.state;
  const st = s.stats;
  const hist = st.history.length ? st.history : [0];
  const max = Math.max(1, ...hist);
  let html = `<h3>Income per minute <span class="muted small">last ${hist.length} min</span></h3><div class="chart">${hist.map(v => `<i style="height:${Math.max(2, (v / max) * 100)}%" title="${fmtMoney(v)}"></i>`).join('')}</div>
    <div class="kv3"><div><span>Now</span><b>${fmtMoney(g.rates.money)}/s</b></div><div><span>Best minute</span><b>${fmtMoney(max)}</b></div><div><span>Upkeep+salaries</span><b>${fmtMoney(g.upkeepPerSecond() + s.employees.reduce((a, e) => a + salaryOf(e), 0) * g.mods.salary)}/s</b></div></div>
    <div class="rtable">
      <div class="rrow"><span class="grow">Earned this run</span><b>${fmtMoney(st.runEarned)}</b></div>
      <div class="rrow"><span class="grow">Earned in total</span><b>${fmtMoney(st.totalEarned)}</b></div>
      <div class="rrow"><span class="grow">Play time</span><b>${fmtTime(st.playTime)}</b></div>
      <div class="rrow"><span class="grow">Floors</span><b>${s.floors.length}/${FLOORS.length}</b></div>
      <div class="rrow"><span class="grow">Buildings</span><b>${s.buildings.length}</b></div>
      <div class="rrow"><span class="grow">Employees</span><b>${s.employees.length}</b></div>
      <div class="rrow"><span class="grow">Research</span><b>${s.research.length}/${RESEARCH.length}</b></div>
      <div class="rrow"><span class="grow">Upgrades performed</span><b>${fmt(st.upgrades)}</b></div>
      <div class="rrow"><span class="grow">Special orders completed</span><b>${st.ordersDone}</b></div>
      <div class="rrow"><span class="grow">Global production bonus</span><b>${pct(g.mods.global)}</b></div>
    </div><h3>Produced (this run)</h3><div class="rtable">`;
  for (const r of [...ITEM_IDS, 'rp'] as ResourceId[]) {
    const v = st.produced[r] ?? 0;
    if (v > 0) html += `<div class="rrow">${resIcon(r)}<span class="grow">${resName(r)}</span><b>${fmt(v)}</b><span class="muted small">sold ${fmt(st.sold[r] ?? 0)}</span></div>`;
  }
  html += `</div><h3>Reconstruction</h3><p class="small">${s.prestige.count} reconstructions · ${s.prestige.totalBlueprints} blueprints earned (+${pct(s.prestige.totalBlueprints * BALANCE.prestige.bonusPerBlueprint)} production)</p>
    ${btn('Open Reconstruction', 'open', 'prestige', { cls: 'wide' })}`;
  return html;
}

// ------------------------------------------------------------------ BUILDING
function buildingPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const b = s.buildings.find(x => x.uid === ui.arg);
  if (!b) return '<p class="empty">This building no longer exists.</p>';
  const d = BUILDING_MAP[b.type];
  const staff = g.staffMap.get(b.uid) ?? [];
  const slots = slotsFor(b.type);
  let html = `<div class="bhead"><img class="thumb big s${d.size}" src="${thumb(b.type, b.level >= 10 ? 2 : b.level >= 5 ? 1 : 0)}" alt="">
    <span class="grow"><span class="small muted">Floor -${b.floor} · ${CATEGORY_NAMES[d.category]}</span><br>${statusPill(b)}
    ${b.buildLeft > 0 ? `${bar(1 - b.buildLeft / b.buildTotal)}<span class="small">${fmtTime(b.buildLeft)} left</span>` : d.recipe ? `<br><span class="small">Efficiency <b>${pct(b.efficiency)}</b></span>${bar(b.progress, 'thin')}` : ''}</span></div>
    <p class="small">${d.description}</p>`;
  // Production numbers
  const rows: string[] = [];
  if (d.recipe) {
    const k = (b.efficiency * speedMult(b.level)) / d.recipe.time;
    for (const [r, v] of Object.entries(d.recipe.in) as [ResourceId, number][]) rows.push(`<div class="rrow">${resIcon(r)}<span class="grow">Consumes ${resName(r)}</span><span class="rate neg">-${fmt(v * k)}/s</span></div>`);
    for (const [r, v] of Object.entries(d.recipe.out) as [ResourceId, number][]) rows.push(`<div class="rrow">${resIcon(r)}<span class="grow">Produces ${resName(r)}</span><span class="rate">+${fmt(v * k)}/s</span></div>`);
    rows.push(`<div class="rrow"><span class="grow">Cycle time</span><span>${(d.recipe.time / speedMult(b.level)).toFixed(1)}s at 100%</span></div>`);
    rows.push(`<div class="rrow"><span class="grow">Produced in total</span><span>${fmt(b.produced)}</span></div>`);
  }
  if (d.power > 0) rows.push(`<div class="rrow">${icon('power', 14)}<span class="grow">Generates electricity</span><span class="rate">+${fmt(powerOut(d, b.level) * g.mods.power * staffMult(d, staff, g.mods.autoBase))}</span></div>`);
  if (d.power < 0) rows.push(`<div class="rrow">${icon('power', 14)}<span class="grow">Electricity use</span><span class="rate neg">-${fmt(powerUse(d, b.level))}</span></div>`);
  if (d.fuel) rows.push(`<div class="rrow">${resIcon('fuel')}<span class="grow">Burns fuel</span><span class="rate neg">-${fmt(fuelUse(d, b.level) * g.mods.fuelUse)}/s</span></div>`);
  if (d.storage) rows.push(`<div class="rrow"><span class="grow">Adds storage per material</span><span>+${fmt(d.storage * b.level * g.mods.storage)}</span></div>`);
  if (d.employeeCap) rows.push(`<div class="rrow">${icon('staff', 14)}<span class="grow">Employee capacity</span><span>+${d.employeeCap * b.level}</span></div>`);
  if (d.xpBonus) rows.push(`<div class="rrow"><span class="grow">Experience bonus</span><span>+${pct(d.xpBonus * b.level)}</span></div>`);
  if (d.maintenance) rows.push(`<div class="rrow"><span class="grow">Floor efficiency bonus</span><span>+${pct(Math.min(0.4, d.maintenance * b.level))}</span></div>`);
  rows.push(`<div class="rrow">${resIcon('money')}<span class="grow">Upkeep</span><span class="rate neg">-${fmtMoney(upkeepOf(d, b.level))}/s</span></div>`);
  html += `<div class="rtable">${rows.join('')}</div>`;

  if (slots > 0) {
    html += `<h3>Staff ${staff.length}/${slots} <span class="muted small">needs ${d.staff} · ${d.jobs.map(j => JOBS[j].name).join(', ')}</span></h3><div class="list">`;
    for (const e of staff) {
      html += `<div class="row emp"><span class="avatar" style="--c:${JOBS[e.job].color}"></span><span class="grow"><b>${escapeHtml(e.name)}</b> <span class="muted">${JOBS[e.job].name} · Lv ${e.level}</span>
        ${isGoodFit(e, b.type) ? '' : '<br><span class="small warn">Wrong job: 50% effect</span>'}</span>${btn('Remove', 'unassign', e.id, { cls: 'ghost' })}</div>`;
    }
    html += `</div>${staff.length < slots ? btn('Assign best idle employee', 'autoassign', b.uid, { cls: 'wide', disabled: !s.employees.some(e => e.assigned == null) }) : ''}`;
    if (!s.employees.some(e => e.assigned == null) && staff.length < slots) html += `<p class="hint">No idle employees. ${btn('Hire staff', 'open', 'staff', { cls: 'ghost' })}</p>`;
  }

  if (b.broken) {
    html += `<div class="row warnbox"><span class="grow"><b>Broken down</b><br><span class="small">The crew repairs it for free in ${fmtTime(b.repairLeft)}. Pay to repair now, or assign a technician to speed it up.</span></span>
      ${btn(`Repair<br><small>${fmtMoney(repairCost(b))}</small>`, 'repair', b.uid, { disabled: s.resources.money < repairCost(b) })}</div>`;
  }

  const up = canUpgrade(g, b);
  const maxLv = Math.min(d.maxLevel, BALANCE.maxBuildingLevel);
  if (b.level < maxLv) {
    const next = b.level + 1;
    const gains: string[] = [];
    if (d.recipe) gains.push(`speed ${pct(speedMult(b.level))} → ${pct(speedMult(next))}`);
    if (d.power > 0) gains.push(`power +${fmt(powerOut(d, b.level))} → +${fmt(powerOut(d, next))}`);
    if (d.power < 0) gains.push(`uses ${fmt(powerUse(d, next))} power`);
    if (d.storage) gains.push(`storage +${fmt(d.storage * g.mods.storage)}`);
    if (d.employeeCap) gains.push(`+${d.employeeCap} employees`);
    if (next === 5 || next === 10) gains.push('<span class="good">new look</span>');
    html += `<div class="row upg"><span class="grow"><b>Upgrade to level ${next}</b> <span class="muted small">max ${maxLv}</span><br><span class="small">${gains.join(' · ')}</span><br>${costHtml(g, upgradeCost(b))}</span>
      ${btn('Upgrade', 'upgrade', b.uid, { disabled: !up.ok, cls: 'primary' })}</div>`;
  } else html += '<p class="small good">Maximum level reached.</p>';

  const conf = ui.confirm === `demolish:${b.uid}`;
  html += `<div class="btnrow">${b.buildLeft > 0 ? '' : btn(b.paused ? 'Resume' : 'Pause', 'pause', b.uid, { cls: 'ghost' })}
    ${btn(conf ? `Confirm demolish (+${costHtml(g, demolishRefund(b)).replace(/<[^>]+>/g, ' ').trim()})` : 'Demolish', 'demolish', b.uid, { cls: conf ? 'danger' : 'ghost' })}</div>`;
  return html;
}

function elevatorPanel(g: Game): string {
  const s = g.state;
  const l = g.logistics;
  return `<p class="small">The elevator moves every material produced or consumed below floor -1. If demand exceeds capacity, all deeper floors slow down.</p>
    <div class="kv3"><div><span>Level</span><b>${s.elevatorLevel}</b></div><div><span>Capacity</span><b>${fmt(l.cap)}/s</b></div><div><span>Demand</span><b class="${l.ratio < 1 ? 'warn' : ''}">${fmt(l.demand)}/s</b></div></div>
    ${bar(l.cap > 0 ? Math.min(1, l.demand / l.cap) : 0, l.ratio < 1 ? 'warn' : 'good')}
    <div class="row"><span class="grow"><b>Upgrade elevator</b><br><span class="small">+${pct(BALANCE.elevator.capGrowth - 1)} capacity, faster cab</span><br>${costHtml(g, elevatorCost(s.elevatorLevel))}</span>
      ${btn('Upgrade', 'elevator', '', { cls: 'primary', disabled: !canAfford(s, elevatorCost(s.elevatorLevel)) || s.elevatorLevel >= BALANCE.elevator.maxLevel })}</div>
    <div class="row"><span class="grow"><b>Conveyor belts Lv ${s.conveyorLevel}</b><br><span class="small">Faster belts on every floor: +transport, +speed</span><br>${s.floors.length < 2 ? '<span class="small muted">Requires floor -2</span>' : costHtml(g, conveyorCost(s.conveyorLevel))}</span>
      ${btn('Upgrade', 'conveyor', '', { disabled: s.floors.length < 2 || !canAfford(s, conveyorCost(s.conveyorLevel)) })}</div>`;
}

function floorPanel(g: Game): string {
  const s = g.state;
  const depth = s.floors.length + 1;
  const f = FLOORS[depth - 1];
  if (!f) return '<p class="empty">You have reached the deepest floor.</p>';
  const chk = canUnlockFloor(g);
  const news = BUILDINGS.filter(b => b.minFloor === depth);
  return `<p>${f.description}</p><h3>New on this floor</h3><div class="thumbrow">${news.map(b => `<span class="tb"><img class="thumb s${b.size}" src="${thumb(b.id)}" alt=""><span class="small">${b.name}</span></span>`).join('') || '<span class="muted small">More space for production</span>'}</div>
    <div class="row"><span class="grow"><b>Excavate floor -${depth}</b><br>${costHtml(g, f.unlockCost)}
    ${f.research && !s.research.includes(f.research) ? `<br><span class="small warn">Requires research: ${RESEARCH_MAP[f.research].name}</span>` : ''}</span>
    ${btn('Excavate', 'unlockfloor', '', { cls: 'primary', disabled: !chk.ok })}</div>`;
}

function expandPanel(g: Game, ui: UIState): string {
  const d = ui.arg;
  const fs = g.state.floors[d - 1];
  const f = FLOORS[d - 1];
  if (!fs) return '';
  const chk = canExpand(g, d);
  return `<p class="small">Dig further into the rock to gain building space.</p>
    <div class="kv3"><div><span>Floor</span><b>-${d}</b></div><div><span>Slots</span><b>${fs.slots}/${f.maxSlots}</b></div></div>
    ${fs.slots < f.maxSlots ? `<div class="row"><span class="grow"><b>Excavate +1 slot</b><br>${costHtml(g, expandCost(d, fs.slots))}</span>${btn('Excavate', 'expand', d, { cls: 'primary', disabled: !chk.ok })}</div>` : '<p class="good">Fully excavated.</p>'}
    <p class="hint">Tip: tapping the rock face also digs out a little ore by hand.</p>`;
}

function settingsPanel(g: Game, ui: UIState): string {
  const st = g.state.settings;
  const tg = (key: string, label: string, on: boolean) => `<button class="toggle${on ? ' on' : ''}" data-act="setting" data-arg="${key}">${label}: ${on ? 'ON' : 'OFF'}</button>`;
  const conf = ui.confirm === 'reset';
  return `<h3>Audio & saving</h3><div class="btnrow">${tg('sfx', 'Sound effects', st.sfx)}${tg('ambient', 'Ambience', st.ambient)}${tg('autosave', 'Autosave', st.autosave)}</div>
    <div class="btnrow">${btn('Save now', 'savenow', '', { cls: 'primary' })}${btn('Reconstruction', 'open', 'prestige', { cls: 'ghost' })}</div>
    <h3>Export / import</h3><p class="small">Copy this code to back up your empire or move it to another device.</p>
    <textarea id="exportBox" readonly rows="3">${ui.exportCode}</textarea>
    <div class="btnrow">${btn('Create export code', 'export', '', { cls: 'ghost' })}${btn('Copy', 'copyexport', '', { cls: 'ghost', disabled: !ui.exportCode })}</div>
    <textarea id="importBox" rows="3" placeholder="Paste a save code (UE2:...)"></textarea>
    ${ui.importError ? `<p class="hint warn">${escapeHtml(ui.importError)}</p>` : ''}
    <div class="btnrow">${btn('Import save', 'import', '', { cls: 'ghost' })}</div>
    <h3>Danger zone</h3><div class="btnrow">${btn(conf ? 'Tap again to erase everything' : 'Reset game', 'reset', '', { cls: conf ? 'danger' : 'ghost' })}</div>
    <h3>How to play</h3><ul class="small how">
      <li>Drag to move, pinch or scroll to zoom. Tap buildings to inspect them.</li>
      <li>Tap an empty slot or open <b>Build</b> to construct. Every machine needs electricity.</li>
      <li>Chains: Mine → Ore Processing → Metal → Factories → higher-value products. Sell in the <b>Market</b>.</li>
      <li>Staff boosts buildings from ${pct(BALANCE.staffing.autoBase)} to 100%+. The elevator limits deeper floors.</li>
      <li>Your facility keeps producing while you are away (up to ${g.mods.offlineHours} h).</li></ul>
    <p class="muted small">Underground Empire v1.0 · save format v${g.state.version}</p>`;
}

function prestigePanel(g: Game, ui: UIState): string {
  const s = g.state;
  const pr = s.prestige;
  const gain = prestigeGain(g);
  const chk = canPrestige(g);
  const conf = ui.confirm === 'prestige';
  let html = `<p class="small">Tear down the facility and rebuild it stronger. You keep blueprints, permanent upgrades, achievements and archived research. Everything else restarts.</p>
    <div class="kv3"><div><span>Blueprints</span><b>${pr.blueprints}</b></div><div><span>Earned in total</span><b>${pr.totalBlueprints}</b></div><div><span>Passive bonus</span><b>+${pct(pr.totalBlueprints * BALANCE.prestige.bonusPerBlueprint)}</b></div></div>
    <div class="row"><span class="grow"><b>Reconstruct now: +${gain} blueprints</b><br><span class="small">${chk.ok ? `Each blueprint permanently adds +${pct(BALANCE.prestige.bonusPerBlueprint)} production.` : chk.reason}</span>
      ${bar(Math.min(1, s.stats.runEarned / BALANCE.prestige.minRunEarned))}</span>
      ${btn(conf ? 'Confirm' : 'Reconstruct', 'prestige', '', { cls: conf ? 'danger' : 'primary', disabled: !chk.ok })}</div>
    <h3>Permanent upgrades</h3><div class="list">`;
  for (const p of PERKS) {
    const lvl = pr.perks[p.id] ?? 0;
    const cost = p.cost(lvl);
    html += `<div class="row"><span class="grow"><b>${p.name}</b> <span class="muted">${lvl}/${p.maxLevel}</span><br><span class="small">${p.desc}</span></span>
      ${lvl >= p.maxLevel ? '<span class="pill good">Max</span>' : btn(`${cost} BP`, 'perk', p.id, { disabled: pr.blueprints < cost })}</div>`;
  }
  return html + '</div>';
}

export const PANEL_TITLES: Record<SheetKind, string> = {
  build: 'Build', staff: 'Staff', research: 'Research', production: 'Production', market: 'Market', missions: 'Missions',
  stats: 'Statistics', building: 'Building', elevator: 'Elevator & Logistics', floor: 'Excavation', expand: 'Expand floor',
  settings: 'Settings', prestige: 'Reconstruction',
};

export function panelTitle(g: Game, ui: UIState): string {
  if (ui.sheet === 'building') {
    const b = g.state.buildings.find(x => x.uid === ui.arg);
    return b ? `${BUILDING_MAP[b.type].name} · Lv ${b.level}` : 'Building';
  }
  if (ui.sheet === 'floor') {
    const f = FLOORS[g.state.floors.length];
    return f ? `Floor -${f.depth}: ${f.name}` : 'Excavation';
  }
  return ui.sheet ? PANEL_TITLES[ui.sheet] : '';
}

export function renderPanel(g: Game, ui: UIState): string {
  switch (ui.sheet) {
    case 'build': return buildPanel(g, ui);
    case 'staff': return staffPanel(g, ui);
    case 'research': return researchPanel(g, ui);
    case 'production': return productionPanel(g);
    case 'market': return marketPanel(g);
    case 'missions': return missionsPanel(g);
    case 'stats': return statsPanel(g);
    case 'building': return buildingPanel(g, ui);
    case 'elevator': return elevatorPanel(g);
    case 'floor': return floorPanel(g);
    case 'expand': return expandPanel(g, ui);
    case 'settings': return settingsPanel(g, ui);
    case 'prestige': return prestigePanel(g, ui);
    default: return '';
  }
}
