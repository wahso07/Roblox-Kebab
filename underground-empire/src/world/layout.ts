/** World-space layout (in texels). All rendering and hit-testing derive from these. */
export const L = {
  SLOT_W: 40,
  FLOOR_H: 56,
  SLAB_H: 7,
  SHAFT_X: 2,
  SHAFT_W: 26,
  X0: 36, // first slot x
  SURFACE_H: 60, // sky/surface area above floor -1 (negative y)
  ROCKFACE_W: 14,
  BUILD_H: 40,
  WORLD_W: 36 + 15 * 40 + 70,
} as const;

export const floorTop = (depth: number) => (depth - 1) * L.FLOOR_H;
export const floorBottom = (depth: number) => floorTop(depth) + L.FLOOR_H - L.SLAB_H; // where buildings stand
export const slotX = (slot: number) => L.X0 + slot * L.SLOT_W;
export const rockX = (slots: number) => L.X0 + slots * L.SLOT_W;
