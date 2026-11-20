import Phaser from 'phaser';
import { BIOMES } from '../config/biomes';
import { SPECIES_MAP } from '../config/species';
import { renderCreature, ART_SIZE } from '../creatures/art';
import type { BiomeId, MutationId } from '../game/types';
import { seeded } from '../utils/rng';
import { T, TILE_COUNT } from './mapgen';

const TS = 16;

function hexRgb(h: string) { const n = parseInt(h.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; }
export function shade(h: string, k: number): string {
  const [r, g, b] = hexRgb(h);
  const f = (v: number) => Math.max(0, Math.min(255, Math.round(k > 0 ? v + (255 - v) * k : v * (1 + k))));
  return '#' + [f(r), f(g), f(b)].map(v => v.toString(16).padStart(2, '0')).join('');
}

class P {
  constructor(public ctx: CanvasRenderingContext2D, public ox = 0, public oy = 0) {}
  r(x: number, y: number, w: number, h: number, c: string) { this.ctx.fillStyle = c; this.ctx.fillRect(this.ox + x, this.oy + y, w, h); }
  p(x: number, y: number, c: string) { this.r(x, y, 1, 1, c); }
}

/** Draws one 16x16 ground tile. */
function drawTile(p: P, biome: BiomeId, t: number, frame: number) {
  const g = BIOMES[biome].ground;
  const rng = seeded(t * 31 + biome.length * 7 + 3);
  const speckle = (base: string, n: number, cols: string[]) => {
    p.r(0, 0, TS, TS, base);
    for (let i = 0; i < n; i++) p.p(Math.floor(rng() * TS), Math.floor(rng() * TS), cols[i % cols.length]);
  };
  switch (t) {
    case T.GRASS: speckle(g.grass, 14, [shade(g.grass, -0.12), shade(g.grass, 0.1)]); break;
    case T.GRASS2: speckle(g.grass2, 10, [shade(g.grass2, -0.15), shade(g.grass2, 0.12)]); p.p(4, 11, g.accent); p.p(12, 4, shade(g.rock, 0.1)); break;
    case T.TALL: {
      p.r(0, 0, TS, TS, g.tall);
      for (let i = 0; i < 9; i++) {
        const x = (i * 5 + 2) % 15, y = 4 + ((i * 7) % 10);
        const sway = frame && i % 2 ? 1 : 0;
        p.r(x + sway, y - 4, 1, 4, shade(g.tall2, 0.15));
        p.p(x + sway + (i % 2 ? 1 : -1), y - 5, shade(g.tall2, 0.3));
        p.r(x, y, 1, 2, shade(g.tall, -0.2));
      }
      break;
    }
    case T.PATH: speckle(g.path, 12, [shade(g.path, -0.12), shade(g.path, 0.12)]); break;
    case T.SHALLOW: {
      p.r(0, 0, TS, TS, g.water2);
      for (let i = 0; i < 3; i++) p.r(((i * 6 + frame * 3) % 14), 3 + i * 5, 3, 1, shade(g.water2, 0.35));
      break;
    }
    case T.DEEP: {
      p.r(0, 0, TS, TS, g.deep);
      for (let i = 0; i < 4; i++) p.r(((i * 5 + frame * 2) % 13), 2 + i * 4, 4, 1, shade(g.water, 0.2));
      break;
    }
    case T.SAND: speckle(g.sand, 12, [shade(g.sand, -0.1), shade(g.sand, 0.12)]); break;
    case T.CAVE: speckle(g.cave, 12, [shade(g.cave, -0.15), shade(g.cave, 0.1)]); p.r(3, 9, 4, 1, shade(g.cave, -0.25)); break;
    case T.WALL: {
      p.r(0, 0, TS, TS, g.wall);
      p.r(0, 0, TS, 3, g.wall2);
      p.r(0, 3, TS, 1, shade(g.wall2, 0.15));
      for (let y = 6; y < TS; y += 5) p.r(0, y, TS, 1, shade(g.wall, -0.2));
      p.r(5, 6, 1, 5, shade(g.wall, -0.2)); p.r(11, 11, 1, 5, shade(g.wall, -0.2));
      break;
    }
    case T.FLOWER: {
      speckle(g.grass, 8, [shade(g.grass, -0.1)]);
      const cols = [g.accent, '#ff8fb0', '#ffffff', '#9fd0ff'];
      for (let i = 0; i < 4; i++) { const x = 2 + (i * 4) % 12, y = 3 + ((i * 7) % 10); p.p(x, y, cols[i]); p.p(x + 1, y + 1, shade(g.grass, -0.25)); }
      break;
    }
    case T.BRIDGE: {
      p.r(0, 0, TS, TS, g.deep);
      const wood = biome === 'ember' ? '#3a3036' : biome === 'crystal' ? '#4a4670' : '#8a6040';
      p.r(1, 0, 14, TS, wood);
      for (let y = 0; y < TS; y += 4) p.r(1, y, 14, 1, shade(wood, -0.3));
      p.r(1, 0, 1, TS, shade(wood, -0.4)); p.r(14, 0, 1, TS, shade(wood, -0.4));
      break;
    }
    case T.GATE: {
      p.r(0, 0, TS, TS, g.path);
      p.r(2, 2, 12, 12, shade(g.rock, -0.1));
      p.r(3, 3, 10, 10, shade(g.rock, 0.1));
      p.r(6, 5, 4, 6, g.accent);
      break;
    }
  }
}

/** Builds (or rebuilds) the tileset textures for a biome: 2 animation frames. */
export function buildTileset(scene: Phaser.Scene, biome: BiomeId): { frames: HTMLCanvasElement[]; key: string } {
  const frames = [0, 1].map(f => {
    const c = document.createElement('canvas');
    c.width = TILE_COUNT * TS; c.height = TS;
    const ctx = c.getContext('2d')!;
    for (let t = 0; t < TILE_COUNT; t++) drawTile(new P(ctx, t * TS, 0), biome, t, f);
    return c;
  });
  const key = `tiles_${biome}`;
  if (scene.textures.exists(key)) scene.textures.remove(key);
  const tex = scene.textures.createCanvas(key, TILE_COUNT * TS, TS)!;
  tex.getContext().drawImage(frames[0], 0, 0);
  tex.refresh();
  return { frames, key };
}

function canvasTex(scene: Phaser.Scene, key: string, w: number, h: number, draw: (p: P) => void, frameW?: number) {
  if (scene.textures.exists(key)) scene.textures.remove(key);
  const tex = scene.textures.createCanvas(key, w, h)!;
  const ctx = tex.getContext();
  draw(new P(ctx));
  if (frameW) for (let i = 0; i * frameW < w; i++) tex.add(String(i), 0, i * frameW, 0, frameW, h);
  tex.refresh();
}

/** Objects (trees, rocks, crystals, ruins) in the biome's style. 3 variants each. */
export function buildObjects(scene: Phaser.Scene, biome: BiomeId) {
  const g = BIOMES[biome].ground;
  canvasTex(scene, `tree_${biome}`, 48, 30, p => {
    for (let v = 0; v < 3; v++) {
      p.ox = v * 16;
      const leaf = v === 1 ? g.tree2 : g.tree, dark = shade(leaf, -0.3), light = shade(leaf, 0.2);
      p.r(7, 20, 3, 9, g.trunk); p.r(7, 20, 1, 9, shade(g.trunk, 0.2));
      if (biome === 'frost') {
        for (let i = 0; i < 4; i++) { const w = 4 + i * 3; p.r(8 - w / 2, 3 + i * 5, w, 5, i % 2 ? leaf : dark); p.r(8 - w / 2, 3 + i * 5, w, 1, '#ffffff'); }
        p.r(7, 1, 2, 2, '#ffffff');
      } else if (biome === 'ember') {
        p.r(7, 6, 3, 15, g.trunk);
        p.r(3, 9, 4, 2, g.trunk); p.r(10, 6, 4, 2, g.trunk); p.r(3, 7, 1, 2, g.trunk); p.r(13, 4, 1, 2, g.trunk);
        p.p(4, 8, g.accent); p.p(12, 5, '#ff6a2a');
      } else if (biome === 'crystal') {
        p.r(5, 8, 6, 21, leaf); p.r(5, 8, 2, 21, light); p.r(9, 12, 2, 17, dark); p.r(6, 5, 4, 3, light); p.r(7, 3, 2, 2, '#ffffff');
        p.r(1, 18, 4, 11, dark); p.r(11, 15, 4, 14, leaf);
      } else {
        const r = biome === 'shadow' ? 5 : 6;
        for (let y = -r; y <= r; y++) for (let x = -r - 1; x <= r + 1; x++) {
          if ((x * x) / ((r + 1) * (r + 1)) + (y * y) / (r * r) > 1) continue;
          p.p(8 + x, 11 + y, y < -2 && x < 1 ? light : y > 2 || x > 3 ? dark : leaf);
        }
        if (biome === 'shadow') { p.p(5, 9, g.accent); p.p(11, 12, '#7fffd2'); }
        else if (v === 2) { p.p(5, 9, '#ff6a6a'); p.p(10, 13, '#ff6a6a'); }
      }
    }
  }, 16);
  canvasTex(scene, `rock_${biome}`, 32, 14, p => {
    for (let v = 0; v < 2; v++) {
      p.ox = v * 16;
      p.r(2, 5, 12, 8, g.rock); p.r(4, 3, 8, 3, g.rock); p.r(4, 3, 6, 2, shade(g.rock, 0.25)); p.r(2, 11, 12, 2, shade(g.rock, -0.3));
      if (v) p.p(7, 7, g.accent);
    }
  }, 16);
  canvasTex(scene, `crystal_${biome}`, 48, 26, p => {
    for (let v = 0; v < 3; v++) {
      p.ox = v * 16;
      const c = v === 1 ? '#7fe0ff' : v === 2 ? '#ff8fe0' : '#b8a0ff';
      p.r(6, 4, 4, 21, c); p.r(6, 4, 1, 21, '#ffffff'); p.r(7, 2, 2, 2, '#ffffff');
      p.r(2, 12, 3, 13, shade(c, -0.2)); p.r(11, 9, 3, 16, shade(c, 0.1)); p.r(11, 9, 1, 16, '#ffffff');
    }
  }, 16);
  canvasTex(scene, `pillar_${biome}`, 48, 28, p => {
    for (let v = 0; v < 3; v++) {
      p.ox = v * 16;
      p.r(4, 6 + v * 2, 8, 22 - v * 2, '#55505e'); p.r(4, 6 + v * 2, 2, 22 - v * 2, '#6a6578'); p.r(3, 4 + v * 2, 10, 3, '#6a6578');
      p.r(5, 14, 6, 1, '#3a3640'); p.p(7, 10, '#7fffd2');
      if (v === 2) p.r(3, 22, 3, 6, '#2c4634');
    }
  }, 16);
}

/** Researcher sprite sheet: 4 directions x 3 frames (16x20). */
export function buildPlayer(scene: Phaser.Scene, key = 'player', coat = '#eef2f5', hair = '#5a3a2a', shirt = '#4f86b1') {
  canvasTex(scene, key, 16 * 12, 20, p => {
    for (let d = 0; d < 4; d++) for (let f = 0; f < 3; f++) {
      p.ox = (d * 3 + f) * 16;
      const step = f === 0 ? 0 : f === 1 ? 1 : -1;
      // legs
      p.r(5, 15, 2, 4 + (step > 0 ? -1 : 0), '#2c3040');
      p.r(9, 15, 2, 4 + (step < 0 ? -1 : 0), '#2c3040');
      p.r(5, 18 + (step > 0 ? -1 : 0), 2, 1, '#1a1a22'); p.r(9, 18 + (step < 0 ? -1 : 0), 2, 1, '#1a1a22');
      // coat
      p.r(4, 8, 8, 8, coat); p.r(4, 15, 8, 1, shade(coat, -0.2));
      if (d !== 3) p.r(7, 8, 2, 7, shirt);
      p.r(3, 9, 1, 5, coat); p.r(12, 9, 1, 5, coat);
      p.r(3, 13 + (step > 0 ? 1 : 0), 1, 2, '#e8b88f'); p.r(12, 13 + (step < 0 ? 1 : 0), 1, 2, '#e8b88f');
      // head
      p.r(5, 2, 6, 6, '#e8b88f');
      p.r(4, 1, 8, 3, hair);
      if (d === 3) p.r(4, 1, 8, 6, hair);
      if (d === 0) { p.p(6, 5, '#1a1a22'); p.p(9, 5, '#1a1a22'); }
      if (d === 1) { p.r(4, 1, 3, 5, hair); p.p(6, 5, '#1a1a22'); }
      if (d === 2) { p.r(9, 1, 3, 5, hair); p.p(9, 5, '#1a1a22'); }
      // goggles on head
      p.r(5, 3, 6, 1, '#7fe0ff');
    }
  }, 16);
}

export function buildMisc(scene: Phaser.Scene, biome: BiomeId) {
  const g = BIOMES[biome].ground;
  canvasTex(scene, 'node_herb', 32, 14, p => {
    for (let f = 0; f < 2; f++) {
      p.ox = f * 16;
      p.r(7, 6, 2, 8, '#3f8f3a'); p.r(4, 7 + f, 3, 2, '#5fd068'); p.r(9, 5 - f, 3, 2, '#5fd068');
      p.r(6, 2, 4, 4, '#ff8fe0'); p.r(7, 3, 2, 2, '#fff2a8');
    }
  }, 16);
  canvasTex(scene, 'node_ore', 32, 14, p => {
    for (let f = 0; f < 2; f++) {
      p.ox = f * 16;
      p.r(2, 5, 12, 8, '#6a6470'); p.r(4, 3, 8, 3, '#7a7480'); p.r(2, 11, 12, 2, '#4a4450');
      p.r(5, 6, 2, 2, f ? '#ffe04a' : '#ffb547'); p.r(9, 8, 2, 2, '#7fe0ff'); p.p(11, 5, '#ffffff');
    }
  }, 16);
  canvasTex(scene, 'node_relic', 32, 14, p => {
    for (let f = 0; f < 2; f++) {
      p.ox = f * 16;
      p.r(4, 6, 8, 7, '#8a6a4a'); p.r(4, 6, 8, 2, '#a8865a'); p.r(7, 8, 2, 3, f ? '#7fffd2' : '#5fd0a8');
    }
  }, 16);
  canvasTex(scene, 'chest', 32, 14, p => {
    for (let f = 0; f < 2; f++) {
      p.ox = f * 16;
      p.r(2, 4, 12, 9, '#8a5a32'); p.r(2, 4, 12, 3, '#a8703f'); p.r(2, 7, 12, 1, '#5a3a20');
      p.r(7, 6, 2, 3, f ? '#fff2a8' : '#ffd24a');
      if (f) p.r(2, 1, 12, 3, '#a8703f');
    }
  }, 16);
  canvasTex(scene, 'gate_open', 32, 32, p => {
    p.r(2, 4, 6, 28, '#6a6470'); p.r(24, 4, 6, 28, '#6a6470'); p.r(2, 2, 28, 6, '#7a7480');
    p.r(8, 8, 16, 24, 'rgba(127,224,255,0.35)'); p.r(14, 3, 4, 3, g.accent);
  });
  canvasTex(scene, 'gate_locked', 32, 32, p => {
    p.r(2, 4, 6, 28, '#4a4450'); p.r(24, 4, 6, 28, '#4a4450'); p.r(2, 2, 28, 6, '#5a5460');
    for (let x = 9; x < 24; x += 4) p.r(x, 8, 2, 24, '#2a2630');
    p.r(13, 16, 6, 5, '#f28c28'); p.r(14, 13, 4, 3, '#f28c28'); p.r(15, 14, 2, 2, '#2a2630');
  });
  canvasTex(scene, 'shadow', 16, 6, p => { p.ctx.fillStyle = 'rgba(0,0,0,0.28)'; p.ctx.beginPath(); p.ctx.ellipse(8, 3, 7, 2.5, 0, 0, Math.PI * 2); p.ctx.fill(); });
  canvasTex(scene, 'dot', 2, 2, p => p.r(0, 0, 2, 2, '#ffffff'));
  canvasTex(scene, 'bang', 6, 10, p => { p.r(1, 0, 4, 10, '#1a1a22'); p.r(2, 1, 2, 5, '#ffd24a'); p.r(2, 7, 2, 2, '#ffd24a'); });
  // soft light for night
  if (scene.textures.exists('light')) scene.textures.remove('light');
  const lt = scene.textures.createCanvas('light', 256, 256)!;
  const lc = lt.getContext();
  const grad = lc.createRadialGradient(128, 128, 10, 128, 128, 128);
  grad.addColorStop(0, 'rgba(255,230,180,0.55)');
  grad.addColorStop(1, 'rgba(255,230,180,0)');
  lc.fillStyle = grad; lc.fillRect(0, 0, 256, 256);
  lt.refresh();
}

/** Creature texture with 2 animation frames (64x32). Cached per species+mutation. */
export function creatureTexture(scene: Phaser.Scene, species: string, mutation: MutationId | null): string {
  const key = `cr:${species}:${mutation ?? 'n'}`;
  if (scene.textures.exists(key)) return key;
  const s = SPECIES_MAP[species];
  const tex = scene.textures.createCanvas(key, ART_SIZE * 2, ART_SIZE)!;
  const ctx = tex.getContext();
  ctx.putImageData(renderCreature(s.art, s.stage, mutation, 0), 0, 0);
  ctx.putImageData(renderCreature(s.art, s.stage, mutation, 1), ART_SIZE, 0);
  tex.add('0', 0, 0, 0, ART_SIZE, ART_SIZE);
  tex.add('1', 0, ART_SIZE, 0, ART_SIZE, ART_SIZE);
  tex.refresh();
  return key;
}
