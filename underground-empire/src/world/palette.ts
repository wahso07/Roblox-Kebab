/** The single, limited palette every sprite and UI element is built from. */
export const PAL = {
  void: '#0d0e11',
  rock0: '#14161a', rock1: '#1b1e23', rock2: '#23272d', rock3: '#2c3138',
  anth0: '#2a2f37', anth1: '#373e48', anth2: '#48515d', anth3: '#5d6875',
  steel0: '#284660', steel1: '#386283', steel2: '#4f86b1', steel3: '#7db0d8',
  orange0: '#7f4310', orange1: '#c2661b', orange2: '#f28c28', orange3: '#ffbd6b',
  green0: '#245c2f', green1: '#379447', green2: '#5fd068', green3: '#a4f2a9',
  white: '#eef2f5', grey: '#a2acb8',
} as const;

export type PalKey = keyof typeof PAL;

export const hex = (c: string) => parseInt(c.slice(1), 16);

/** Colour used for crates / chips of each resource. */
export const RES_COLOR: Record<string, string> = {
  money: PAL.green2, rp: PAL.green3, ore: PAL.grey, metal: PAL.steel3, fuel: PAL.orange2,
  components: PAL.anth3, electronics: PAL.green2, machinery: PAL.steel2, modules: PAL.white,
  cores: PAL.green3, data: PAL.steel3,
};
