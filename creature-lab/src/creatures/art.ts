import type { MutationId } from '../game/types';

/**
 * Pixel-art creature renderer.
 * Every species is described by a hand-written ArtSpec (body plan + features + palette).
 * Shapes are rasterised into a 32x32 index grid, then outlined and shaded automatically,
 * so all 50 species share one consistent pixel style.
 */
export type BodyPlan = 'blob' | 'quad' | 'biped' | 'bird' | 'serpent' | 'fish' | 'bug' | 'golem' | 'floater' | 'bat';

export interface ArtSpec {
  body: BodyPlan;
  /** base, accent, accent2 (shade/light are derived) */
  pal: [string, string, string];
  eye?: 'dot' | 'big' | 'slit' | 'visor' | 'sleepy' | 'three';
  ears?: 'long' | 'round' | 'pointy' | 'fins' | 'tufts';
  horns?: 'small' | 'curved' | 'antlers' | 'unicorn' | 'crown';
  tail?: 'thin' | 'flame' | 'leaf' | 'fluffy' | 'fin' | 'club' | 'bolt' | 'none';
  back?: 'spikes' | 'shell' | 'crystals' | 'leaves' | 'mane' | 'sail' | 'flames' | 'icicles';
  wings?: 'small' | 'big' | 'leaf' | 'crystal';
  pattern?: 'spots' | 'stripes' | 'belly' | 'mask';
  extra?: ('gem' | 'whiskers' | 'fangs' | 'cheeks' | 'flower' | 'bolt' | 'halo' | 'snowcap' | 'orbs' | 'eyestalk')[];
}

// palette indices
const E = 0, BASE = 1, SHADE = 2, LIGHT = 3, ACC = 4, ACC2 = 5, WHITE = 6, PUPIL = 7, OUT = 9;
type Grid = number[][];
const N = 32;

class Raster {
  g: Grid = Array.from({ length: N }, () => new Array(N).fill(E));
  px(x: number, y: number, c: number) {
    x = Math.round(x); y = Math.round(y);
    if (x >= 0 && y >= 0 && x < N && y < N) this.g[y][x] = c;
  }
  ellipse(cx: number, cy: number, rx: number, ry: number, c: number) {
    rx = Math.max(0.6, rx); ry = Math.max(0.6, ry);
    for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++)
      for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
        const dx = (x + 0.5 - cx - 0.5) / rx, dy = (y + 0.5 - cy - 0.5) / ry;
        if (dx * dx + dy * dy <= 1) this.px(x, y, c);
      }
  }
  rect(x: number, y: number, w: number, h: number, c: number) {
    for (let j = 0; j < Math.round(h); j++) for (let i = 0; i < Math.round(w); i++) this.px(x + i, y + j, c);
  }
  tri(x0: number, y0: number, x1: number, y1: number, x2: number, y2: number, c: number) {
    const minX = Math.floor(Math.min(x0, x1, x2)), maxX = Math.ceil(Math.max(x0, x1, x2));
    const minY = Math.floor(Math.min(y0, y1, y2)), maxY = Math.ceil(Math.max(y0, y1, y2));
    const area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0);
    if (Math.abs(area) < 0.01) return;
    for (let y = minY; y <= maxY; y++) for (let x = minX; x <= maxX; x++) {
      const px = x + 0.5, py = y + 0.5;
      const w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / area;
      const w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / area;
      const w2 = 1 - w0 - w1;
      if (w0 >= -0.02 && w1 >= -0.02 && w2 >= -0.02) this.px(x, y, c);
    }
  }
  line(x0: number, y0: number, x1: number, y1: number, c: number, t = 1) {
    const steps = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) * 2));
    for (let i = 0; i <= steps; i++) {
      const x = x0 + ((x1 - x0) * i) / steps, y = y0 + ((y1 - y0) * i) / steps;
      if (t <= 1) this.px(x, y, c); else this.ellipse(x - 0.5, y - 0.5, t / 2, t / 2, c);
    }
  }
}

interface Anchors {
  head: { x: number; y: number; r: number };
  face: 1 | -1;
  backY: number; backX0: number; backX1: number;
  tail: { x: number; y: number };
  ground: number;
}

/** Draws the body plan; returns anchor points for features. */
function drawBody(r: Raster, a: ArtSpec, S: number, f: number): Anchors {
  const G = 30; // ground line
  const cx = 16;
  switch (a.body) {
    case 'blob': {
      const rx = 9 * S + (f ? 0.6 : 0), ry = 7.5 * S - (f ? 0.6 : 0);
      const cy = G - ry - 1;
      r.ellipse(cx - 3 * S, G - 1, 2.2 * S, 1.6 * S, BASE);
      r.ellipse(cx + 3 * S, G - 1, 2.2 * S, 1.6 * S, BASE);
      r.ellipse(cx, cy, rx, ry, BASE);
      if (a.pattern === 'belly') r.ellipse(cx, cy + ry * 0.35, rx * 0.6, ry * 0.5, ACC);
      return { head: { x: cx + 2 * S, y: cy - ry * 0.15, r: ry * 0.9 }, face: 1, backY: cy - ry + 1, backX0: cx - rx * 0.6, backX1: cx + rx * 0.3, tail: { x: cx - rx + 1, y: cy + 1 }, ground: G };
    }
    case 'quad': {
      const ty = G - 9 * S, tx = cx - 1;
      const lo = f ? 1 : 0;
      const legH = 6 * S, lw = Math.max(1.5, 2.2 * S);
      r.rect(tx - 6 * S, ty + 2 * S - lo, lw, legH + lo, SHADE); // far legs
      r.rect(tx + 4 * S, ty + 2 * S - (1 - lo), lw, legH + (1 - lo), SHADE);
      r.ellipse(tx, ty, 9 * S, 5 * S, BASE);
      if (a.pattern === 'belly') r.ellipse(tx + 1, ty + 2.5 * S, 6 * S, 2 * S, ACC);
      r.rect(tx - 4 * S, ty + 2 * S - (1 - lo), lw, legH + (1 - lo), BASE); // near legs
      r.rect(tx + 6 * S, ty + 2 * S - lo, lw, legH + lo, BASE);
      const hx = tx + 9 * S, hy = ty - 5 * S;
      r.ellipse(tx + 6.5 * S, ty - 2.5 * S, 3 * S, 3.5 * S, BASE); // neck
      r.ellipse(hx, hy, 4.5 * S, 4 * S, BASE);
      r.ellipse(hx + 3.5 * S, hy + 1.5 * S, 2.5 * S, 2 * S, BASE); // snout
      return { head: { x: hx, y: hy, r: 4.5 * S }, face: 1, backY: ty - 5 * S + 1, backX0: tx - 7 * S, backX1: tx + 4 * S, tail: { x: tx - 8.5 * S, y: ty - 1 }, ground: G };
    }
    case 'biped': {
      const ty = G - 9 * S;
      const lo = f ? 1 : 0;
      r.rect(cx - 4 * S, ty + 4 * S, 2.6 * S, 5 * S + 1 - lo, SHADE);
      r.rect(cx + 1.5 * S, ty + 4 * S, 2.6 * S, 5 * S + lo, BASE);
      r.ellipse(cx, ty, 6 * S, 7 * S, BASE);
      if (a.pattern === 'belly') r.ellipse(cx + 1, ty + 1.5 * S, 3.5 * S, 4.5 * S, ACC);
      r.ellipse(cx + 5.5 * S, ty - 1 * S + lo, 1.8 * S, 3 * S, BASE); // arm
      const hy = ty - 9 * S;
      r.ellipse(cx + 1, hy, 6 * S, 5.5 * S, BASE);
      return { head: { x: cx + 1, y: hy, r: 5.5 * S }, face: 1, backY: ty - 6 * S, backX0: cx - 5 * S, backX1: cx - 1, tail: { x: cx - 5 * S, y: ty + 3 * S }, ground: G };
    }
    case 'bird': {
      const ty = G - 9 * S;
      r.line(cx - 1, ty + 4 * S, cx - 2, G, SHADE);
      r.line(cx + 2, ty + 4 * S, cx + 2, G, SHADE);
      r.tri(cx - 7 * S, ty - 1, cx - 13 * S, ty - 3 * S, cx - 11 * S, ty + 3 * S, ACC); // tail feathers
      r.ellipse(cx, ty, 7.5 * S, 6 * S, BASE);
      if (a.pattern === 'belly') r.ellipse(cx + 2, ty + 2 * S, 4.5 * S, 3.5 * S, ACC2);
      const hx = cx + 6 * S, hy = ty - 6 * S;
      r.ellipse(hx, hy, 4.5 * S, 4.5 * S, BASE);
      r.tri(hx + 3.5 * S, hy - 1, hx + 8 * S, hy + 1.5 * S, hx + 3.5 * S, hy + 2.5 * S, ACC2); // beak
      // wing
      if (f) r.tri(cx - 5 * S, ty - 2 * S, cx + 3 * S, ty - 2 * S, cx - 6 * S, ty - 10 * S, SHADE);
      else r.ellipse(cx - 1, ty + 0.5 * S, 5 * S, 3 * S, SHADE);
      return { head: { x: hx, y: hy, r: 4.5 * S }, face: 1, backY: ty - 6 * S, backX0: cx - 5 * S, backX1: cx + 2, tail: { x: cx - 7 * S, y: ty }, ground: G };
    }
    case 'serpent': {
      const segs = 7;
      let hx = 0, hy = 0;
      for (let i = 0; i < segs; i++) {
        const t = i / (segs - 1);
        const x = cx - 11 * S + t * 20 * S;
        const y = G - 3 * S - Math.sin(t * Math.PI * 1.5 + (f ? 0.5 : 0)) * 3 * S - t * 9 * S;
        const rr = (2 + t * 2.4) * S;
        r.ellipse(x, y, rr, rr, BASE);
        if (a.pattern === 'stripes' && i % 2) r.ellipse(x, y, rr * 0.5, rr * 0.9, ACC);
        hx = x; hy = y;
      }
      r.ellipse(hx + 1.5 * S, hy - 0.5 * S, 5 * S, 4 * S, BASE);
      return { head: { x: hx + 1.5 * S, y: hy - 0.5 * S, r: 4.5 * S }, face: 1, backY: hy, backX0: cx - 8 * S, backX1: cx + 4 * S, tail: { x: cx - 11 * S, y: G - 3 * S }, ground: G };
    }
    case 'fish': {
      const ty = G - 10 * S + (f ? 1 : 0);
      if (f) r.tri(cx - 7 * S, ty, cx - 13 * S, ty - 5 * S, cx - 13 * S, ty + 5 * S, ACC);
      else r.tri(cx - 7 * S, ty, cx - 12 * S, ty - 6 * S, cx - 14 * S, ty + 4 * S, ACC);
      r.tri(cx - 2 * S, ty - 5 * S, cx + 4 * S, ty - 5 * S, cx - 4 * S, ty - 10 * S, ACC); // dorsal
      r.ellipse(cx, ty, 9 * S, 6 * S, BASE);
      if (a.pattern === 'belly') r.ellipse(cx + 1, ty + 3 * S, 6 * S, 2.5 * S, ACC2);
      r.tri(cx, ty + 3 * S, cx + 4 * S, ty + 3 * S, cx + 1, ty + 7 * S, ACC); // pectoral
      return { head: { x: cx + 5 * S, y: ty - 1 * S, r: 4.5 * S }, face: 1, backY: ty - 6 * S, backX0: cx - 4 * S, backX1: cx + 3 * S, tail: { x: cx - 8 * S, y: ty }, ground: G };
    }
    case 'bug': {
      const ty = G - 6 * S;
      for (let i = 0; i < 3; i++) {
        const lx = cx - 5 * S + i * 5 * S;
        const off = (i + f) % 2 ? 1 : -1;
        r.line(lx, ty, lx - 2 * S + off, G, SHADE);
        r.line(lx + 1, ty, lx + 3 * S + off, G, SHADE);
      }
      r.ellipse(cx - 4 * S, ty - 1, 6 * S, 4.5 * S, BASE); // abdomen
      if (a.pattern === 'stripes') for (let i = -1; i <= 1; i++) r.rect(cx - 4 * S + i * 3 * S, ty - 4 * S, Math.max(1, S), 7 * S, ACC);
      r.ellipse(cx + 3 * S, ty - 2 * S, 4 * S, 3.5 * S, BASE); // thorax
      const hx = cx + 8 * S, hy = ty - 4 * S;
      r.ellipse(hx, hy, 3.5 * S, 3.5 * S, BASE);
      r.line(hx, hy - 3 * S, hx + 2 * S, hy - 8 * S, SHADE);
      r.line(hx + 1, hy - 3 * S, hx + 5 * S, hy - 7 * S, SHADE);
      return { head: { x: hx, y: hy, r: 3.5 * S }, face: 1, backY: ty - 5 * S, backX0: cx - 8 * S, backX1: cx + 3 * S, tail: { x: cx - 10 * S, y: ty }, ground: G };
    }
    case 'golem': {
      const ty = G - 10 * S;
      const sw = f ? 1 : 0;
      r.rect(cx - 6 * S, ty + 6 * S, 4 * S, 4 * S, SHADE);
      r.rect(cx + 2 * S, ty + 6 * S, 4 * S, 4 * S, SHADE);
      r.ellipse(cx, ty, 9 * S, 8 * S, BASE);
      r.rect(cx - 7 * S, ty - 3 * S, 14 * S, 9 * S, BASE);
      r.ellipse(cx - 9 * S, ty + 1 + sw, 3 * S, 5 * S, SHADE); // far arm
      r.ellipse(cx + 9 * S, ty + 2 - sw, 3.2 * S, 5.5 * S, BASE); // near arm
      if (a.pattern === 'spots') { r.ellipse(cx - 3 * S, ty + 2 * S, 1.5 * S, 1.5 * S, ACC); r.ellipse(cx + 3 * S, ty - 2 * S, 1.2 * S, 1.2 * S, ACC); }
      const hy = ty - 8 * S;
      r.ellipse(cx + 1, hy, 4.5 * S, 4 * S, BASE);
      return { head: { x: cx + 1, y: hy, r: 4 * S }, face: 1, backY: ty - 7 * S, backX0: cx - 6 * S, backX1: cx + 5 * S, tail: { x: cx - 8 * S, y: ty + 4 * S }, ground: G };
    }
    case 'floater': {
      const ty = G - 11 * S - (f ? 1 : 0);
      for (let i = 0; i < 4; i++) {
        const x = cx - 5 * S + i * 3.3 * S;
        const wave = (i + f) % 2 ? 1 : -1;
        r.line(x, ty + 3 * S, x + wave, ty + 9 * S + (i % 2 ? 1 : 0), ACC, Math.max(1, S * 1.2));
      }
      r.ellipse(cx, ty, 8 * S, 7 * S, BASE);
      if (a.pattern === 'belly') r.ellipse(cx, ty + 3 * S, 6 * S, 2 * S, ACC);
      return { head: { x: cx + 1, y: ty - 1, r: 6.5 * S }, face: 1, backY: ty - 7 * S, backX0: cx - 6 * S, backX1: cx + 6 * S, tail: { x: cx - 8 * S, y: ty }, ground: G };
    }
    case 'bat': {
      const ty = G - 12 * S;
      const up = f ? -3 * S : 2 * S;
      r.tri(cx - 3 * S, ty - 1, cx - 15 * S, ty + up - 5 * S, cx - 11 * S, ty + 5 * S, SHADE);
      r.tri(cx + 3 * S, ty - 1, cx + 15 * S, ty + up - 5 * S, cx + 11 * S, ty + 5 * S, SHADE);
      r.ellipse(cx, ty + 1, 5 * S, 5.5 * S, BASE);
      r.line(cx - 1, ty + 6 * S, cx - 2, ty + 9 * S, SHADE);
      r.line(cx + 2, ty + 6 * S, cx + 3, ty + 9 * S, SHADE);
      return { head: { x: cx, y: ty - 3 * S, r: 4.5 * S }, face: 1, backY: ty - 5 * S, backX0: cx - 3 * S, backX1: cx + 3 * S, tail: { x: cx - 4 * S, y: ty + 5 * S }, ground: G };
    }
  }
}

function drawTail(r: Raster, a: ArtSpec, an: Anchors, S: number, f: number) {
  const { x, y } = an.tail;
  const w = f ? 1 : 0;
  switch (a.tail) {
    case 'thin': r.line(x, y, x - 6 * S, y - 3 * S - w, BASE, Math.max(1, S * 1.4)); break;
    case 'flame':
      r.line(x, y, x - 5 * S, y - 4 * S, BASE, Math.max(1, S * 1.4));
      r.ellipse(x - 6 * S, y - 6 * S - w, 2.4 * S, 3.2 * S, ACC);
      r.ellipse(x - 6 * S, y - 5 * S - w, 1.2 * S, 1.6 * S, ACC2);
      break;
    case 'leaf':
      r.line(x, y, x - 4 * S, y - 2 * S, SHADE, 1);
      r.ellipse(x - 6 * S, y - 3 * S - w, 3 * S, 2 * S, ACC);
      break;
    case 'fluffy': r.ellipse(x - 3 * S, y - 3 * S - w, 3.5 * S, 3 * S, ACC2); break;
    case 'fin': r.tri(x, y, x - 7 * S, y - 4 * S - w, x - 6 * S, y + 3 * S, ACC); break;
    case 'club':
      r.line(x, y, x - 6 * S, y - 1, BASE, Math.max(1, S * 1.6));
      r.ellipse(x - 7 * S, y - 1 - w, 2.6 * S, 2.6 * S, ACC);
      break;
    case 'bolt':
      r.line(x, y, x - 3 * S, y - 4 * S, ACC, Math.max(1, S * 1.4));
      r.line(x - 3 * S, y - 4 * S, x - 1 * S, y - 5 * S, ACC, Math.max(1, S * 1.4));
      r.line(x - 1 * S, y - 5 * S, x - 5 * S, y - 10 * S - w, ACC, Math.max(1, S * 1.4));
      break;
  }
}

function drawBack(r: Raster, a: ArtSpec, an: Anchors, S: number, f: number) {
  const { backY: y, backX0: x0, backX1: x1 } = an;
  const n = Math.max(2, Math.round((x1 - x0) / (3 * S)));
  for (let i = 0; i <= n; i++) {
    const x = x0 + ((x1 - x0) * i) / n;
    const h = (i % 2 ? 2.5 : 4) * S;
    switch (a.back) {
      case 'spikes': r.tri(x - 1.4 * S, y + 1, x + 1.4 * S, y + 1, x, y - h, ACC); break;
      case 'crystals': r.tri(x - 1.2 * S, y + 1, x + 1.2 * S, y + 1, x + (i % 2 ? 1 : -1), y - h * 1.3, ACC2); break;
      case 'icicles': r.tri(x - 1.2 * S, y + 1, x + 1.2 * S, y + 1, x, y - h, ACC2); break;
      case 'flames': r.ellipse(x, y - h * 0.5 - (f && i % 2 ? 1 : 0), 1.6 * S, h * 0.6, i % 2 ? ACC2 : ACC); break;
      case 'leaves': r.ellipse(x, y - 1.5 * S, 2 * S, 1.3 * S, i % 2 ? ACC : ACC2); break;
    }
  }
  if (a.back === 'mane') {
    // a tuft of fur at the neck, not a slab along the whole back
    const nx = x1;
    r.ellipse(nx - 1 * S, y + 1, 2.2 * S, 2.6 * S, ACC);
    r.ellipse(nx + 1.5 * S, y - 0.5 * S, 2 * S, 2.4 * S, ACC);
    r.ellipse(nx + 0.5 * S, y + 2.5 * S, 1.6 * S, 2 * S, ACC2);
  }
  if (a.back === 'shell') r.ellipse((x0 + x1) / 2, y + 2 * S, (x1 - x0) / 2 + 2 * S, 4 * S, ACC);
  if (a.back === 'shell') r.ellipse((x0 + x1) / 2, y + 2 * S, (x1 - x0) / 4, 2 * S, ACC2);
  if (a.back === 'sail') r.tri(x0, y + 1, x1, y + 1, (x0 + x1) / 2, y - 7 * S, ACC);
}

function drawWings(r: Raster, a: ArtSpec, an: Anchors, S: number, f: number) {
  if (!a.wings) return;
  const x = (an.backX0 + an.backX1) / 2, y = an.backY + 2;
  const big = a.wings === 'big' ? 1.4 : 1;
  const lift = f ? -2 * S : 0;
  const c = a.wings === 'crystal' ? ACC2 : a.wings === 'leaf' ? ACC : ACC;
  r.tri(x, y, x - 9 * S * big, y - 6 * S * big + lift, x - 4 * S, y + 3 * S, c);
  if (a.wings !== 'small') r.tri(x, y, x - 6 * S * big, y - 9 * S * big + lift, x - 2 * S, y - 1, c);
}

function drawHead(r: Raster, a: ArtSpec, an: Anchors, S: number) {
  const { x, y, r: hr } = an.head;
  // ears / horns behind face features
  switch (a.ears) {
    case 'long':
      r.ellipse(x - hr * 0.5, y - hr - 3 * S, 1.6 * S, 4 * S, BASE);
      r.ellipse(x + hr * 0.2, y - hr - 3.5 * S, 1.6 * S, 4.3 * S, BASE);
      r.ellipse(x + hr * 0.2, y - hr - 3.5 * S, 0.7 * S, 3 * S, ACC);
      break;
    case 'round':
      r.ellipse(x - hr * 0.7, y - hr * 0.8, 2.2 * S, 2.2 * S, BASE);
      r.ellipse(x + hr * 0.5, y - hr * 0.9, 2.2 * S, 2.2 * S, BASE);
      r.ellipse(x + hr * 0.5, y - hr * 0.9, 1 * S, 1 * S, ACC);
      break;
    case 'pointy':
      r.tri(x - hr * 0.8, y - hr * 0.3, x - hr * 0.1, y - hr * 0.7, x - hr * 0.7, y - hr - 4 * S, BASE);
      r.tri(x + hr * 0.1, y - hr * 0.7, x + hr * 0.8, y - hr * 0.3, x + hr * 0.5, y - hr - 4 * S, BASE);
      break;
    case 'fins':
      r.tri(x - hr * 0.4, y - hr * 0.2, x - hr - 3 * S, y - hr - 2 * S, x - hr - 1, y + 1, ACC);
      break;
    case 'tufts':
      r.ellipse(x - hr * 0.6, y - hr, 1.4 * S, 2 * S, ACC);
      r.ellipse(x + hr * 0.4, y - hr - 0.5 * S, 1.4 * S, 2.2 * S, ACC);
      break;
  }
  switch (a.horns) {
    case 'small': r.tri(x - 1, y - hr + 1, x + 1.5 * S, y - hr + 1, x - 0.5 * S, y - hr - 2.5 * S, ACC2); break;
    case 'curved':
      r.line(x - 1 * S, y - hr + 1, x - 3 * S, y - hr - 3 * S, ACC2, Math.max(1, S * 1.3));
      r.line(x - 3 * S, y - hr - 3 * S, x - 1 * S, y - hr - 5 * S, ACC2, Math.max(1, S * 1.1));
      break;
    case 'antlers':
      r.line(x - 1, y - hr + 1, x - 3 * S, y - hr - 6 * S, ACC2, 1);
      r.line(x - 2 * S, y - hr - 3 * S, x - 5 * S, y - hr - 4 * S, ACC2, 1);
      r.line(x + 1, y - hr + 1, x + 3 * S, y - hr - 6 * S, ACC2, 1);
      r.line(x + 2 * S, y - hr - 3 * S, x + 5 * S, y - hr - 5 * S, ACC2, 1);
      break;
    case 'unicorn': r.tri(x + hr * 0.2 - 1, y - hr + 1, x + hr * 0.2 + 1.5, y - hr + 1, x + hr * 0.5, y - hr - 6 * S, ACC2); break;
    case 'crown':
      for (let i = -1; i <= 1; i++) r.tri(x + i * 2 * S - 1, y - hr + 1, x + i * 2 * S + 1, y - hr + 1, x + i * 2 * S, y - hr - (i === 0 ? 4 : 3) * S, ACC2);
      break;
  }
}

function drawFace(r: Raster, a: ArtSpec, an: Anchors, S: number, f: number) {
  const { x, y, r: hr } = an.head;
  const ex = x + hr * 0.35, ey = y - hr * 0.1;
  const blink = f === 1 && a.eye === 'sleepy';
  switch (a.eye ?? 'dot') {
    case 'dot': r.px(ex, ey, PUPIL); r.px(ex - hr * 0.6, ey, PUPIL); break;
    case 'big':
      r.ellipse(ex - 0.5, ey - 0.5, Math.max(1.1, 1.5 * S), Math.max(1.3, 1.8 * S), WHITE);
      r.px(ex + 0.3 * S, ey, PUPIL); r.px(ex + 0.3 * S, ey - 1, PUPIL);
      if (hr > 3) { r.ellipse(ex - hr * 0.7 - 0.5, ey - 0.5, Math.max(1, 1.2 * S), Math.max(1.2, 1.6 * S), WHITE); r.px(ex - hr * 0.65, ey, PUPIL); }
      break;
    case 'slit': r.rect(ex - 1, ey, Math.max(2, 2 * S), 1, ACC2); r.px(ex, ey, PUPIL); break;
    case 'visor': r.rect(x - hr * 0.5, ey - 1, hr * 1.3, Math.max(1, 1.5 * S), ACC2); break;
    case 'sleepy': r.rect(ex - 1, ey, 2, 1, PUPIL); if (!blink) r.px(ex - hr * 0.6, ey, PUPIL); break;
    case 'three': r.px(ex, ey, PUPIL); r.px(ex - 2, ey + 1, PUPIL); r.px(ex - 1, ey - 2, PUPIL); break;
  }
  for (const e of a.extra ?? []) {
    switch (e) {
      case 'cheeks': r.px(ex + 1, ey + 2, ACC); break;
      case 'fangs': r.px(x + hr * 0.6, y + hr * 0.5, WHITE); break;
      case 'whiskers': r.line(x + hr * 0.6, y + hr * 0.2, x + hr + 3, y + hr * 0.1, SHADE); break;
      case 'gem': r.ellipse(x - 0.5, y - hr * 0.55, Math.max(0.8, S), Math.max(0.8, S), ACC2); break;
      case 'flower': r.ellipse(x - hr * 0.6, y - hr * 0.9, 1.5 * S, 1.5 * S, ACC2); r.px(x - hr * 0.6, y - hr * 0.9, ACC); break;
      case 'bolt': r.line(x - hr * 0.2, y - hr * 0.6, x + hr * 0.3, y - hr * 0.1, ACC2); break;
      case 'snowcap': r.ellipse(x, y - hr * 0.75, hr * 0.8, Math.max(1, hr * 0.35), WHITE); break;
      case 'eyestalk': r.line(x, y - hr, x + 1, y - hr - 4 * S, SHADE); r.ellipse(x + 1, y - hr - 4 * S, 1.3 * S, 1.3 * S, WHITE); r.px(x + 1, y - hr - 4 * S, PUPIL); break;
      default: break;
    }
  }
}

// ------------------------------------------------------------------ mutation details
function drawMutation(r: Raster, m: MutationId, an: Anchors, S: number, f: number) {
  const { x, y, r: hr } = an.head;
  switch (m) {
    case 'crystal':
      for (let i = 0; i < 3; i++) {
        const bx = an.backX0 + ((an.backX1 - an.backX0) * (i + 0.5)) / 3;
        r.tri(bx - 1.5, an.backY + 2, bx + 1.5, an.backY + 2, bx + (i - 1), an.backY - (4 + (i % 2) * 2) * S - 1, ACC2);
      }
      break;
    case 'radiant':
      for (let i = -3; i <= 3; i++) r.px(x + i, y - hr - 3 - Math.round(Math.abs(i) * 0.3) - (f ? 1 : 0), ACC2);
      break;
    case 'ancient':
      r.line(x - hr * 0.6, y + hr * 0.3, x + hr * 0.2, y + hr * 0.3, ACC2);
      r.px((an.backX0 + an.backX1) / 2, an.backY + 3, ACC2);
      r.px((an.backX0 + an.backX1) / 2 + 2, an.backY + 4, ACC2);
      r.ellipse(an.backX0 + 1, an.backY + 2, 1.6 * S + 0.5, 1.2 * S + 0.5, ACC);
      break;
    case 'golden':
      for (let i = -1; i <= 1; i++) r.tri(x + i * 2 - 1, y - hr + 1, x + i * 2 + 1, y - hr + 1, x + i * 2, y - hr - 3, ACC2);
      break;
    case 'shadow':
      for (let i = 0; i < 4; i++) r.ellipse(an.backX0 + i * 3 + (f ? 1 : 0), an.ground - 1, 1.5, 1.2, ACC);
      break;
  }
}

// ------------------------------------------------------------------ colours
function hexToRgb(h: string): [number, number, number] {
  const n = parseInt(h.slice(1), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}
function mix(a: string, b: string, t: number): string {
  const A = hexToRgb(a), B = hexToRgb(b);
  return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join('');
}
const shadeOf = (c: string) => mix(c, '#14101c', 0.32);
const lightOf = (c: string) => mix(c, '#ffffff', 0.28);

function mutatedPalette(p: [string, string, string], m: MutationId | null): { pal: [string, string, string]; pupil: string; white: string; outline?: string } {
  switch (m) {
    case 'crystal': return { pal: [mix(p[0], '#86e3ff', 0.55), mix(p[1], '#c8f4ff', 0.5), '#eafcff'], pupil: '#16324a', white: '#ffffff' };
    case 'shadow': return { pal: [mix(p[0], '#251a3b', 0.72), '#8a3cff', '#ff5fd2'], pupil: '#ff5fd2', white: '#ffd6f4', outline: '#07040c' };
    case 'golden': return { pal: [mix(p[0], '#f3c24b', 0.78), '#fff2a8', '#ffe15c'], pupil: '#3a2408', white: '#ffffff' };
    case 'ancient': return { pal: [mix(p[0], '#8a8c7a', 0.65), '#5c8f4a', '#5fffc1'], pupil: '#5fffc1', white: '#1c2a24' };
    case 'radiant': return { pal: [mix(p[0], '#fff6e0', 0.45), mix(p[1], '#ffe6a3', 0.4), '#fff7b0'], pupil: '#2d2440', white: '#ffffff' };
    default: return { pal: p, pupil: '#1a1622', white: '#ffffff' };
  }
}

// ------------------------------------------------------------------ public API
export const STAGE_SCALE: Record<number, number> = { 1: 0.62, 2: 0.82, 3: 1.0 };

export function renderCreature(spec: ArtSpec, stage: number, mutation: MutationId | null, frame: number): ImageData {
  const S = STAGE_SCALE[stage] ?? 1;
  const r = new Raster();
  const scratch = new Raster(); // body to compute anchors first
  const an = drawBody(scratch, spec, S, frame);
  drawTail(r, spec, an, S, frame);
  if (spec.wings) drawWings(r, spec, an, S, frame);
  drawHead(r, spec, an, S); // ears behind head
  // body on top
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) if (scratch.g[y][x] !== E) r.g[y][x] = scratch.g[y][x];
  if (spec.back) drawBack(r, spec, an, S, frame);
  if (spec.pattern === 'spots' && spec.body !== 'golem') {
    r.ellipse(an.head.x - an.head.r * 1.6, an.head.y + an.head.r * 1.4, 1.2 * S, 1.2 * S, ACC);
    r.ellipse(an.backX0 + 2, an.backY + 4 * S, 1.2 * S, 1.2 * S, ACC);
  }
  if (spec.pattern === 'mask') r.rect(an.head.x - an.head.r * 0.2, an.head.y - an.head.r * 0.35, an.head.r * 1.2, Math.max(1, an.head.r * 0.45), SHADE);
  if (spec.extra?.includes('orbs')) { r.ellipse(an.head.x - an.head.r - 3, an.head.y - 3 - frame, 1.5, 1.5, ACC2); r.ellipse(an.head.x + an.head.r + 3, an.head.y - 4 + frame, 1.5, 1.5, ACC2); }
  if (spec.extra?.includes('halo')) for (let i = -3; i <= 3; i++) r.px(an.head.x + i, an.head.y - an.head.r - 3, ACC2);
  if (mutation) drawMutation(r, mutation, an, S, frame);
  drawFace(r, spec, an, S, frame);

  // shading (light from top-left) on base colour
  const g = r.g;
  const shaded = g.map(row => row.slice());
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    if (g[y][x] !== BASE) continue;
    const up = y > 0 ? g[y - 1][x] : E, left = x > 0 ? g[y][x - 1] : E;
    const down = y < N - 1 ? g[y + 1][x] : E, right = x < N - 1 ? g[y][x + 1] : E;
    if (up === E || (left === E && up !== BASE)) shaded[y][x] = LIGHT;
    else if (down === E || right === E) shaded[y][x] = SHADE;
  }
  // outline
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    if (shaded[y][x] !== E) continue;
    const n = (dx: number, dy: number) => { const yy = y + dy, xx = x + dx; return yy >= 0 && xx >= 0 && yy < N && xx < N && g[yy][xx] !== E && g[yy][xx] !== OUT; };
    if (n(1, 0) || n(-1, 0) || n(0, 1) || n(0, -1)) shaded[y][x] = OUT;
  }
  const mp = mutatedPalette(spec.pal, mutation);
  const colors: Record<number, string> = {
    [BASE]: mp.pal[0], [SHADE]: shadeOf(mp.pal[0]), [LIGHT]: lightOf(mp.pal[0]), [ACC]: mp.pal[1], [ACC2]: mp.pal[2],
    [WHITE]: mp.white, [PUPIL]: mp.pupil, [OUT]: mp.outline ?? mix(mp.pal[0], '#0c0a12', 0.82),
  };
  const img = new ImageData(N, N);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const c = shaded[y][x];
    if (c === E) continue;
    const [R, G, B] = hexToRgb(colors[c]);
    const i = (y * N + x) * 4;
    img.data[i] = R; img.data[i + 1] = G; img.data[i + 2] = B; img.data[i + 3] = 255;
  }
  return img;
}

export const ART_SIZE = N;

/** Silhouette (for undiscovered Dex entries). */
export function silhouette(img: ImageData, color = [40, 44, 56]): ImageData {
  const out = new ImageData(img.width, img.height);
  for (let i = 0; i < img.data.length; i += 4) {
    if (img.data[i + 3] === 0) continue;
    out.data[i] = color[0]; out.data[i + 1] = color[1]; out.data[i + 2] = color[2]; out.data[i + 3] = 255;
  }
  return out;
}

const urlCache = new Map<string, string>();
/** Data-URL of a creature at an integer scale (UI). */
export function creatureURL(spec: ArtSpec, key: string, stage: number, mutation: MutationId | null, scale = 4, frame = 0, sil = false): string {
  const k = `${key}|${mutation}|${scale}|${frame}|${sil}`;
  const hit = urlCache.get(k);
  if (hit) return hit;
  let img = renderCreature(spec, stage, mutation, frame);
  if (sil) img = silhouette(img);
  const c = document.createElement('canvas');
  c.width = N; c.height = N;
  c.getContext('2d')!.putImageData(img, 0, 0);
  const big = document.createElement('canvas');
  big.width = N * scale; big.height = N * scale;
  const bctx = big.getContext('2d')!;
  bctx.imageSmoothingEnabled = false;
  bctx.drawImage(c, 0, 0, N * scale, N * scale);
  const url = big.toDataURL();
  urlCache.set(k, url);
  return url;
}
