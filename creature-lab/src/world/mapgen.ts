import { BALANCE } from '../config/balance';
import { BIOMES, BIOME_ORDER } from '../config/biomes';
import type { BiomeId, Zone } from '../game/types';
import { seeded, type Rng } from '../utils/rng';

/** Tile ids */
export const T = {
  GRASS: 0, GRASS2: 1, TALL: 2, PATH: 3, SHALLOW: 4, DEEP: 5, SAND: 6, CAVE: 7, WALL: 8, FLOWER: 9, BRIDGE: 10, GATE: 11,
} as const;
export const TILE_COUNT = 12;
export const BLOCKING = new Set<number>([T.DEEP, T.WALL]);

export type ObjKind = 'tree' | 'rock' | 'crystal' | 'pillar' | 'bush';
export interface WorldObj { kind: ObjKind; x: number; y: number; v: number } // tile coords
export interface NodeSpot { id: string; x: number; y: number; kind: 'herb' | 'ore' | 'relic' }
export interface NpcSpot { id: string; x: number; y: number; role: 'professor' | 'guide' | 'trainer' | 'trader'; name: string }
export interface GateSpot { id: string; x: number; y: number; to: BiomeId }
export interface HiddenSpot { id: string; x: number; y: number }
export interface Area { id: string; name: string; x0: number; y0: number; x1: number; y1: number }

export interface WorldMap {
  biome: BiomeId;
  w: number;
  h: number;
  tiles: number[][];
  blocked: boolean[][]; // tiles + objects
  objects: WorldObj[];
  nodes: NodeSpot[];
  npcs: NpcSpot[];
  gates: GateSpot[];
  hidden: HiddenSpot[];
  areas: Area[];
  spawn: { x: number; y: number };
}

const AREA_NAMES: Record<BiomeId, string[]> = {
  valley: ['Nordwiese', 'Hügelwald', 'Quellbach', 'Westfeld', 'Talmitte', 'Sonnenlichtung', 'Moorrand', 'Südufer', 'Felsenhöhle'],
  ember: ['Ascheplateau', 'Glutkamm', 'Rauchschlot', 'Schlackenfeld', 'Lavamitte', 'Feuerhang', 'Kraterrand', 'Obsidianweg', 'Glühende Grotte'],
  frost: ['Gipfelblick', 'Tannenhain', 'Eissee', 'Windkante', 'Schneemitte', 'Firnfeld', 'Gletscherzunge', 'Raureifwald', 'Eishöhle'],
  crystal: ['Prismengang', 'Leuchthalle', 'Quarzader', 'Echokammer', 'Kristallmitte', 'Funkenstollen', 'Unterer See', 'Geodengrotte', 'Uralte Kammer'],
  shadow: ['Nebelpfad', 'Wurzelhain', 'Sumpfufer', 'Ruinentor', 'Waldmitte', 'Irrlichtwiese', 'Moderbruch', 'Schattensenke', 'Vergessene Gruft'],
};
const NPCS: Record<BiomeId, [string, string]> = {
  valley: ['Professorin Ivy', 'Ranger Tom'],
  ember: ['Vulkanologin Kaya', 'Feuerforscher Brann'],
  frost: ['Polarforscher Sven', 'Eiskletterin Mila'],
  crystal: ['Geologin Opal', 'Ingenieur Volta'],
  shadow: ['Archivarin Nox', 'Waldläufer Fenn'],
};

// --------------------------------------------------------------- noise
function valueNoise(rng: Rng, w: number, h: number, scale: number): number[][] {
  const gw = Math.ceil(w / scale) + 2, gh = Math.ceil(h / scale) + 2;
  const grid = Array.from({ length: gh }, () => Array.from({ length: gw }, () => rng()));
  const smooth = (t: number) => t * t * (3 - 2 * t);
  return Array.from({ length: h }, (_, y) => Array.from({ length: w }, (_, x) => {
    const gx = x / scale, gy = y / scale;
    const x0 = Math.floor(gx), y0 = Math.floor(gy);
    const tx = smooth(gx - x0), ty = smooth(gy - y0);
    const a = grid[y0][x0], b = grid[y0][x0 + 1], c = grid[y0 + 1][x0], d = grid[y0 + 1][x0 + 1];
    return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty;
  }));
}

export function generateMap(biome: BiomeId): WorldMap {
  const def = BIOMES[biome];
  const rng = seeded(def.seed);
  const W = BALANCE.mapW, H = BALANCE.mapH;
  const tiles: number[][] = Array.from({ length: H }, () => new Array(W).fill(T.GRASS));
  const obj: (WorldObj | null)[][] = Array.from({ length: H }, () => new Array(W).fill(null));
  const elev = valueNoise(rng, W, H, 9);
  const forest = valueNoise(rng, W, H, 7);
  const grass = valueNoise(rng, W, H, 5);
  const isCaveWorld = biome === 'crystal';

  // ground variation + water bodies
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const e = elev[y][x];
    if (e < 0.2) tiles[y][x] = T.DEEP;
    else if (e < 0.27) tiles[y][x] = T.SHALLOW;
    else if (e < 0.3) tiles[y][x] = T.SAND;
    else tiles[y][x] = (x * 7 + y * 13) % 5 === 0 ? T.GRASS2 : T.GRASS;
    if (isCaveWorld) {
      if (e > 0.72) tiles[y][x] = T.WALL;
      else if (tiles[y][x] === T.GRASS || tiles[y][x] === T.GRASS2) tiles[y][x] = T.CAVE;
    }
  }
  // river
  if (biome !== 'crystal') {
    let x = Math.floor(W * (0.35 + rng() * 0.3));
    for (let y = 0; y < H; y++) {
      x += Math.round((rng() - 0.5) * 2.2);
      x = Math.max(8, Math.min(W - 9, x));
      for (let dx = -2; dx <= 2; dx++) tiles[y][x + dx] = Math.abs(dx) <= 1 ? T.DEEP : T.SHALLOW;
    }
  }
  // cave pocket in one corner (the "hidden" dangerous area of each biome)
  const cq = { x: rng() < 0.5 ? 10 : W - 18, y: rng() < 0.5 ? 9 : H - 17 };
  for (let y = cq.y - 7; y <= cq.y + 7; y++) for (let x = cq.x - 8; x <= cq.x + 8; x++) {
    if (y < 1 || x < 1 || y >= H - 1 || x >= W - 1) continue;
    const d = Math.hypot((x - cq.x) / 8, (y - cq.y) / 7);
    if (d < 0.78) tiles[y][x] = T.CAVE;
    else if (d < 1) tiles[y][x] = T.WALL;
  }
  const caveEntrance = { x: cq.x < W / 2 ? cq.x + 8 : cq.x - 8, y: cq.y };
  for (let dx = -1; dx <= 1; dx++) tiles[caveEntrance.y][caveEntrance.x + dx] = T.CAVE;

  // forests and tall grass
  for (let y = 1; y < H - 1; y++) for (let x = 1; x < W - 1; x++) {
    const t = tiles[y][x];
    if (t !== T.GRASS && t !== T.GRASS2 && !(isCaveWorld && t === T.CAVE && elev[y][x] > 0.5)) continue;
    if (forest[y][x] > 0.6 && rng() < 0.75) obj[y][x] = { kind: isCaveWorld ? 'crystal' : biome === 'shadow' && rng() < 0.12 ? 'pillar' : 'tree', x, y, v: Math.floor(rng() * 3) };
    else if (grass[y][x] > 0.56 && !isCaveWorld) tiles[y][x] = T.TALL;
    else if (rng() < 0.012) obj[y][x] = { kind: 'rock', x, y, v: Math.floor(rng() * 2) };
    else if (rng() < 0.02 && !isCaveWorld) tiles[y][x] = T.FLOWER;
  }
  if (isCaveWorld) for (let y = 1; y < H - 1; y++) for (let x = 1; x < W - 1; x++) if (tiles[y][x] === T.CAVE && grass[y][x] > 0.6) tiles[y][x] = T.TALL;

  // border
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    if (x < 2 || y < 2 || x >= W - 2 || y >= H - 2) {
      if (isCaveWorld) tiles[y][x] = T.WALL;
      else { obj[y][x] = { kind: (x + y) % 3 === 0 ? 'rock' : 'tree', x, y, v: (x * y) % 3 }; if (tiles[y][x] === T.DEEP || tiles[y][x] === T.SHALLOW) tiles[y][x] = T.SAND; }
    }
  }

  // ---------- landmarks
  const spawn = { x: 6, y: Math.floor(H / 2) };
  const idx = BIOME_ORDER.indexOf(biome);
  const gates: GateSpot[] = [];
  const prev = BIOME_ORDER[idx - 1];
  if (def.next) gates.push({ id: `gate:${biome}:east`, x: W - 3, y: Math.floor(H / 2), to: def.next });
  if (prev) gates.push({ id: `gate:${biome}:west`, x: 2, y: Math.floor(H / 2) + 4, to: prev });
  const npcs: NpcSpot[] = [
    { id: `npc:${biome}:0`, x: 11, y: Math.floor(H / 2) - 3, role: biome === 'valley' ? 'professor' : 'guide', name: NPCS[biome][0] },
    { id: `npc:${biome}:1`, x: Math.floor(W * 0.55), y: Math.floor(H * 0.3), role: 'trainer', name: NPCS[biome][1] },
  ];

  const clear = (x: number, y: number, t: number = T.PATH) => {
    if (x < 1 || y < 1 || x >= W - 1 || y >= H - 1) return;
    obj[y][x] = null;
    const cur = tiles[y][x];
    if (cur === T.DEEP || cur === T.SHALLOW) tiles[y][x] = T.BRIDGE;
    else if (cur === T.WALL) tiles[y][x] = isCaveWorld ? T.CAVE : T.PATH;
    else if (cur !== T.CAVE && cur !== T.BRIDGE) tiles[y][x] = t;
  };
  const carve = (a: { x: number; y: number }, b: { x: number; y: number }) => {
    let x = a.x, y = a.y;
    let guard = 0;
    while ((x !== b.x || y !== b.y) && guard++ < 500) {
      clear(x, y);
      if (y > 0) clear(x, y + 1);
      if (x !== b.x && (rng() < 0.6 || y === b.y)) x += Math.sign(b.x - x); else y += Math.sign(b.y - y);
    }
    clear(b.x, b.y);
  };
  const center = { x: Math.floor(W / 2), y: Math.floor(H / 2) };
  // a straight road leads from the camp into the map, plus an open camp clearing
  for (let x = spawn.x; x <= center.x; x++) { clear(x, spawn.y); clear(x, spawn.y + 1); }
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 3; dx++) clear(spawn.x + dx, spawn.y + dy, T.GRASS);
  carve(spawn, center);
  for (const gt of gates) carve(center, { x: gt.x === 2 ? 3 : gt.x - 1, y: gt.y });
  for (const n of npcs) carve(center, { x: n.x, y: n.y + 1 });
  carve(center, caveEntrance);
  for (const g of gates) { clear(g.x, g.y); tiles[g.y][g.x] = T.GATE; obj[g.y][g.x] = null; }
  for (const n of npcs) { obj[n.y][n.x] = null; if (tiles[n.y][n.x] === T.DEEP) tiles[n.y][n.x] = T.SAND; }
  for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { obj[spawn.y + dy][spawn.x + dx] = null; if (BLOCKING.has(tiles[spawn.y + dy][spawn.x + dx])) tiles[spawn.y + dy][spawn.x + dx] = T.PATH; }

  // hidden clearings: ring of trees/walls with one narrow gap, chest in the middle
  const hidden: HiddenSpot[] = [];
  const spots = [{ x: Math.floor(W * 0.2), y: Math.floor(H * 0.78) }, { x: Math.floor(W * 0.75), y: Math.floor(H * 0.72) }, { x: Math.floor(W * 0.82), y: Math.floor(H * 0.18) }];
  spots.forEach((p, i) => {
    for (let y = p.y - 3; y <= p.y + 3; y++) for (let x = p.x - 3; x <= p.x + 3; x++) {
      const ring = Math.max(Math.abs(x - p.x), Math.abs(y - p.y));
      if (ring === 3) { obj[y][x] = { kind: isCaveWorld ? 'crystal' : biome === 'shadow' ? 'pillar' : 'tree', x, y, v: (x + y) % 3 }; tiles[y][x] = isCaveWorld ? T.CAVE : T.GRASS; }
      else { obj[y][x] = null; tiles[y][x] = isCaveWorld ? T.CAVE : T.FLOWER; }
    }
    // the gap faces the map centre
    const gx = p.x + (p.x < W / 2 ? 3 : -3);
    obj[p.y][gx] = null;
    tiles[p.y][gx] = isCaveWorld ? T.CAVE : T.GRASS;
    carve(center, { x: gx + (p.x < W / 2 ? 2 : -2), y: p.y });
    obj[p.y][gx + (p.x < W / 2 ? 1 : -1)] = null;
    hidden.push({ id: `hidden:${biome}:${i}`, x: p.x, y: p.y });
  });

  // blocking grid
  const blocked: boolean[][] = Array.from({ length: H }, (_, y) => Array.from({ length: W }, (_, x) => BLOCKING.has(tiles[y][x]) || !!obj[y][x]));

  // connectivity: everything important must be reachable from spawn
  const reach = flood(blocked, spawn.x, spawn.y);
  for (const p of [...gates, ...npcs.map(n => ({ x: n.x, y: n.y + 1 })), ...hidden, caveEntrance]) {
    if (!reach[p.y][p.x]) {
      carve(spawn, p);
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) blocked[y][x] = BLOCKING.has(tiles[y][x]) || !!obj[y][x];
    }
  }
  for (const n of npcs) blocked[n.y][n.x] = true;

  // resource nodes on walkable, reachable tiles
  const reach2 = flood(blocked, spawn.x, spawn.y);
  const nodes: NodeSpot[] = [];
  let tries = 0;
  while (nodes.length < 12 && tries++ < 5000) {
    const x = 3 + Math.floor(rng() * (W - 6)), y = 3 + Math.floor(rng() * (H - 6));
    const t = tiles[y][x];
    if (!reach2[y][x] || t === T.PATH || t === T.GATE || t === T.BRIDGE || nodes.some(n => Math.abs(n.x - x) + Math.abs(n.y - y) < 6)) continue;
    const kind = t === T.CAVE ? 'ore' : t === T.SAND || t === T.SHALLOW ? 'relic' : 'herb';
    nodes.push({ id: `node:${biome}:${nodes.length}`, x, y, kind: rng() < 0.25 ? 'relic' : kind });
  }

  const areas: Area[] = [];
  for (let j = 0; j < 3; j++) for (let i = 0; i < 3; i++) {
    areas.push({ id: `area:${biome}:${j * 3 + i}`, name: AREA_NAMES[biome][j * 3 + i], x0: Math.floor((i * W) / 3), y0: Math.floor((j * H) / 3), x1: Math.floor(((i + 1) * W) / 3), y1: Math.floor(((j + 1) * H) / 3) });
  }
  // the cave pocket gets its own name
  const caveArea = areas.find(a => cq.x >= a.x0 && cq.x < a.x1 && cq.y >= a.y0 && cq.y < a.y1);
  if (caveArea) caveArea.name = AREA_NAMES[biome][8];

  const objects = obj.flat().filter(Boolean) as WorldObj[];
  return { biome, w: W, h: H, tiles, blocked, objects, nodes, npcs, gates, hidden, areas, spawn };
}

export function flood(blocked: boolean[][], sx: number, sy: number): boolean[][] {
  const H = blocked.length, W = blocked[0].length;
  const seen = Array.from({ length: H }, () => new Array(W).fill(false));
  const q: [number, number][] = [[sx, sy]];
  seen[sy][sx] = true;
  while (q.length) {
    const [x, y] = q.pop()!;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= W || ny >= H || seen[ny][nx] || blocked[ny][nx]) continue;
      seen[ny][nx] = true;
      q.push([nx, ny]);
    }
  }
  return seen;
}

export function zoneAt(m: WorldMap, x: number, y: number): Zone | null {
  const t = m.tiles[y]?.[x];
  if (t === T.TALL) return 'grass';
  if (t === T.SHALLOW) return 'water';
  if (t === T.CAVE) return 'cave';
  return null;
}
