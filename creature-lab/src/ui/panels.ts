import { ABILITIES } from '../config/abilities';
import { BALANCE } from '../config/balance';
import { BIOMES, BIOME_ORDER } from '../config/biomes';
import { ELEMENTS, ELEMENT_INFO } from '../config/elements';
import { CAPSULES, CAPSULE_IDS, RESOURCE_INFO } from '../config/items';
import { ACHIEVEMENTS, CHALLENGES, DEX_MILESTONES, type Reward } from '../config/missions';
import { MUTATIONS, MUTATION_IDS } from '../config/mutations';
import { RARITIES } from '../config/rarity';
import { RESEARCH } from '../config/research';
import { SPECIES, SPECIES_MAP, familyOf } from '../config/species';
import { UPGRADES } from '../config/upgrades';
import { compatibility, breedCost, onCooldown } from '../breeding/breeding';
import { speciesCaught, speciesSeen } from '../collection/collection';
import { displayName, maxHp, statsOf } from '../creatures/creatures';
import { checkEvolution } from '../evolution/evolution';
import type { Game } from '../game/Game';
import type { BiomeId, Creature, Element, GameState } from '../game/types';
import { expressedMutation, geneGrade, geneQuality, geneValue, isCarrier, secondaryElement } from '../genetics/genetics';
import { lab } from '../laboratory/lab';
import { currentMain, dailyProgress, goalValue, mainDone } from '../missions/missions';
import { researchState } from '../research/research';
import { escapeHtml, fmt, fmtTime } from '../utils/format';
import { bar, btn, cimg, el, img, mut, rar, resIcon, statBars, tabs, tile } from './common';
import { icon } from './icons';

export type SheetKind = 'creatures' | 'dex' | 'lab' | 'inventory' | 'missions' | 'settings';
export type LabTab = 'research' | 'breeding' | 'evolution' | 'mutation' | 'upgrades';

export interface UIState {
  sheet: SheetKind | null;
  creature: number | null; // detail
  dexSpecies: string | null;
  dexBiome: BiomeId | 'all';
  dexElement: Element | 'all';
  dexStatus: 'all' | 'caught' | 'missing';
  dexSort: 'num' | 'name' | 'rarity';
  dexSearch: string;
  labTab: LabTab;
  breedA: number | null;
  breedB: number | null;
  pickFor: 'A' | 'B' | null;
  evoSel: number | null;
  confirm: string | null;
  exportCode: string;
  importError: string;
  sort: 'level' | 'rarity' | 'new';
}

const GENE_LABEL = { power: 'Kraft', speed: 'Tempo', defense: 'Abwehr' } as const;

function genesHtml(s: GameState, c: Creature): string {
  const a = lab.analysis(s);
  const g = c.genes;
  if (a === 0) return `<div class="note">Gene unbekannt. Baue im Labor die <b>Gen-Analyse</b> aus. Bewertung: <b class="grade">${geneGrade(g)}</b></div>`;
  const rows = (['power', 'speed', 'defense'] as const).map(k => `<div class="gene"><span>${GENE_LABEL[k]}</span><b>${geneValue(g[k]).toFixed(1).replace('.', ',')}</b>
    ${a >= 2 ? `<span class="allele">${g[k][0]} | ${g[k][1]}</span>` : ''}${bar(geneValue(g[k]) / 15, 'gene-bar')}</div>`).join('');
  const sec = secondaryElement(g, SPECIES_MAP[c.species].element);
  const carrier = isCarrier(g);
  const scanner = s.research.includes('mut_scan') || a >= 2;
  return `<div class="genes">${rows}
    <div class="gene"><span>Element</span>${a >= 2 ? `<span class="allele">${ELEMENT_INFO[g.element[0]].name} | ${ELEMENT_INFO[g.element[1]].name}</span>` : ''}<b>${sec ? `+ ${ELEMENT_INFO[sec].name}` : 'rein'}</b></div>
    <div class="gene"><span>Mutation</span>${scanner ? `<span class="allele">${g.mutation.map(m => (m ? MUTATIONS[m].name : '–')).join(' | ')}</span>` : ''}<b>${c.mutation ? MUTATIONS[c.mutation].name : scanner && carrier ? 'Träger' : scanner ? 'keine' : '?'}</b></div>
    <div class="gene"><span>Qualität</span><b class="grade">${geneGrade(g)}</b>${bar(geneQuality(g), 'gene-bar')}</div></div>`;
}

// ------------------------------------------------------------------ CREATURES
function creatureCard(s: GameState, c: Creature, act = 'creature', extra = ''): string {
  const sp = SPECIES_MAP[c.species];
  const inTeam = s.team.indexOf(c.uid);
  return `<button class="ccard${inTeam >= 0 ? ' team' : ''}" data-act="${act}" data-arg="${c.uid}" data-key="c${c.uid}">
    ${inTeam === 0 ? '<span class="lead-badge">Anführer</span>' : inTeam > 0 ? '<span class="team-badge">Team</span>' : ''}
    <span class="cc-img">${cimg(c, 2)}</span>
    <span class="cc-txt"><b>${escapeHtml(displayName(c))}</b><span class="small">Stufe ${c.level} ${el(sp.element, true)}</span>
    ${bar(c.hp / maxHp(c), c.hp < maxHp(c) * 0.3 ? 'warn thin' : 'thin')}${mut(c.mutation)}${extra}</span></button>`;
}

function creaturesPanel(g: Game, ui: UIState): string {
  const s = g.state;
  if (ui.creature != null) {
    const c = s.creatures.find(x => x.uid === ui.creature);
    if (c) return creatureDetail(g, c, ui);
  }
  const order = { level: (a: Creature, b: Creature) => b.level - a.level, rarity: (a: Creature, b: Creature) => RARITIES.indexOf(SPECIES_MAP[b.species].rarity) - RARITIES.indexOf(SPECIES_MAP[a.species].rarity), new: (a: Creature, b: Creature) => b.caughtAt - a.caughtAt }[ui.sort];
  const team = s.team.map(id => s.creatures.find(c => c.uid === id)!).filter(Boolean);
  const rest = s.creatures.filter(c => !s.team.includes(c.uid)).sort(order);
  const hurt = s.creatures.some(c => c.hp < maxHp(c));
  return `<div class="stats">${tile('Team', `${team.length}/${lab.teamSize(s)}`)}${tile('Lager', `${s.creatures.length}/${lab.storage(s)}`)}${tile('Arten', `${speciesCaught(s)}/50`)}</div>
    ${hurt ? `<div class="card row"><span class="grow small">Kreaturen erholen sich beim Erkunden langsam. Sofort heilen:</span>${btn(`${icon('heal', 14)} Alle heilen · 20`, 'healall', '', { cls: 'sm', disabled: s.resources.credits < 20 })}</div>` : ''}
    <h3>Aktives Team</h3><div class="cgrid">${team.map(c => creatureCard(s, c)).join('')}</div>
    <h3>Sammlung <span class="muted">${rest.length}</span></h3>
    ${tabs<UIState['sort']>([['level', 'Stufe'], ['rarity', 'Seltenheit'], ['new', 'Neueste']], ui.sort, 'csort')}
    <div class="cgrid">${rest.map(c => creatureCard(s, c)).join('') || '<p class="muted small">Fange mehr Kreaturen, um deine Sammlung zu füllen.</p>'}</div>`;
}

function creatureDetail(g: Game, c: Creature, ui: UIState): string {
  const s = g.state;
  const sp = SPECIES_MAP[c.species];
  const st = statsOf(c);
  const sec = secondaryElement(c.genes, sp.element);
  const evo = checkEvolution(g, c);
  const inTeam = s.team.includes(c.uid);
  const conf = ui.confirm === `release:${c.uid}`;
  const hist = c.history.slice(-6).reverse().map(h => {
    const t = new Date(h.at).toLocaleDateString('de-DE');
    const txt = h.type === 'caught' ? `Gefangen (${BIOMES[(h.note as BiomeId) ?? 'valley']?.name ?? ''})` : h.type === 'evolved' ? `Entwickelt: ${SPECIES_MAP[h.from!]?.name} → ${SPECIES_MAP[h.to!]?.name}` : h.type === 'bred' ? (h.note === 'parent' ? 'War Elternteil einer Zucht' : 'Geschlüpft im Labor') : h.type === 'mutated' ? 'Mutagen-Experiment erfolgreich' : 'Startkreatur';
    return `<li><span class="muted">${t}</span> ${txt}</li>`;
  }).join('');
  return `<button class="back" data-act="creature" data-arg="">‹ Zurück</button>
    <div class="hero ${c.mutation ? `mut-${c.mutation}` : ''}"><div class="hero-img">${cimg(c, 5, true)}</div>
      <div class="hero-txt"><h2>${escapeHtml(displayName(c))}</h2><div class="badges">${el(sp.element)}${sec ? el(sec) : ''}${rar(sp.rarity)}${mut(c.mutation)}</div>
      <div class="small muted">#${sp.num} ${sp.name} · Stufe ${sp.stage} · Generation ${c.generation}</div>
      <div class="lvl">Stufe <b>${c.level}</b></div>${bar(c.xp / BALANCE.xpForLevel(c.level), 'xp')}<span class="small muted">${fmt(c.xp)} / ${fmt(BALANCE.xpForLevel(c.level))} EP</span></div></div>
    <div class="actions">${btn(inTeam ? 'Aus dem Team' : 'Ins Team', 'team', c.uid, { cls: inTeam ? 'ghost sm' : 'primary sm' })}
      ${inTeam && s.team[0] !== c.uid ? btn('Zum Anführer', 'leader', c.uid, { cls: 'ghost sm' }) : ''}
      ${btn(`Trainieren · ${BALANCE.trainingCost}`, 'train', c.uid, { cls: 'ghost sm', disabled: s.resources.credits < BALANCE.trainingCost })}
      ${evo ? btn(`${icon('evolve', 12)} Evolution`, 'goevo', c.uid, { cls: evo.ok ? 'primary sm glow' : 'ghost sm' }) : ''}</div>
    <h3>Werte</h3><div class="card">KP ${fmt(c.hp)}/${fmt(st.hp)}${bar(c.hp / st.hp, 'hp')}${statBars(st)}</div>
    <h3>Gene</h3>${genesHtml(s, c)}
    <h3>Fähigkeiten</h3><div class="abil">${sp.abilities.map(a => { const d = ABILITIES[a]; return `<div class="ab"><b>${d.name}</b><span class="small muted">${d.element === 'neutral' ? 'Neutral' : ELEMENT_INFO[d.element].name}${d.power ? ` · Stärke ${d.power}` : ''}</span><span class="small">${d.desc}</span></div>`; }).join('')}</div>
    <h3>Geschichte</h3><ul class="hist">${hist}</ul>
    <div class="actions">${btn(conf ? 'Wirklich freilassen?' : 'Freilassen', 'release', c.uid, { cls: conf ? 'danger sm' : 'ghost sm' })}</div>`;
}

// ------------------------------------------------------------------ DEX
function dexPanel(g: Game, ui: UIState): string {
  const s = g.state;
  if (ui.dexSpecies) return dexDetail(g, ui.dexSpecies);
  const caught = speciesCaught(s), seen = speciesSeen(s);
  let list = SPECIES.filter(sp => (ui.dexBiome === 'all' || sp.biome === ui.dexBiome) && (ui.dexElement === 'all' || sp.element === ui.dexElement));
  if (ui.dexStatus !== 'all') list = list.filter(sp => ((s.dex[sp.id]?.caught ?? 0) > 0) === (ui.dexStatus === 'caught'));
  const q = ui.dexSearch.trim().toLowerCase();
  if (q) list = list.filter(sp => (s.dex[sp.id]?.seen ?? 0) > 0 && sp.name.toLowerCase().includes(q));
  if (ui.dexSort === 'name') list.sort((a, b) => a.name.localeCompare(b.name));
  if (ui.dexSort === 'rarity') list.sort((a, b) => RARITIES.indexOf(b.rarity) - RARITIES.indexOf(a.rarity));
  const ms = DEX_MILESTONES.filter(m => !s.claimed.includes(m.id));
  const next = ms[0];
  return `<div class="dexhead card"><div class="grow"><b class="big">${Math.round((caught / 50) * 100)} %</b><span class="small muted">${caught} gefangen · ${seen} gesichtet · 50 Arten</span>${bar(caught / 50)}</div>
      ${next ? (caught >= next.count ? btn(`Belohnung ${next.count}`, 'milestone', next.id, { cls: 'primary sm glow' }) : `<span class="small muted">Nächster Meilenstein: ${next.count}</span>`) : ''}</div>
    <input id="dexSearch" class="search" type="search" placeholder="Art suchen…" value="${escapeHtml(ui.dexSearch)}" autocomplete="off">
    ${tabs<BiomeId | 'all'>([['all', 'Alle'], ...BIOME_ORDER.map(b => [b, BIOMES[b].name] as [BiomeId, string])], ui.dexBiome, 'dexbiome')}
    ${tabs<Element | 'all'>([['all', 'Alle Elemente'], ...ELEMENTS.map(e => [e, ELEMENT_INFO[e].name] as [Element, string])], ui.dexElement, 'dexelem')}
    <div class="row2">${tabs<UIState['dexStatus']>([['all', 'Alle'], ['caught', 'Gefangen'], ['missing', 'Fehlt']], ui.dexStatus, 'dexstatus')}
    ${tabs<UIState['dexSort']>([['num', 'Nr.'], ['name', 'Name'], ['rarity', 'Seltenheit']], ui.dexSort, 'dexsort')}</div>
    <div class="dexgrid">${list.map(sp => {
      const d = s.dex[sp.id];
      const st = d?.caught ? 'caught' : d?.seen ? 'seen' : 'unknown';
      return `<button class="dexcell ${st}" data-act="dexsp" data-arg="${sp.id}">${img(sp.id, null, 2, { sil: st === 'unknown' })}
        <span class="num">#${String(sp.num).padStart(2, '0')}</span><span class="nm">${st === 'unknown' ? '???' : sp.name}</span>
        ${d?.mutations.length ? '<span class="mdot">✦</span>' : ''}</button>`;
    }).join('') || '<p class="muted small">Keine Treffer.</p>'}</div>`;
}

function dexDetail(g: Game, id: string): string {
  const s = g.state;
  const sp = SPECIES_MAP[id];
  const d = s.dex[id];
  const known = !!d?.seen;
  const fam = familyOf(sp.family);
  const stars = { common: 1, uncommon: 2, rare: 3, epic: 4, legendary: 5, mythic: 5 }[sp.rarity];
  const zone = { grass: 'Hohes Gras', water: 'Wasser', cave: 'Höhlen', any: 'Überall' }[sp.zone];
  return `<button class="back" data-act="dexsp" data-arg="">‹ Zurück zum Dex</button>
    <div class="hero"><div class="hero-img">${known ? img(id, null, 5, { anim: true }) : img(id, null, 5, { sil: true })}</div>
      <div class="hero-txt"><span class="small muted">#${String(sp.num).padStart(2, '0')}</span><h2>${known ? sp.name : '???'}</h2>
      ${known ? `<div class="badges">${el(sp.element)}${rar(sp.rarity)}</div>` : ''}
      <span class="small muted">${d?.caught ? `${d.caught}× gefangen` : d?.seen ? 'Gesichtet, noch nicht gefangen' : 'Noch nicht entdeckt'}</span></div></div>
    ${known ? `<p>${sp.desc}</p>
    <div class="stats">${tile('Lebensraum', BIOMES[sp.biome].name)}${tile('Fundort', zone + (sp.time ? (sp.time === 'night' ? ', nachts' : ', tagsüber') : ''))}${tile('Fang-Schwierigkeit', '★'.repeat(stars) + '☆'.repeat(5 - stars))}</div>
    <p class="small muted">${sp.habitat}</p>
    <h3>Basiswerte</h3><div class="card">${statBars({ hp: sp.base.hp * 2, atk: sp.base.atk * 2, def: sp.base.def * 2, spd: sp.base.spd * 2 })}</div>
    <h3>Fähigkeiten</h3><p class="small">${sp.abilities.map(a => ABILITIES[a].name).join(' · ')}</p>
    <h3>Beobachtete Mutationen</h3><div class="mutrow">${MUTATION_IDS.map(m => `<span class="mutchip${d.mutations.includes(m) ? ' on' : ''}" style="--c:${MUTATIONS[m].color}">${d.mutations.includes(m) ? img(id, m, 2) : '<span class="q">?</span>'}<small>${MUTATIONS[m].name}</small></span>`).join('')}</div>`
    : `<div class="note">Erkunde ${BIOMES[sp.biome].name}, um diese Art zu entdecken.</div>`}
    ${fam.length > 1 ? `<h3>Evolutionsfamilie</h3><div class="family">${fam.map((f, i) => {
      const fk = (s.dex[f.id]?.seen ?? 0) > 0;
      const req = f.evolves;
      return `${i ? '<span class="fl-arrow">➜</span>' : ''}<button class="fam" data-act="dexsp" data-arg="${f.id}">${img(f.id, null, 2, { sil: !fk })}<span class="small">${fk ? f.name : '???'}</span></button>${req && i < fam.length - 1 ? `<span class="req small muted">Stufe ${req.level}${req.time ? (req.time === 'night' ? ', Nacht' : ', Tag') : ''}${req.biome ? `, ${BIOMES[req.biome].name}` : ''}</span>` : ''}`;
    }).join('')}</div>` : ''}`;
}

// ------------------------------------------------------------------ LAB
function labPanel(g: Game, ui: UIState): string {
  const s = g.state;
  let html = tabs<LabTab>([['research', 'Forschung'], ['breeding', 'Zucht'], ['evolution', 'Evolution'], ['mutation', 'Mutation'], ['upgrades', 'Upgrades']], ui.labTab, 'labtab');
  switch (ui.labTab) {
    case 'research': {
      html += `<div class="rp-head card">${icon('rp', 26)}<div class="grow"><b class="big">${fmt(s.resources.rp)}</b><span class="small muted">Forschungspunkte · Forscherstufe ${s.researcher.level}</span></div></div>
        <p class="lead small">Forschungspunkte gibt es für Fänge, Entdeckungen, Zucht, Evolution und Missionen.</p><div class="list">`;
      const secName = { expedition: 'Expedition', capture: 'Fangtechnik', breeding: 'Zucht', evolution: 'Evolution', mutation: 'Mutation', team: 'Team' };
      for (const r of RESEARCH) {
        const st = researchState(g, r.id);
        html += `<div class="card row node ${st}"><span class="node-dot">${st === 'done' ? icon('check', 14) : icon(r.section === 'expedition' ? 'map' : r.section === 'capture' ? 'capsule' : r.section === 'breeding' ? 'egg' : r.section === 'evolution' ? 'evolve' : r.section === 'mutation' ? 'dna' : 'creatures', 14)}</span>
          <div class="grow"><b>${r.name}</b><span class="small muted">${secName[r.section]} · ab Forscherstufe ${r.level}</span><span class="small">${r.desc}</span></div>
          ${st === 'done' ? '<span class="pill good">erforscht</span>' : st === 'locked' ? `<span class="pill">${icon('lock', 10)} gesperrt</span>` : btn(`${r.rp} FP`, 'research', r.id, { cls: s.resources.rp >= r.rp ? 'primary sm' : 'sm', disabled: s.resources.rp < r.rp })}</div>`;
      }
      return html + '</div>';
    }
    case 'breeding': return html + breedingPanel(g, ui);
    case 'evolution': return html + evolutionPanel(g, ui);
    case 'mutation': return html + mutationPanel(g);
    case 'upgrades': {
      html += `<p class="lead small">Upgrades kosten Credits und wirken sofort.</p><div class="list">`;
      for (const u of UPGRADES) {
        const l = s.upgrades[u.id] ?? 0;
        const cost = Math.round(u.cost(l));
        html += `<div class="card row"><div class="grow"><b>${u.name}</b> <span class="small muted">Stufe ${l}/${u.max}</span><span class="small">${u.desc(l)}${l < u.max ? ` → <b>${u.desc(l + 1)}</b>` : ''}</span></div>
          ${l >= u.max ? '<span class="pill good">max</span>' : btn(`${icon('credits', 12)} ${fmt(cost)}`, 'upgrade', u.id, { cls: 'sm', disabled: s.resources.credits < cost })}</div>`;
      }
      return html + '</div>';
    }
  }
}

function breedingPanel(g: Game, ui: UIState): string {
  const s = g.state;
  if (!s.research.includes('breed_lab')) return `<div class="empty">${icon('egg', 32)}<p>Das Zuchtlabor ist noch nicht erforscht.</p><p class="small">Forschung → <b>Zuchtlabor</b> (30 FP, ab Forscherstufe 3)</p></div>`;
  if (ui.pickFor) {
    const other = ui.pickFor === 'A' ? ui.breedB : ui.breedA;
    const o = s.creatures.find(c => c.uid === other);
    return `<h3>Elternteil ${ui.pickFor} wählen</h3><p class="small muted">Gleiche Familie oder gleiches Element, beide ab Stufe 5.</p><div class="cgrid">${s.creatures.map(c => {
      const cc = o ? compatibility(o, c) : null;
      const cd = onCooldown(g, c);
      return creatureCard(s, c, 'pickparent', `<span class="small ${cc && !cc.ok ? 'warn' : 'good'}">${cd ? `Erholt sich: ${fmtTime(cd / 1000)}` : cc ? (cc.ok ? 'passt' : 'passt nicht') : c.level < 5 ? 'zu jung' : ''}</span>`);
    }).join('')}</div>${btn('Abbrechen', 'pickcancel', '', { cls: 'ghost wide' })}`;
  }
  const now = Date.now();
  let html = `<h3>Brutkammern ${s.incubators.length}/${lab.incubators(s)}</h3><div class="list">`;
  for (const inc of s.incubators) {
    const total = lab.breedTime(s) * 1000;
    const left = Math.max(0, inc.readyAt - now);
    html += `<div class="card row"><span class="egg ${left ? 'wobble' : 'ready'}">${icon('egg', 34)}</span><div class="grow"><b>Ei</b><span class="small muted">Eltern: ${[inc.parentA, inc.parentB].map(u => { const c = s.creatures.find(x => x.uid === u); return c ? escapeHtml(displayName(c)) : '?'; }).join(' + ')}</span>
      ${bar(1 - left / total)}<span class="small">${left ? `schlüpft in ${fmtTime(left / 1000)}` : s.creatures.length >= lab.storage(s) ? 'Lager voll: Platz schaffen!' : 'schlüpft gleich …'}</span></div></div>`;
  }
  if (!s.incubators.length) html += '<p class="small muted">Alle Kammern sind frei.</p>';
  html += '</div><h3>Neue Zucht</h3>';
  const A = s.creatures.find(c => c.uid === ui.breedA), B = s.creatures.find(c => c.uid === ui.breedB);
  const slot = (c: Creature | undefined, k: 'A' | 'B') => `<button class="parent" data-act="pickslot" data-arg="${k}">${c ? `${cimg(c, 3)}<b>${escapeHtml(displayName(c))}</b><span class="small">Stufe ${c.level} · Gene ${geneGrade(c.genes)}</span>` : `<span class="plus">+</span><span class="small">Elternteil ${k}</span>`}</button>`;
  html += `<div class="parents">${slot(A, 'A')}<span class="heart">${icon('heart', 22)}</span>${slot(B, 'B')}</div>`;
  if (A && B) {
    const cmp = compatibility(A, B);
    const cost = breedCost();
    if (!cmp.ok) html += `<div class="note warn">${cmp.reason}</div>`;
    else {
      const an = lab.analysis(s);
      const range = (k: 'power' | 'speed' | 'defense') => `${Math.min(...A.genes[k], ...B.genes[k])}–${Math.max(...A.genes[k], ...B.genes[k])}`;
      const mutA = A.genes.mutation, mutB = B.genes.mutation;
      const shared = MUTATION_IDS.filter(m => mutA.includes(m) && mutB.includes(m));
      const chance = shared.length ? shared.map(m => (mutA.filter(x => x === m).length / 2) * (mutB.filter(x => x === m).length / 2)).reduce((a, b) => a + b, 0) : 0;
      const scan = s.research.includes('mut_scan') || an >= 2;
      html += `<div class="card"><b>Möglicher Nachwuchs</b><div class="offspring">${cmp.offspring.map(id => `<span>${img(id, null, 3)}<small>${SPECIES_MAP[id].name}</small></span>`).join('')}</div>
        ${an >= 1 ? `<div class="small">Erwartete Gene: Kraft ${range('power')}, Tempo ${range('speed')}, Abwehr ${range('defense')}${s.research.includes('breed_select') ? ' · <span class="good">Selektive Zucht aktiv</span>' : ''}</div>` : '<div class="small muted">Gen-Analyse zeigt die erwarteten Gene.</div>'}
        <div class="small">Mutation: ${scan ? (chance > 0 ? `<b class="good">${Math.round(chance * 100)} %</b> für ${shared.map(m => MUTATIONS[m].name).join(', ')}` : 'nur spontan möglich') : 'unbekannt (Mutationsscanner erforschen)'} · spontan ${(BALANCE.breeding.spontaneous * lab.mutationMult(s) * 100).toFixed(1).replace('.', ',')} %</div>
        <div class="small muted">Brutzeit ${fmtTime(lab.breedTime(s))} · Kosten: ${cost.samples} ${icon('samples', 12)} + ${cost.credits} ${icon('credits', 12)}</div></div>
        ${btn(`${icon('egg', 14)} Zucht starten`, 'breed', '', { cls: 'primary wide', disabled: s.incubators.length >= lab.incubators(s) || s.resources.samples < cost.samples || s.resources.credits < cost.credits })}`;
    }
  }
  return html;
}

function evolutionPanel(g: Game, ui: UIState): string {
  const s = g.state;
  const cands = s.creatures.filter(c => SPECIES_MAP[c.species].evolves);
  if (!cands.length) return '<div class="empty"><p>Keine deiner Kreaturen kann sich entwickeln.</p></div>';
  const sel = s.creatures.find(c => c.uid === ui.evoSel) ?? cands.find(c => checkEvolution(g, c)?.ok) ?? cands[0];
  const chk = checkEvolution(g, sel)!;
  const target = SPECIES_MAP[chk.target];
  const conf = ui.confirm === `evolve:${sel.uid}`;
  const seenTarget = (s.dex[target.id]?.seen ?? 0) > 0;
  return `<div class="evo card"><div class="evo-from">${cimg(sel, 4, true)}<b>${escapeHtml(displayName(sel))}</b><span class="small">Stufe ${sel.level}</span></div>
      <span class="evo-arrow">${icon('evolve', 24)}</span>
      <div class="evo-to">${img(target.id, sel.mutation, 4, { sil: !seenTarget })}<b>${seenTarget ? target.name : '???'}</b><span class="small">${el(target.element, true)} ${rar(target.rarity)}</span></div></div>
    <h3>Bedingungen</h3><div class="conds">${chk.conditions.map(c => `<div class="cond ${c.ok ? 'ok' : ''}">${c.ok ? icon('check', 14) : '○'} ${c.text}</div>`).join('')}</div>
    ${btn(conf ? 'Ja, jetzt entwickeln!' : `${icon('evolve', 14)} Entwickeln`, 'evolve', sel.uid, { cls: conf ? 'primary wide glow' : 'primary wide', disabled: !chk.ok })}
    ${conf ? '<p class="small muted center">Die Entwicklung kann nicht rückgängig gemacht werden.</p>' : ''}
    <h3>Alle Kandidaten</h3><div class="cgrid">${cands.map(c => { const k = checkEvolution(g, c)!; return creatureCard(s, c, 'evosel', `<span class="small ${k.ok ? 'good' : 'muted'}">${k.ok ? 'bereit!' : `ab Stufe ${SPECIES_MAP[c.species].evolves!.level}`}</span>`); }).join('')}</div>`;
}

function mutationPanel(g: Game): string {
  const s = g.state;
  const scan = s.research.includes('mut_scan') || lab.analysis(s) >= 2;
  let html = `<p class="lead small">Mutationen sind <b>rezessiv</b>: Eine Kreatur zeigt sie nur, wenn beide Allele dieselbe Mutation tragen. Züchte zwei Träger, um sie sichtbar zu machen.</p><div class="mutcat">`;
  for (const m of MUTATION_IDS) {
    const d = MUTATIONS[m];
    const owned = s.creatures.filter(c => c.mutation === m).length;
    const sample = s.creatures.find(c => c.mutation === m)?.species ?? 'sprossel';
    html += `<div class="mutcard" style="--c:${d.color}">${img(sample, m, 3, { anim: true })}<b>${d.name}</b><span class="small">${d.desc}</span><span class="small muted">${owned} im Besitz</span></div>`;
  }
  html += '</div><h3>Träger verborgener Mutationen</h3>';
  if (!scan) return html + '<div class="note">Erforsche den <b>Mutationsscanner</b>, um Träger zu erkennen.</div>';
  const carriers = s.creatures.filter(c => !c.mutation && isCarrier(c.genes));
  if (!carriers.length) return html + '<p class="small muted">Keine deiner Kreaturen trägt ein verborgenes Mutations-Gen. Wilde Kreaturen tragen es in etwa 13 % der Fälle.</p>';
  const can = s.research.includes('mut_boost');
  const { samples, materials, chance } = BALANCE.mutagen;
  html += `<p class="small muted">${can ? `Mutagen-Experiment: ${samples} Genproben + ${materials} Material, ${Math.round(chance * 100)} % Erfolg.` : 'Erforsche das Mutagen-Labor für Experimente.'}</p><div class="list">`;
  for (const c of carriers) {
    const m = isCarrier(c.genes)!;
    html += `<div class="card row">${cimg(c, 2)}<div class="grow"><b>${escapeHtml(displayName(c))}</b><span class="small">Träger: <span style="color:${MUTATIONS[m].color}">${MUTATIONS[m].name}</span>${expressedMutation(c.genes) ? '' : ' (verborgen)'}</span></div>
      ${can ? btn(`${icon('dna', 12)} Experiment`, 'mutagen', c.uid, { cls: 'sm', disabled: s.resources.samples < samples || s.resources.materials < materials }) : ''}</div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ INVENTORY
function inventoryPanel(g: Game): string {
  const s = g.state;
  let html = '<h3>Ressourcen</h3><div class="list">';
  for (const [k, v] of Object.entries(RESOURCE_INFO)) html += `<div class="card row">${resIcon(k, 22)}<div class="grow"><b>${v.name}</b><span class="small muted">${v.desc}</span></div><b class="big2">${fmt(s.resources[k as keyof typeof s.resources])}</b></div>`;
  html += '</div><h3>Kapseln</h3><div class="list">';
  for (const id of CAPSULE_IDS) {
    const c = CAPSULES[id];
    const unlocked = lab.capsuleUnlocked(s, id);
    html += `<div class="card row"><span class="capsule" style="--c:${c.color}"></span><div class="grow"><b>${c.name}</b><span class="small muted">Fangchance ×${String(c.mult).replace('.', ',')} · ${c.price} Credits</span><span class="small">Vorrat: <b>${s.capsules[id]}</b></span></div>
      ${unlocked ? `<span class="btncol">${btn('+1', 'buy', `${id}:1`, { cls: 'sm', disabled: s.resources.credits < c.price })}${btn('+5', 'buy', `${id}:5`, { cls: 'ghost sm', disabled: s.resources.credits < c.price * 5 })}</span>` : `<span class="pill">${icon('lock', 10)} Forschung</span>`}</div>`;
  }
  html += '</div><h3>Weltkarte</h3><div class="list">';
  for (const b of BIOME_ORDER) {
    const open = s.unlockedBiomes.includes(b);
    const here = s.player.biome === b;
    html += `<div class="card row biome-${b}"><span class="bdot"></span><div class="grow"><b>${BIOMES[b].name}</b><span class="small muted">${BIOMES[b].desc}</span><span class="small">Stufen ${BIOMES[b].levels[0]}–${BIOMES[b].levels[1]} · ${SPECIES.filter(x => x.biome === b && (s.dex[x.id]?.caught ?? 0) > 0).length}/10 Arten</span></div>
      ${here ? '<span class="pill good">Du bist hier</span>' : open ? btn('Reisen', 'travel', b, { cls: 'sm' }) : `<span class="pill">${icon('lock', 10)}</span>`}</div>`;
  }
  return html + '</div>';
}

// ------------------------------------------------------------------ MISSIONS
function missionsPanel(g: Game): string {
  const s = g.state;
  const m = currentMain(s);
  let html = '';
  if (m) {
    const v = Math.min(goalValue(s, m.goal), m.goal.count);
    html += `<div class="card goal${mainDone(s) ? ' ready' : ''}"><div class="grow"><span class="label">Forschungsmission ${s.mainMission + 1}</span><b>${m.text}</b><span class="small muted">${m.hint}</span>${bar(v / m.goal.count)}<span class="small">${v}/${m.goal.count} · ${rewardHtml(m.reward)}</span></div>
      ${btn('Abholen', 'claimmain', '', { cls: mainDone(s) ? 'primary glow' : 'sm', disabled: !mainDone(s) })}</div>`;
  } else html += '<div class="note good">Alle Forschungsmissionen erfüllt!</div>';
  html += '<h3>Tagesaufträge</h3><div class="list">';
  s.daily.list.forEach((d, i) => {
    const p = dailyProgress(s, i);
    html += `<div class="card row"><div class="grow"><b>${p.text}</b>${bar(Math.min(1, p.value / p.target))}<span class="small">${Math.min(p.value, p.target)}/${p.target}</span></div>
      ${d.claimed ? `<span class="pill good">${icon('check', 10)}</span>` : btn('Abholen', 'claimdaily', i, { cls: p.value >= p.target ? 'primary sm' : 'sm', disabled: p.value < p.target })}</div>`;
  });
  html += '</div><h3>Herausforderungen</h3><div class="list">';
  for (const c of CHALLENGES) {
    if (s.claimed.includes(c.id)) continue;
    if (c.goal.biome && !s.unlockedBiomes.includes(c.goal.biome)) continue;
    const v = Math.min(goalValue(s, c.goal), c.goal.count);
    html += `<div class="card row"><div class="grow"><b>${c.text}</b><span class="small muted">${c.hint}</span>${bar(v / c.goal.count)}<span class="small">${v}/${c.goal.count} · ${rewardHtml(c.reward)}</span></div>
      ${btn('Abholen', 'challenge', c.id, { cls: v >= c.goal.count ? 'primary sm' : 'sm', disabled: v < c.goal.count })}</div>`;
  }
  html += `</div><h3>Erfolge <span class="muted">${s.achievements.length}/${ACHIEVEMENTS.length}</span></h3><div class="ach">`;
  for (const a of ACHIEVEMENTS) html += `<div class="achi${s.achievements.includes(a.id) ? ' got' : ''}">${icon('star', 16)}<span><b>${a.name}</b><span class="small">${a.desc}</span></span></div>`;
  html += `</div><h3>Statistik</h3><div class="stats">${tile('Gefangen', String(s.stats.caught))}${tile('Kämpfe', String(s.stats.battlesWon))}${tile('Gezüchtet', String(s.stats.bred))}${tile('Entwickelt', String(s.stats.evolved))}${tile('Schritte', fmt(s.stats.steps))}${tile('Spielzeit', fmtTime(s.stats.playTime))}</div>`;
  return html;
}

export function rewardHtml(r: Reward): string {
  const parts: string[] = [];
  if (r.credits) parts.push(`${icon('credits', 11)}${fmt(r.credits)}`);
  if (r.rp) parts.push(`${icon('rp', 11)}${r.rp}`);
  if (r.samples) parts.push(`${icon('samples', 11)}${r.samples}`);
  if (r.materials) parts.push(`${icon('materials', 11)}${r.materials}`);
  if (r.capsules) parts.push(`${icon('capsule', 11)}${r.capsules}`);
  if (r.xp) parts.push(`${r.xp} EP`);
  return `<span class="rew">${parts.join(' ')}</span>`;
}

// ------------------------------------------------------------------ SETTINGS
function settingsPanel(g: Game, ui: UIState): string {
  const st = g.state.settings;
  const sw = (k: string, l: string, on: boolean) => `<button class="switch big${on ? ' on' : ''}" data-act="setting" data-arg="${k}" aria-pressed="${on}"><i></i>${l}</button>`;
  const conf = ui.confirm === 'reset';
  return `<div class="list">${sw('sfx', 'Soundeffekte', st.sfx)}${sw('music', 'Hintergrund-Ambiente', st.music)}${sw('autosave', 'Automatisch speichern', st.autosave)}${sw('joystickLeft', 'Joystick links (sonst rechts)', st.joystickLeft)}</div>
    <div class="actions">${btn('Jetzt speichern', 'savenow', '', { cls: 'primary sm' })}${btn('Tutorial neu starten', 'tutorialrestart', '', { cls: 'ghost sm' })}</div>
    <h3>Steuerung</h3><ul class="small how"><li><b>Handy:</b> Joystick zum Laufen, runder Knopf für Aktionen.</li><li><b>Computer:</b> WASD/Pfeiltasten, E oder Leertaste für Aktionen, Klick zum Hinlaufen.</li>
    <li>Tasten: 1 Kreaturen · 2 Dex · 3 Labor · 4 Inventar · 5 Missionen · Esc schließen</li></ul>
    <h3>Spielstand sichern</h3><textarea id="exportBox" readonly rows="3">${ui.exportCode}</textarea>
    <div class="actions">${btn('Code erstellen', 'export', '', { cls: 'ghost sm' })}${btn('Kopieren', 'copyexport', '', { cls: 'ghost sm', disabled: !ui.exportCode })}</div>
    <textarea id="importBox" rows="3" placeholder="Code einfügen (CL1:…)"></textarea>
    ${ui.importError ? `<div class="note warn">${escapeHtml(ui.importError)}</div>` : ''}
    <div class="actions">${btn('Spielstand laden', 'import', '', { cls: 'ghost sm' })}</div>
    <h3>Neu anfangen</h3><div class="actions">${btn(conf ? 'Wirklich alles löschen?' : 'Spiel zurücksetzen', 'reset', '', { cls: conf ? 'danger sm' : 'ghost sm' })}</div>
    <p class="small muted">Creature Lab – Evolution Project v1.0</p>`;
}

export const TITLES: Record<SheetKind, string> = { creatures: 'Kreaturen', dex: 'Creature-Dex', lab: 'Labor', inventory: 'Inventar', missions: 'Missionen', settings: 'Einstellungen' };

export function renderPanel(g: Game, ui: UIState): string {
  switch (ui.sheet) {
    case 'creatures': return creaturesPanel(g, ui);
    case 'dex': return dexPanel(g, ui);
    case 'lab': return labPanel(g, ui);
    case 'inventory': return inventoryPanel(g);
    case 'missions': return missionsPanel(g);
    case 'settings': return settingsPanel(g, ui);
    default: return '';
  }
}

