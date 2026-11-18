# UNDERGROUND EMPIRE

A minimalist pixel-art, side-view industrial tycoon for mobile and desktop browsers.
Start with a patch of rock and $250, dig ore by hand, and grow a seven-floor automated
industrial complex with production chains, staff, research, events and a prestige system.

Built with **TypeScript, Phaser 3, Vite, HTML5/CSS3 and LocalStorage**.

**Version 2.0:** The whole game is now in German, with a redesigned, cleaner interface and an interactive tutorial:
- **Tutorial:** Rita, the forewoman, guides new players step by step with highlights and a pointing hand, then gives one-time tips when new situations come up.
- **Guide:** an in-game help section (Menü → Anleitung).
- **Simpler controls:** 5 tabs instead of 7, automatic selling from the start, and hiring staff directly from a building.
- **Livelier world:** lamp light, "+" build slots, rising product icons and production progress bars.

## Run locally

```bash
cd underground-empire
npm install
npm run dev          # http://localhost:5173 (also reachable from your phone on the same Wi-Fi)
```

Other scripts:

| Command | What it does |
| --- | --- |
| `npm test` | Unit tests for the simulation, save system and economy pacing (Vitest) |
| `npm run typecheck` | Strict TypeScript check |
| `npm run build` | Production build to `dist/` (static files) |
| `npm run build:single` | Everything in one self-contained `dist-single/index.html` |
| `npm run preview` | Serve the production build locally |
| `node tests/e2e/smoke.mjs http://localhost:4173/?test` | Browser smoke test (Playwright) on iPhone, iPad, landscape phone and desktop viewports. Run `npm run preview` first. |

## Deploy as a public browser game

The game is fully static, so any static host works.

- **GitHub Pages:** `npm run build`, then publish `dist/` (for example with the `actions/deploy-pages` workflow or by pushing `dist/` to a `gh-pages` branch). `base: './'` is already set, so sub-paths work.
- **Netlify / Vercel / Cloudflare Pages:** build command `npm run build`, output directory `dist`, root directory `underground-empire`.
- **itch.io:** run `npm run build`, zip the *contents* of `dist/`, and upload the zip as an HTML game ("This file will be played in the browser").
- **Single file:** `npm run build:single` produces one HTML file you can host anywhere or open directly.

On iPhone/iPad, "Add to Home Screen" gives a full-screen experience (status bar and safe areas are handled).

## How to play

- **Drag** to move, **pinch / mouse wheel** to zoom, **tap** to select.
- Tap the **rock wall** at the end of a floor to dig ore by hand; the orange sign above it expands the floor.
- Tap an **empty slot** (or open **Build**) to construct. Green slots are valid, orange ones are not.
- The **objective bar** at the top always shows the next goal.
- Tap the **elevator shaft** to upgrade logistics, and the **locked floor** below to excavate.

## Game systems

| System | Summary |
| --- | --- |
| World | Side view of stacked floors (-1 to -7) connected by an animated elevator; floors can be expanded sideways. |
| Buildings | 20 buildings in 5 categories, each with 3 visual stages (levels 1/5/10), 2-frame animation, construction scaffolding, upgrade levels, pause, repair and demolish. |
| Production | Recipes with inputs, outputs and cycle times. Chain: Mine → Ore → Ore Processing → Metal → Metal Factory → Components; Metal + Fuel → Electronics; Components + Electronics → Machinery; up to Tech Modules and Quantum Cores. |
| Bottlenecks | Electricity supply vs demand, elevator transport capacity for deeper floors, storage limits, missing inputs, fuel for power stations, unpaid salaries. |
| Economy | 11 resources, market prices with trend and sell pressure, buying of basic materials, building/upgrade costs, upkeep, salaries. All values are in `src/config/`. |
| Employees | 5 jobs (worker, technician, engineer, manager, scientist) with name, salary, productivity, XP, level and workplace; hiring pool, assignment, training, dismissal; visible as walking pixel workers. |
| Research | 30 projects across 7 branches (Energy, Mining, Manufacturing, Automation, Logistics, Management, Advanced). They unlock buildings and floors and change the simulation. |
| Automation | Unstaffed efficiency (35% → 85%), auto-sell with stock limits, faster self-repair, elevator and conveyor upgrades. |
| Events | Power outage, machine malfunction, equipment failure, unexpected delivery, special production orders, resource shortage, production bonus. |
| Missions | 34-step guided main chain plus endless goals, 3 daily missions, 18 permanent achievements (+1% production each). |
| Reconstruction | Prestige once $1M is earned in a run: Blueprints give +3% production each, plus 7 permanent upgrades (including Research Archives, which keeps research). |
| Offline | Timestamp-based simulation in 10 s steps (4 h cap, extendable). It includes consumption, storage limits, breakdowns and auto-sell, and ends with a "Welcome back" report. |
| Saving | Autosave every 15 s and on hide/close; save versioning, checksum, validation/repair, migration, backup slot, export/import codes, reset with confirmation, and a single-tab lock so two tabs can't duplicate earnings. |
| Audio | Original Web Audio synthesis: UI sounds, construction, machine ticks, events and a low industrial ambience (toggles in Settings). |

## Project structure

```
underground-empire/
├─ index.html                 # mobile meta tags, safe areas, font
├─ src/
│  ├─ main.ts                 # boot: load save, offline calc, Phaser, UI, main loop, autosave
│  ├─ styles.css              # industrial pixel UI (bottom sheet on phones, side panel on wide screens)
│  ├─ config/                 # ALL balancing data: balance, buildings, resources, floors,
│  │                          # research, employees, events, missions/achievements, prestige perks
│  ├─ game/                   # types.ts (interfaces), state.ts (new game), Game.ts (fixed-step simulation)
│  ├─ buildings/              # placement validation, construction, upgrades, breakdowns, repair
│  ├─ production/             # electricity, logistics, recipe processing, level scaling
│  ├─ economy/                # modifiers, market, storage caps, costs
│  ├─ employees/              # hiring, assignment, XP, training, salaries
│  ├─ research/               # technology tree logic
│  ├─ automation/             # elevator/conveyor upgrades, auto-sell
│  ├─ progression/            # floor unlock/expansion, Reconstruction (prestige)
│  ├─ events/                 # random events and their resolution
│  ├─ missions/               # main chain, daily missions, achievements
│  ├─ save/                   # persistence, validation, migration, export/import
│  ├─ audio/                  # synthesized sound engine
│  ├─ world/                  # palette, procedural pixel-art sprites, pixel font, layout
│  ├─ scenes/WorldScene.ts    # Phaser rendering, camera (drag/pinch/wheel), tap hit-testing
│  ├─ ui/                     # DOM UI: HUD, dock, panels, tutorial coach (tutorial.ts), guide (help.ts), icons
│  └─ utils/                  # formatting, seeded RNG, event emitter
└─ tests/
   ├─ sim.test.ts             # 21 simulation + save-system tests
   ├─ balance.test.ts         # bot player that plays hours of game time to check pacing
   └─ e2e/smoke.mjs           # Playwright browser smoke test
```

Gameplay logic (`game/`, `production/`, `economy/` …) has no rendering or DOM code and runs in
Node for tests. The Phaser scene and the DOM UI read the state and listen to simulation events
(`game.bus`). They talk to each other only through `ui/bridge.ts`.

## Test results (at time of delivery)

- `npm run typecheck`: no errors (strict mode).
- `npm test`: 23/23 passed (simulation, bottlenecks, staff, research, floors, prestige, market, events, missions, offline, save/backup/migration, pacing).
- Bot-player pacing, measured in game time (v2): floor -2 ≈ 6–7 min, floor -3 ≈ 61 min, floor -4 ≈ 2.6 h, Reconstruction ready ≈ 4 h. The bot plays worse than an engaged human.
- Browser smoke test (Chromium): it plays the **whole interactive tutorial with real taps** on an iPhone 13 (dig, build generator and mine, hire, auto-sell). It then opens every tab and menu page plus the stock popup, saves and reloads, and renders a late-game layout on iPad, desktop and phone (portrait and landscape). No console errors.

## Known limitations

- Tested in Chromium device emulation, not on physical iOS Safari. iOS uses WebKit, so check it on a real device.
- Production uses one shared stock per resource. Item transport is simulated as elevator capacity plus animated crates, not as individual items on belts.
- Balance targets an idle/tycoon pace. Floors -5 to -7 and later Reconstruction runs have been checked by simulation only, not by long human play sessions.
- Saves live in the browser's LocalStorage. Clearing site data deletes them; use **Export** in Settings for backups.
- Music is ambient synthesis only; there is no composed soundtrack.
- The Phaser bundle is about 390 kB gzipped. There is no service worker, so it isn't playable offline as an installed PWA yet.
