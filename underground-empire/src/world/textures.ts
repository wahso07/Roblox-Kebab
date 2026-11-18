import Phaser from 'phaser';
import { BUILDINGS } from '../config/buildings';
import { JOB_IDS } from '../config/employees';
import { ART, Painter, scaffold } from './art';
import { L } from './layout';
import { PAL } from './palette';
import { seeded } from '../utils/rng';
import { ICONS } from '../ui/icons';

export const BUILD_H = L.BUILD_H;
export const buildW = (size: number) => size * L.SLOT_W - 4;

// 3x5 pixel font --------------------------------------------------------------
export const FONT_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-+$.:/%!? ';
const GLYPHS: string[] = [
  '010101111101101', '110101110101110', '011100100100011', '110101101101110', '111100110100111',
  '111100110100100', '011100101101011', '101101111101101', '111010010010111', '001001001101010',
  '101101110101101', '100100100100111', '101111111101101', '110101101101101', '010101101101010',
  '110101110100100', '010101101110011', '110101110101101', '011100010001110', '111010010010010',
  '101101101101111', '101101101101010', '101101111111101', '101101010101101', '101101010010010',
  '111001010100111', '111101101101111', '010110010010111', '110001010100111', '110001010001110',
  '101101111001001', '111100110001110', '011100111101111', '111001010010010', '111101111101111',
  '111101111001110', '000000111000000', '000010111010000', '011110010011110', '000000000000010',
  '000010000010000', '001001010100100', '101001010100101', '010010010000010', '110001010000010',
  '000000000000000',
];

function canvasTex(scene: Phaser.Scene, key: string, w: number, h: number, draw: (p: Painter, ctx: CanvasRenderingContext2D) => void, frames?: { name: string; x: number; y: number; w: number; h: number }[]) {
  if (scene.textures.exists(key)) scene.textures.remove(key);
  const tex = scene.textures.createCanvas(key, w, h)!;
  const ctx = tex.getContext();
  ctx.imageSmoothingEnabled = false;
  draw(new Painter(ctx), ctx);
  frames?.forEach(f => tex.add(f.name, 0, f.x, f.y, f.w, f.h));
  tex.refresh();
}

/** Small offscreen canvas with a building drawn at an integer scale (UI thumbnails). */
export function buildingThumb(type: string, stage = 0, scale = 2): string {
  const def = BUILDINGS.find(b => b.id === type)!;
  const w = buildW(def.size), h = BUILD_H;
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const ctx = c.getContext('2d')!;
  ART[type](new Painter(ctx), w, h, stage, 0);
  const big = document.createElement('canvas');
  big.width = w * scale; big.height = h * scale;
  const bctx = big.getContext('2d')!;
  bctx.imageSmoothingEnabled = false;
  bctx.drawImage(c, 0, 0, w * scale, h * scale);
  return big.toDataURL();
}

export function generateTextures(scene: Phaser.Scene): void {
  // Buildings: 3 visual stages, 2 animation frames each.
  for (const d of BUILDINGS) {
    const w = buildW(d.size), h = BUILD_H;
    for (let s = 0; s < 3; s++) {
      canvasTex(scene, `b_${d.id}_${s}`, w * 2, h, p => {
        ART[d.id](p, w, h, s, 0);
        p.ox = w;
        ART[d.id](p, w, h, s, 1);
      }, [{ name: 'f0', x: 0, y: 0, w, h }, { name: 'f1', x: w, y: 0, w, h }]);
    }
  }
  for (const size of [1, 2]) canvasTex(scene, `scaffold_${size}`, buildW(size), BUILD_H, p => scaffold(p, buildW(size), BUILD_H));

  // Rock tile with ore specks
  canvasTex(scene, 'rock', 32, 32, p => {
    const r = seeded(7);
    p.r(0, 0, 32, 32, 'rock1');
    for (let i = 0; i < 90; i++) p.r(Math.floor(r() * 32), Math.floor(r() * 32), 1 + Math.floor(r() * 2), 1, r() < 0.5 ? 'rock2' : 'rock0');
    for (let i = 0; i < 4; i++) p.r(Math.floor(r() * 30), Math.floor(r() * 30), 2, 1, 'rock3');
    if (r() < 2) p.p(Math.floor(r() * 32), Math.floor(r() * 32), 'steel1');
  });
  // Deeper floors use a warmer rock
  canvasTex(scene, 'rockdeep', 32, 32, p => {
    const r = seeded(11);
    p.r(0, 0, 32, 32, 'rock1');
    for (let i = 0; i < 90; i++) p.r(Math.floor(r() * 32), Math.floor(r() * 32), 1 + Math.floor(r() * 2), 1, r() < 0.5 ? 'rock2' : 'rock0');
    for (let i = 0; i < 3; i++) p.p(Math.floor(r() * 32), Math.floor(r() * 32), 'orange0');
  });
  // Floor back wall panel
  canvasTex(scene, 'wall', 24, L.FLOOR_H - L.SLAB_H, p => {
    const h = L.FLOOR_H - L.SLAB_H;
    p.r(0, 0, 24, h, 'anth0');
    p.r(0, 0, 1, h, 'rock2');
    p.r(0, 4, 24, 3, 'steel0'); p.r(0, 4, 24, 1, 'steel1');
    p.r(0, h - 10, 24, 1, 'rock2');
    for (let y = 12; y < h - 12; y += 9) p.p(12, y, 'anth1');
    p.r(0, 0, 24, 3, 'anth2'); p.r(4, 1, 1, 1, 'anth3'); p.r(16, 1, 1, 1, 'anth3');
  });
  canvasTex(scene, 'slab', 16, L.SLAB_H, p => {
    p.r(0, 0, 16, L.SLAB_H, 'anth1'); p.r(0, 0, 16, 1, 'anth3'); p.r(0, L.SLAB_H - 1, 16, 1, 'rock0');
    p.p(3, 3, 'anth2'); p.p(11, 4, 'anth0');
  });
  canvasTex(scene, 'conveyor', 8, 3, p => {
    p.r(0, 0, 8, 3, 'anth2'); p.r(0, 0, 8, 1, 'anth3'); p.r(0, 2, 8, 1, 'rock0');
    p.r(0, 1, 2, 1, 'orange1');
  });
  canvasTex(scene, 'shaft', L.SHAFT_W, 8, p => {
    p.r(0, 0, L.SHAFT_W, 8, 'rock0');
    p.r(0, 0, 2, 8, 'steel0'); p.r(L.SHAFT_W - 2, 0, 2, 8, 'steel0');
    p.r(2, 0, L.SHAFT_W - 4, 1, 'anth0');
    p.r(L.SHAFT_W / 2 - 1, 0, 1, 8, 'anth1');
  });
  canvasTex(scene, 'cab', 22, 20, p => {
    p.box(0, 0, 22, 20, 'steel1', 'steel3', 'steel0');
    p.r(2, 3, 18, 13, 'steel0'); p.r(3, 4, 16, 11, 'rock1');
    p.r(4, 14, 14, 1, 'orange2'); p.r(10, 0, 2, 2, 'orange2');
  });
  canvasTex(scene, 'rockface', L.ROCKFACE_W, L.FLOOR_H - L.SLAB_H, (p) => {
    const r = seeded(3), h = L.FLOOR_H - L.SLAB_H;
    p.r(0, 0, L.ROCKFACE_W, h, 'rock2');
    for (let y = 0; y < h; y += 2) p.r(0, y, 1 + Math.floor(r() * 4), 2, 'rock0');
    for (let i = 0; i < 18; i++) p.r(2 + Math.floor(r() * 11), Math.floor(r() * h), 2, 1, r() < 0.5 ? 'rock3' : 'rock1');
    for (let i = 0; i < 6; i++) p.r(3 + Math.floor(r() * 9), 4 + Math.floor(r() * (h - 8)), 2, 2, r() < 0.5 ? 'grey' : 'steel2');
  });
  canvasTex(scene, 'expand', 13, 14, p => {
    p.r(5, 6, 2, 8, 'anth3');
    p.box(0, 0, 13, 8, 'orange2', 'orange3', 'orange0');
    p.r(6, 2, 1, 5, 'rock0'); p.r(4, 4, 5, 1, 'rock0');
  });
  canvasTex(scene, 'lock', 9, 10, p => {
    p.r(2, 0, 5, 1, 'grey'); p.r(1, 1, 1, 4, 'grey'); p.r(7, 1, 1, 4, 'grey');
    p.box(0, 4, 9, 6, 'orange2', 'orange3', 'orange0'); p.r(4, 6, 1, 2, 'rock0');
  });
  // Surface headframe over the elevator shaft (2 frames: wheel spin)
  canvasTex(scene, 'headframe', 72, 56, p => {
    for (let f = 0; f < 2; f++) {
      p.ox = f * 36;
      p.r(4, 10, 3, 46, 'steel1'); p.r(29, 10, 3, 46, 'steel1');
      for (let y = 14; y < 56; y += 8) { p.r(4, y, 28, 1, 'steel0'); }
      p.r(2, 8, 32, 3, 'steel2'); p.r(2, 8, 32, 1, 'steel3');
      p.r(12, 0, 12, 8, 'anth2'); p.r(14, 2, 8, 4, 'rock0');
      p.r(f ? 17 : 15, 3, 2, 2, 'orange2'); p.r(f ? 15 : 19, 3, 2, 2, 'anth3');
      p.r(17, 11, 1, 45, 'grey');
    }
    p.ox = 0;
  }, [{ name: 'f0', x: 0, y: 0, w: 36, h: 56 }, { name: 'f1', x: 36, y: 0, w: 36, h: 56 }]);
  // Surface office
  canvasTex(scene, 'hq', 70, 30, p => {
    p.box(0, 8, 70, 22, 'anth1', 'anth2', 'anth0');
    p.r(0, 6, 70, 2, 'steel1');
    for (let i = 0; i < 6; i++) p.r(5 + i * 11, 13, 7, 6, i % 2 ? 'orange3' : 'orange2');
    p.r(30, 22, 10, 8, 'rock0'); p.r(30, 22, 10, 1, 'orange1');
  });

  // Workers: 5x9 px, helmet colour = job
  const jobColor: Record<string, string> = { worker: PAL.orange2, technician: PAL.steel2, engineer: PAL.white, manager: PAL.anth3, scientist: PAL.green2 };
  for (const j of JOB_IDS) {
    canvasTex(scene, `emp_${j}`, 15, 9, p => {
      for (let f = 0; f < 3; f++) {
        p.ox = f * 5;
        p.r(1, 0, 3, 2, jobColor[j]);
        p.r(1, 2, 3, 2, '#d9b38c');
        p.r(0, 4, 5, 3, j === 'scientist' ? PAL.white : j === 'manager' ? PAL.anth2 : PAL.steel0);
        if (j === 'manager') p.r(2, 4, 1, 3, PAL.green2);
        if (f === 0) { p.r(1, 7, 1, 2, PAL.rock0); p.r(3, 7, 1, 2, PAL.rock0); }
        if (f === 1) { p.r(0, 7, 1, 2, PAL.rock0); p.r(4, 7, 1, 2, PAL.rock0); }
        if (f === 2) { p.r(1, 7, 3, 2, PAL.rock0); }
      }
      p.ox = 0;
    }, [0, 1, 2].map(f => ({ name: 'f' + f, x: f * 5, y: 0, w: 5, h: 9 })));
  }

  // Resource icons (same pixel data as the UI icons)
  for (const r of ['ore', 'metal', 'fuel', 'components', 'electronics', 'machinery', 'modules', 'cores', 'data', 'rp', 'money']) {
    const def = ICONS[r];
    canvasTex(scene, `ri_${r}`, 8, 8, p => def.rows.forEach((row, y) => [...row].forEach((ch, x) => {
      if (ch === '1') p.p(x, y, def.c1);
      else if (ch === '2') p.p(x, y, def.c2 ?? def.c1);
    })));
  }
  // Soft warm light cone under ceiling lamps
  if (scene.textures.exists('glow')) scene.textures.remove('glow');
  const gt = scene.textures.createCanvas('glow', 64, 48)!;
  const gctx = gt.getContext();
  const grad = gctx.createRadialGradient(32, 0, 2, 32, 0, 48);
  grad.addColorStop(0, 'rgba(255,189,107,0.55)');
  grad.addColorStop(0.5, 'rgba(242,140,40,0.16)');
  grad.addColorStop(1, 'rgba(242,140,40,0)');
  gctx.fillStyle = grad;
  gctx.fillRect(0, 0, 64, 48);
  gt.refresh();
  // Sky gradient for the surface
  if (scene.textures.exists('sky')) scene.textures.remove('sky');
  const st = scene.textures.createCanvas('sky', 4, 64)!;
  const sctx = st.getContext();
  const sg = sctx.createLinearGradient(0, 0, 0, 64);
  sg.addColorStop(0, '#0f1420');
  sg.addColorStop(1, '#27303d');
  sctx.fillStyle = sg;
  sctx.fillRect(0, 0, 4, 64);
  st.refresh();
  canvasTex(scene, 'skyline', 96, 20, p => {
    const r = seeded(21);
    let x = 0;
    while (x < 96) { const w = 6 + Math.floor(r() * 10), h = 5 + Math.floor(r() * 14); p.r(x, 20 - h, w, h, '#161b24'); if (r() < 0.6) p.p(x + 2, 20 - h + 3, '#3a3524'); x += w + 1; }
  });

  canvasTex(scene, 'crate', 4, 4, p => { p.r(0, 0, 4, 4, '#ffffff'); p.r(0, 3, 4, 1, '#999999'); p.r(3, 0, 1, 4, '#bbbbbb'); });
  canvasTex(scene, 'px', 1, 1, p => p.r(0, 0, 1, 1, '#ffffff'));
  canvasTex(scene, 'lamp', 5, 4, p => { p.r(1, 0, 3, 1, 'anth3'); p.r(0, 1, 5, 2, 'orange3'); p.r(1, 3, 3, 1, 'orange2'); });

  // Status icons (7x7)
  const icon = (key: string, rows: string[], c: string) => canvasTex(scene, key, 7, 7, p => {
    rows.forEach((row, y) => [...row].forEach((ch, x) => { if (ch === '1') p.p(x, y, c); }));
  });
  icon('ic_power', ['0001100', '0011000', '0111110', '0001100', '0011000', '0010000', '0100000'], PAL.orange3);
  icon('ic_input', ['0011100', '0011100', '0011100', '1111111', '0111110', '0011100', '0001000'], PAL.orange3);
  icon('ic_full', ['1111111', '1000001', '1011101', '1000001', '1011101', '1000001', '1111111'], PAL.orange3);
  icon('ic_broken', ['0110000', '0110000', '0111000', '0011100', '0001110', '0000111', '0000011'], PAL.orange2);
  icon('ic_pause', ['0110110', '0110110', '0110110', '0110110', '0110110', '0110110', '0110110'], PAL.steel3);
  icon('ic_fuel', ['0011100', '0111110', '0111110', '1111111', '1111111', '0111110', '0011100'], PAL.orange2);

  // Bitmap font
  canvasTex(scene, 'pixfont', FONT_CHARS.length * 4, 6, p => {
    GLYPHS.forEach((g, i) => {
      for (let y = 0; y < 5; y++) for (let x = 0; x < 3; x++) if (g[y * 3 + x] === '1') p.p(i * 4 + x, y, '#ffffff');
    });
  });
  const cfg: Phaser.Types.GameObjects.BitmapText.RetroFontConfig = {
    image: 'pixfont', width: 4, height: 6, chars: FONT_CHARS, charsPerRow: FONT_CHARS.length,
    'offset.x': 0, 'offset.y': 0, 'spacing.x': 0, 'spacing.y': 0, lineSpacing: 1,
  };
  scene.cache.bitmapFont.add('pix', Phaser.GameObjects.RetroFont.Parse(scene, cfg));
}
