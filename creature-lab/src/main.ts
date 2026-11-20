import Phaser from 'phaser';
import './styles.css';
import { BALANCE } from './config/balance';
import { Game } from './game/Game';
import { createState } from './game/state';
import { maxHp } from './creatures/creatures';
import { hatchReady } from './breeding/breeding';
import { browserStorage, claimSession, exportSave, importSave, loadGame, saveGame, sessionOwner, wipeSave } from './save/save';
import { WorldScene } from './scenes/WorldScene';
import { audio } from './audio/audio';
import { bridge } from './ui/bridge';
import { UI } from './ui/ui';
import { fmtTime } from './utils/format';

const kv = browserStorage();
const loaded = loadGame(kv);
const game = new Game(loaded.state);
bridge.game = game;
const sessionId = Math.random().toString(36).slice(2);
let locked = false;

function save(): boolean {
  if (locked || !game.state.started) return false;
  const owner = sessionOwner(kv);
  if (owner && owner.id !== sessionId) { lockTab(); return false; }
  claimSession(kv, sessionId);
  return saveGame(kv, game.state);
}

/** Time away: creatures recover, eggs keep incubating, the day goes on. */
function applyAway(seconds: number): string | null {
  if (seconds < 60 || !game.state.started) return null;
  const s = game.state;
  for (const c of s.creatures) c.hp = Math.min(maxHp(c), c.hp + maxHp(c) * BALANCE.regenPerSec * seconds);
  s.clock = (s.clock + (Math.min(seconds, 86400) * 1440) / BALANCE.dayLength) % 1440;
  const hatched = hatchReady(game);
  return `Du warst ${fmtTime(seconds)} weg. Dein Team hat sich erholt${hatched.length ? ` und ${hatched.length} Ei${hatched.length > 1 ? 'er sind' : ' ist'} geschlüpft` : ''}.`;
}

const away = (Date.now() - game.state.lastTick) / 1000;
const awayMsg = loaded.source !== 'new' ? applyAway(away) : null;
claimSession(kv, sessionId);

const ui = new UI(game, {
  save,
  hasSave: () => game.state.started,
  exportCode: () => exportSave(game.state),
  importCode: code => {
    try { const st = importSave(code); st.lastTick = Date.now(); game.load(st); save(); return null; }
    catch (e) { return (e as Error).message; }
  },
  reset: () => { wipeSave(kv); game.load(createState(Date.now())); },
  startWorld: () => { bridge.rebuild(); bridge.paused = false; ui.applySettings(); },
});
ui.applySettings();
ui.showTitle();
if (loaded.error) ui.toast(loaded.error, 'warn');
if (awayMsg) setTimeout(() => ui.toast(awayMsg, 'info'), 1200);

function lockTab() {
  locked = true;
  ui.showModal(`<h2>In einem anderen Tab geöffnet</h2><p>Creature Lab läuft bereits in einem anderen Tab. Dieser Tab ist pausiert, damit dein Spielstand sicher bleibt.</p><button class="btn primary wide" data-act="reload">Hier weiterspielen</button>`);
}

// ---------------------------------------------------------------- rendering
const dpr = Math.min(2, Math.max(1, Math.round((window.devicePixelRatio || 1) * 2) / 2));
const phaser = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  backgroundColor: '#101218',
  pixelArt: true,
  banner: false,
  scale: { mode: Phaser.Scale.NONE, width: window.innerWidth * dpr, height: window.innerHeight * dpr, zoom: 1 / dpr },
  input: { activePointers: 3 },
  callbacks: { preBoot: g => g.registry.set('dpr', dpr) },
  scene: [WorldScene],
});
bridge.paused = true;
window.addEventListener('resize', () => { phaser.scale.resize(window.innerWidth * dpr, window.innerHeight * dpr); phaser.scale.setZoom(1 / dpr); });

let lastWall = Date.now();
let lastSave = Date.now();
function loop(t: number) {
  const now = Date.now();
  const gap = (now - lastWall) / 1000;
  lastWall = now;
  if (!locked && game.state.started) {
    if (gap > 60) { const m = applyAway(gap); if (m) ui.toast(m, 'info'); save(); }
    else game.tick(Math.min(gap, 1));
    if (game.state.settings.autosave && now - lastSave > 15000) { save(); lastSave = now; }
  }
  ui.tick(t);
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);

const persist = () => { if (!locked) save(); };
document.addEventListener('visibilitychange', () => { if (document.hidden) persist(); });
window.addEventListener('pagehide', persist);
window.addEventListener('pointerdown', () => audio.unlock(), { passive: true });
window.addEventListener('storage', e => { if (e.key === 'creature_lab_session' && !locked) { const o = sessionOwner(kv); if (o && o.id !== sessionId) lockTab(); } });

const w = window as unknown as Record<string, unknown>;
w.__cl = { game, ui, bridge, save, phaser };
