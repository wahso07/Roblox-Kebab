import Phaser from 'phaser';
import './styles.css';
import { BALANCE } from './config/balance';
import { Game } from './game/Game';
import { createState } from './game/state';
import { browserStorage, claimSession, exportSave, importSave, loadGame, saveGame, sessionOwner, wipeSave } from './save/save';
import { WorldScene } from './scenes/WorldScene';
import { audio } from './audio/audio';
import { bridge } from './ui/bridge';
import { UI } from './ui/ui';
import { PAL } from './world/palette';
import { FLOORS } from './config/floors';

// ---------------------------------------------------------------- simulation + save
const kv = browserStorage();
const loaded = loadGame(kv);
const game = new Game(loaded.state);
bridge.game = game;

const sessionId = Math.random().toString(36).slice(2);
let locked = false;

function save(): boolean {
  if (locked) return false;
  const owner = sessionOwner(kv);
  if (owner && owner.id !== sessionId) {
    lockTab();
    return false;
  }
  claimSession(kv, sessionId);
  return saveGame(kv, game.state);
}

// Offline progression: simulate the time since the last save, then save at once
// so the same period can never be paid out twice.
let offlineReport: ReturnType<Game['simulateOffline']> | null = null;
const awaySeconds = (Date.now() - game.state.lastTick) / 1000;
if (loaded.source !== 'new' && awaySeconds > BALANCE.offline.minSeconds) offlineReport = game.simulateOffline(awaySeconds);
claimSession(kv, sessionId);
save();

const ui = new UI(game, {
  save,
  exportCode: () => exportSave(game.state),
  importCode: code => {
    try {
      const st = importSave(code);
      st.lastTick = Date.now();
      game.load(st);
      save();
      return null;
    } catch (e) {
      return (e as Error).message;
    }
  },
  reset: () => {
    wipeSave(kv);
    game.load(createState(Date.now()));
    save();
  },
});
ui.applySettings();

if (offlineReport && offlineReport.seconds > 0) ui.showOffline(offlineReport);
else if (loaded.source === 'new' && !loaded.error) {
  ui.showModal(`<h2>Underground Empire</h2>
    <p>You own a small plot of rock and $${BALANCE.startMoney}. Turn it into an industrial empire.</p>
    <ul class="small how"><li><b>Drag</b> to move, <b>pinch</b> to zoom.</li><li><b>Tap the rock wall</b> on the right to dig ore by hand.</li>
    <li>Follow the <b>objective bar</b> at the top: it always shows the next step.</li></ul>
    <button class="btn primary wide" data-act="modalclose">Start building</button>`);
}
if (loaded.error) ui.showModal(`<h2>Save notice</h2><p>${loaded.error}</p><button class="btn primary wide" data-act="modalclose">OK</button>`);

function lockTab() {
  locked = true;
  ui.showModal(`<h2>Opened in another tab</h2><p>Underground Empire is running in another tab or window. This tab is paused to protect your save from duplicate progress.</p>
    <button class="btn primary wide" data-act="reload">Continue here</button>`);
}

// ---------------------------------------------------------------- rendering
const dpr = Math.min(3, Math.max(1, Math.round((window.devicePixelRatio || 1) * 2) / 2));
const phaser = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  backgroundColor: PAL.void,
  pixelArt: true,
  banner: false,
  scale: { mode: Phaser.Scale.NONE, width: window.innerWidth * dpr, height: window.innerHeight * dpr, zoom: 1 / dpr },
  input: { activePointers: 3 },
  callbacks: { preBoot: g => g.registry.set('dpr', dpr) },
  scene: [WorldScene],
});
window.addEventListener('resize', () => {
  phaser.scale.resize(window.innerWidth * dpr, window.innerHeight * dpr);
  phaser.scale.setZoom(1 / dpr);
  ui.measure();
});

// ---------------------------------------------------------------- main loop (wall-clock based)
let lastWall = Date.now();
let lastSave = Date.now();
function loop(t: number) {
  const now = Date.now();
  const gap = (now - lastWall) / 1000;
  lastWall = now;
  if (!locked) {
    if (gap > BALANCE.offline.minSeconds) {
      // Tab was suspended (phone locked, app switched): treat as offline time.
      const rep = game.simulateOffline(gap);
      game.state.lastTick = now;
      save();
      if (rep.seconds > 0) ui.showOffline(rep);
    } else if (gap > 0) {
      let left = gap;
      while (left > 0) { const d = Math.min(1, left); game.update(d); left -= d; }
    }
    if (game.state.settings.autosave && now - lastSave > BALANCE.autosaveSeconds * 1000) { save(); lastSave = now; }
  }
  ui.tick(t);
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);

const persist = () => { if (!locked) save(); };
document.addEventListener('visibilitychange', () => { if (document.hidden) persist(); });
window.addEventListener('pagehide', persist);
window.addEventListener('beforeunload', persist);
window.addEventListener('pointerdown', () => audio.unlock(), { passive: true });
window.addEventListener('storage', e => {
  if (e.key === 'underground_empire_session' && !locked) {
    const owner = sessionOwner(kv);
    if (owner && owner.id !== sessionId) lockTab();
  }
});

// Debug / test handles (inspection only; the cheat helper exists only with ?test in the URL)
const w = window as unknown as Record<string, unknown>;
w.__ue = { game, ui, bridge, save };
w.__phaser = phaser;
if (location.search.includes('test')) {
  w.__ueTest = {
    unlockAll() {
      const s = game.state;
      while (s.floors.length < FLOORS.length) s.floors.push({ slots: FLOORS[s.floors.length].slots });
      const layout: [string, number, number][] = [
        ['generator', 1, 0], ['generator', 1, 1], ['mine', 1, 2], ['mine', 1, 3], ['ore_processing', 1, 4], ['storage', 1, 5],
        ['fuel_refinery', 2, 0], ['metal_factory', 2, 1], ['power_station', 2, 2], ['maintenance', 2, 4], ['deep_drill', 2, 5],
        ['electronics_factory', 3, 0], ['assembly_plant', 3, 2], ['generator', 3, 4], ['storage', 3, 5],
        ['office', 4, 0], ['quarters', 4, 1], ['training', 4, 2], ['research_lab', 4, 3], ['storage', 4, 4],
        ['advanced_facility', 5, 0], ['tech_center', 5, 2], ['reactor', 5, 4],
        ['geothermal', 6, 0], ['quantum_foundry', 7, 0],
      ];
      for (const [t, f, sl] of layout) {
        s.buildings.push({ uid: s.nextUid++, type: t, floor: f, slot: sl, level: 1 + ((sl * 3 + f) % 11), progress: 0, buildLeft: 0, buildTotal: 1,
          broken: false, repairLeft: 0, paused: false, status: 'ok', efficiency: 1, produced: 0, cycles: 0 });
      }
      s.buildings[3].broken = true;
      s.resources.fuel = 500; s.resources.data = 500;
      game.bus.emit('loaded');
    },
  };
}
