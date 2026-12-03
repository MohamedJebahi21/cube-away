# Function Reference

This is a reference to the important runtime and algorithm functions verified in the current source. Paths are repository-relative.

## Puzzle rules and data

| Function | File | Purpose, inputs, outputs, dependencies, limits |
|---|---|---|
| `Directions.vector(dir)` | `scripts/core/directions.gd` | Maps enum direction to `Vector3i`; used by ray traversal, arrow setup, and fly-out. The enum includes six axes even though campaign validation permits only horizontal X/Z exits. |
| `Directions.is_valid(dir)` / `is_vertical(dir)` / `name_of(dir)` | same | Validate and describe directions; `LevelDefinition.validate()` uses validity and vertical checks. |
| `Directions.badge_yaw(dir)` | same | Maps each horizontal exit to a fixed cube-local top badge yaw. Current `CubeView` uses this runtime path. |
| `Directions.badge_yaw_for_camera()`, `badge_yaw_from_projected_vectors()`, `badge_yaw_at_camera_point()` | same | Projection math helpers for arrow yaw. They exist and have tests, but current `CubeView._build_exit_badge()` does not call the camera-point helper. |
| `GridCube._init(id, cell, exit_dir, palette_index=0)` | `scripts/core/grid_cube.gd` | Initializes one data record. `exit_vector()` returns `Directions.vector(exit_dir)`. No scene or state mutation. |
| `LevelDefinition.is_in_bounds(cell)` | `scripts/core/level_definition.gd` | Inclusive bounds check on all three coordinates. |
| `LevelDefinition.validate()` | same | Returns human-readable issues: invalid bounds/empty level/null/out-of-bounds cube/invalid or vertical direction/duplicate ID or cell. Does not repair the level. |
| `PuzzleGrid._init(level)` | `scripts/core/puzzle_grid.gd` | Copies level cubes into `_cells`, keyed by `Vector3i`; requires a non-null definition. |
| `PuzzleGrid.find_blocker(cell)` | same | Walks the selected cube's direction ray inside fixed bounds and returns the first occupied cell, or `NO_BLOCKER`. |
| `PuzzleGrid.is_exit_clear(cell)` | same | True only if a cube exists at the cell and `find_blocker()` finds none. |
| `PuzzleGrid.try_remove(cell)` | same | Returns `NO_CUBE`, `BLOCKED`, or `OK`; only `OK` erases occupancy. This is the authoritative move decision. |
| `PuzzleGrid.cubes_in_play()` / `remaining_cells_sorted()` | same | Stable live-cube list, sorted by z, then y, then x. |

## Levels and saves

| Function | File | Purpose, inputs, outputs, dependencies, limits |
|---|---|---|
| `CampaignLevelBuilder.build(level_index)` | `scripts/core/campaign_level_builder.gd` | Returns a deterministic generated `LevelDefinition` for zero-based indices 5–99; null outside range. Builds shape, layer-specific horizontal directions, bounds, IDs, and palette indices; `LevelCatalog` attaches measured difficulty metadata. |
| `CampaignLevelBuilder._build_exit_directions(cells, dimensions, signs, variation)` | same | Assigns deterministic horizontal directions to generated levels 6–100. Authored levels 1–5 keep their explicit direction entries. |
| `_build_shape()`, `_motif_score()`, `_cell_tiebreak()` | same | Grow connected cells from a seed using the bounded frontier, score for a motif, and deterministically break equal scores. |
| `_build_exit_directions()`, `_ray_has_blocker()` | same | Choose between the layer’s signed X and Z directions, preferring an occupied blocker where available. The layer-specific directions decrease a signed coordinate potential and stay within that layer. |
| `LevelCatalog.get_level(index)` | `scripts/core/level_catalog.gd` | Returns an independent copy of a cached level template for a zero-based index; first load builds geometry, applies horizontal exits/metrics, and stores a prototype. |
| `get_level_count()`, `has_next_level()`, `get_level_name()`, `get_chapter_count()`, `get_chapter_name()`, `get_chapter_index()`, `get_difficulty_name()` | same | Catalog metadata and progression helpers; the difficulty getter returns the label derived from structural metrics. |
| `SaveManager.save_progress(current_level, highest_unlocked)` | `scripts/core/save_manager.gd` | Loads existing config, clamps indices, writes current/highest values. Reports save errors. |
| `SaveManager.load_progress()` | same | Returns validated progression/settings or safe defaults; partial-level state is not persisted. |
| `PlayerRecords.current_date_key()` / `daily_level_index()` / `unlocked_achievements()` | `scripts/core/player_records.gd` | Build local daily keys, select a date-stable unlocked puzzle, and derive milestone badges. |
| `SaveManager.player_stats()` / `daily_challenge_level()` / `record_completion()` | `scripts/core/save_manager.gd` | Persist personal stats and daily results offline; daily completion is counted once per date. |
| `SaveManager.save_setting(key, value)` | same | Accepts only sound/haptics boolean keys; ignores unknown keys or wrong types. |

## Board, visuals, camera, input

| Function | File | Purpose, inputs, outputs, dependencies, limits |
|---|---|---|
| `Board.build(level)` | `scripts/game/board.gd` | Clears previous views, builds `PuzzleGrid`, computes center, creates one `CubeView` per live cube, assigns world position and intro. |
| `Board.request_remove(cell)` | same | Gets the cube, calls `PuzzleGrid.try_remove()`, then flies out and emits signals on `OK`, or finds the blocker and starts blocked feedback on `BLOCKED`. Returns `RemovalResult`. |
| `Board.cell_to_world(cell)` / `_compute_center(grid)` | same | Convert between integer cell centers and centered world coordinates; bounds, not remaining occupancy, determine center. |
| `CubeMesh.beveled(size, bevel)` | `scripts/game/cube_mesh.gd` | Returns or creates a cached flat-shaded chamfered `ArrayMesh`. Helper polygon functions create its faces. |
| `CubeView.setup(cube)` / `cell()` | `scripts/game/cube_view.gd` | Attach `GridCube` data to a view and expose its cell. |
| `_build_meshes()`, `_build_body()`, `_build_exit_badge()`, `_build_flat_arrow()` | same | Create body and top badge; set opaque materials and fixed horizontal badge yaw. |
| `CubeView.play_intro(delay)` / `set_hovered(value)` | same | Staggered scale-in and hover color/scale/lift. Hover affects `Visual`, not the collider root. |
| `CubeView.play_blocked(blocker_position, direction)` | same | Calculates safe travel as blocker separation minus body size, slides, swaps the direction arrow to red, returns to saved root position, restores the arrow. A per-view guard prevents duplication. |
| `_set_blocked_red()`, `_restore_blocked_material()`, `_finish_blocked_feedback()` | same | Temporary red arrow material, restore the idle arrow, release the animation guard. |
| `CubeView.fly_out(direction, travel_distance)` | same | Disables collider, moves beyond the direction-specific board edge at a bounded flight duration, scales/rotates, then frees node. Called only after grid removal. |
| `OrbitCamera.orbit_pixels(delta)` | `scripts/camera/orbit_camera.gd` | Updates continuous horizontal yaw and pitch clamped to -82°…-8° from screen drag. |
| `zoom_by(ratio)` / `zoom_steps(steps)` | same | Updates clamped distance; used by pinch and mouse wheel. |
| `reset_view()` / `frame_bounds(min,max)` | same | Set default view targets or compute fit distance from 3D bounds and FOV. |
| `TapOrbitInput._input(event)` / `_unhandled_input(event)` | `scripts/input/tap_orbit_input.gd` | Route native touch vs mouse input; emits tap/hover signals and calls OrbitCamera. |
| `_handle_touch()`, `_handle_touch_drag()`, `_handle_mouse_button()`, `_handle_mouse_motion()` | same | Track pointer state, classify tap/drag/pinch, suppress duplicate emulated mouse events. |

## Game coordination, UI, services

| Function | File | Purpose, inputs, outputs, dependencies, limits |
|---|---|---|
| `GameManager._ready()` / `_setup_subsystems()` | `scripts/game/game_manager.gd` | Create AudioManager/AdManager, connect all signals, load saved data, start level. |
| `_load_saved_progression()` / `_start_level()` | same | Load preferences/progress; validate catalog level, build board, frame camera, set background, labels/counts, reset gestures. |
| `_apply_level_background()` | same | Writes the four sky shader parameters to the single fixed palette. |
| `_on_tap_requested(screen_position)` / `_cell_at_screen(screen_position)` | same | Raycast from camera against layer 1 and submit the resulting `Vector3i` to Board; no hit gives HUD missed-tap copy. |
| `_on_cube_removed()` / `_on_board_cleared()` | same | Update HUD/audio; unlock and save next level, play completion response, show overlay. |
| `_restart_level()`, `_on_next_level()`, `_on_level_selected()`, `_on_reset_camera()` | same | Restart, advance, load an unlocked level, or reset camera. |
| `HUD._ready()` and `_build_*()` functions | `scripts/ui/hud.gd` | Dynamically construct vignette, status/actions, completion panel, and level-selector overlay. |
| `set_level_name()`, `set_counts()` | same | Display level label and remaining/total count; animate counter tint and progress bar. |
| `show_blocked_feedback()`, `show_missed_tap_feedback()` | same | Show timed warning text then restore the normal instruction. |
| `show_complete(value, has_next, chapter_complete)` / `show_level_select(highest,current)` | same | Render victory/campaign state or chapter grid with lock/current/completed states. |
| `AudioManager.play_remove()`, `play_blocked()`, `play_complete()` | `scripts/game/audio_manager.gd` | Play generated PCM cues and optionally invoke `Input.vibrate_handheld()` on mobile. |
| `_create_sine_pcm()`, `_create_fanfare_pcm()` | same | Generate mono 16-bit 22,050 Hz `AudioStreamWAV` data at runtime. |
| `AdManager.on_level_completed()`, `request_rewarded_hint()` | `scripts/monetization/ad_manager.gd` | Ads default to disabled. Disabled ads grant hints directly; enabled rewarded requests remain pending until a real provider reports a verified reward. |

## Current accessibility, touch, and Arrow Hunt additions

| Function | File | Purpose and limits |
|---|---|---|
| `TouchMetrics.drag_threshold(viewport, fallback_viewport_units)` | `scripts/input/touch_metrics.gd` | Converts an 8 dp touch-slop target into viewport coordinates using Android DPI and screen/viewport dimensions; falls back to the supplied viewport-unit value if metrics are unavailable or platform is not mobile. |
| `TapOrbitInput._touch_drag_threshold()` | `scripts/input/tap_orbit_input.gd` | Uses shared touch metrics for campaign native touch classification. Mouse threshold remains separately configurable. |
| `ArrowHuntMode._touch_tap_threshold()` | `scripts/game/arrow_hunt_mode.gd` | Uses the same device-aware touch target for Arrow Hunt's separate gesture handler. |
| `GameManager._on_accessible_clear_move_pressed()` / `_attempt_cell(cell)` | `scripts/game/game_manager.gd` | Chooses a legal clear campaign cube, then routes it through the same authoritative Board request path as a selected cube. |
| `ArrowHuntMode._on_accessible_clear_move_requested()` | `scripts/game/arrow_hunt_mode.gd` | Selects a free arrow from `ArrowHuntGrid` and submits it through `_try_remove()`. |
| `ArrowHuntGrid.free_arrows_sorted()` / `try_remove(arrow_id)` | `scripts/core/arrow_hunt_grid.gd` | Returns clear arrow IDs in stable order and applies authoritative Arrow Hunt removal rules. |
| `_show_style_overlay()` / `_on_style_pressed(index)` | `scripts/ui/arrow_hunt_hud.gd` | Opens the Arrow Hunt cosmetics dialog, refreshes unlocks, and manages focus/selection; cosmetic state is not part of puzzle legality. |
| `HomeMenu._open_privacy_policy()` | `scripts/ui/home_menu.gd` | Opens the configured HTTPS privacy URL; the button stays disabled until a URL is configured in Project Settings. |

`scripts/ui/ui_palette.gd` is a constants-only `RefCounted` script with no `class_name`; `HomeMenu`, `HUD`, and `ArrowHuntHUD` use an explicit `preload()` alias named `UI_PALETTE` to avoid stale global class cache errors.

## Key algorithm in sequence

1. `PuzzleGrid.find_blocker(c)` gets the selected `GridCube`, converts its exit enum to integer step `d`, and probes `c+d` while within the immutable level bounds.
2. First occupied probe returns immediately; otherwise the probe advances by `d`.
3. `try_remove(c)` rejects missing or blocked cubes. Only a clear cube is erased.
4. `Board` uses the same blocker data to animate a blocked response; it never recomputes a different rule from collision geometry.

This distinction is important: 3D colliders answer “which visible cube did the user tap?”; `PuzzleGrid` answers “may it leave?”.
