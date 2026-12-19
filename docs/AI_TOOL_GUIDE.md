# Exit Vector architecture and AI tool guide

**Checked against source:** 2026-12-17 (`main`)
**Engine:** Godot 4.7.2, GDScript, Mobile renderer, portrait-first 720 × 1280 design viewport with adaptive layout.
**App:** Exit Vector, Android ID `com.mohamedjebahi.exitvector`, version 0.3.0 (code 3).

Read the root [AGENTS.md](../AGENTS.md) first. This guide maps the game, says where behaviour belongs and lists the checks. When a document and the source disagree, the source wins; fix the document.

## Tool setup

| Tool | Where it reads project rules |
| --- | --- |
| Codex | Root `AGENTS.md` |
| Cursor | `.cursor/rules/cube-away.mdc`, which points to `AGENTS.md` |
| Google Antigravity / Gemini | `GEMINI.md`, a short pointer to `AGENTS.md` |
| Other agents | Give them `AGENTS.md` and this guide |

Keep game rules in `AGENTS.md` and this guide only. `.agents/skills/` holds optional agent skills and `addons/godot_mcp/` the Godot MCP bridge; setup notes are in [ai-game-development/](ai-game-development/).

## Project shape

```text
project.godot          Settings; boots scenes/splash.tscn; no autoloads; quit_on_go_back=false
export_presets.cfg     Android APK (Debug, arm64+x86_64) and Android AAB (Release, arm64)
scenes/
  splash.tscn          Short in-engine splash, then the home menu
  home_menu.tscn       Home, Daily, Level map, Classic, Journal, Skins, Settings, Playtest (debug)
  arrow_hunt.tscn      Arrow Hunt campaign, daily and playtest runs
  main.tscn            Classic Blocks
  cube.tscn, hud.tscn  Classic components
scripts/
  core/                Models, solvers, level packs, saves, player records
  game/                ArrowHuntMode, GameManager, Board, audio, effects
  input/               Classic gestures, touch thresholds
  camera/              Orbit camera, Arrow Hunt framing and trackball
  ui/                  Home menu, both HUDs, Soft Toy widgets
  visuals/             Arrow Hunt renderer and arrow meshes
  release/             Preflight, signing check, release exporter
ui/theme/palette.gd    Soft Toy colour, type and size tokens (no class_name; preload it)
shaders/               cube_face_tone (three-tone faces), orbit_sky (Classic background)
data/                  campaign (100), daily (366) and playtest (10) level packs
tools/                 Offline level generator, store-art builder
tests/                 Headless tests, smoke tests, capture harness
```

There are no autoload singletons. `SaveManager`, catalogs and packs expose static methods; `ArrowHuntMode` and `GameManager` create their own child services.

## Scene routes

`splash.tscn` fades to `home_menu.tscn`. `HomeMenu` makes Arrow Hunt the one-tap **Play** action and opens the other pages. It hands the chosen mode to the game scene through `SaveManager.pending_launch_mode` (a runtime value, never saved):

- `arrow_hunt.tscn` for campaign levels, the daily puzzle (`daily_arrow_hunt`) and Playtest (`playtest`).
- `main.tscn` for Classic Blocks.

## Arrow Hunt

```text
HomeMenu → ArrowHuntMode
             ├── ArrowHuntGenerator.build_level / build_daily_level
             │     └── ArrowHuntLevelPack → data/*/…json → ArrowHuntLevel (LineArrow list)
             ├── ArrowHuntGrid        body-cell occupancy and head-ray legality
             ├── ArrowHuntPicking     ray → nearest line under the finger
             ├── ArrowHuntTrackball + ArrowHuntFraming
             ├── ArrowHuntRenderer    cube, line meshes, snake exits, hint overlay
             ├── ArrowHuntHUD         stars, hints, pause, completion, out of stars
             └── SaveManager / PlayerRecords / AudioManager
```

**Levels.** `ArrowHuntGenerator.build_level(i)` returns pack entry `i` from `data/campaign/campaign_levels.json`; `build_daily_level(date)` returns entry `day_number % 366` from `data/daily/daily_levels.json`. Seeded generation remains only as a fallback for indexes outside the packs (tests and tools). A pack entry stores each arrow as `[face_id, [[x, y], …]]`, tail first; reverse ID order is a valid solution. Campaign worlds: 1 = 4–6 cells per face edge, 21–63 arrows; 2 = 5–8, 36–105; 3 = 7–8, 54–113; 4 = 8–9, 84–119; 5 = 8–10, 101–120. Packs are made offline (see [Making levels](#making-levels)).

**Rules.** A `LineArrow` is an orthogonal path of 2–9 cells on one face. It leaves along its head's direction when every cell on that straight ray to the face edge is empty. Tapping anywhere on its body selects it. A blocked tap bounces the line back in red and costs one of three mistake stars; the third blocked tap opens *Out of stars* (Retry or Home). A clear earns the stars left (3/2/1). An Assist removal (Settings, session only) makes that clear worth 0. Three hints per level show a pulsing gold copy of a free line; Restart refills them. `ArrowHuntScoring` holds these numbers. Blocked taps are derived from move count minus removed IDs, so the save format stays the same.

**Look.** Opaque cube with camera-relative three-tone faces (`shaders/cube_face_tone.gdshader`: white top, `#E9EDF2` and `#C9CEDD` sides), plum `#2B2233` arrow ink with 0.30-cell strokes, 0.90-cell heads and 0.12-cell turn joins, inset 0.12 cell from face edges, a soft floor shadow and a warm background. `ArrowHuntFraming` fits the projected cube corners to 88% of the safe play width, centred between the HUD and the bottom actions. Skins recolour the ink: Classic, Mint, Coral and Gold, unlocked at 0, 5, 20 and 45 total stars.

**Runs.** A tap marks the run dirty; `ArrowHuntMode` writes it at most once per short delay and flushes at once on pause, backgrounding, leaving, failure and Settings. Snapshot fields: run version (now 5), level, removed IDs, move count, hints used, daily flag and date. A snapshot with an older version is discarded once; stars and unlocks are kept. Daily snapshots resume only on the same UTC date.

**Playtest.** `data/playtest/playtest_levels.json` holds 10 calibration levels. The page shows only when `OS.is_debug_build()` and `application/config/playtest_enabled` are true and the pack exists. Results go to a separate save section and never touch campaign progress. See [PLAYTEST.md](PLAYTEST.md).

## Classic Blocks

```text
HomeMenu → main.tscn / GameManager
             ├── LevelCatalog → LevelDefinition / GridCube   (levels 1–5 hand-made, 6–100 built by CampaignLevelBuilder)
             ├── Board → PuzzleGrid + CubeView
             ├── OrbitCamera + TapOrbitInput
             └── HUD (hud_style → hud_level_select → hud)
```

`PuzzleGrid` owns occupancy, bounds, first-blocker lookup and removal. `Board` maps cells to views and asks `PuzzleGrid` before anything moves. `CubeView` draws and animates; it never decides legality. `TapOrbitInput` separates tap, drag and pinch; `GameManager` raycasts the tap to a cube cell. Exits are horizontal only (`±X`, `±Z`). The HUD matches Arrow Hunt's header and footer, with secondary actions in Pause. `LevelDefinition` still supports a `MULTI_FACE` rule mode for tests; no shipped level uses it. See [PUZZLE_RULES.md](PUZZLE_RULES.md) and [LEVEL_CATALOG.md](LEVEL_CATALOG.md).

## Saves and services

- `SaveManager` writes `user://progress.cfg` in the fixed user-data folder `exit_vector`, through a temporary file and a rotated backup, and recovers from the backup if the main file is missing or unreadable. The progress schema is version 1. On first launch after the rename it imports a save from the old default folder.
- Sections: `game` (Classic progress), `settings`, `records`, `arrow_hunt` (unlocks, stars, skin), `arrow_hunt_run`, `playtest`.
- `PlayerRecords` handles UTC dates, daily streaks, clear totals and achievements, all local.
- No network code: no analytics, accounts, cloud save or ads.
- The privacy policy link (`application/config/privacy_policy_url`) opens https://exit-vector-privacy-guide.lovable.app; the Home link is enabled only for an HTTPS URL.
- Android Back: `quit_on_go_back=false`. `HomeMenu`, `ArrowHuntMode` and `GameManager` close the top page or open Pause; Home and Arrow Hunt ignore a second Back within 250 ms.

## Making levels

`tools/level_generator/` runs offline:

1. `bake_levels.gd -- --generator partition` builds about 1,000 candidates with the partition generator (`scripts/core/arrow_hunt_partition.gd`) and measures them (`difficulty_metrics.gd`). Raw output goes to the ignored `tools/level_generator/out/`.
2. `analyze_candidates.py` and `curate_campaign.py` score them with the [difficulty model](LEVEL_DIFFICULTY_MODEL.md), drop look-alikes (including rotated or mirrored faces) and assign worlds; the record is in `tools/level_generator/analysis/`.
3. `export_pack.gd` rebuilds the chosen candidates, checks them with the solver and writes pack chunks; `finalize_packs.py` merges, re-scores and orders them into `data/campaign/` and `data/daily/`.

`tests/test_campaign_packs.gd`, `test_level_pack.gd` and `test_face_variety.gd` check the packs: counts, solvability, world order and no repeated face patterns.

## GDScript notes

- Prefer `const X = preload("res://…")` for shared helpers. If a new `class_name` does not resolve, run one editor import (`--editor --quit-after 200`); never hide a parse error by deleting a real dependency.
- Use `Vector3i` / `Vector2i` for grid cells. Never infer legality from physics contacts.
- Many HUD controls are built in code, not in `.tscn` files; `@onready` paths must still match the scenes.
- `config/features` carries the `4.5` tag; the engine used is 4.7.2.

## Invariants

1. Rules live in the mode's grid, never in visuals, input or HUD code.
2. A blocked move changes no model state or progress.
3. A successful move updates the model before its animation starts.
4. Arrow Hunt and Classic saves stay separate; do not merge their level indices.
5. The phone never generates shipped levels.
6. Dynamic UI keeps focus, visible focus styles, accessibility names and alternate actions.
7. Touch thresholds use device-aware units (`TouchMetrics`, 8 dp).
8. Layout changes must fit narrow portrait and landscape without shrinking main buttons below touch size.

## Checks

```sh
godot --headless --path . --editor --quit-after 200                   # import / class cache
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/smoke_gameplay.gd
godot --headless --path . --script res://tests/test_gestures.gd
godot --headless --path . --script res://tests/test_tap_stress.gd
godot --headless --path . --script res://tests/test_scene_integrity.gd
python3 scripts/release/preflight.py
python3 scripts/ci/check_markdown_links.py   # Markdown links, anchors, referenced paths
```

CI (`.github/workflows/godot-tests.yml`) runs the Godot checks and preflight on every push; `.github/workflows/docs-links.yml` runs the Markdown check on every pull request. Extra tools: `tests/capture_layouts.gd` (screenshots of every screen at three sizes), `tests/benchmark_arrow_hunt.gd` and `tests/performance_profile.gd` (timings), `tests/run_focused.gd` (one test file), `tests/test_indicator_prototype.gd` and `tests/test_blocked_drift.gd` (standalone Classic checks).

**Last verified:** 2026-12-17, Godot 4.7.2 on Linux desktop: every CI check and the preflight passed. Desktop runs do not prove phone performance, touch feel or TalkBack; use the [phone checklist](PHONE_TEST_CHECKLIST.md).

## Read next

| Task | Read |
| --- | --- |
| Arrow Hunt rules and look | [ARROW_HUNT_DESIGN.md](ARROW_HUNT_DESIGN.md), `scripts/core/arrow_hunt_grid.gd`, `scripts/game/arrow_hunt_mode.gd` |
| Levels and difficulty | [LEVEL_DIFFICULTY_MODEL.md](LEVEL_DIFFICULTY_MODEL.md), `tools/level_generator/` |
| Classic Blocks | [PUZZLE_RULES.md](PUZZLE_RULES.md), [LEVEL_CATALOG.md](LEVEL_CATALOG.md) |
| Saves | `scripts/core/save_manager.gd`, `scripts/core/player_records.gd` |
| UI | [design/soft_toy_ui.md](design/soft_toy_ui.md), `ui/theme/palette.gd`, `scripts/ui/soft_toy_ui.gd` |
| Text and languages | [LOCALIZATION.md](LOCALIZATION.md) |
| Release | [GOOGLE_PLAY_RELEASE_CHECKLIST.md](GOOGLE_PLAY_RELEASE_CHECKLIST.md), [RELEASE_SIGNING_GUIDE.md](RELEASE_SIGNING_GUIDE.md), [STORE_LISTING.md](STORE_LISTING.md) |
