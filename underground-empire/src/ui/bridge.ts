import type { Game } from '../game/Game';

export type Hit =
  | { kind: 'building'; uid: number }
  | { kind: 'slot'; floor: number; slot: number }
  | { kind: 'elevator' }
  | { kind: 'rock'; floor: number; x: number; y: number }
  | { kind: 'expand'; floor: number }
  | { kind: 'locked' }
  | { kind: 'none' };

export interface Placement {
  type: string;
  floor?: number;
  slot?: number;
}

/**
 * Shared state between the Phaser world (rendering/input) and the DOM UI.
 * Neither side imports the other directly.
 */
export const bridge = {
  game: null as unknown as Game,
  placement: null as Placement | null,
  selected: null as number | null,
  elevatorSelected: false,
  /** css-pixel areas covered by DOM UI, so the camera can keep content visible */
  insets: { top: 90, bottom: 70, right: 0 },
  onTap: (_h: Hit) => {},
  focusFloor: (_d: number) => {},
  focusBuilding: (_uid: number) => {},
  popText: (_text: string, _x: number, _y: number, _color?: number) => {},
  digFx: (_x: number, _y: number, _amount: number) => {},
  /** world rectangle -> CSS pixel rectangle on screen (null until the scene is ready) */
  worldRectToScreen: (_r: { x: number; y: number; w: number; h: number }): { x: number; y: number; w: number; h: number } | null => null,
};
