import Phaser from 'phaser';
import { BUILDING_MAP } from '../config/buildings';
import { FLOORS } from '../config/floors';
import type { Game } from '../game/Game';
import type { Building } from '../game/types';
import { checkSlot, occupied } from '../buildings/buildings';
import { visualStage } from '../production/levels';
import { bridge, type Hit } from '../ui/bridge';
import { L, floorBottom, floorTop, rockX, slotX } from '../world/layout';
import { PAL, RES_COLOR, hex } from '../world/palette';
import { BUILD_H, buildW, generateTextures } from '../world/textures';

interface BView {
  sprite: Phaser.GameObjects.Image;
  scaff: Phaser.GameObjects.Image;
  barBg: Phaser.GameObjects.Rectangle;
  bar: Phaser.GameObjects.Rectangle;
  led: Phaser.GameObjects.Rectangle;
  icon: Phaser.GameObjects.Image;
  iconBg: Phaser.GameObjects.Rectangle;
  stage: number;
  phase: number;
  smokeT: number;
}

interface EView {
  sprite: Phaser.GameObjects.Image;
  x: number;
  vx: number;
  pause: number;
  key: string;
}

interface Particle {
  obj: Phaser.GameObjects.Image | Phaser.GameObjects.BitmapText;
  vx: number;
  vy: number;
  life: number;
  max: number;
  stopX?: number;
}

/** The pixel font has no umlauts. */
const pixText = (t: string) => t.toUpperCase().replace(/Ä/g, 'AE').replace(/Ö/g, 'OE').replace(/Ü/g, 'UE').replace(/ß/g, 'SS');

const CHIMNEY: Record<string, [number, number]> = {
  ore_processing: [28, 3], fuel_refinery: [23, 0], power_station: [39, 4], generator: [26, 5],
  reactor: [38, 6], deep_drill: [66, 17], geothermal: [14, 4],
};

export class WorldScene extends Phaser.Scene {
  private g!: Game;
  private dpr = 1;
  private floorLayer!: Phaser.GameObjects.Container;
  private floorSig = '';
  private views = new Map<number, BView>();
  private emps = new Map<number, EView>();
  private conveyors: Phaser.GameObjects.TileSprite[] = [];
  private shaft!: Phaser.GameObjects.TileSprite;
  private cab!: Phaser.GameObjects.Image;
  private head!: Phaser.GameObjects.Image;
  private cabY = 0;
  private cabDir = 1;
  private cabWait = 0;
  private hl!: Phaser.GameObjects.Graphics;
  private ghost!: Phaser.GameObjects.Image;
  private parts: Particle[] = [];
  private lastPop = new Map<number, number>();
  private clock = 0;
  // input state
  private down = false;
  private dragging = false;
  private pinching = false;
  private startX = 0;
  private startY = 0;
  private lastX = 0;
  private lastY = 0;
  private velX = 0;
  private velY = 0;
  private pinchDist = 0;
  private pinchZoom = 1;

  constructor() {
    super('world');
  }

  create(): void {
    this.g = bridge.game;
    this.dpr = (this.game.registry.get('dpr') as number) ?? 1;
    generateTextures(this);

    const cam = this.cameras.main;
    cam.setBackgroundColor(PAL.void);
    cam.roundPixels = true;

    this.add.image(-400, -L.SURFACE_H - 400, 'sky').setOrigin(0).setDisplaySize(L.WORLD_W + 800, L.SURFACE_H + 400).setDepth(-10);
    this.add.tileSprite(-400, -22, L.WORLD_W + 800, 20, 'skyline').setOrigin(0).setDepth(-8);
    this.add.tileSprite(-400, 0, L.WORLD_W + 800, 4 * L.FLOOR_H, 'rock').setOrigin(0).setDepth(-9);
    this.add.tileSprite(-400, 4 * L.FLOOR_H, L.WORLD_W + 800, 2000, 'rockdeep').setOrigin(0).setDepth(-9);
    // Surface
    this.add.tileSprite(-400, -2, L.WORLD_W + 800, L.SLAB_H, 'slab').setOrigin(0).setDepth(-5);
    this.head = this.add.image(L.SHAFT_X - 5, -2, 'headframe', 'f0').setOrigin(0, 1).setDepth(-4);
    this.add.image(L.X0 + 24, -2, 'hq').setOrigin(0, 1).setDepth(-4);
    this.add.bitmapText(L.X0 + 104, -30, 'pix', 'UNDERGROUND EMPIRE').setTint(hex(PAL.orange2)).setDepth(-4).setScale(2);

    this.shaft = this.add.tileSprite(L.SHAFT_X, -2, L.SHAFT_W, 100, 'shaft').setOrigin(0).setDepth(1);
    this.cab = this.add.image(L.SHAFT_X + 2, 0, 'cab').setOrigin(0, 1).setDepth(6);
    this.floorLayer = this.add.container(0, 0).setDepth(0);
    this.hl = this.add.graphics().setDepth(20);
    this.ghost = this.add.image(0, 0, 'b_generator_0', 'f0').setOrigin(0, 1).setAlpha(0.55).setDepth(19).setVisible(false);

    this.setupInput();
    this.wireBus();
    this.scale.on('resize', () => this.clampCamera());

    bridge.focusFloor = d => this.focusFloor(d);
    bridge.focusBuilding = uid => {
      const b = this.g.state.buildings.find(x => x.uid === uid);
      if (b) this.panTo(slotX(b.slot) + buildW(BUILDING_MAP[b.type].size) / 2, floorBottom(b.floor) - 20);
    };
    bridge.popText = (t, x, y, c) => this.popText(t, x, y, c);
    bridge.digFx = (x, y, a) => this.digEffect(x, y, a);
    bridge.worldRectToScreen = r => {
      const c = this.cameras.main;
      const k = c.zoom / this.dpr;
      return { x: (r.x - c.worldView.x) * k, y: (r.y - c.worldView.y) * k, w: r.w * k, h: r.h * k };
    };

    this.rebuildFloors();
    this.resetZoom();
    this.focusFloor(1, false);
  }

  // ---------------------------------------------------------------- camera
  private defaultZoom(): number {
    const w = this.scale.width, h = this.scale.height;
    const usableH = h - (bridge.insets.top + bridge.insets.bottom) * this.dpr;
    const usableW = w - bridge.insets.right * this.dpr;
    const content = rockX(this.g.state.floors[0].slots) + L.ROCKFACE_W + 12;
    const z = Math.min(usableW / Math.max(content, L.X0 + 6 * L.SLOT_W + 26), usableH / (2.4 * L.FLOOR_H));
    return Math.max(1, Math.floor(z * 2) / 2);
  }
  private resetZoom() {
    this.cameras.main.setZoom(this.defaultZoom());
  }
  private zoomLimits(): [number, number] {
    const w = this.scale.width;
    return [Math.max(0.5, (w / (L.WORLD_W + 40)) * 0.9), 12 * Math.max(1, this.dpr / 1.5)];
  }
  /** world coordinate at screen center of the area not covered by UI */
  private viewCenterOffset(): { dx: number; dy: number } {
    const z = this.cameras.main.zoom;
    return {
      dx: (-bridge.insets.right * this.dpr) / 2 / z,
      dy: ((bridge.insets.top - bridge.insets.bottom) * this.dpr) / 2 / z,
    };
  }
  private panTo(x: number, y: number, animate = true) {
    const cam = this.cameras.main;
    this.clampCamera();
    const o = this.viewCenterOffset();
    const tx = x - o.dx, ty = y - o.dy;
    if (animate) cam.pan(tx, ty, 380, 'Sine.easeInOut');
    else cam.centerOn(tx, ty);
  }
  focusFloor(d: number, animate = true) {
    const slots = this.g.state.floors[d - 1]?.slots ?? 6;
    const cam = this.cameras.main;
    const visibleW = (this.scale.width - bridge.insets.right * this.dpr) / cam.zoom;
    const contentW = rockX(slots) + L.ROCKFACE_W;
    const x = contentW < visibleW ? contentW / 2 : Phaser.Math.Clamp(cam.midPoint.x, visibleW / 2 - 10, contentW - visibleW / 2 + 10);
    this.panTo(x, floorTop(d) + L.FLOOR_H / 2, animate);
  }
  private worldBounds() {
    const floors = this.g.state.floors.length;
    const bottom = floorTop(floors + 2) + 10;
    return { x: -40, y: -L.SURFACE_H - 30, w: L.WORLD_W + 80, h: bottom + L.SURFACE_H + 30 };
  }
  private clampCamera() {
    const cam = this.cameras.main;
    const b = this.worldBounds();
    const z = cam.zoom;
    const padTop = (bridge.insets.top * this.dpr) / z;
    const padBottom = (bridge.insets.bottom * this.dpr) / z;
    const padRight = (bridge.insets.right * this.dpr) / z;
    cam.setBounds(b.x, b.y - padTop, b.w + padRight, b.h + padTop + padBottom);
  }

  private setupInput() {
    this.input.addPointer(2);
    const cam = this.cameras.main;
    const threshold = 8 * this.dpr;
    this.input.on('pointerdown', (p: Phaser.Input.Pointer) => {
      const p1 = this.input.pointer1, p2 = this.input.pointer2;
      if (p1.isDown && p2.isDown) {
        this.pinching = true;
        this.pinchDist = Phaser.Math.Distance.Between(p1.x, p1.y, p2.x, p2.y);
        this.pinchZoom = cam.zoom;
        return;
      }
      this.down = true;
      this.dragging = false;
      this.pinching = false;
      this.startX = this.lastX = p.x;
      this.startY = this.lastY = p.y;
      this.velX = this.velY = 0;
      cam.panEffect.reset();
    });
    this.input.on('pointermove', (p: Phaser.Input.Pointer) => {
      const p1 = this.input.pointer1, p2 = this.input.pointer2;
      if (this.pinching && p1.isDown && p2.isDown) {
        const d = Phaser.Math.Distance.Between(p1.x, p1.y, p2.x, p2.y);
        const mx = (p1.x + p2.x) / 2, my = (p1.y + p2.y) / 2;
        this.zoomAt(this.pinchZoom * (d / Math.max(1, this.pinchDist)), mx, my);
        return;
      }
      if (!this.down || !p.isDown) return;
      if (!this.dragging && Phaser.Math.Distance.Between(p.x, p.y, this.startX, this.startY) > threshold) this.dragging = true;
      if (this.dragging) {
        const dx = (p.x - this.lastX) / cam.zoom, dy = (p.y - this.lastY) / cam.zoom;
        cam.scrollX -= dx;
        cam.scrollY -= dy;
        this.velX = this.velX * 0.5 + dx * 0.5;
        this.velY = this.velY * 0.5 + dy * 0.5;
      }
      this.lastX = p.x;
      this.lastY = p.y;
    });
    this.input.on('pointerup', (p: Phaser.Input.Pointer) => {
      if (this.pinching) {
        if (!this.input.pointer1.isDown && !this.input.pointer2.isDown) this.pinching = false;
        this.down = false;
        return;
      }
      if (this.down && !this.dragging) {
        const wp = cam.getWorldPoint(p.x, p.y);
        bridge.onTap(this.hitTest(wp.x, wp.y));
      }
      this.down = false;
    });
    this.input.on('wheel', (p: Phaser.Input.Pointer, _o: unknown, _dx: number, dy: number) => {
      this.zoomAt(cam.zoom * (dy > 0 ? 0.85 : 1.18), p.x, p.y);
    });
  }

  zoomAt(z: number, sx: number, sy: number) {
    const cam = this.cameras.main;
    const [min, max] = this.zoomLimits();
    z = Phaser.Math.Clamp(z, min, max);
    const before = cam.getWorldPoint(sx, sy);
    cam.setZoom(z);
    this.clampCamera();
    cam.preRender();
    const after = cam.getWorldPoint(sx, sy);
    cam.scrollX += before.x - after.x;
    cam.scrollY += before.y - after.y;
  }

  private hitTest(x: number, y: number): Hit {
    const s = this.g.state;
    if (x >= L.SHAFT_X - 4 && x < L.SHAFT_X + L.SHAFT_W + 2 && y < floorBottom(s.floors.length) + L.SLAB_H) return { kind: 'elevator' };
    if (y < 0) return { kind: 'none' };
    const d = Math.floor(y / L.FLOOR_H) + 1;
    if (d > s.floors.length) return d === s.floors.length + 1 && FLOORS[d - 1] ? { kind: 'locked' } : { kind: 'none' };
    const slots = s.floors[d - 1].slots;
    const rx = rockX(slots);
    if (x >= rx - 2) {
      if (x < rx + L.ROCKFACE_W + 18) {
        const sy = y - floorTop(d);
        if (slots < FLOORS[d - 1].maxSlots && x >= rx - 1 && sy >= 6 && sy < 24) return { kind: 'expand', floor: d };
        return { kind: 'rock', floor: d, x: rx + 4, y };
      }
      return { kind: 'none' };
    }
    if (x < L.X0) return { kind: 'none' };
    const slot = Math.floor((x - L.X0) / L.SLOT_W);
    const b = occupied(this.g, d, slot);
    if (b) return { kind: 'building', uid: b.uid };
    return { kind: 'slot', floor: d, slot };
  }

  // ---------------------------------------------------------------- floors
  private rebuildFloors() {
    const s = this.g.state;
    const sig = s.floors.map(f => f.slots).join(',');
    if (sig === this.floorSig) return;
    this.floorSig = sig;
    this.floorLayer.removeAll(true);
    this.conveyors = [];
    const n = s.floors.length;
    const add = <T extends Phaser.GameObjects.GameObject>(o: T) => { this.floorLayer.add(o); return o; };
    for (let d = 1; d <= n; d++) {
      const slots = s.floors[d - 1].slots;
      const top = floorTop(d), bot = floorBottom(d), rx = rockX(slots);
      // corridor from shaft to rooms
      add(this.add.tileSprite(L.SHAFT_X + L.SHAFT_W, top, rx - (L.SHAFT_X + L.SHAFT_W), L.FLOOR_H - L.SLAB_H, 'wall').setOrigin(0));
      add(this.add.tileSprite(L.SHAFT_X, bot, rx + L.ROCKFACE_W - L.SHAFT_X, L.SLAB_H, 'slab').setOrigin(0));
      for (let x = L.X0 + 18; x < rx - 6; x += 80) {
        add(this.add.image(x, top + 6, 'glow').setOrigin(0.5, 0).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.8));
        add(this.add.image(x, top + 3, 'lamp').setOrigin(0.5, 0));
      }
      add(this.add.bitmapText(L.X0 + 2, top + 9, 'pix', `-${d} ${pixText(FLOORS[d - 1].name)}`).setTint(hex(PAL.grey)).setAlpha(0.55));
      add(this.add.image(rx, top, 'rockface').setOrigin(0));
      if (slots < FLOORS[d - 1].maxSlots) add(this.add.image(rx + 1, top + 8, 'expand').setOrigin(0));
      const conv = this.add.tileSprite(L.SHAFT_X + L.SHAFT_W, bot, rx - (L.SHAFT_X + L.SHAFT_W), 3, 'conveyor').setOrigin(0);
      add(conv);
      this.conveyors.push(conv);
      // shaft door frame
      add(this.add.rectangle(L.SHAFT_X + L.SHAFT_W - 2, top + 12, 3, L.FLOOR_H - L.SLAB_H - 12, hex(PAL.anth2)).setOrigin(0));
      add(this.add.bitmapText(L.SHAFT_X + 4, top + 4, 'pix', `-${d}`).setTint(hex(PAL.orange2)));
    }
    const next = FLOORS[n];
    if (next) {
      const top = floorTop(n + 1);
      const g = add(this.add.graphics());
      g.lineStyle(1, hex(PAL.orange1), 0.6);
      for (let x = L.X0; x < L.X0 + 6 * L.SLOT_W; x += 8) g.lineBetween(x, top + 6, x + 4, top + 6);
      for (let x = L.X0; x < L.X0 + 6 * L.SLOT_W; x += 8) g.lineBetween(x, top + L.FLOOR_H - 8, x + 4, top + L.FLOOR_H - 8);
      add(this.add.image(L.X0 + 8, top + 18, 'lock').setOrigin(0));
      add(this.add.bitmapText(L.X0 + 22, top + 18, 'pix', `ETAGE -${n + 1} ${pixText(next.name)}`).setTint(hex(PAL.orange2)));
      add(this.add.bitmapText(L.X0 + 22, top + 28, 'pix', 'ANTIPPEN ZUM GRABEN').setTint(hex(PAL.white)).setAlpha(0.8));
    }
    // shaft spans to the deepest unlocked floor
    this.shaft.height = floorBottom(n) + L.SLAB_H + 2;
    this.clampCamera();
  }

  // ---------------------------------------------------------------- buildings
  private makeView(b: Building): BView {
    const d = BUILDING_MAP[b.type];
    const x = slotX(b.slot) + 2, y = floorBottom(b.floor);
    const w = buildW(d.size);
    const stage = visualStage(b.level);
    const sprite = this.add.image(x, y, `b_${b.type}_${stage}`, 'f0').setOrigin(0, 1).setDepth(3);
    const scaff = this.add.image(x, y, `scaffold_${d.size}`).setOrigin(0, 1).setDepth(3.5);
    const barBg = this.add.rectangle(x, y + 3, w, 2, hex(PAL.rock0)).setOrigin(0).setDepth(7);
    const bar = this.add.rectangle(x, y + 3, 1, 2, hex(PAL.green2)).setOrigin(0).setDepth(7.1);
    const led = this.add.rectangle(x + w - 4, y - 2, 2, 2, hex(PAL.green2)).setOrigin(0).setDepth(7);
    const icon = this.add.image(x + w - 7, y - BUILD_H + 6, 'ic_power').setDepth(8).setVisible(false);
    const iconBg = this.add.rectangle(x + w - 7, y - BUILD_H + 6, 11, 11, hex(PAL.rock0)).setStrokeStyle(1, hex(PAL.orange1)).setDepth(7.9).setVisible(false);
    return { sprite, scaff, barBg, bar, led, icon, iconBg, stage, phase: Math.random() * 2, smokeT: Math.random() };
  }
  private destroyView(v: BView) {
    v.sprite.destroy(); v.scaff.destroy(); v.barBg.destroy(); v.bar.destroy(); v.led.destroy(); v.icon.destroy(); v.iconBg.destroy();
  }

  private syncBuildings(dt: number) {
    const s = this.g.state;
    const alive = new Set<number>();
    for (const b of s.buildings) {
      alive.add(b.uid);
      let v = this.views.get(b.uid);
      if (!v) { v = this.makeView(b); this.views.set(b.uid, v); }
      const d = BUILDING_MAP[b.type];
      const constructing = b.buildLeft > 0;
      v.scaff.setVisible(constructing);
      v.sprite.setAlpha(constructing ? 0.35 : 1);
      v.barBg.setVisible(constructing);
      v.bar.setVisible(constructing);
      if (constructing) v.bar.width = Math.max(1, buildW(d.size) * (1 - b.buildLeft / b.buildTotal));
      const stage = visualStage(b.level);
      const active = !constructing && (b.status === 'ok' || (d.power > 0 && b.status !== 'broken' && b.status !== 'paused')) && b.efficiency > 0.02;
      const frame = active && Math.floor((this.clock * Math.min(4, 1 + b.efficiency * 1.5) + v.phase) * 2) % 2 === 1 ? 'f1' : 'f0';
      if (stage !== v.stage) { v.stage = stage; }
      v.sprite.setTexture(`b_${b.type}_${stage}`, frame);
      // status LED and icon
      let ledColor: string = PAL.green2;
      let icon: string | null = null;
      switch (b.status) {
        case 'no_power': ledColor = PAL.orange2; icon = 'ic_power'; break;
        case 'no_input': ledColor = PAL.orange2; icon = 'ic_input'; break;
        case 'storage_full': ledColor = PAL.orange2; icon = 'ic_full'; break;
        case 'no_fuel': ledColor = PAL.orange2; icon = 'ic_fuel'; break;
        case 'broken': ledColor = Math.floor(this.clock * 4) % 2 ? PAL.orange2 : PAL.rock0; icon = 'ic_broken'; break;
        case 'paused': ledColor = PAL.steel2; icon = 'ic_pause'; break;
        case 'constructing': ledColor = PAL.orange1; break;
        case 'idle': ledColor = PAL.steel2; break;
      }
      if (b.status === 'ok' && d.power < 0 && this.g.power.ratio < 0.999) { ledColor = PAL.orange1; }
      v.led.fillColor = hex(ledColor);
      const showIcon = !!icon && !constructing && (b.status !== 'broken' || Math.floor(this.clock * 3) % 2 === 0);
      v.icon.setVisible(showIcon);
      v.iconBg.setVisible(showIcon);
      if (icon) v.icon.setTexture(icon);
      // smoke
      const ch = CHIMNEY[b.type];
      if (ch && active) {
        v.smokeT -= dt;
        if (v.smokeT <= 0) {
          v.smokeT = 0.5 + Math.random() * 0.6;
          const sx = slotX(b.slot) + 2 + ch[0], sy = floorBottom(b.floor) - BUILD_H + ch[1];
          if (sy > floorTop(b.floor) + 4) this.spawnParticle('px', sx, sy, (Math.random() - 0.5) * 2, -5, 1.6, hex(PAL.anth3), 2);
        }
      }
    }
    for (const [uid, v] of this.views) if (!alive.has(uid)) { this.destroyView(v); this.views.delete(uid); }
  }

  // ---------------------------------------------------------------- employees
  private syncEmployees(dt: number) {
    const s = this.g.state;
    const alive = new Set<number>();
    const buildingMap = new Map(s.buildings.map(b => [b.uid, b]));
    let idleIdx = 0;
    for (const e of s.employees) {
      alive.add(e.id);
      let v = this.emps.get(e.id);
      if (!v) {
        const sprite = this.add.image(L.X0, 0, `emp_${e.job}`, 'f0').setOrigin(0.5, 1).setDepth(5);
        v = { sprite, x: L.X0 + Math.random() * 20, vx: 5 + Math.random() * 4, pause: 0, key: '' };
        this.emps.set(e.id, v);
      }
      const b = e.assigned != null ? buildingMap.get(e.assigned) : undefined;
      let floor = 1, min = L.X0 - 4, max = L.X0 + 26;
      if (b && b.buildLeft <= 0) {
        floor = b.floor;
        min = slotX(b.slot) + 4;
        max = slotX(b.slot) + buildW(BUILDING_MAP[b.type].size) - 4;
      } else {
        // idle staff wait in the break area next to the elevator on floor -1
        min = L.SHAFT_X + L.SHAFT_W + 1 + (idleIdx % 3) * 2;
        max = min + 6;
        idleIdx++;
      }
      const key = `${floor}:${min}`;
      if (v.key !== key) { v.key = key; v.x = Phaser.Math.Clamp(v.x, min, max); if (v.x < min || v.x > max) v.x = min; }
      if (v.pause > 0) {
        v.pause -= dt;
        v.sprite.setFrame('f2');
      } else {
        v.x += v.vx * dt;
        if (v.x > max) { v.x = max; v.vx = -Math.abs(v.vx); v.pause = Math.random() * 2; }
        if (v.x < min) { v.x = min; v.vx = Math.abs(v.vx); v.pause = Math.random() * 2; }
        v.sprite.setFrame(Math.floor(this.clock * 6 + e.id) % 2 ? 'f0' : 'f1');
      }
      v.sprite.setFlipX(v.vx < 0);
      v.sprite.setPosition(Math.round(v.x), floorBottom(floor));
    }
    for (const [id, v] of this.emps) if (!alive.has(id)) { v.sprite.destroy(); this.emps.delete(id); }
  }

  // ---------------------------------------------------------------- effects
  private spawnParticle(key: string, x: number, y: number, vx: number, vy: number, life: number, tint: number, scale = 1, stopX?: number) {
    if (this.parts.length > 160) return;
    const obj = this.add.image(x, y, key).setTint(tint).setScale(scale).setDepth(9);
    this.parts.push({ obj, vx, vy, life, max: life, stopX });
  }
  popText(text: string, x: number, y: number, color = hex(PAL.white)) {
    const obj = this.add.bitmapText(x, y, 'pix', text.toUpperCase()).setTint(color).setDepth(30).setOrigin(0.5);
    this.parts.push({ obj, vx: 0, vy: -14, life: 1.1, max: 1.1 });
  }
  popIcon(res: string, x: number, y: number, label: string) {
    if (this.parts.length > 160 || !this.textures.exists(`ri_${res}`)) return;
    const img = this.add.image(x, y, `ri_${res}`).setOrigin(0, 1).setDepth(30);
    const txt = this.add.bitmapText(x + 10, y - 7, 'pix', label).setTint(hex(PAL.white)).setDepth(30);
    this.parts.push({ obj: img, vx: 0, vy: -9, life: 1.3, max: 1.3 });
    this.parts.push({ obj: txt, vx: 0, vy: -9, life: 1.3, max: 1.3 });
  }

  private burst(x: number, y: number, color: number, n: number) {
    for (let i = 0; i < n; i++) this.spawnParticle('px', x, y, (Math.random() - 0.5) * 40, -Math.random() * 30, 0.6 + Math.random() * 0.4, color, 1);
  }

  private wireBus() {
    const bus = this.g.bus;
    bus.on('cycle', (ev: { uid: number; cycles: number }) => {
      const b = this.g.state.buildings.find(x => x.uid === ev.uid);
      if (!b) return;
      const d = BUILDING_MAP[b.type];
      const out = Object.keys(d.recipe?.out ?? {})[0];
      if (!out) return;
      const now = this.clock;
      if ((this.lastPop.get(b.uid) ?? -9) < now - 1.6) {
        this.lastPop.set(b.uid, now);
        const amt = (d.recipe?.out as Record<string, number> | undefined)?.[out] ?? 1;
        this.popIcon(out, slotX(b.slot) + buildW(d.size) / 2 - 4, floorBottom(b.floor) - BUILD_H + 2, `+${amt * ev.cycles}`);
      }
      if (out === 'rp' || Math.random() > 0.7) return;
      const x = slotX(b.slot) + buildW(d.size) / 2;
      const speed = 14 * (1 + this.g.state.conveyorLevel * 0.25);
      this.spawnParticle('crate', x, floorBottom(b.floor) - 2, -speed, 0, 999, hex(RES_COLOR[out] ?? PAL.grey), 1, L.SHAFT_X + L.SHAFT_W + 2);
    });
    const flash = (b: Building, n: number) => {
      const v = this.views.get(b.uid);
      const d = BUILDING_MAP[b.type];
      const cx = slotX(b.slot) + buildW(d.size) / 2, cy = floorBottom(b.floor) - BUILD_H / 2;
      this.burst(cx, cy, hex(PAL.orange3), n);
      if (v) {
        v.sprite.setTintFill(0xffffff);
        this.time.delayedCall(90, () => v.sprite.clearTint());
      }
    };
    bus.on('built', (b: Building) => {
      flash(b, 14);
      const v = this.views.get(b.uid);
      if (v) { v.sprite.setScale(1, 0.6); this.tweens.add({ targets: v.sprite, scaleY: 1, duration: 420, ease: 'Back.Out' }); }
      this.cameras.main.shake(120, 0.0015);
    });
    bus.on('upgraded', (b: Building) => { flash(b, 10); this.popText(`STUFE ${b.level}`, slotX(b.slot) + buildW(BUILDING_MAP[b.type].size) / 2, floorBottom(b.floor) - BUILD_H - 4, hex(PAL.green2)); });
    bus.on('placed', (b: Building) => {
      const d = BUILDING_MAP[b.type];
      this.burst(slotX(b.slot) + buildW(d.size) / 2, floorBottom(b.floor) - 2, hex(PAL.anth3), 12);
    });
    bus.on('broken', (b: Building) => {
      const d = BUILDING_MAP[b.type];
      this.burst(slotX(b.slot) + buildW(d.size) / 2, floorBottom(b.floor) - BUILD_H + 10, hex(PAL.orange2), 10);
    });
    bus.on('floor', () => this.time.delayedCall(10, () => this.rebuildFloors()));
    bus.on('expand', () => this.time.delayedCall(10, () => this.rebuildFloors()));
    bus.on('loaded', () => {
      this.floorSig = '';
      for (const v of this.views.values()) this.destroyView(v);
      this.views.clear();
      for (const v of this.emps.values()) v.sprite.destroy();
      this.emps.clear();
      this.rebuildFloors();
      this.focusFloor(1, false);
    });
  }

  digEffect(x: number, y: number, amount: number) {
    for (let i = 0; i < 6; i++) this.spawnParticle('px', x, y, -Math.random() * 30, -Math.random() * 25, 0.5, hex(i % 2 ? PAL.grey : PAL.rock3), 1.5);
    if (amount > 0) this.popIcon('ore', x - 4, y - 6, `+${amount % 1 ? amount.toFixed(1).replace('.', ',') : amount}`);
  }

  // ---------------------------------------------------------------- per frame
  update(_t: number, deltaMs: number): void {
    const dt = Math.min(0.1, deltaMs / 1000);
    this.clock += dt;
    const s = this.g.state;
    const cam = this.cameras.main;

    // inertia after drag
    if (!this.down && !this.pinching && (Math.abs(this.velX) > 0.05 || Math.abs(this.velY) > 0.05)) {
      cam.scrollX -= this.velX;
      cam.scrollY -= this.velY;
      this.velX *= 0.9;
      this.velY *= 0.9;
    }

    this.rebuildFloors();
    this.syncBuildings(dt);
    this.syncEmployees(dt);

    // conveyors & headframe wheel
    const speed = 10 * (1 + s.conveyorLevel * 0.25);
    for (const c of this.conveyors) c.tilePositionX += speed * dt;
    this.head.setFrame(Math.floor(this.clock * 4) % 2 ? 'f1' : 'f0');

    // elevator cab ping-pongs between floors
    const n = s.floors.length;
    const topY = floorBottom(1) - 0, botY = floorBottom(n);
    const cabSpeed = 18 + s.elevatorLevel * 6;
    if (this.cabWait > 0) this.cabWait -= dt;
    else {
      const prev = this.cabY;
      this.cabY += this.cabDir * cabSpeed * dt;
      if (this.cabY >= botY) { this.cabY = botY; this.cabDir = -1; this.cabWait = 0.6; }
      if (this.cabY <= topY - L.FLOOR_H + 6) { this.cabY = topY - L.FLOOR_H + 6; this.cabDir = 1; this.cabWait = 0.6; }
      for (let d = 1; d <= n; d++) {
        const fy = floorBottom(d);
        if ((prev - fy) * (this.cabY - fy) < 0) { this.cabY = fy; this.cabWait = 0.5; break; }
      }
    }
    this.cab.y = Math.round(this.cabY);

    // particles
    for (let i = this.parts.length - 1; i >= 0; i--) {
      const p = this.parts[i];
      p.life -= dt;
      p.obj.x += p.vx * dt;
      p.obj.y += p.vy * dt;
      if (p.stopX !== undefined) {
        if (p.obj.x <= p.stopX) p.life = 0;
      } else p.obj.setAlpha(Math.max(0, p.life / p.max));
      if (p.life <= 0) { p.obj.destroy(); this.parts.splice(i, 1); }
    }

    this.drawHighlights();
  }

  private drawHighlights() {
    const g = this.hl;
    g.clear();
    const s = this.g.state;
    const pl = bridge.placement;
    this.ghost.setVisible(false);
    for (let d = 1; d <= s.floors.length; d++) {
      const slots = s.floors[d - 1].slots, bot = floorBottom(d);
      for (let i = 0; i < slots; i++) {
        const x = slotX(i);
        if (pl) {
          const def = BUILDING_MAP[pl.type];
          if (i + def.size > slots) continue;
          const ok = checkSlot(this.g, pl.type, d, i).ok;
          if (ok) {
            g.fillStyle(hex(PAL.green2), 0.16);
            g.fillRect(x + 2, bot - BUILD_H, def.size * L.SLOT_W - 4, BUILD_H);
            g.lineStyle(1, hex(PAL.green2), 0.7);
            g.strokeRect(x + 2.5, bot - BUILD_H + 0.5, def.size * L.SLOT_W - 5, BUILD_H - 1);
          } else if (!occupied(this.g, d, i)) {
            g.fillStyle(hex(PAL.orange1), 0.1);
            g.fillRect(x + 2, bot - BUILD_H, L.SLOT_W - 4, BUILD_H);
          }
        } else if (!occupied(this.g, d, i)) {
          // inviting "+" build marker
          const a = 0.35 + 0.2 * Math.sin(this.clock * 2.5 + i);
          const cx = x + L.SLOT_W / 2, cy = bot - 16;
          g.lineStyle(1, hex(PAL.anth3), a);
          g.strokeRoundedRect(x + 6.5, bot - 30.5, L.SLOT_W - 13, 27, 4);
          g.fillStyle(hex(PAL.grey), a + 0.1);
          g.fillRect(cx - 4, cy - 1, 9, 2); g.fillRect(cx - 1, cy - 4, 2, 8);
        }
      }
    }
    if (pl && pl.floor !== undefined && pl.slot !== undefined) {
      const def = BUILDING_MAP[pl.type];
      const ok = checkSlot(this.g, pl.type, pl.floor, pl.slot).ok;
      this.ghost.setTexture(`b_${pl.type}_0`, 'f0').setPosition(slotX(pl.slot) + 2, floorBottom(pl.floor)).setVisible(true);
      this.ghost.setTint(ok ? 0xffffff : hex(PAL.orange2));
      g.lineStyle(1, hex(ok ? PAL.white : PAL.orange2), 0.9);
      g.strokeRect(slotX(pl.slot) + 1.5, floorBottom(pl.floor) - BUILD_H - 1.5, def.size * L.SLOT_W - 3, BUILD_H + 2);
    }
    // production progress under each running machine
    for (const b of s.buildings) {
      const d = BUILDING_MAP[b.type];
      if (!d.recipe || b.buildLeft > 0 || b.broken) continue;
      const w = buildW(d.size);
      g.fillStyle(hex(PAL.rock0), 0.9);
      g.fillRect(slotX(b.slot) + 4, floorBottom(b.floor) + 4, w - 4, 2);
      g.fillStyle(hex(b.status === 'ok' ? PAL.green2 : PAL.orange2), 0.95);
      g.fillRect(slotX(b.slot) + 4, floorBottom(b.floor) + 4, Math.max(1, (w - 4) * Math.min(1, b.progress)), 2);
    }
    const a = 0.6 + 0.4 * Math.sin(this.clock * 5);
    if (bridge.selected != null) {
      const b = s.buildings.find(x => x.uid === bridge.selected);
      if (b) {
        const w = buildW(BUILDING_MAP[b.type].size) + 4;
        const x0 = slotX(b.slot), y0 = floorBottom(b.floor) - BUILD_H - 3, h = BUILD_H + 6, c = 6;
        g.fillStyle(hex(PAL.white), a);
        for (const [cx, cy, sx, sy] of [[x0, y0, 1, 1], [x0 + w, y0, -1, 1], [x0, y0 + h, 1, -1], [x0 + w, y0 + h, -1, -1]] as const) {
          g.fillRect(sx > 0 ? cx : cx - c, sy > 0 ? cy : cy - 1, c, 1);
          g.fillRect(sx > 0 ? cx : cx - 1, sy > 0 ? cy : cy - c, 1, c);
        }
      }
    }
    if (bridge.elevatorSelected) {
      g.lineStyle(1, hex(PAL.white), a);
      g.strokeRect(L.SHAFT_X - 0.5, -1.5, L.SHAFT_W + 1, floorBottom(s.floors.length) + 3);
    }
  }
}
