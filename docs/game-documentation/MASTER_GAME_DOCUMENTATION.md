# Cube Away — Complete Game Documentation

**Purpose:** Current technical and gameplay brief for maintainers and AI coding assistants. Refreshed 2026-12-03 against source. Recorded tests and device evidence below are historical evidence with their dates; they do not validate untested source edits made after those dates. Start with [AGENTS.md](../../AGENTS.md) and [AI Tool Guide](../AI_TOOL_GUIDE.md) for repository workflow and the architecture map.

## 1. Game concept and objective

Cube Away is a portrait-first 3D directional cube-removal puzzle made with Godot 4.7.2 and GDScript for Android, with an adaptive landscape HUD. It draws on the directional block-removal puzzle format associated with *Cube Away 3D Puzzle*: inspect arrows, select cubes whose straight route to the outer boundary is clear, and remove them to open routes for others. This source contains its own implementation and assets and does not establish affiliation with another publisher.

The player clears every cube from a 3D structure. A cube's top badge points along one of four horizontal world axes: `+X`, `-X`, `+Z`, or `-Z`. If any other occupied cell lies along that ray before it leaves the fixed level bounds, the cube is blocked. A clear cube may leave. There is no timer, lives, score, or failure screen. Since removal only deletes occupancy, legal moves cannot make another cube newly blocked; solvable levels have a monotonic clear path.

The campaign loop is: load the saved current level → inspect/orbit the board → tap a visible cube or use the accessible clear-move action → validate against the occupancy grid → fly it out or show blocked feedback → update HUD/audio/haptics → show completion and unlock the next level when the grid empties. The home screen also launches Daily Puzzle, the three 6-SIDE demonstrations, and a separate 36-level Arrow Hunt mode.

## 2. Exact puzzle model and interaction

### Data and coordinates

`GridCube` (`scripts/core/grid_cube.gd`) stores `id`, integer `cell: Vector3i`, `exit_dir`, and `palette_index`. `LevelDefinition` (`scripts/core/level_definition.gd`) stores inclusive 3D bounds and an array of cubes. Adjacent cells differ by one in one coordinate. `PuzzleGrid` (`scripts/core/puzzle_grid.gd`) maps occupied `Vector3i` cells to `GridCube` objects in `_cells`; empty cells do not block. It keeps the level's original bounds even after cubes leave.

`Directions.Dir` defines all six cardinal vectors, but `LevelDefinition.validate()` rejects `+Y/-Y`, and campaign loading rewrites exits to horizontal X/Z directions. The generic `PuzzleGrid` rule is direction-agnostic and tested in all six axes. Campaign levels use X/Z only, matching the intended right/left/forward/backward controls.

### Rule and blocker resolution

For selected cell `c` with direction vector `d`, `PuzzleGrid.find_blocker(c)` visits `c+d`, `c+2d`, etc. while each probe is inside the fixed inclusive bounds. The first occupied cell is the blocker. If no occupied cell occurs before leaving bounds, `try_remove(c)` returns `OK` and erases that cell. Missing cells return `NO_CUBE`; blocked cells return `BLOCKED` without mutation.

The 3D collider does not decide whether a move is legal. It answers which visible cube was tapped. `PuzzleGrid` is authoritative for move legality.

### Tap/drag/pinch and raycast

`TapOrbitInput` (`scripts/input/tap_orbit_input.gd`) handles native Android touch in `_input()` and mouse events in `_unhandled_input()`. Mouse taps use the configured 8 px movement threshold and 700 ms limit; campaign touch taps use an 8 dp physical target converted into viewport units by `TouchMetrics` (fallback 12 viewport units) and a 1200 ms limit. Selection uses the original press point. A drag rotates the camera and cancels the tap; a second finger cancels a pending tap and enables pinch zoom. Mouse-emulated duplicates are ignored for one second after touch input. Arrow Hunt has its own gesture handler and shared `TouchMetrics` conversion.

`GameManager._cell_at_screen(screen_position)` (`scripts/game/game_manager.gd`) calls `Camera3D.project_ray_origin()`/`project_ray_normal()`, casts 500 units against collision layer 1, resolves the `StaticBody3D` parent to `CubeView`, and returns the cube's cell. It can select exposed cube faces from an underside view; occluded cubes remain occluded/unselectable until exposed.

### Successful and blocked response

`Board.request_remove(cell)` (`scripts/game/board.gd`) calls `PuzzleGrid.try_remove()` first. A successful removal commits in logical state before `CubeView.fly_out()`, emits `cube_removed`, updates the HUD, and can emit `cleared` when remaining count is zero. Fly-out is visual: 0.26 s, three units along the exit vector, with scale-down/rotation and a small visual pop before freeing.

For a blocked move, Board asks the same grid for the first blocker and passes its world position and the cube's exit direction to `CubeView.play_blocked()`. The safe slide distance is `max(0, abs((blocker_position - rest).dot(direction)) - SIZE)` where body size is 0.98. The cube slides toward, but not through, the blocker; then its direction arrow turns red, then it returns to the stored position. Durations are 0.22 s slide (cubic ease-out), 0.22 s red hold, and 0.24 s return (cubic ease-in-out). The red arrow material is temporary; the idle arrow and body/hover state are restored. `_blocked_active` prevents restarting the same cube's animation; there is no global input lock, so a different cube can still be tapped.

The HUD displays an explanatory warning for blocked and missed taps. The blocked message fades after 1.7 s and returns to normal instructions. Hover brightens the body and slightly scales/lifts its `Visual` child.

## 3. Camera and controls

`OrbitCamera` (`scripts/camera/orbit_camera.gd`) is a pivot with its `Camera3D` child at local +Z. Yaw is unbounded for a continuous 360-degree horizontal orbit; pitch is clamped to -82°…-8° for views from near overhead to a shallow side angle. Roll and under-board views are disabled through normal gestures. Drag sensitivity is 0.34 degrees/pixel. Pinch and mouse wheel adjust multiplicative distance between 4.6 and 26.0 units. `_process()` eases yaw/pitch/distance with damping 11.0. `frame_bounds()` fits the whole 3D bounds using the camera FOV and bounds diagonal. Recenter returns to yaw -32°, pitch -46°, and the level's computed frame distance.

## 4. Level catalog, difficulty, unlocks, and saves

`LevelCatalog` (`scripts/core/level_catalog.gd`) has 100 levels in five chapters of 20. Levels 1–5 keep explicit coordinate and exit-direction arrays in `level_01.gd`…`level_05.gd`. Levels 6–100 use deterministic shape and horizontal direction recipes in `scripts/core/campaign_level_builder.gd`.

The recipe builder grows a connected shape using a six-neighbor frontier. A motif score (`_motif_score`) encourages one of five forms—Crossing paths, Rising staircase, Stacked towers, Open bridge, Layered core—and deterministic coordinate tie-breaks remove randomness. Chapter dimensions grow from 4×4×3 to 5×5×5. Cube counts increase by one per level from 10 through 121. Generated exits choose between a signed X direction and a signed Z direction; `_build_exit_directions()` prefers directions with a blocker where available. Directions descend a signed coordinate potential, avoiding dependency cycles. `TestCampaign` checks level validity/uniqueness, increasing counts, initial clear/non-clear mix, and greedy solver completion.

Difficulty labels now come from rule-derived structural metrics: dependency depth, initial-choice scarcity, blocker density, horizontal direction variety, and branching. The model is deterministic and solver-based, but still needs human playtesting to calibrate labels. `docs/LEVEL_CATALOG.md` lists per-level measurements and scores.

`GameManager` stores zero-based `_current_level_index` and `_highest_unlocked`. Completing a level unlocks the next; the player advances explicitly via Next. The level selector disables indices greater than highest unlocked. `SaveManager` (`scripts/core/save_manager.gd`) stores campaign indices, sound/haptics settings, unique campaign clears, lifetime clear/cube totals, and UTC Arrow Hunt daily completion/streak data in `user://progress.cfg`. The daily is generated from the UTC `YYYYMMDD` date and does not select from or advance campaign levels. Values are validated and campaign indices clamped. Reopening campaign rebuilds the selected level from its original cube array; individual removed cubes and camera angle are not saved. Records stay on this device; there is no cloud save.

## 5. 3D presentation and Android renderer

The entry scene is `scenes/main.tscn`, project setting `run/main_scene`, running the Mobile renderer. It contains `WorldEnvironment`, warm shadowed key light, cool shadowless fill light, `Board`, `CameraRig/Camera3D`, `InputController`, and `HUD`. `scenes/cube.tscn` provides a layer-1 `StaticBody3D` with a 0.98-unit box collider; it is for picking rather than physical collision response.

`Board.cell_to_world()` places cube centers on a one-unit grid centered on inclusive level bounds. `CubeMesh.beveled(size, bevel)` builds and caches a flat-shaded watertight chamfered ArrayMesh; current body size is 0.99 and bevel 0.018. `CubeView` creates the body, a light top badge, and dark arrow in code. The default palette has one light body tone; the optional high-contrast palette maps `palette_index` onto a stronger set. Body material is opaque, per-pixel lit, roughness 1, metallic 0, `SPECULAR_SCHLICK_GGX`, and has no idle emission/rim. The badge and arrow are also opaque and non-specular.

No floor mesh exists. `shaders/orbit_sky.gdshader` renders an atmospheric gradient with orbital arcs, a tilted orbital trace, and sparse stable stars. `GameManager._apply_level_background()` sets one fixed cool sky palette for every level. `HUD._build_vignette()` adds a low-cost screen-space edge vignette from `shaders/vignette.gdshader`.

`CubeView._build_exit_badge()` uses `Directions.badge_yaw()` to orient the arrow to the fixed X/Z world exit. Several camera-projection helper functions exist in `Directions`, but the current runtime badge does not call them. The badge is part of the cube and appears to rotate on screen only because the camera rotates.

Cube body and badge meshes are reused, and the badge arrow shaft/head are merged into one mesh surface. `LevelCatalog` caches generated template data but returns independent copies. Level 100 has 363 mesh instances plus 121 picking colliders; see `tests/performance_profile.gd`. Headless runs cannot report Android draw calls or frame time, so device profiling remains open.

## 6. Architecture and ownership

```mermaid
flowchart TD
  Save[SaveManager] --> GM[GameManager]
  Catalog[LevelCatalog] --> GM
  Builder[CampaignLevelBuilder] --> Catalog
  GM --> Board
  Board --> Grid[PuzzleGrid: authoritative occupancy]
  Board --> Views[CubeView nodes]
  Pointer[TapOrbitInput] --> GM
  GM -->|screen raycast| Board
  Board -->|cube_removed / cleared| GM
  GM --> HUD
  GM --> Audio[AudioManager]
  GM --> Sky[WorldEnvironment shader]
```

- `PuzzleGrid`: rules/state only; no scene tree.
- `Board`: owns grid/views, cell/world conversion, removal animations/signals.
- `CubeView`: body, badge, material, hover/intro/blocked/fly-out presentation.
- `GameManager`: wires services and signals, level lifecycle, raycast, HUD, sky, saves.
- `TapOrbitInput` and `OrbitCamera`: gestures/control and camera state.
- `HUD`: dynamically builds status/actions, feedback, completion, chapter selector.
- `AudioManager`: procedural audio and mobile vibration calls.
- `AdManager`: disabled adapter stub, not an active provider.

Important exact APIs and details are in [FUNCTION_REFERENCE.md](FUNCTION_REFERENCE.md). State flow is also described in [GAME_STATE_AND_DATA_FLOW.md](GAME_STATE_AND_DATA_FLOW.md).

## 7. Important function map

| Function | File | Role |
|---|---|---|
| `PuzzleGrid.find_blocker()` / `is_exit_clear()` / `try_remove()` | `scripts/core/puzzle_grid.gd` | Find nearest blocker, check legality, commit removal. |
| `LevelDefinition.validate()` | `scripts/core/level_definition.gd` | Validate inclusive bounds, cells, IDs, and campaign direction constraints. |
| `CampaignLevelBuilder.build()` / `_build_exit_directions()` | `scripts/core/campaign_level_builder.gd` | Build deterministic 6–100 recipes and assign horizontal directions. |
| `LevelCatalog.get_level()` / `get_difficulty_name()` | `scripts/core/level_catalog.gd` | Select authored/generated definition and apply metadata. |
| `PlayerRecords.current_date_key()` / `daily_seed()` / `ArrowHuntGenerator.build_daily_level()` | `scripts/core/player_records.gd`, `scripts/core/arrow_hunt_generator.gd` | UTC date seed, separate medium Arrow Hunt daily template, streak calculation, spoiler-free share text, and local persistence. |
| `SaveManager.load_progress()` / `save_progress()` / `save_setting()` | `scripts/core/save_manager.gd` | Load, validate, clamp, and persist indices/settings. |
| `Board.build()` / `request_remove()` / `cell_to_world()` | `scripts/game/board.gd` | Construct view/grid state, resolve model result to visual response, convert coordinates. |
| `CubeView.play_blocked()` / `fly_out()` / `set_hovered()` | `scripts/game/cube_view.gd` | Invalid move feedback, successful move presentation, hover. |
| `CubeMesh.beveled()` | `scripts/game/cube_mesh.gd` | Cached chamfered mesh generation. |
| `OrbitCamera.orbit_pixels()` / `zoom_by()` / `frame_bounds()` | `scripts/camera/orbit_camera.gd` | Orbit/zoom targets and full-board framing. |
| `TapOrbitInput._input()` / `_unhandled_input()` | `scripts/input/tap_orbit_input.gd` | Native touch/mouse classification and camera gestures. |
| `GameManager._start_level()` / `_cell_at_screen()` / `_on_tap_requested()` / `_on_board_cleared()` | `scripts/game/game_manager.gd` | Level setup, collider ray selection, request dispatch, victory/unlock. |
| `HUD.set_counts()` / `show_blocked_feedback()` / `show_complete()` / `show_level_select()` | `scripts/ui/hud.gd` | HUD progress/warnings/completion/selector. |
| `AudioManager.play_remove()` / `play_blocked()` / `play_complete()` | `scripts/game/audio_manager.gd` | Procedural sound/haptic feedback. |

## 8. Current verification and status

### Verified

- Godot `tests/run_tests.gd`: puzzle and all 100 campaign tests passed.
- `tests/test_gestures.gd`: drag/tap distinction, pinch, jitter, native touch, and camera-above/below checks passed.
- `tests/test_tap_stress.gd`: 300 deterministic input-classifier-to-raycast/board taps passed (142 removals and 14 clears in the latest run). It also verifies underside bottom-row ray-picking and the complete blocked response: reaches safe touching distance, red state, fixed blocker, exact return, animation guard, material restoration.
- Android debug APK exported to `build/cube-away-debug.apk`, installed/launched over ADB on Samsung SM-G991B. Manual blocked selection showed a red cube and HUD warning, kept the count at 35/35, then returned the cube to its original position.
- Screenshots during earlier phone checks showed the camera can look below the board and the cubes render as solid colors.
- The player journal opens from the HUD and shows saved records and milestone states. The previous campaign-backed daily behavior is historical; on 2026-12-06 the home menu daily route moved to the separate UTC-seeded Arrow Hunt scene.
- UTC daily date/seed rules, streak idempotency, spoiler-free result text, and the Arrow Hunt daily scene/HUD route are covered by the 2026-12-06 test run. Earlier daily campaign-return checks describe the retired route.

### Partial, missing, or unverified

- Difficulty labels use a transparent structural score, not player telemetry or playtest-calibrated ratings.
- Audio and haptics are coded but their quality/behavior was not separately recorded or measured on device.
- Maximum-level frame rate, memory, thermal behavior, low-end-device compatibility, audio focus, notch areas, and compact-screen UX are unmeasured.
- Reduced motion is persisted and available in settings; localization, screen-reader support, text scaling, and safe-area behavior still need review.
- Ads are not integrated. `AdManager` remains disabled; rewarded completion is inert until a real provider callback is connected.
- Production release readiness is absent: the release keystore credentials are blank and no signed AAB has been inspected. Android launcher artwork is wired in the export presets. Export previously fell back to build-tools 35.0.1 against target SDK 36.

## 9. Confirmed technical weaknesses and improvement ideas

1. **Release pipeline (P1):** configure a protected release key, production icons, consistent Android SDK/build tools, export and inspect a signed AAB, and test release configuration.
2. **Difficulty and repetition (P2):** generated motifs repeat in five recipe families; continue human playtesting to validate structural difficulty labels and tune recipe variety.
3. **Touch threshold (P2):** 90-pixel/1200-ms native touch tolerance can make short slow drags select cubes; test density-aware thresholds and actual finger drags.
4. **UI adaptation/accessibility (P2):** portrait layout and reduced motion exist; safe-area, screen-reader, localization, and text-scaling support need device/accessibility review.
5. **Ad integration (P2):** keep disabled; integrate a consent-aware provider and verified reward callbacks before any enablement.
6. **Visual shading (P3):** unshaded body fulfills solid color goals but reduces shape shading; experiment with subtle opaque face shading.
7. **Exit travel length (P3):** successful removal always travels three units, so at the largest bounds it may disappear before visually reaching the outer edge; derive travel from level bounds.
8. **Android performance (P3):** headless structure counts and desktop CPU lookups improved; measure frame time, memory, and thermal behavior on actual Android hardware before considering deeper batching.
9. **Save migration (P3):** add a save schema version before changing configuration fields.
10. **Arrow helper clarity (P3):** projection helper functions/comments are not the current badge path; align documentation/tests with actual fixed-world runtime behavior.

More detail and confirmed-vs-hypothesis separation: [TECHNICAL_AUDIT.md](TECHNICAL_AUDIT.md).

## 10. Repository files to inspect first

1. `scripts/core/puzzle_grid.gd` — actual movement rule.
2. `scripts/game/board.gd` — connection from rule results to cube views.
3. `scripts/game/cube_view.gd` — materials and animations.
4. `scripts/game/game_manager.gd` — scene coordination and raycast.
5. `scripts/input/tap_orbit_input.gd` and `scripts/camera/orbit_camera.gd` — device gestures and view controls.
6. `scripts/core/level_catalog.gd`, `campaign_level_builder.gd`, and `save_manager.gd` — content/progression.
7. `scripts/ui/hud.gd` — touch interface and level selector.
8. `tests/run_tests.gd`, `test_gestures.gd`, `test_tap_stress.gd`, and `smoke_gameplay.gd` — verification coverage.

## 11. Companion documents

- [GAME_OVERVIEW.md](GAME_OVERVIEW.md)
- [GAMEPLAY_MECHANICS.md](GAMEPLAY_MECHANICS.md)
- [LEVEL_SYSTEM.md](LEVEL_SYSTEM.md)
- [3D_RENDERING.md](3D_RENDERING.md)
- [CODEBASE_ARCHITECTURE.md](CODEBASE_ARCHITECTURE.md)
- [FUNCTION_REFERENCE.md](FUNCTION_REFERENCE.md)
- [GAME_STATE_AND_DATA_FLOW.md](GAME_STATE_AND_DATA_FLOW.md)
- [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md)
- [TECHNICAL_AUDIT.md](TECHNICAL_AUDIT.md)

## 12. Boundaries and unresolved questions

This is a technical knowledge handoff, not a Play Store readiness certification. Only one Samsung SM-G991B was used for historic manual game interaction. There is no evidence in this repository for cloud saves, account identity, analytics, level telemetry, live ads, localization, or production release signing. The code supports the behavior described above, but frame-rate/performance conclusions need measurements on more Android devices. The tap-threshold documentation was refreshed on 2026-12-03. The current source changes still need a clean Godot parse/run after the recent parser fixes.

## 13. Current source-change verification note (2026-12-03)

Source edits on 2026-12-03 added responsive controls, density-aware touch thresholds, focus navigation, accessible clear-move actions, shared palette tokens, idle-processing changes, and a temporary-project release exporter. Godot 4.7.2 subsequently reported missing global identifiers for newly introduced helpers and an indentation parse error; those code issues were corrected by explicit script preloads and indentation repair. The project has not yet been reopened in Godot after those corrections. Do not describe these changes as runtime-verified until a fresh editor/project launch and relevant test runs succeed.

### Arrow Hunt architecture

Arrow Hunt is a separate game path, not a variant of `PuzzleGrid`. `ArrowHuntMode` obtains deterministic generated content from `ArrowHuntGenerator`, tracks removals in `ArrowHuntGrid`, resolves surface-arrow picking with `ArrowHuntPicking`, and sends packed geometry to `ArrowHuntRenderer`. The mode has an endless deterministic level path, a UTC-seeded medium daily puzzle, standard/wrap/double-ended arrow rules, Zen/challenge state, stars, unlocked cosmetic styles, pooled removal views, and its own HUD. `ArrowHuntGrid` owns clear-path legality and adjacent-face wrap transfers. Its accessible clear-move action chooses a free arrow from the model; UI and renderer are not rule authorities.

The launch scene is `scenes/home_menu.tscn`. It switches into `scenes/main.tscn` for Classic Blocks and internal 6-SIDE demonstrations, and `scenes/arrow_hunt.tscn` for Arrow Hunt campaign and UTC daily play. No project autoloads are declared; shared services are static/ref-counted classes or children created by the active mode. Shared interface colors live in `scripts/ui/ui_palette.gd`; consumers explicitly preload this script as `UI_PALETTE` rather than depending on global class-cache registration.
