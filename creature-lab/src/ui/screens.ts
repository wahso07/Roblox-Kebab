import { BIOMES } from '../config/biomes';
import { SPECIES, SPECIES_MAP } from '../config/species';
import { healAll } from '../collection/collection';
import { makeCreature } from '../creatures/creatures';
import { wildLevel } from '../encounters/encounters';
import type { Game } from '../game/Game';
import type { Creature } from '../game/types';
import type { NpcSpot } from '../world/mapgen';
import { el, img } from './common';
import { icon } from './icons';

export const STARTERS = ['sprossel', 'tropfi', 'funkling'];

export function titleHtml(hasSave: boolean): string {
  const parade = ['sprossel', 'tropfi', 'funkling', 'zundfuchs', 'floeckli', 'quarzling', 'irrlicht', 'pyrophoenix', 'aurorahirsch', 'resonax', 'nyxaris'];
  return `<div class="title-bg"></div><div class="title">
    <div class="logo"><span>CREATURE</span><span>LAB</span></div><div class="sub">Evolution Project</div>
    <div class="parade">${parade.map((id, i) => `<span style="--i:${i}">${img(id, null, 3, { anim: true })}</span>`).join('')}</div>
    <div class="title-btns">${hasSave ? '<button class="btn primary big" data-act="continue">Weiterspielen</button>' : ''}
      <button class="btn ${hasSave ? 'ghost' : 'primary'} big" data-act="newgame">${hasSave ? 'Neues Spiel' : 'Forschung beginnen'}</button></div>
    <p class="small muted">50 Arten · 5 Gebiete · Zucht, Gene & Mutationen</p></div>`;
}

export function starterHtml(): string {
  return `<div class="title-bg"></div><div class="starter"><div class="mb-head">${icon('lab', 36)}<div><h2>Wähle deinen Partner</h2><p class="small muted">Professorin Ivy vertraut dir eine ihrer Forschungskreaturen an.</p></div></div>
    <div class="starters">${STARTERS.map(id => { const s = SPECIES_MAP[id]; return `<button class="starter-card" data-act="pickstarter" data-arg="${id}">${img(id, null, 5, { anim: true })}<b>${s.name}</b>${el(s.element)}<span class="small">${s.desc}</span></button>`; }).join('')}</div></div>`;
}

const TIPS: Record<string, string[]> = {
  valley: ['Kreaturen im hohen Gras, am Wasser und in der Höhle sind verschieden. Schau überall nach!', 'Manche Arten erscheinen nur nachts. Die Uhr oben zeigt die Tageszeit.', 'Weiche Gegner erst im Kampf auf: Dann gelingt der Fang viel öfter.', 'Mit der Forschung „Zuchtlabor“ kannst du Kreaturen züchten und gute Gene kombinieren.'],
  ember: ['Feuer-Kreaturen sind schwach gegen Wasser.', 'Der Feuerluchs entwickelt sich nur hier in den Glutbergen weiter.'],
  frost: ['Das Frostleviathan entwickelt sich nur in klaren Frostnächten.', 'Frost schlägt Natur und Schatten.'],
  crystal: ['Kristallhöhlen sind voller genetischer Anomalien. Achte auf Mutationen!', 'Der Blitzskorpion braucht ein starkes Kraft-Gen zur Entwicklung.'],
  shadow: ['Im Schattenwald zeigen sich die seltensten Wesen, vor allem nachts.', 'Man sagt, ein Drache aus Sternenlicht streift hier umher.'],
};

export interface NpcResult { html: string; trainerBattle?: { foe: Creature; queue: Creature[]; name: string } }

/** NPC dialogue. Professors/guides heal and give a daily gift; trainers offer a battle challenge. */
export function talk(g: Game, npc: NpcSpot): NpcResult {
  const s = g.state;
  const day = new Date().toDateString();
  const giftKey = `gift:${npc.id}:${day}`;
  const tips = TIPS[s.player.biome];
  const tip = tips[Math.floor(Math.random() * tips.length)];
  const role = npc.role === 'professor' ? 'Professorin' : npc.role === 'trainer' ? 'Forscher' : 'Begleiterin';
  if (npc.role === 'trainer') {
    const beaten = s.talked.includes(`beat:${npc.id}`);
    const pool = SPECIES.filter(x => x.biome === s.player.biome && x.rarity !== 'legendary' && x.rarity !== 'mythic');
    const team: Creature[] = [0, 1, 2].map(i => {
      const sp = pool[(i * 3 + npc.x) % pool.length];
      const c = makeCreature(g, sp.id, wildLevel(s.player.biome, sp, Math.random) + 1, { mutation: null });
      return c;
    });
    return {
      html: `<div class="dlg"><div class="mb-head"><span class="npc-face trainer">${icon('sword', 28)}</span><div><b>${npc.name}</b><span class="small muted">${role} · ${BIOMES[s.player.biome].name}</span></div></div>
        <p>${beaten ? 'Revanche? Ich habe weiter trainiert!' : 'Ich erforsche das Kampfverhalten der Kreaturen hier. Zeig mir, was dein Team kann! Wenn du gewinnst, teile ich meine Forschungsdaten mit dir.'}</p>
        <p class="small muted">Gegner: ${team.map(c => `${SPECIES_MAP[c.species].name} (Lv ${c.level})`).join(', ')}${beaten ? '' : ' · Belohnung beim ersten Sieg: 300 Credits, 3 Material, 25 FP'}</p>
        <div class="actions"><button class="btn primary" data-act="trainerfight">Herausforderung annehmen</button><button class="btn ghost" data-act="modalclose">Später</button></div></div>`,
      trainerBattle: { foe: team[0], queue: team.slice(1), name: npc.name },
    };
  }
  let gift = '';
  if (!s.talked.includes(giftKey)) {
    s.talked.push(giftKey);
    if (npc.role === 'professor') { s.capsules.basic += 5; s.resources.samples += 3; gift = 'Hier sind 5 Kapseln und 3 Genproben für heute.'; }
    else { s.resources.credits += 80; s.resources.materials += 1; gift = 'Nimm diese 80 Credits und etwas Evolutionsmaterial.'; }
  }
  healAll(g);
  return {
    html: `<div class="dlg"><div class="mb-head"><span class="npc-face">${icon('lab', 28)}</span><div><b>${npc.name}</b><span class="small muted">${role} · ${BIOMES[s.player.biome].name}</span></div></div>
      <p>${npc.role === 'professor' ? 'Schön dich zu sehen! ' : ''}Ich habe dein Team geheilt.${gift ? ' ' + gift : ''}</p>
      <p class="tip">${icon('star', 12)} ${tip}</p>
      <div class="actions"><button class="btn primary" data-act="modalclose">Danke!</button></div></div>`,
  };
}
