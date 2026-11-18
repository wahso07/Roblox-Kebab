import { PAL, type PalKey } from './palette';

/**
 * Procedural pixel-art painter. Every sprite in the game is drawn here from the
 * shared palette at 1 px = 1 texel, then scaled with nearest-neighbour filtering.
 */
export class Painter {
  constructor(public ctx: CanvasRenderingContext2D, public ox = 0, public oy = 0) {}
  r(x: number, y: number, w: number, h: number, c: PalKey | string): void {
    this.ctx.fillStyle = (PAL as Record<string, string>)[c] ?? c;
    this.ctx.fillRect(this.ox + x, this.oy + y, w, h);
  }
  p(x: number, y: number, c: PalKey | string): void { this.r(x, y, 1, 1, c); }
  /** box with top highlight and bottom shadow */
  box(x: number, y: number, w: number, h: number, fill: PalKey, light: PalKey, dark: PalKey): void {
    this.r(x, y, w, h, fill);
    this.r(x, y, w, 1, light);
    this.r(x, y + h - 1, w, 1, dark);
    this.r(x + w - 1, y + 1, 1, h - 2, dark);
  }
  outline(x: number, y: number, w: number, h: number, c: PalKey): void {
    this.r(x, y, w, 1, c); this.r(x, y + h - 1, w, 1, c); this.r(x, y, 1, h, c); this.r(x + w - 1, y, 1, h, c);
  }
}

export type ArtFn = (p: Painter, w: number, h: number, stage: number, frame: number) => void;

function base(p: Painter, w: number, h: number) {
  p.r(0, h - 3, w, 3, 'anth0');
  p.r(1, h - 3, w - 2, 1, 'anth2');
}
function light(p: Painter, x: number, y: number, on: boolean, c: PalKey = 'green2') {
  p.r(x, y, 2, 2, on ? c : 'anth0');
}

export const ART: Record<string, ArtFn> = {
  generator(p, w, h, s, f) {
    base(p, w, h);
    p.box(4, 14, 28, 23, 'anth1', 'anth2', 'anth0');
    for (let i = 0; i < 5; i++) p.r(7 + i * 4, 18, 2, 11, (i + f) % 2 ? 'orange2' : 'orange1');
    p.r(6, 31, 24, 1, 'anth0');
    p.r(24, 6, 4, 8, 'anth2'); p.r(23, 5, 6, 1, 'anth3');
    if (s >= 1) { p.r(6, 32, 24, 3, 'steel1'); p.r(7, 33, 1, 1, 'steel3'); p.r(28, 33, 1, 1, 'steel3'); }
    if (s >= 2) { p.r(4, 11, 28, 3, 'steel2'); p.r(4, 11, 28, 1, 'steel3'); light(p, 7, 7, true); p.r(10, 7, 6, 4, 'anth2'); }
  },
  storage(p, w, h, s) {
    base(p, w, h);
    const top = s >= 1 ? 6 : 14;
    p.r(3, top, 2, 37 - top, 'anth2'); p.r(31, top, 2, 37 - top, 'anth2');
    const shelves = s >= 1 ? [16, 26] : [24];
    shelves.forEach(y => p.r(3, y, 30, 2, 'anth3'));
    p.r(3, top, 30, 2, 'anth3');
    const crates: PalKey[] = ['orange1', 'steel1', 'anth3', 'green1', 'steel2', 'orange2'];
    const rows = s >= 1 ? [9, 19, 29] : [17, 29];
    rows.forEach((y, ri) => {
      for (let i = 0; i < 3; i++) {
        const c = crates[(i + ri * 2) % crates.length];
        p.box(6 + i * 8, y, 7, ri === rows.length - 1 ? 8 : 7, c, 'white', 'anth0');
        p.r(8 + i * 8, y + 2, 3, 1, 'anth0');
      }
    });
    if (s >= 2) { p.r(2, 3, 32, 3, 'steel1'); p.r(2, 3, 32, 1, 'steel3'); }
  },
  power_station(p, w, h, s, f) {
    base(p, w, h);
    p.box(2, 16, 44, 21, 'anth1', 'anth2', 'anth0');
    for (let i = 0; i < 5; i++) p.r(5 + i * 8, 21, 5, 4, (i + f) % 3 === 0 ? 'orange3' : 'orange2');
    p.r(4, 29, 40, 1, 'anth0');
    // cooling tower
    for (let y = 0; y < 31; y++) {
      const inset = Math.round(4 - 4 * Math.sin((y / 30) * Math.PI));
      p.r(50 + inset, 6 + y, 22 - inset * 2, 1, y % 6 === 0 ? 'steel2' : 'steel1');
    }
    p.r(52, 6, 18, 1, 'steel3');
    p.r(36, 4, 6, 12, 'anth2'); p.r(36, 4, 6, 1, f ? 'orange2' : 'orange1');
    if (s >= 1) { p.r(44, 26, 8, 3, 'steel2'); p.r(44, 31, 8, 2, 'steel0'); }
    if (s >= 2) { p.r(26, 7, 5, 9, 'anth2'); p.r(26, 7, 5, 1, 'orange1'); light(p, 6, 32, true); light(p, 10, 32, f === 1); }
  },
  maintenance(p, w, h, s, f) {
    base(p, w, h);
    p.box(3, 12, 30, 25, 'anth1', 'anth2', 'anth0');
    p.r(6, 19, 16, 18, 'anth0');
    for (let y = 20; y < 37; y += 3) p.r(7, y, 14, 1, y % 6 === 2 ? 'orange1' : 'orange0');
    // wrench sign
    p.r(25, 15, 5, 2, 'white'); p.r(26, 17, 2, 4, 'white'); p.r(25, 21, 1, 1, 'white'); p.r(28, 21, 1, 1, 'white');
    p.r(25, 24, 4, 3, f ? 'orange3' : 'orange1');
    if (s >= 1) { p.box(24, 31, 7, 5, 'orange2', 'orange3', 'orange0'); }
    if (s >= 2) { p.r(2, 7, 32, 2, 'steel1'); p.r(16, 9, 1, 6, 'steel3'); p.r(15, 15, 3, 2, 'steel2'); }
  },
  reactor(p, w, h, s, f) {
    base(p, w, h);
    p.r(4, 22, 8, 15, 'anth2'); p.r(64, 22, 8, 15, 'anth2');
    p.r(18, 6, 40, 31, 'steel1'); p.r(16, 8, 44, 27, 'steel1'); p.r(18, 6, 40, 1, 'steel3');
    p.r(28, 12, 20, 19, 'steel0');
    p.r(31, 15, 14, 13, f ? 'orange3' : 'orange2'); p.r(35, 19, 6, 5, f ? 'white' : 'orange3');
    p.outline(28, 12, 20, 19, 'steel2');
    if (s >= 1) { p.r(12, 26, 4, 3, 'steel2'); p.r(60, 26, 4, 3, 'steel2'); }
    if (s >= 2) { for (let i = 0; i < 4; i++) p.r(20 + i * 3, 33, 2, 2, i <= f + 1 ? 'green2' : 'green0'); }
  },
  geothermal(p, w, h, s, f) {
    p.r(0, h - 3, w, 3, f ? 'orange2' : 'orange1');
    p.r(0, h - 3, w, 1, 'orange3');
    p.r(8, 4, 12, 33, 'steel1'); p.r(8, 4, 12, 1, 'steel3');
    for (let y = 8; y < 36; y += 6) p.r(8, y, 12, 1, 'steel0');
    p.box(26, 14, 46, 23, 'anth1', 'anth2', 'anth0');
    p.r(20, 22, 6, 3, 'steel2'); p.r(20, 30, 6, 3, 'steel2');
    for (let i = 0; i < 4; i++) p.r(30 + i * 10, 18, 6, 6, (i + f) % 2 ? 'orange2' : 'orange1');
    if (s >= 1) p.r(30, 28, 38, 2, 'steel2');
    if (s >= 2) { p.r(11, 1, 6, 3, 'anth2'); light(p, 64, 30, true); }
  },
  mine(p, w, h, s, f) {
    base(p, w, h);
    p.r(15, 5, 6, 26, 'anth2');
    for (let y = 8; y < 30; y += 5) p.r(13, y, 10, 1, 'anth3');
    p.r(13, 3, 10, 3, 'steel2'); p.r(16, 2, 4, 1, 'steel3');
    p.r(17, 31, 2, 4 + (f ? 2 : 0), 'steel3');
    p.box(23, 22, 10, 10, 'anth1', 'anth2', 'anth0');
    p.r(26, 25, 3, 2, f ? 'orange3' : 'orange1');
    for (let i = 0; i < 4; i++) p.r(2 + i, 33 - i, 10 - i * 2, 1, i % 2 ? 'grey' : 'anth3');
    if (s >= 1) { p.r(3, 34, 9, 3, 'grey'); p.r(5, 33, 2, 1, 'steel3'); }
    if (s >= 2) { p.r(23, 18, 10, 4, 'steel1'); p.r(23, 18, 10, 1, 'steel3'); light(p, 30, 19, true); }
  },
  ore_processing(p, w, h, s, f) {
    base(p, w, h);
    for (let i = 0; i < 7; i++) p.r(6 + i, 8 + i, 20 - i * 2, 1, i === 0 ? 'anth3' : 'anth2');
    p.r(9, 9, 14, 2, 'grey');
    p.box(6, 15, 24, 22, 'anth1', 'anth2', 'anth0');
    p.r(11, 25, 11, 7, 'rock0');
    p.r(12, 27, 9, 5, f ? 'orange3' : 'orange2');
    p.r(26, 3, 4, 12, 'anth2'); p.r(25, 3, 6, 1, 'anth3');
    if (s >= 1) { p.r(31, 33, 4, 2, 'steel3'); p.r(31, 31, 4, 2, 'steel2'); }
    if (s >= 2) { p.r(6, 15, 24, 3, 'steel1'); p.r(6, 15, 24, 1, 'steel3'); }
  },
  fuel_refinery(p, w, h, s, f) {
    base(p, w, h);
    p.r(3, 14, 12, 23, 'steel1'); p.r(5, 14, 2, 23, 'steel2'); p.r(3, 13, 12, 1, 'steel3');
    p.r(3, 21, 12, 1, 'steel0'); p.r(3, 29, 12, 1, 'steel0');
    p.r(20, 5, 6, 32, 'anth2');
    for (let y = 9; y < 36; y += 7) p.r(19, y, 8, 1, 'anth3');
    p.r(21, 1, 4, 4, f ? 'orange3' : 'orange2'); p.r(22, 0, 2, 1, 'orange3');
    p.r(15, 25, 5, 2, 'anth3');
    if (s >= 1) { p.r(29, 22, 6, 15, 'steel1'); p.r(29, 21, 6, 1, 'steel3'); p.r(26, 28, 3, 2, 'anth3'); }
    if (s >= 2) { light(p, 6, 17, true); p.r(9, 32, 3, 3, 'green1'); }
  },
  deep_drill(p, w, h, s, f) {
    base(p, w, h);
    p.r(10, 2, 3, 35, 'anth2'); p.r(25, 2, 3, 35, 'anth2');
    for (let y = 5; y < 34; y += 5) p.r(10, y, 18, 1, 'anth3');
    p.r(8, 1, 22, 2, 'steel2');
    p.r(18, 4, 2, 32, 'steel3'); p.r(17, 33 + (f ? 1 : 0), 4, 3, 'grey');
    p.box(34, 14, 24, 23, 'anth1', 'anth2', 'anth0');
    p.r(38, 19, 16, 6, 'steel0'); p.r(39, 20, f ? 14 : 8, 4, 'orange2');
    p.r(60, 18, 12, 19, 'steel1'); p.r(60, 17, 12, 1, 'steel3'); p.r(62, 18, 2, 19, 'steel2');
    for (let i = 0; i < 3; i++) p.r(2, 34 - i * 2, 7 - i * 2, 2, 'grey');
    if (s >= 1) { p.r(36, 29, 20, 3, 'anth3'); }
    if (s >= 2) { light(p, 54, 15, true); light(p, 50, 15, f === 1, 'orange2'); p.r(28, 10, 6, 2, 'steel2'); }
  },
  metal_factory(p, w, h, s, f) {
    base(p, w, h);
    p.r(5, 7, 4, 30, 'anth2'); p.r(27, 7, 4, 30, 'anth2'); p.r(5, 7, 26, 4, 'anth2'); p.r(5, 7, 26, 1, 'anth3');
    p.r(17, 11, 2, f ? 3 : 9, 'steel3');
    p.box(12, f ? 14 : 20, 12, 6, 'steel2', 'steel3', 'steel0');
    p.box(10, 29, 16, 5, 'anth3', 'grey', 'anth1');
    p.r(1, 31, 4, 6, 'anth3'); p.r(1, 31, 4, 1, 'grey'); p.r(31, 33, 4, 4, 'anth3');
    if (s >= 1) { p.r(9, 12, 1, 14, 'orange2'); p.r(26, 12, 1, 14, 'orange2'); }
    if (s >= 2) { light(p, 7, 3, true); p.r(10, 3, 16, 3, 'steel1'); }
  },
  electronics_factory(p, w, h, s, f) {
    base(p, w, h);
    p.box(2, 10, 72, 27, 'steel0', 'steel2', 'rock1');
    for (let i = 0; i < 5; i++) {
      const x = 6 + i * 13;
      p.r(x, 15, 9, 9, 'rock1');
      p.r(x + 1, 19, 7, 1, 'green1'); p.r(x + 4, 16, 1, 7, 'green1');
      p.p(x + ((i + f) % 2 ? 2 : 6), 17, 'green3');
    }
    p.r(6, 28, 64, 5, 'anth1');
    for (let i = 0; i < 8; i++) p.r(8 + i * 8, 29, 2, 2, (i + f) % 2 ? 'green2' : 'orange2');
    p.r(10, 6, 12, 4, 'anth2'); p.r(54, 6, 12, 4, 'anth2');
    if (s >= 1) { p.r(36, 2, 1, 8, 'grey'); p.r(35, 1, 3, 1, f ? 'orange2' : 'anth3'); }
    if (s >= 2) { p.r(2, 8, 72, 2, 'steel3'); p.r(26, 5, 20, 3, 'steel1'); }
  },
  assembly_plant(p, w, h, s, f) {
    base(p, w, h);
    p.box(2, 8, 72, 29, 'anth1', 'anth2', 'anth0');
    p.r(4, 31, 68, 3, 'anth3');
    for (let x = 5; x < 72; x += 4) p.p(x, 32, 'anth1');
    const off = f ? 4 : 0;
    for (let i = 0; i < 4; i++) p.box(8 + i * 16 + off, 25, 7, 6, 'steel2', 'steel3', 'steel0');
    const arm = (x: number) => {
      p.r(x, 14, 4, 17, 'orange1'); p.r(x - 1, 12, 6, 3, 'orange2');
      p.r(x + 4, f ? 13 : 16, 8, 3, 'orange2'); p.r(x + 10, f ? 16 : 19, 2, 5, 'grey');
    };
    arm(22);
    if (s >= 1) arm(50);
    if (s >= 2) { p.r(2, 4, 72, 3, 'steel1'); p.r(2, 4, 72, 1, 'steel3'); p.r(30 + off * 3, 7, 6, 3, 'steel2'); }
  },
  advanced_facility(p, w, h, s, f) {
    base(p, w, h);
    p.box(2, 8, 72, 29, 'anth2', 'anth3', 'anth0');
    p.r(6, 13, 64, 12, 'steel3'); p.r(6, 13, 64, 1, 'white');
    for (let i = 0; i < 4; i++) {
      p.r(12 + i * 15, 17, 6, 8, 'steel1');
      p.r(14 + i * 15, (i + f) % 2 ? 15 : 17, 2, 2, 'white');
    }
    p.r(6, 28, 64, 5, 'anth1');
    for (let i = 0; i < 6; i++) p.r(10 + i * 10, 30, 3, 2, (i + f) % 2 ? 'green2' : 'green0');
    if (s >= 1) { p.r(10, 3, 5, 5, 'anth3'); p.r(60, 3, 5, 5, 'anth3'); }
    if (s >= 2) { p.r(28, 2, 20, 6, 'steel2'); p.r(30, 1, 16, 1, 'steel3'); light(p, 37, 4, true); }
  },
  quantum_foundry(p, w, h, s, f) {
    base(p, w, h);
    p.r(4, 30, 68, 7, 'anth1'); p.r(4, 30, 68, 1, 'anth3');
    const cx = 38, cy = 18, R = 14;
    for (let a = 0; a < 64; a++) {
      const t = (a / 64) * Math.PI * 2;
      p.r(Math.round(cx + Math.cos(t) * R) - 1, Math.round(cy + Math.sin(t) * (R - 3)) - 1, 3, 3, 'steel2');
    }
    p.r(cx - 5, cy - 4, 10, 8, f ? 'green3' : 'green2');
    p.r(cx - 2, cy - 2, 4, 4, f ? 'white' : 'green3');
    p.r(10, 10, 4, 20, 'anth2'); p.r(62, 10, 4, 20, 'anth2');
    if (s >= 1) { p.r(14, 18, 8, 2, 'steel3'); p.r(54, 18, 8, 2, 'steel3'); }
    if (s >= 2) { for (let i = 0; i < 6; i++) p.r(14 + i * 9, 33, 4, 2, (i + f) % 2 ? 'green2' : 'steel3'); }
  },
  office(p, w, h, s, f) {
    base(p, w, h);
    p.box(3, 8, 30, 29, 'anth1', 'anth2', 'anth0');
    for (let i = 0; i < 2; i++) for (let j = 0; j < 2; j++) {
      p.r(6 + i * 14, 12 + j * 11, 10, 8, 'steel0');
      p.r(8 + i * 14, 15 + j * 11, 5, 3, (i + j + f) % 2 ? 'green2' : 'green1');
      p.r(7 + i * 14, 19 + j * 11, 8, 1, 'anth3');
    }
    if (s >= 1) { p.r(10, 4, 16, 4, 'steel1'); p.r(12, 5, 12, 1, 'white'); }
    if (s >= 2) { p.r(30, 1, 1, 7, 'grey'); p.r(29, 0, 3, 1, f ? 'orange2' : 'anth3'); }
  },
  quarters(p, w, h, s, f) {
    base(p, w, h);
    const top = s >= 1 ? 4 : 12;
    p.box(3, top, 30, 37 - top, 'anth1', 'anth2', 'anth0');
    p.r(15, 27, 7, 10, 'orange1'); p.r(20, 32, 1, 1, 'orange3');
    const wins = s >= 1 ? [8, 17] : [16];
    wins.forEach((y, j) => { p.r(6, y, 7, 6, (j + f) % 2 ? 'orange3' : 'orange2'); p.r(24, y, 7, 6, (j + f + 1) % 2 ? 'orange3' : 'anth0'); });
    if (s >= 2) { p.r(2, 2, 32, 2, 'steel1'); light(p, 30, 28, true); }
  },
  training(p, w, h, s, f) {
    base(p, w, h);
    p.box(3, 8, 30, 29, 'anth1', 'anth2', 'anth0');
    p.r(6, 12, 20, 12, 'green0'); p.outline(5, 11, 22, 14, 'anth3');
    p.r(8, 15, 10, 1, 'white'); p.r(8, 18, 14, 1, 'white'); p.r(8, 21, f ? 8 : 12, 1, 'white');
    p.r(24, 28, 6, 9, 'anth2'); p.r(23, 27, 8, 2, 'anth3');
    if (s >= 1) { p.r(7, 29, 3, 8, 'steel2'); p.r(12, 29, 3, 8, 'steel2'); p.r(17, 29, 3, 8, 'steel2'); }
    if (s >= 2) { p.r(10, 4, 16, 4, 'steel1'); p.r(17, 5, 2, 2, 'orange2'); }
  },
  research_lab(p, w, h, s, f) {
    base(p, w, h);
    p.box(3, 8, 30, 29, 'anth1', 'anth2', 'anth0');
    p.r(5, 26, 26, 2, 'anth3');
    const flask = (x: number, c: PalKey) => {
      p.r(x + 1, 17, 2, 3, 'grey'); p.r(x, 20, 4, 6, 'grey'); p.r(x + 1, 21, 2, 5, c);
      p.p(x + 1 + ((x + f) % 2), f ? 18 : 16, 'green3');
    };
    flask(7, 'green2'); flask(13, 'steel3');
    if (s >= 1) flask(19, 'orange2');
    p.r(24, 12, 7, 6, 'steel0'); p.r(25, 13, 5, 4, f ? 'green2' : 'green1');
    if (s >= 2) { p.r(6, 30, 24, 5, 'steel1'); light(p, 8, 31, true); light(p, 12, 31, f === 1, 'orange2'); }
  },
  tech_center(p, w, h, s, f) {
    base(p, w, h);
    p.box(2, 6, 72, 31, 'anth1', 'anth2', 'anth0');
    const racks = s >= 1 ? 5 : 4;
    for (let i = 0; i < racks; i++) {
      p.r(5 + i * 9, 10, 7, 25, 'rock1');
      for (let y = 12; y < 33; y += 3) p.r(6 + i * 9, y, 2, 1, (y + i + f) % 4 === 0 ? 'orange2' : 'green2');
    }
    p.box(52, 18, 18, 17, 'steel1', 'steel3', 'steel0');
    p.r(56, 22, 10, 6, f ? 'green3' : 'green2');
    if (s >= 2) { p.r(52, 10, 18, 4, 'steel2'); p.r(60, 6, 2, 4, 'grey'); }
  },
};

export function scaffold(p: Painter, w: number, h: number): void {
  base(p, w, h);
  for (let x = 2; x < w - 1; x += 10) p.r(x, 4, 2, h - 7, 'anth3');
  for (let y = 6; y < h - 3; y += 9) { p.r(1, y, w - 2, 2, 'anth2'); p.r(1, y, w - 2, 1, 'orange1'); }
  for (let i = 0; i < w - 2; i += 4) p.r(1 + i, h - 5, 2, 2, i % 8 ? 'orange2' : 'anth0');
}
