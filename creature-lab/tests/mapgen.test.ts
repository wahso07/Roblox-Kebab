import { describe, expect, it } from 'vitest';
import { generateMap, flood, zoneAt } from '../src/world/mapgen';
import { SPECIES } from '../src/config/species';
import type { BiomeId } from '../src/game/types';

describe('world generation', () => {
  for (const b of ['valley', 'ember', 'frost', 'crystal', 'shadow'] as BiomeId[]) {
    it(`${b}: connected, has landmarks and every habitat`, () => {
      const m = generateMap(b);
      expect(m.blocked[m.spawn.y][m.spawn.x]).toBe(false);
      const r = flood(m.blocked, m.spawn.x, m.spawn.y);
      for (const g of m.gates) expect(r[g.y][g.x]).toBe(true);
      for (const n of m.npcs) expect(r[n.y + 1][n.x]).toBe(true);
      for (const h of m.hidden) expect(r[h.y][h.x]).toBe(true);
      for (const n of m.nodes) expect(r[n.y][n.x]).toBe(true);
      expect(m.nodes.length).toBeGreaterThanOrEqual(8);
      expect(m.areas.length).toBe(9);
      const zones = new Set<string>();
      for (let y = 0; y < m.h; y++) for (let x = 0; x < m.w; x++) { const z = zoneAt(m, x, y); if (z && r[y][x]) zones.add(z); }
      for (const s of SPECIES.filter(s => s.biome === b)) expect(zones.has(s.zone)).toBe(true);
      // deterministic
      expect(generateMap(b).tiles).toEqual(m.tiles);
    });
  }
});
