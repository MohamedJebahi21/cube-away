# Exit Vector AI Tool and Architecture Guide

**Last checked against source:** 2026-12-08
**Engine/project:** Godot 4.7.2, GDScript, Mobile renderer, portrait-first 720 × 1280 design viewport with adaptive layout. Product title: Exit Vector; Android application ID: `com.mohamedjebahi.exitvector`.
**Audience:** AI coding tools and human contributors working in this repository.

## Start here

Read the root [AGENTS.md](../AGENTS.md) first. This file explains how the game is divided, where behavior belongs, how to check claims, and which project-specific risks matter. The design and QA documents under `docs/` include dated snapshots; the executable source wins when a snapshot conflicts with current behavior.

The game targets Google Play publication and a broad audience. Do not infer that release readiness, viral market fit, TalkBack behavior, or performance on Android devices has been proven by repository tests or desktop runs.

## Connect the tools to shared project context

| Tool | Project context path | How to use it |
|---|---|---|
| Codex | Root `AGENTS.md` | Codex loads repository instructions from `AGENTS.md`. Begin work with that file and follow its linked architecture guide. |
| Cursor | `.cursor/rules/cube-away.mdc` and root `AGENTS.md` | The committed always-on project rule points back to the canonical `AGENTS.md`; keep game rules in one source. |
| Google Antigravity | Root `AGENTS.md` or `GEMINI.md` | Antigravity supports either workspace file as an always-on rule. `GEMINI.md` is only a short pointer to the canonical instructions. |
| Freebuff / Codebuff-based clients | Root `AGENTS.md` | Supply `AGENTS.md` as project knowledge if the client does not discover it automatically. Some SDKs accept project knowledge files explicitly. Do not load repository `.agents` executable modules unless you have reviewed and trust them. |
| Other coding agents | Root `AGENTS.md`, then this guide | If the tool has project rules, point them to the root guide. If it does not, include both files in the initial project context. |

Tool conventions change. If a tool stops discovering `AGENTS.md`, configure its native project rule to include the root file and keep this guide as the shared architecture reference. Avoid copying gameplay rules into multiple tool-specific files.

## Project shape

```text
project.godot                 Godot settings; launches the in-engine splash, then the home menu; no autoload section
export_presets.cfg            Android debug APK and release AAB presets
scenes/
  home_menu.tscn              Main menu scene
  splash.tscn                 Brief in-engine boot splash
  main.tscn                   Classic campaign and 6-SIDE compatibility scene
  arrow_hunt.tscn             Arrow Hunt campaign and UTC daily scene
  cube.tscn                   Pickable campaign cube scene
  hud.tscn                    Campaign HUD root
scripts/
  core/                       Pure rules, definitions, generators, save and player records
  game/                       Runtime coordinators, board/views, audio and game modes
  input/                      Campaign gesture routing and shared touch metrics
  camera/                     Camera rigs and Arrow Hunt trackball math
  ui/                         Menus, HUDs, semantic UI palette
  visuals/                    Arrow Hunt renderer and generated arrow-path geometry
  release/                    Signing configuration check and staged release exporter
tests/                        Godot rule, integration, input, rendering and profiling scripts
docs/                         Design specs, release docs, audits and implementation status
```

There are no project autoload singletons. `SaveManager`, catalogs and data helpers expose static methods; `GameManager` and `ArrowHuntMode` create per-session child services as needed.

## Runtime entry points and ownership

### Scene routes

`project.godot` starts `scenes/splash.tscn`, which fades to `scenes/home_menu.tscn`. `HomeMenu` presents Arrow Hunt as the primary one-tap PLAY action, with Daily, Level map, Classic, Journal, Skins, and Settings pages. Menu selections hand off one-shot runtime intents to the game coordinators; these intents are not persisted. It launches:

- `scenes/main.tscn` for Classic Blocks and the internal 6-SIDE demonstrations.
- `scenes/arrow_hunt.tscn` for Arrow Hunt campaign levels and the daily puzzle.

### Classic Blocks and internal compatibility path

```text
HomeMenu → Main/GameManager
                  ├── LevelCatalog → LevelDefinition / GridCube
                  ├── Board → PuzzleGrid + CubeView instances
                  ├── OrbitCamera + TapOrbitInput
                  ├── HUD
                  ├── SaveManager / PlayerRecords
                  └── AudioManager
```

- `PuzzleGrid` owns cell occupancy, bounds, first-blocker lookup, and legal removal. It does not depend on scenes, colliders, or camera state.
- `Board` maps cells to cube views and delegates move legality to `PuzzleGrid`. It commits/removes model state before playing view effects.
- `CubeView` owns cube visuals, picking collider, hover, blocked response, and removal animation. It never decides whether a move is legal.
- `TapOrbitInput` distinguishes native touch or mouse tap/drag/pinch and emits screen positions. `GameManager` raycasts the camera into a pickable cube, then passes its logical cell to `Board`.
- 6-SIDE demos reuse the campaign board/rule family with hand-authored demo content and separate completion/tutorial state.
- The former 6-SIDE picker is not exposed in the player HUD. Arrow Hunt presents a first-run tutorial for rotation, free arrows, blockers, and hints.

### Arrow Hunt path

```text
HomeMenu → ArrowHuntMode
              ├── ArrowHuntGenerator → ArrowHuntLevel / ArrowHuntShape
              ├── ArrowHuntGrid → logical free-path checks and removals
              ├── ArrowHuntPicking + ArrowHuntTrackball
              ├── ArrowHuntRenderer → beveled cube and face-aligned line meshes
              ├── ArrowHuntHUD
              └── SaveManager / AudioManager / pooled removal views
```

Arrow Hunt's arrows are not `GridCube`s. Keep its model and solver (`ArrowHuntGrid`, `ArrowHuntSolver`) separate from campaign `PuzzleGrid`; only share neutral utilities such as `TouchMetrics` or persistence APIs. `LineArrow` models a tail-to-head orthogonal path of 2–9 cells on one face grid; `SurfaceArrow` remains for historical callers. The grid indexes every line body cell and checks the head's straight exit ray. The renderer builds from model data and must not become a second rules engine. Each line has one pick area with a box for every body cell. Ray picking walks front-to-back until the visible cube surface, then selects the nearest candidate line; a clear move is selected from `ArrowHuntGrid.free_arrows_sorted()`. Seeded generation weights short/medium/long paths 40/40/20, permits 0–3 turns, rejects tight U-turns and long parallel serpentine runs, and balances each face's exit directions. Challenge shows three mistake stars; each blocked tap removes one, and the third blocked tap ends the run. A completed Challenge level awards the mistake stars left (3/2/1 after 0/1/2 blocked taps); an assisted clear awards 0. Moves used and removed line IDs derive blocked taps, so the save schema stays unchanged. There is no Challenge move budget. Hint creates a temporary gold overlay using the free line's full mesh, pulses it, and removes it; reduced motion shows it without pulsing.

> **Current content (2026-12-17):** The campaign (100 levels) and dailies (366) ship as fixed JSON packs in `data/campaign/` and `data/daily/`, loaded by `ArrowHuntLevelPack`; `ArrowHuntGenerator.build_level()` and `build_daily_level()` read the packs first and only fall back to seeded generation for indexes beyond them (tests and tools). Packs are produced offline by `tools/level_generator/` using the approved model in `docs/LEVEL_DIFFICULTY_MODEL.md`. Board look: camera-relative three-tone faces (`shaders/cube_face_tone.gdshader`), plum `#2B2233` arrow ink, warm backdrop with a soft shadow. The generator notes below describe how candidates are built.

Generated Arrow Hunt layouts use cubes only. Face grids are 4×4 on levels 1–5, 5×5–6×6 on levels 6–15, 6×6–8×8 on levels 16–30, and grow from 8×8 to a 10×10 cap after level 30. Daily and endless call the same seeded generator. The generator grows self-avoiding paths on empty face cells, places each path only with an unobstructed head ray, rejects three consecutive same-way turns and heads that finish inside their earlier-leg bounds, and stores a reverse removal order that `ArrowHuntSolver` verifies. Random growth targets 90% occupancy; a short-line fill pass and deterministic reverse-safe face fallback bring cube faces at level 6 and later to at least 95%. Fallback straights and bent macros obey the same path constraints and dependency ordering as random growth. Smaller tutorial faces can remain sparser. `ArrowHuntGrid` owns body-cell occupancy and head-ray legality; UI and renderer are not rule authorities. Static presentation draws each path as near-black line geometry with 0.30-cell strokes and 0.12-cell turn joins, inset 0.12 cell from every face edge, on an opaque #FFFFFF cube with roughness 0.90 and stable white-top/#E9EDF2-side colors against the pale-blue scene background. The cube has no transparency or ghost-through rendering pass. Transient snake-flight geometry keeps its full exit travel. Clear taps animate the whole line as a snake along its exit ray; blocked taps advance and bounce back in red. Runtime movement, body-wide picking, and hints use `LineArrow`; `SurfaceArrow` remains only as a compatibility view. `ArrowHuntFraming` projects the cube’s eight bounds corners to fit the default/reset camera to 88% of the safe play-area width, centers the projected silhouette vertically between the HUD and bottom actions, and handles `KEEP_WIDTH` for portrait layouts. The capture harness reports silhouette width and center at the reference viewport sizes; keep camera and tile-size logic out of the renderer.

The daily puzzle uses this same Arrow Hunt scene. `PlayerRecords.current_date_key()` reads the UTC system date; `ArrowHuntGenerator.build_daily_level()` picks entry `day_number % 366` from the fixed daily pack, independently of campaign progress (the seeded generator is only a fallback if the pack is missing). Daily completion and the consecutive UTC-day streak are stored locally, and the completion HUD can copy spoiler-free text with the streak.

## State, saves, and external services

- `SaveManager` stores campaign progress, settings, mode unlocks, Arrow Hunt progression, and the active Arrow Hunt run in local `user://progress.cfg`. Active Arrow Hunt snapshots contain run version, level identity, removed arrow IDs, move count, mode, and daily date where applicable. Version 2 discards old single-tile run snapshots while retaining saved stars and unlocked levels; the progress schema remains version 1. Runs save on successful removals and app pause/window close; only same-date daily snapshots resume. The project uses a stable `exit_vector` custom data-directory name and imports a prior default `Cube Away` save when found.
- `PlayerRecords` records UTC daily dates, seed inputs, local clear totals, streaks, and achievements. Data is not synced to an account or server.
- There is no analytics, login, cloud save, ad SDK, or active ad request path in the current source. The old `AdManager` placeholder was removed; adding ads would need a real provider integration.
- The project privacy setting `application/config/privacy_policy_url` is blank. The home-menu policy button is enabled only for an HTTPS URL. The draft policy needs publisher review and publication before a store release.
- Release preset signing fields are intentionally blank. `scripts/release/export_release.py` stages secrets only in a temporary project copy and expects an external keystore and local Godot/Android export setup.

## GDScript and Godot notes

- Existing `class_name` types are used throughout the project; follow nearby code, but do not assume a newly added global class is immediately present in Godot's generated class cache.
- Prefer explicit `const SOME_SCRIPT = preload("res://...")` for new shared utility scripts and use that script resource for static members. `UiPalette` was deliberately changed to no `class_name` and explicit preloads after a fresh Godot launch reported it undeclared. `TouchMetrics` follows the same pattern.
- Use `Vector3i` for grid positions and cardinal direction data. Do not infer puzzle legality from 3D collision contacts.
- Node paths in `@onready` declarations must match the `.tscn` hierarchy. Many HUD controls are created dynamically in GDScript, not serialized in scenes.
- Classic keeps one straight arrow on each cube's configured face, with exit direction read from `GridCube.exit_dir`. Campaign cubes cycle the Soft Toy coral, mint, butter, and sky colors; preserve that direction cue and palette without adding the retired side-axis/fallback prototype. Classic's in-game HUD shares Arrow Hunt's pause/level/moves header, arrow progress strip, and centered Hint/Reset footer; secondary actions live in Pause. The performance monitor exists only in debug builds and starts hidden until its `PERF` toggle is enabled.
- `config/features` includes the `4.5` feature tag so APIs such as accessibility metadata are represented; the checked development/runtime binary is Godot 4.7.2. Check both feature compatibility and installed engine version when changing APIs.
- If a new script file does not appear to resolve by global class name, explicitly preload it or open/reimport the project in Godot to refresh the script class scan. Never “fix” a parse error by removing a real dependency or hiding the parse failure.

## Core invariants

1. Rules live in the mode's logical grid, never in visuals, input code, or HUD buttons.
2. A blocked move leaves model occupancy and progress unchanged.
3. Successful moves update model state before their animation begins.
4. Campaign bounds are fixed for the full puzzle; removed cubes leave empty cells that do not block.
5. Campaign and Arrow Hunt saves remain local and mode-specific; do not merge their level indices.
6. Keep focusable controls, visible focus indicators, accessibility names/descriptions, and alternate actions in step with dynamically created UI.
7. Keep touch thresholds in logical/device-aware units. `TouchMetrics` targets 8 dp and maps to viewport units using DPI and screen/viewport dimensions; device feel still needs physical checks.
8. Responsive HUD changes should fit narrow portrait windows and landscape without shrinking primary actions below usable touch size.
9. Update docs when game behavior or release settings change. Add dates to QA evidence and identify source-only versus runtime/device validation.

## Working and validation workflow

1. Read this guide and the relevant source/spec before proposing edits.
2. Find both definitions and call sites before changing a signal, save key, class, or scene route.
3. Keep patches focused. Preserve the project's GDScript style (tabs, `snake_case` functions/variables, descriptive scene/script names).
4. When asked to verify, run the smallest applicable Godot check, then `tests/run_tests.gd` if the change touches shared rules or progression. Launch a scene for parser/UI changes. Report exact commands and outcomes.
5. For Android behavior, separately export/install/profile on representative physical devices. Desktop rendering and headless tests do not prove mobile performance or touch behavior.
6. Never state a check passed unless it was run on the current source. Test reports dated before the latest edits are historical.

Common commands (from repository root, with Godot 4.7.2 available on `PATH`):

```sh
godot --path .
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/smoke_gameplay.gd
godot --headless --path . --script res://tests/test_gestures.gd
godot --headless --path . --script res://tests/test_arrow_hunt_generation.gd
```

**Latest desktop verification:** On 2026-12-07 with Godot 4.7.2, `tests/run_tests.gd` passed after the line-arrow regression suite was expanded and was rerun after the capture-harness update. It validates and solver-checks 300 seeds in each of four level bands (1,200 generated samples total); tests blocked/free rules, snake length and path order, per-cell picking boxes aligned to the full body, and discarding a version 1 run while preserving stars and unlocks with progress schema 1. It also covers nearest-ray selection, both counter modes and descriptions, and the full-line hint mesh. `tests/test_scene_integrity.gd` passed after the preceding HUD and hint update; tests do not simulate a player tap through live physics picking or the hint pulse. The desktop capture harness was rerun after the line-arrow migration: 39 screen images at 720×1280, 1080×2400, and 1440×3200, plus 720×720 crops for levels 1, 12, 27, and 36. Its projected grid-cell diagnostic measured 97.6/146.4/195.2 px for level 1, 64.0/96.1/128.1 px for level 12, and 47.7/71.5/95.3 px for levels 27 and 36 at those respective widths; these are visual grid-cell measurements, not touch-target measurements. The capture process exited successfully on desktop Vulkan and logged existing SubViewport resize warnings and renderer/text-resource shutdown leak diagnostics. These desktop checks do not replace Android export, physical-device, accessibility, or release verification.

**2026-12-08 framing and capture follow-up:** The full suite passed on Godot 4.7.2 after the spiral rejection, 0.12-cell turn radius, and projected-corner camera fit changes. The capture harness refreshed 39 full-screen images at 720×1280, 1080×2400, and 1440×3200, plus 720×720 board crops for levels 1, 12, 27, and 36. The eight-corner silhouette measured 88.0% of safe play-area width and centered at 0.512 viewport height for every checked level and size. The windowed capture exited with code 0 and logged SubViewport resize and renderer/text-resource shutdown leak diagnostics. The generated reference study was removed; the actual reference image is still pending. These are desktop checks, not Android-device or release evidence.

**Previous runtime check:** On 2026-12-06, `scenes/main.tscn` and `scenes/arrow_hunt.tscn` each launched for 120 frames without script errors. This predates the 2026-12-07 polish pass.

## Read next by task

| Task | Read |
|---|---|
| Campaign rules/content | `docs/PUZZLE_RULES.md`, `docs/game-documentation/GAMEPLAY_MECHANICS.md`, `docs/LEVEL_CATALOG.md` |
| Arrow Hunt rules/design | `docs/ARROW_HUNT_DESIGN.md`, `scripts/core/arrow_hunt_grid.gd`, `scripts/game/arrow_hunt_mode.gd` |
| Save flow | `scripts/core/save_manager.gd`, `scripts/core/player_records.gd`, `docs/game-documentation/GAME_STATE_AND_DATA_FLOW.md` |
| UI/accessibility | `scripts/ui/`, `scripts/input/touch_metrics.gd`, `docs/audits/ANDROID_GAME_AUDIT.md` |
| Soft Toy UI system | `docs/design/soft_toy_ui.md`, `docs/design/screens/README.md`, `ui/theme/`, `scripts/ui/soft_toy_ui.gd` |
| Android release | `docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md`, `docs/RELEASE_SIGNING_GUIDE.md`, `docs/PRIVACY_POLICY_DRAFT.md` |
| Performance | `tests/performance_profile.gd`, `docs/game-documentation/TECHNICAL_AUDIT.md`; physical Android profiling is still required |

## Tool references

These links describe tool-specific instruction discovery and may change; checked 2026-12-03:

- [Codex: AGENTS.md](https://developers.openai.com/codex/guides/agents-md)
- [Google Antigravity: workspace rules](https://antigravity.google/docs/rules/)
- [Cursor: project rules](https://cursor.com/docs/context/rules)
- [Codebuff SDK knowledge files](https://github.com/CodebuffAI/freebuff/blob/main/sdk/README.md)
