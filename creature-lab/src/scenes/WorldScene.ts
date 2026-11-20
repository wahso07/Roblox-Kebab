import Phaser from 'phaser';
import { BALANCE } from '../config/balance';
import { BIOMES } from '../config/biomes';
import { MUTATIONS } from '../config/mutations';
import { RARITY_INFO } from '../config/rarity';
import { RESEARCH_MAP } from '../config/research';
import { SPECIES_MAP } from '../config/species';
import { markSeen } from '../collection/collection';
import { gainXp, makeCreature } from '../creatures/creatures';
import { pickWildSpecies, wildLevel } from '../encounters/encounters';
import type { Game } from '../game/Game';
import type { BiomeId, Creature, Zone } from '../game/types';
import { lab } from '../laboratory/lab';
import { bridge, type Interactable } from '../ui/bridge';
import { generateMap, zoneAt, type WorldMap } from '../world/mapgen';
import { buildMisc, buildObjects, buildPlayer, buildTileset, creatureTexture } from '../world/tiles';

const TS = 16;

interface Wild {
  id: string;
  c: Creature;
  zone: Zone;
  sprite: Phaser.GameObjects.Sprite;
  shade: Phaser.GameObjects.Image;
  tag?: Phaser.GameObjects.Text;
  tx: number; ty: number;
  wait: number;
  life: number;
  seen: boolean;
  sparkle: number;
}

interface Particle { o: Phaser.GameObjects.Image; vx: number; vy: number; life: number; max: number; fade: boolean }

export class WorldScene extends Phaser.Scene {
  private g!: Game;
  private dpr = 1;
  private map!: WorldMap;
  private layer?: Phaser.Tilemaps.TilemapLayer;
  private tileFrames: HTMLCanvasElement[] = [];
  private tileFrame = 0;
  private animClock = 0;
  private player!: Phaser.GameObjects.Sprite;
  private playerShadow!: Phaser.GameObjects.Image;
  private wilds: Wild[] = [];
  private zoneTiles: Record<Zone, [number, number][]> = { grass: [], water: [], cave: [], any: [] };
  private spawnTimer = 0;
  private nodeSprites = new Map<string, Phaser.GameObjects.Sprite>();
  private chestSprites = new Map<string, Phaser.GameObjects.Sprite>();
  private npcSprites = new Map<string, { s: Phaser.GameObjects.Sprite; bang: Phaser.GameObjects.Image }>();
  private night!: Phaser.GameObjects.Rectangle;
  private light!: Phaser.GameObjects.Image;
  private parts: Particle[] = [];
  private keys!: Record<string, Phaser.Input.Keyboard.Key>;
  private moveTarget: { x: number; y: number } | null = null;
  private walkClock = 0;
  private dir = 0;
  private lastArea = '';
  private stepAcc = 0;
  private wildSeq = 0;
  private built = false;

  constructor() { super('world'); }

  create() {
    this.g = bridge.game;
    this.dpr = (this.game.registry.get('dpr') as number) ?? 1;
    buildPlayer(this, 'player');
    buildPlayer(this, 'npc_professor', '#ffffff', '#c8c8d0', '#5fd068');
    buildPlayer(this, 'npc_guide', '#d8c8a0', '#2a2a30', '#ff8a3d');
    buildPlayer(this, 'npc_trainer', '#4a4f6a', '#e0b050', '#e8574a');
    this.keys = this.input.keyboard!.addKeys('W,A,S,D,UP,DOWN,LEFT,RIGHT,E,SPACE,ENTER') as Record<string, Phaser.Input.Keyboard.Key>;
    for (const k of ['E', 'SPACE', 'ENTER']) this.keys[k].on('down', () => { if (!bridge.paused) this.interact(); });
    this.input.on('pointerdown', (p: Phaser.Input.Pointer) => this.onPointer(p));

    bridge.interact = () => this.interact();
    bridge.endEncounter = (id, r) => this.endEncounter(id, r);
    bridge.travel = b => this.travel(b, 'menu');
    bridge.rebuild = () => this.build(this.g.state.player.biome);
    bridge.worldRectToScreen = r => {
      const cam = this.cameras.main;
      const k = cam.zoom / this.dpr;
      return { x: (r.x - cam.worldView.x) * k, y: (r.y - cam.worldView.y) * k, w: r.w * k, h: r.h * k };
    };
    bridge.nearestCreatureRect = () => {
      let best: Wild | null = null, bd = Infinity;
      for (const w of this.wilds) { const d = Phaser.Math.Distance.Between(w.sprite.x, w.sprite.y, this.player.x, this.player.y); if (d < bd) { bd = d; best = w; } }
      return best ? { x: best.sprite.x - 10, y: best.sprite.y - 22, w: 20, h: 22 } : null;
    };
    this.scale.on('resize', () => this.setZoom());
    this.g.bus.on('loaded', () => this.build(this.g.state.player.biome));
    this.build(this.g.state.player.biome);
  }

  private setZoom() {
    const cssW = this.scale.width / this.dpr, cssH = this.scale.height / this.dpr;
    const k = Phaser.Math.Clamp(Math.floor(Math.min(cssW / (TS * 12), cssH / (TS * 10)) * 2) / 2, 2, 4);
    this.cameras.main.setZoom(k * this.dpr);
  }

  // ------------------------------------------------------------------ world building
  build(biome: BiomeId) {
    this.children.removeAll(true);
    this.wilds = [];
    this.parts = [];
    this.nodeSprites.clear(); this.chestSprites.clear(); this.npcSprites.clear();
    const s = this.g.state;
    this.map = generateMap(biome);
    const m = this.map;
    buildObjects(this, biome);
    buildMisc(this, biome);
    const ts = buildTileset(this, biome);
    this.tileFrames = ts.frames;
    const tm = this.make.tilemap({ data: m.tiles, tileWidth: TS, tileHeight: TS });
    const tileset = tm.addTilesetImage(ts.key, ts.key, TS, TS, 0, 0)!;
    this.layer = tm.createLayer(0, tileset, 0, 0)!.setDepth(-1000);

    for (const o of m.objects) {
      const key = `${o.kind === 'bush' ? 'tree' : o.kind}_${biome}`;
      const img = this.add.sprite(o.x * TS + 8, o.y * TS + 16, key, String(o.kind === 'rock' ? o.v % 2 : o.v % 3)).setOrigin(0.5, 1);
      img.setDepth(img.y);
    }
    for (const g of m.gates) {
      const open = s.unlockedBiomes.includes(g.to);
      this.add.image(g.x * TS + 8, g.y * TS + 16, open ? 'gate_open' : 'gate_locked').setOrigin(0.5, 1).setDepth(g.y * TS + 16);
      this.add.text(g.x * TS + 8, g.y * TS - 20, BIOMES[g.to].name, { fontFamily: 'monospace', fontSize: '7px', color: open ? '#ffffff' : '#ffb547', resolution: 4 }).setOrigin(0.5, 1).setDepth(9000);
    }
    for (const n of m.npcs) {
      const sp = this.add.sprite(n.x * TS + 8, n.y * TS + 16, `npc_${n.role === 'professor' ? 'professor' : n.role === 'trainer' ? 'trainer' : 'guide'}`, '0').setOrigin(0.5, 1).setDepth(n.y * TS + 16);
      const bang = this.add.image(sp.x, sp.y - 24, 'bang').setDepth(9000);
      this.npcSprites.set(n.id, { s: sp, bang });
    }
    for (const n of m.nodes) {
      const sp = this.add.sprite(n.x * TS + 8, n.y * TS + 15, `node_${n.kind}`, '0').setOrigin(0.5, 1).setDepth(n.y * TS + 15);
      this.nodeSprites.set(n.id, sp);
    }
    for (const h of m.hidden) {
      const cs = this.add.sprite(h.x * TS + 8, h.y * TS + 15, 'chest', s.discovered.includes(`chest:${h.id}`) ? '1' : '0').setOrigin(0.5, 1).setDepth(h.y * TS + 15);
      this.chestSprites.set(h.id, cs);
    }

    // zone tiles for spawning
    this.zoneTiles = { grass: [], water: [], cave: [], any: [] };
    for (let y = 0; y < m.h; y++) for (let x = 0; x < m.w; x++) {
      const z = zoneAt(m, x, y);
      if (z && !m.blocked[y][x]) this.zoneTiles[z].push([x, y]);
    }

    // player
    let px = s.player.x, py = s.player.y;
    if (px < 0 || py < 0 || this.blockedAt(px, py)) { px = m.spawn.x * TS + 8; py = m.spawn.y * TS + 12; }
    this.playerShadow = this.add.image(px, py, 'shadow').setDepth(py - 1);
    this.player = this.add.sprite(px, py, 'player', '0').setOrigin(0.5, 0.95).setDepth(py);
    s.player.x = px; s.player.y = py;

    const cam = this.cameras.main;
    cam.setBounds(0, 0, m.w * TS, m.h * TS);
    cam.startFollow(this.player, true, 0.15, 0.15);
    cam.setRoundPixels(true);
    cam.setBackgroundColor(BIOMES[biome].ground.wall);
    this.setZoom();

    this.night = this.add.rectangle(0, 0, m.w * TS, m.h * TS, 0x0a0c24, 0).setOrigin(0).setDepth(9500);
    this.light = this.add.image(px, py, 'light').setDepth(9501).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0);
    for (let i = 0; i < BALANCE.wildPerBiome; i++) this.spawnWild(true);
    this.lastArea = '';
    this.built = true;
    cam.fadeIn(350, 0, 0, 0);
  }

  private blockedAt(px: number, py: number): boolean {
    const tx = Math.floor(px / TS), ty = Math.floor(py / TS);
    if (tx < 0 || ty < 0 || tx >= this.map.w || ty >= this.map.h) return true;
    return this.map.blocked[ty][tx];
  }

  // ------------------------------------------------------------------ wild creatures
  private spawnWild(initial = false) {
    const time = this.g.timeOfDay();
    const zones: Zone[] = ['grass', 'water', 'cave'].filter(z => this.zoneTiles[z as Zone].length) as Zone[];
    if (!zones.length) return;
    const zone = zones[Math.floor(Math.random() * zones.length)];
    const tiles = this.zoneTiles[zone];
    for (let tries = 0; tries < 20; tries++) {
      const [tx, ty] = tiles[Math.floor(Math.random() * tiles.length)];
      const x = tx * TS + 8, y = ty * TS + 12;
      const d = Phaser.Math.Distance.Between(x, y, this.player?.x ?? 0, this.player?.y ?? 0);
      if (d < (initial ? 70 : 120)) continue;
      const sp = pickWildSpecies(this.map.biome, zone, time, Math.random);
      if (!sp) return;
      const c = makeCreature(this.g, sp.id, wildLevel(this.map.biome, sp, Math.random));
      const key = creatureTexture(this, sp.id, c.mutation);
      const shade = this.add.image(x, y, 'shadow').setDepth(y - 1);
      const sprite = this.add.sprite(x, y, key, '0').setOrigin(0.5, 0.94).setScale(0.75).setDepth(y);
      sprite.setAlpha(0);
      this.tweens.add({ targets: sprite, alpha: 1, duration: 500 });
      this.wilds.push({ id: `w${this.wildSeq++}`, c, zone, sprite, shade, tx: x, ty: y, wait: Math.random() * 2, life: 150 + Math.random() * 120, seen: false, sparkle: 0 });
      return;
    }
  }

  private updateWilds(dt: number) {
    const s = this.g.state;
    for (const w of [...this.wilds]) {
      w.life -= dt;
      const d = Phaser.Math.Distance.Between(w.sprite.x, w.sprite.y, this.player.x, this.player.y);
      if (w.life <= 0 && d > 140) { this.removeWild(w, true); continue; }
      if (!w.seen && d < 80 && s.started) {
        w.seen = true;
        markSeen(this.g, w.c.species, w.c.mutation);
        if (w.c.mutation || ['legendary', 'mythic', 'epic'].includes(SPECIES_MAP[w.c.species].rarity)) bridge.toast(w.c.mutation ? `Eine mutierte Kreatur ist in der Nähe!` : `Eine sehr seltene Kreatur ist in der Nähe!`, 'good');
      }
      if (!bridge.paused) {
        if (w.wait > 0) w.wait -= dt;
        else {
          const dx = w.tx - w.sprite.x, dy = w.ty - w.sprite.y;
          const dist = Math.hypot(dx, dy);
          if (dist < 1) {
            w.wait = 1 + Math.random() * 3;
            const tiles = this.zoneTiles[w.zone];
            const cx = Math.floor(w.sprite.x / TS), cy = Math.floor(w.sprite.y / TS);
            const near = tiles.filter(([x, y]) => Math.abs(x - cx) <= 3 && Math.abs(y - cy) <= 3);
            if (near.length) { const [nx, ny] = near[Math.floor(Math.random() * near.length)]; w.tx = nx * TS + 8; w.ty = ny * TS + 12; }
          } else {
            const sp = 16 * dt;
            w.sprite.x += (dx / dist) * Math.min(sp, dist);
            w.sprite.y += (dy / dist) * Math.min(sp, dist);
            w.sprite.setFlipX(dx < 0);
          }
        }
      }
      w.sprite.setFrame(Math.floor(this.animClock * 2.5 + w.c.uid) % 2 ? '1' : '0');
      w.sprite.setDepth(w.sprite.y);
      w.shade.setPosition(w.sprite.x, w.sprite.y).setDepth(w.sprite.y - 1);
      // name tag & scanner info when close
      const show = d < 48 || (lab.scanner(s) >= 1 && d < 110);
      if (show && !w.tag) {
        const sp = SPECIES_MAP[w.c.species];
        const known = (s.dex[w.c.species]?.caught ?? 0) > 0;
        const rar = lab.scanner(s) >= 1 ? ` · ${RARITY_INFO[sp.rarity].name}` : '';
        const mut = w.c.mutation && lab.scanner(s) >= 2 ? ` · ${MUTATIONS[w.c.mutation].name}` : '';
        w.tag = this.add.text(0, 0, `${known ? sp.name : '???'} Lv${w.c.level}${rar}${mut}`, { fontFamily: 'monospace', fontSize: '6px', color: lab.scanner(s) >= 1 ? RARITY_INFO[sp.rarity].color : '#ffffff', backgroundColor: '#000000aa', padding: { x: 2, y: 1 }, resolution: 4 }).setOrigin(0.5, 1).setDepth(9100);
      } else if (!show && w.tag) { w.tag.destroy(); w.tag = undefined; }
      w.tag?.setPosition(w.sprite.x, w.sprite.y - 24);
      // sparkles for special creatures
      const rarity = SPECIES_MAP[w.c.species].rarity;
      if (w.c.mutation || rarity === 'legendary' || rarity === 'mythic') {
        w.sparkle -= dt;
        if (w.sparkle <= 0) {
          w.sparkle = 0.25;
          const col = w.c.mutation ? MUTATIONS[w.c.mutation].particle : RARITY_INFO[rarity].color;
          this.particle(w.sprite.x + (Math.random() - 0.5) * 16, w.sprite.y - 6 - Math.random() * 14, 0, -10, 0.9, Phaser.Display.Color.HexStringToColor(col).color, 1);
        }
      }
    }
    this.spawnTimer -= dt;
    if (this.spawnTimer <= 0) {
      this.spawnTimer = BALANCE.wildRespawn;
      if (this.wilds.length < BALANCE.wildPerBiome) this.spawnWild();
    }
  }

  private removeWild(w: Wild, fade = false) {
    this.wilds = this.wilds.filter(x => x !== w);
    w.tag?.destroy();
    if (fade) this.tweens.add({ targets: [w.sprite, w.shade], alpha: 0, duration: 400, onComplete: () => { w.sprite.destroy(); w.shade.destroy(); } });
    else { w.sprite.destroy(); w.shade.destroy(); }
  }

  private endEncounter(id: string, result: 'caught' | 'won' | 'fled' | 'lost') {
    const w = this.wilds.find(x => x.id === id);
    this.g.inBattle = false;
    bridge.paused = false;
    if (!w) return;
    if (result === 'caught' || result === 'won') this.removeWild(w, true);
    else {
      // the creature runs away a bit
      const dx = w.sprite.x - this.player.x, dy = w.sprite.y - this.player.y;
      const l = Math.hypot(dx, dy) || 1;
      w.tx = w.sprite.x + (dx / l) * 40; w.ty = w.sprite.y + (dy / l) * 40;
      if (this.blockedAt(w.tx, w.ty)) { w.tx = w.sprite.x; w.ty = w.sprite.y; }
      w.wait = 0;
      if (result === 'lost') { this.player.x -= (dx / l) * 12; this.player.y -= (dy / l) * 12; }
    }
  }

  // ------------------------------------------------------------------ interaction
  private nearest(): (Interactable & { dist: number }) | null {
    const s = this.g.state;
    const px = this.player.x, py = this.player.y;
    const R = BALANCE.interactRadius;
    let best: (Interactable & { dist: number }) | null = null;
    const consider = (it: Interactable, x: number, y: number, r = R) => {
      const d = Phaser.Math.Distance.Between(px, py, x, y);
      if (d <= r && (!best || d < best.dist)) best = { ...it, dist: d };
    };
    for (const w of this.wilds) {
      const sp = SPECIES_MAP[w.c.species];
      const known = (s.dex[w.c.species]?.caught ?? 0) > 0;
      consider({ kind: 'creature', id: w.id, label: `Begegnen: ${known ? sp.name : '???'}` }, w.sprite.x, w.sprite.y, R + 6);
    }
    for (const n of this.map.npcs) consider({ kind: 'npc', id: n.id, label: `Reden: ${n.name}` }, n.x * TS + 8, n.y * TS + 12, R + 4);
    const now = Date.now();
    for (const n of this.map.nodes) if ((s.nodes[n.id] ?? 0) <= now) consider({ kind: 'node', id: n.id, label: n.kind === 'herb' ? 'Kraut sammeln' : n.kind === 'ore' ? 'Erz abbauen' : 'Relikt bergen' }, n.x * TS + 8, n.y * TS + 10);
    for (const h of this.map.hidden) if (!s.discovered.includes(`chest:${h.id}`)) consider({ kind: 'chest', id: h.id, label: 'Truhe öffnen' }, h.x * TS + 8, h.y * TS + 10);
    for (const gt of this.map.gates) {
      const open = s.unlockedBiomes.includes(gt.to);
      consider({ kind: 'gate', id: gt.id, label: open ? `Reisen: ${BIOMES[gt.to].name}` : `Gesperrt: ${BIOMES[gt.to].name}`, locked: !open }, gt.x * TS + 8, gt.y * TS + 10, R + 6);
    }
    return best;
  }

  interact() {
    if (bridge.paused) return;
    const it = this.nearest();
    if (!it) return;
    const s = this.g.state;
    switch (it.kind) {
      case 'creature': {
        const w = this.wilds.find(x => x.id === it.id);
        if (!w) return;
        bridge.paused = true;
        this.g.inBattle = true;
        s.stats.encounters++;
        markSeen(this.g, w.c.species, w.c.mutation);
        bridge.onEncounter(w.c, w.id);
        break;
      }
      case 'npc': {
        const n = this.map.npcs.find(x => x.id === it.id);
        if (n) bridge.onNpc(n);
        break;
      }
      case 'node': {
        const n = this.map.nodes.find(x => x.id === it.id)!;
        s.nodes[n.id] = Date.now() + BALANCE.nodeRespawn * 1000;
        s.stats.nodesCollected++;
        let msg = '';
        if (n.kind === 'herb') { const k = 1 + Math.floor(Math.random() * 2); s.resources.samples += k; msg = `+${k} Genproben`; }
        else if (n.kind === 'ore') { s.resources.credits += 15; if (Math.random() < 0.55) { s.resources.materials++; msg = '+1 Evolutionsmaterial, +15 Credits'; } else msg = '+15 Credits'; }
        else { s.resources.credits += 25; this.g.addRp(3); msg = '+25 Credits, +Forschungspunkte'; }
        this.g.addResearcherXp(8);
        bridge.toast(msg, 'good');
        this.burst(n.x * TS + 8, n.y * TS + 8, 0xfff2a8);
        this.g.bus.emit('collect');
        break;
      }
      case 'chest': {
        s.discovered.push(`chest:${it.id}`);
        const reward = BALANCE.rewards.hiddenCredits;
        s.resources.credits += reward; s.resources.materials += 2; s.capsules.plus += 2;
        this.g.addResearcherXp(60);
        this.chestSprites.get(it.id)?.setFrame('1');
        this.burst(this.chestSprites.get(it.id)!.x, this.chestSprites.get(it.id)!.y - 6, 0xffd24a);
        bridge.toast(`Truhe: +${reward} Credits, +2 Evolutionsmaterial, +2 Plus-Kapseln!`, 'good');
        break;
      }
      case 'gate': {
        const gt = this.map.gates.find(x => x.id === it.id)!;
        if (it.locked) {
          const r = BIOMES[gt.to].research;
          bridge.toast(`Gesperrt. Benötigt Forschung „${r ? RESEARCH_MAP[r].name : '?'}“ im Labor.`, 'warn');
          return;
        }
        this.travel(gt.to, this.map.biome);
        break;
      }
    }
  }

  travel(to: BiomeId, from: BiomeId | 'menu') {
    const s = this.g.state;
    if (!s.unlockedBiomes.includes(to)) return;
    const cam = this.cameras.main;
    bridge.paused = true;
    cam.fadeOut(300, 0, 0, 0);
    cam.once('camerafadeoutcomplete', () => {
      s.player.biome = to;
      const m = generateMap(to);
      const back = m.gates.find(g => g.to === from);
      if (back) { s.player.x = back.x * TS + (back.x < m.w / 2 ? 24 : -8); s.player.y = back.y * TS + 12; }
      else { s.player.x = m.spawn.x * TS + 8; s.player.y = m.spawn.y * TS + 12; }
      this.build(to);
      bridge.paused = false;
      this.g.bus.emit('travel', to);
    });
  }

  private onPointer(p: Phaser.Input.Pointer) {
    if (bridge.paused || p.wasTouch) return; // touch uses the joystick
    const wp = this.cameras.main.getWorldPoint(p.x, p.y);
    const near = this.nearest();
    if (near && Phaser.Math.Distance.Between(wp.x, wp.y, this.player.x, this.player.y) < 30) { this.interact(); return; }
    this.moveTarget = { x: wp.x, y: wp.y };
  }

  // ------------------------------------------------------------------ effects
  private particle(x: number, y: number, vx: number, vy: number, life: number, tint: number, scale = 1, fade = true) {
    if (this.parts.length > 220) return;
    const o = this.add.image(x, y, 'dot').setTint(tint).setScale(scale * 0.5).setDepth(9200);
    this.parts.push({ o, vx, vy, life, max: life, fade });
  }
  private burst(x: number, y: number, tint: number) {
    for (let i = 0; i < 12; i++) this.particle(x, y, (Math.random() - 0.5) * 50, -Math.random() * 40, 0.7, tint, 1);
  }
  private ambient(dt: number) {
    const b = BIOMES[this.map.biome];
    const cam = this.cameras.main.worldView;
    const rate = { leaves: 2, embers: 6, snow: 10, sparkles: 5, fog: 3 }[b.particle];
    if (Math.random() < rate * dt) {
      const x = cam.x + Math.random() * cam.width, y = cam.y + Math.random() * cam.height;
      switch (b.particle) {
        case 'leaves': this.particle(x, cam.y - 4, 8 + Math.random() * 8, 14, 6, 0x9fd06a, 1.2); break;
        case 'embers': this.particle(x, cam.y + cam.height, (Math.random() - 0.5) * 6, -18, 5, Math.random() < 0.5 ? 0xff8a3d : 0xffd04a, 1); break;
        case 'snow': this.particle(x, cam.y - 4, (Math.random() - 0.5) * 6 - 4, 16, 7, 0xffffff, 1); break;
        case 'sparkles': this.particle(x, y, 0, -3, 1.6, Math.random() < 0.5 ? 0x7fe0ff : 0xd7a8ff, 1); break;
        case 'fog': this.particle(x, y, 4, 0, 5, 0x8a9a9a, 6); break;
      }
    }
  }

  // ------------------------------------------------------------------ main loop
  update(_t: number, deltaMs: number) {
    if (!this.built) return;
    const dt = Math.min(0.1, deltaMs / 1000);
    const s = this.g.state;
    this.animClock += dt;

    // animated water / grass
    const f = Math.floor(this.animClock * 2) % 2;
    if (f !== this.tileFrame && this.layer) {
      this.tileFrame = f;
      const tex = this.textures.get(`tiles_${this.map.biome}`) as Phaser.Textures.CanvasTexture;
      tex.getContext().drawImage(this.tileFrames[f], 0, 0);
      tex.refresh();
    }

    // movement
    let mx = 0, my = 0;
    if (!bridge.paused) {
      const k = this.keys;
      if (k.A.isDown || k.LEFT.isDown) mx -= 1;
      if (k.D.isDown || k.RIGHT.isDown) mx += 1;
      if (k.W.isDown || k.UP.isDown) my -= 1;
      if (k.S.isDown || k.DOWN.isDown) my += 1;
      if (Math.abs(bridge.move.x) + Math.abs(bridge.move.y) > 0.15) { mx = bridge.move.x; my = bridge.move.y; this.moveTarget = null; }
      if (mx || my) this.moveTarget = null;
      if (this.moveTarget) {
        const dx = this.moveTarget.x - this.player.x, dy = this.moveTarget.y - this.player.y;
        const dist = Math.hypot(dx, dy);
        if (dist < 3) this.moveTarget = null; else { mx = dx / dist; my = dy / dist; }
      }
    }
    const len = Math.hypot(mx, my);
    if (len > 0) {
      if (len > 1) { mx /= len; my /= len; }
      const sp = BALANCE.playerSpeed * lab.speed(s) * dt;
      const nx = this.player.x + mx * sp, ny = this.player.y + my * sp;
      const foot = (x: number, y: number) => this.blockedAt(x - 4, y - 2) || this.blockedAt(x + 4, y - 2) || this.blockedAt(x - 4, y + 1) || this.blockedAt(x + 4, y + 1);
      const before = { x: this.player.x, y: this.player.y };
      if (!foot(nx, this.player.y)) this.player.x = nx;
      if (!foot(this.player.x, ny)) this.player.y = ny;
      if (before.x === this.player.x && before.y === this.player.y) this.moveTarget = null;
      this.dir = Math.abs(mx) > Math.abs(my) ? (mx < 0 ? 1 : 2) : my < 0 ? 3 : 0;
      this.walkClock += dt * 8;
      this.stepAcc += Math.hypot(this.player.x - before.x, this.player.y - before.y);
      if (this.stepAcc > TS) { this.stepAcc = 0; s.stats.steps++; }
    } else this.walkClock = 0;
    const frame = len > 0 ? 1 + (Math.floor(this.walkClock) % 2) : 0;
    this.player.setFrame(String(this.dir * 3 + frame));
    this.player.setDepth(this.player.y);
    this.playerShadow.setPosition(this.player.x, this.player.y).setDepth(this.player.y - 1);
    s.player.x = this.player.x; s.player.y = this.player.y; s.player.dir = this.dir;

    // areas & hidden spots (only once the game has started)
    const live = s.started;
    this.player.setVisible(live); this.playerShadow.setVisible(live);
    const tx = Math.floor(this.player.x / TS), ty = Math.floor(this.player.y / TS);
    const area = this.map.areas.find(a => tx >= a.x0 && tx < a.x1 && ty >= a.y0 && ty < a.y1);
    if (area && live) {
      bridge.areaName = area.name;
      if (area.id !== this.lastArea) {
        this.lastArea = area.id;
        if (!s.discovered.includes(area.id)) {
          s.discovered.push(area.id);
          this.g.addResearcherXp(BALANCE.rewards.discoveryXp);
          this.g.addRp(2);
          for (const uid of s.team) { const c = s.creatures.find(x => x.uid === uid); if (c) gainXp(this.g, c, 15); }
          bridge.toast(`Neues Gebiet entdeckt: ${area.name}`, 'good');
        }
      }
    }
    if (live) for (const h of this.map.hidden) {
      if (!s.discovered.includes(h.id) && Math.abs(h.x - tx) <= 2 && Math.abs(h.y - ty) <= 2) {
        s.discovered.push(h.id);
        this.g.addResearcherXp(50);
        bridge.toast('Versteckten Ort gefunden!', 'good');
      }
    }

    // interaction hint
    const near = bridge.paused || !live ? null : this.nearest();
    bridge.context = near ? { kind: near.kind, id: near.id, label: near.label, locked: near.locked } : null;

    // nodes / npc markers
    const now = Date.now();
    for (const n of this.map.nodes) {
      const sp = this.nodeSprites.get(n.id);
      if (!sp) continue;
      const active = (s.nodes[n.id] ?? 0) <= now;
      sp.setVisible(active);
      if (active) sp.setFrame(Math.floor(this.animClock * 2 + n.x) % 2 ? '1' : '0');
    }
    for (const n of this.map.npcs) {
      const v = this.npcSprites.get(n.id);
      if (!v) continue;
      const fresh = !s.talked.includes(`gift:${n.id}:${new Date().toDateString()}`) || (n.role === 'trainer' && !s.talked.includes(`beat:${n.id}`));
      v.bang.setVisible(fresh).setY(v.s.y - 24 + Math.round(Math.sin(this.animClock * 4)));
      const dx = this.player.x - v.s.x;
      v.s.setFrame(Math.abs(dx) < 30 ? (dx < 0 ? '3' : '6') : '0');
    }

    this.updateWilds(dt);

    // day / night
    const dark = this.g.darkness();
    this.night.setFillStyle(0x0a0c24, dark * 0.55);
    this.light.setPosition(this.player.x, this.player.y - 6).setAlpha(dark * 0.55).setScale(0.6);

    this.ambient(dt);
    for (let i = this.parts.length - 1; i >= 0; i--) {
      const p = this.parts[i];
      p.life -= dt;
      p.o.x += p.vx * dt; p.o.y += p.vy * dt;
      if (p.fade) p.o.setAlpha(Math.max(0, Math.min(1, p.life / p.max) * (p.o.scale > 2 ? 0.25 : 1)));
      if (p.life <= 0) { p.o.destroy(); this.parts.splice(i, 1); }
    }
  }
}
