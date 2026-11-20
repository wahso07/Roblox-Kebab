import type { Game } from '../game/Game';
import type { BiomeId, Creature } from '../game/types';
import type { NpcSpot } from '../world/mapgen';

export interface Interactable {
  kind: 'creature' | 'npc' | 'node' | 'gate' | 'chest';
  id: string;
  label: string;
  locked?: boolean;
}

/** Shared channel between the Phaser world and the DOM UI. */
export const bridge = {
  game: null as unknown as Game,
  /** joystick vector (-1..1) */
  move: { x: 0, y: 0 },
  /** nearest thing the player can interact with */
  context: null as Interactable | null,
  /** true while a full-screen overlay (encounter, dialog) is open */
  paused: false,
  areaName: '',
  // set by the scene
  interact: () => {},
  endEncounter: (_id: string, _result: 'caught' | 'won' | 'fled' | 'lost') => {},
  travel: (_b: BiomeId) => {},
  worldRectToScreen: (_r: { x: number; y: number; w: number; h: number }): { x: number; y: number; w: number; h: number } | null => null,
  nearestCreatureRect: (): { x: number; y: number; w: number; h: number } | null => null,
  rebuild: () => {},
  // set by the UI
  onEncounter: (_wild: Creature, _id: string) => {},
  onNpc: (_npc: NpcSpot) => {},
  toast: (_text: string, _kind?: 'good' | 'warn' | 'info') => {},
};
