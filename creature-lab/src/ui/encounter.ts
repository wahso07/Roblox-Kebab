import { ABILITIES } from '../config/abilities';
import { BIOMES } from '../config/biomes';
import { ELEMENT_INFO } from '../config/elements';
import { CAPSULES, CAPSULE_IDS } from '../config/items';
import { SPECIES_MAP } from '../config/species';
import { audio } from '../audio/audio';
import { Battle, type BattleEvent } from '../battles/battle';
import { attemptCatch, catchChance } from '../catching/catching';
import { displayName, maxHp } from '../creatures/creatures';
import type { Game } from '../game/Game';
import type { CapsuleId, Creature } from '../game/types';
import { lab } from '../laboratory/lab';
import { escapeHtml, fmt } from '../utils/format';
import { bridge } from './bridge';
import { bar, btn, cimg, el, mut, rar } from './common';
import { icon } from './icons';

type Mode = 'main' | 'fight' | 'catch' | 'switch' | 'busy' | 'done';

/** Full-screen encounter: inspect, battle and catch a wild creature (or fight a trainer). */
export class EncounterUI {
  private root: HTMLElement;
  private battle!: Battle;
  private wild!: Creature;
  private id = '';
  private mode: Mode = 'main';
  private line = '';
  private result: 'caught' | 'won' | 'fled' | 'lost' | null = null;
  private trainer: string | null = null;
  private onTrainerWin: (() => void) | null = null;
  open = false;

  constructor(private g: Game, private notify: (t: string, k?: 'good' | 'warn' | 'info') => void) {
    this.root = document.createElement('div');
    this.root.id = 'encounter';
    this.root.hidden = true;
    document.getElementById('ui')!.appendChild(this.root);
    this.root.addEventListener('click', e => {
      const t = (e.target as HTMLElement).closest('[data-enc]') as HTMLElement | null;
      if (!t || (t as HTMLButtonElement).disabled) return;
      this.action(t.dataset.enc!, t.dataset.arg ?? '');
    });
  }

  start(wild: Creature, id: string, opts: { trainer?: string; queue?: Creature[]; onWin?: () => void } = {}) {
    this.wild = wild;
    this.id = id;
    this.trainer = opts.trainer ?? null;
    this.onTrainerWin = opts.onWin ?? null;
    this.battle = new Battle(this.g, wild, { trainer: opts.trainer, queue: opts.queue });
    this.mode = 'main';
    this.result = null;
    const sp = SPECIES_MAP[wild.species];
    const known = (this.g.state.dex[wild.species]?.caught ?? 0) > 0;
    this.line = this.trainer ? `${this.trainer} fordert dich heraus!` : `Ein wildes ${known ? sp.name : 'unbekanntes Wesen'} (Stufe ${wild.level}) erscheint!${wild.mutation ? ' Es sieht ungewöhnlich aus …' : ''}`;
    this.open = true;
    this.root.hidden = false;
    document.getElementById('ui')!.classList.add('in-encounter');
    this.root.className = `biome-${this.g.state.player.biome}`;
    audio.play('event');
    this.render(true);
  }

  private close() {
    this.open = false;
    this.root.hidden = true;
    document.getElementById('ui')!.classList.remove('in-encounter');
    this.g.inBattle = false;
    if (!this.trainer) bridge.endEncounter(this.id, this.result ?? 'fled');
    else { bridge.paused = false; }
    this.g.bus.emit('encounterEnd', this.result);
  }

  private render(entrance = false) {
    const b = this.battle;
    const s = this.g.state;
    const foe = b.foe.c, me = b.player.c;
    const sp = SPECIES_MAP[foe.species];
    const known = (s.dex[foe.species]?.caught ?? 0) > 0 || !!this.trainer;
    let actions = '';
    switch (this.mode) {
      case 'main':
        actions = `<div class="eact">
          ${btn(`${icon('sword', 16)} Kämpfen`, '', '', { cls: 'big', disabled: !b.canFight() }).replace('data-act=""', 'data-enc="fightmenu"')}
          ${this.trainer ? '' : btn(`${icon('capsule', 16)} Fangen`, '', '', { cls: 'big primary' }).replace('data-act=""', 'data-enc="catchmenu"')}
          ${btn(`${icon('creatures', 16)} Wechseln`, '', '', { cls: 'big' }).replace('data-act=""', 'data-enc="switchmenu"')}
          ${btn(`${icon('run', 16)} ${this.trainer ? 'Aufgeben' : 'Fliehen'}`, '', '', { cls: 'big ghost' }).replace('data-act=""', 'data-enc="flee"')}</div>`;
        break;
      case 'fight':
        actions = `<div class="eact abil">${SPECIES_MAP[me.species].abilities.map(a => {
          const d = ABILITIES[a];
          const c = d.element === 'neutral' ? '#a2acb8' : ELEMENT_INFO[d.element].color;
          return `<button class="btn ab" style="--c:${c}" data-enc="ability" data-arg="${a}"><b>${d.name}</b><small>${d.power ? `Stärke ${d.power} · ${Math.round(d.acc * 100)} %` : d.desc}</small></button>`;
        }).join('')}</div>${this.backBtn()}`;
        break;
      case 'catch':
        actions = `<div class="eact caps">${CAPSULE_IDS.filter(id => lab.capsuleUnlocked(s, id) || s.capsules[id] > 0).map(id => {
          const c = CAPSULES[id];
          const p = catchChance(this.g, foe, id);
          return `<button class="btn cap" data-enc="throw" data-arg="${id}"${s.capsules[id] <= 0 ? ' disabled' : ''}><span class="capsule" style="--c:${c.color}"></span><b>${c.name}</b><small>${s.capsules[id]}× · Chance ${Math.round(p * 100)} %</small></button>`;
        }).join('')}</div><p class="small muted center">Tipp: Geschwächte Kreaturen fängt man viel leichter.</p>${this.backBtn()}`;
        break;
      case 'switch':
        actions = `<div class="eact sw">${s.team.map(uid => s.creatures.find(c => c.uid === uid)!).filter(Boolean).map(c =>
          `<button class="btn swc" data-enc="switch" data-arg="${c.uid}"${c.hp <= 0 || c.uid === me.uid ? ' disabled' : ''}>${cimg(c, 2)}<b>${escapeHtml(displayName(c))}</b><small>Stufe ${c.level} · ${Math.round(c.hp)}/${maxHp(c)} KP</small></button>`).join('')}</div>${this.backBtn()}`;
        break;
      case 'done': {
        const r = b.rewardSummary;
        const title = this.result === 'caught' ? `${sp.name} gefangen!` : this.result === 'won' ? 'Gewonnen!' : this.result === 'lost' ? 'Dein Team ist erschöpft.' : 'Entkommen.';
        actions = `<div class="eresult ${this.result}"><b>${title}</b>${r.xp ? `<span class="small">+${r.xp} EP · +${fmt(r.credits)} Credits${r.samples ? ` · +${r.samples} Genproben` : ''}${r.materials ? ` · +${r.materials} Material` : ''}</span>` : ''}
          ${this.result === 'lost' ? '<span class="small muted">Deine Kreaturen erholen sich beim Erkunden. Im Kreaturen-Menü kannst du sofort heilen.</span>' : ''}</div>
          <button class="btn primary wide" data-enc="close">Weiter</button>`;
        break;
      }
      case 'busy': actions = '<div class="eact"><span class="small muted center">…</span></div>'; break;
    }
    this.root.innerHTML = `<div class="ebox">
      <div class="estage">
        <div class="foe-card"><div class="nm"><b>${known ? sp.name : '???'}</b> <span class="small">Lv ${foe.level}</span></div>
          <div class="badges">${el(sp.element, true)}${known ? rar(sp.rarity) : ''}${mut(foe.mutation)}</div>
          ${bar(foe.hp / maxHp(foe), foe.hp < maxHp(foe) * 0.3 ? 'hp warn' : 'hp')}</div>
        <div class="foe ${entrance ? 'enter' : ''}" id="foeSprite">${cimg(foe, 6, true)}</div>
        <div class="me" id="meSprite">${cimg(me, 5, true, 'flip')}</div>
        <div class="me-card"><div class="nm"><b>${escapeHtml(displayName(me))}</b> <span class="small">Lv ${me.level}</span></div>
          ${bar(me.hp / maxHp(me), me.hp < maxHp(me) * 0.3 ? 'hp warn' : 'hp')}<span class="small">${Math.ceil(me.hp)}/${maxHp(me)} KP</span></div>
        <div id="capsuleFx"></div>
      </div>
      <div class="elog">${this.line}</div>
      ${actions}
    </div>`;
  }

  private backBtn() { return '<button class="btn ghost wide sm" data-enc="back">Zurück</button>'; }

  private async play(events: BattleEvent[]) {
    this.mode = 'busy';
    for (const ev of events) {
      this.line = ev.text;
      this.render();
      const tgt = ev.actor === 'player' ? 'foeSprite' : 'meSprite';
      const src = ev.actor === 'player' ? 'meSprite' : 'foeSprite';
      document.getElementById(src)?.classList.add('lunge');
      if (ev.damage) { document.getElementById(tgt)?.classList.add('hit'); audio.play('hit'); }
      else if (ev.heal) audio.play('heal');
      else if (ev.miss) audio.play('miss');
      await wait(650);
    }
    const b = this.battle;
    if (b.over === 'won') { this.result = 'won'; this.line = this.trainer ? `Du hast ${this.trainer} besiegt!` : 'Die wilde Kreatur ist besiegt und flieht.'; this.mode = 'done'; audio.play('win'); if (this.trainer) this.onTrainerWin?.(); }
    else if (b.over === 'lost') { this.result = 'lost'; this.line = 'Keine deiner Kreaturen kann noch kämpfen.'; this.mode = 'done'; }
    else this.mode = 'main';
    this.render();
  }

  private async action(a: string, arg: string) {
    audio.play('click');
    const b = this.battle;
    switch (a) {
      case 'fightmenu': this.mode = 'fight'; this.render(); return;
      case 'catchmenu': this.mode = 'catch'; this.render(); return;
      case 'switchmenu': this.mode = 'switch'; this.render(); return;
      case 'back': this.mode = 'main'; this.render(); return;
      case 'close': this.close(); return;
      case 'ability': await this.play(b.turn(arg)); return;
      case 'switch': await this.play(b.switchTo(Number(arg))); return;
      case 'flee': {
        if (this.trainer) { this.result = 'fled'; this.close(); return; }
        if (b.tryFlee()) { this.result = 'fled'; this.line = 'Du bist entkommen.'; this.mode = 'done'; this.render(); }
        else { this.line = 'Flucht gescheitert!'; await this.play(b.foeMove()); }
        return;
      }
      case 'throw': await this.throwCapsule(arg as CapsuleId); return;
    }
  }

  private async throwCapsule(cap: CapsuleId) {
    const r = attemptCatch(this.g, this.wild, cap);
    if (!r) return;
    this.mode = 'busy';
    this.line = `Du wirfst eine ${CAPSULES[cap].name}!`;
    this.render();
    const fx = document.getElementById('capsuleFx')!;
    const foe = document.getElementById('foeSprite')!;
    fx.innerHTML = `<span class="capsule big fly" style="--c:${CAPSULES[cap].color}"></span>`;
    audio.play('throw');
    await wait(600);
    foe.classList.add('absorbed');
    fx.firstElementChild?.classList.add('land');
    await wait(450);
    for (let i = 0; i < r.shakes; i++) {
      fx.firstElementChild?.classList.remove('shake'); void (fx.firstElementChild as HTMLElement)?.offsetWidth;
      fx.firstElementChild?.classList.add('shake');
      audio.play('shake');
      this.line = '.'.repeat(i + 1);
      document.querySelector('#encounter .elog')!.textContent = `Die Kapsel wackelt${'.'.repeat(i + 1)}`;
      await wait(700);
    }
    if (r.success) {
      fx.firstElementChild?.classList.add('sealed');
      audio.play('caught');
      await wait(500);
      const res = this.g.completeCatch(this.wild, this.g.state.player.biome);
      this.result = 'caught';
      this.line = res.ok ? res.msg! : res.msg!;
      if (!res.ok) { this.result = 'fled'; this.notify(res.msg!, 'warn'); }
      this.mode = 'done';
      this.render();
      return;
    }
    fx.firstElementChild?.classList.add('burst');
    foe.classList.remove('absorbed');
    audio.play('break');
    await wait(400);
    fx.innerHTML = '';
    // the creature may run away after breaking free
    if (Math.random() < 0.12 + (SPECIES_MAP[this.wild.species].rarity === 'legendary' ? 0.15 : 0)) {
      this.result = 'fled';
      this.line = `Es hat sich befreit und ist in ${BIOMES[this.g.state.player.biome].name} verschwunden!`;
      this.mode = 'done';
      this.render();
      return;
    }
    this.line = r.shakes === 2 ? 'Fast! Es hat sich in letzter Sekunde befreit.' : 'Es hat sich befreit!';
    this.render();
    await wait(500);
    if (this.battle.canFight()) await this.play(this.battle.foeMove());
    else { this.mode = 'main'; this.render(); }
  }
}

const wait = (ms: number) => new Promise(r => setTimeout(r, ms));
