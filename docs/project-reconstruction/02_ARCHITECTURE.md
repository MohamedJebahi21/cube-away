# Architecture and Runtime Lifecycle

## Scene tree

The main scene instantiates a single root coordinator. Current hierarchy:

```text
Main (Node3D, GameManager)
├── WorldEnvironment (procedural sky shader)
├── KeyLight (DirectionalLight3D, shadows)
├── FillLight (DirectionalLight3D)
├── Board (Node3D, Board)
├── CameraRig (Node3D, OrbitCamera)
│   └── Camera3D
├── InputController (Node, TapOrbitInput)
└── HUD (CanvasLayer instance, HUD script)
```

The main scene resource declarations and nodes are in [scenes/main.tscn](../../scenes/main.tscn#L1). There is no authored floor or separate menu scene. `hud.tscn` is a CanvasLayer root with the HUD script; most controls and overlays are created in code. A cube is a Node3D with its `CubeView` script and a `StaticBody3D` child (`collision_layer=1`, `collision_mask=0`) containing a box collider; see [cube scene](../../scenes/cube.tscn#L1). The HUD scene is [scenes/hud.tscn](../../scenes/hud.tscn#L1).

## Responsibility and ownership map

| Component | Owns / does | Talks to |
|---|---|---|
| `GameManager` | Active campaign/daily indices, hover state, subsystem instances and signal wiring; starts/restarts levels, applies environment colors, raycasts screen taps, updates progression on board clear. | `Board`, `OrbitCamera`, `TapOrbitInput`, `HUD`, `SaveManager`, `LevelCatalog`, `AudioManager`, `AdManager`. |
| `PuzzleGrid` | Authoritative map from integer cell to `GridCube`. It alone decides blocker/removal outcomes. It has no scene tree dependency. | `LevelDefinition`, `Directions`. |
| `Board` | Owns one `PuzzleGrid` and cell-to-`CubeView` mapping; rebuilds views; translates cells to centered world positions; relays events/feedback. | `PuzzleGrid`, packed cube scene, `CubeView`, `GameManager`. |
| `GridCube`, `LevelDefinition` | Level model: identity, integer coordinate, exit enum, palette index; bounds, metadata and validation. | `Directions`, `LevelCatalog`, `PuzzleGrid`. |
| `LevelCatalog`, `CampaignLevelBuilder`, `LevelMetrics` | Produce/cache campaign definitions and derived structure metrics. Catalog returns copied definitions/cubes to callers. | Level model and rule classes. |
| `TapOrbitInput` | Classifies mouse/touch into tap, orbit, hover, pinch/wheel zoom; asks HUD hit-test whether a press started over UI. | `OrbitCamera`, callbacks/signals to `GameManager`; HUD callback. |
| `OrbitCamera` | Smoothed yaw/pitch/distance targets and framing. | `Camera3D`, input. |
| `CubeView` / `CubeMesh` | Per-cube visual mesh, badge, opaque materials, hover/blocked/removal presentation and physics body interaction state. | `GridCube`, `Directions`, `Board`, tween system. |
| `HUD` | Builds top bar, completion modal, level chooser, journal/daily panel and feedback labels; emits intent signals. It does not own puzzle state. | `GameManager`; CanvasLayer UI controls. |
| `SaveManager` / `PlayerRecords` | Offline ConfigFile data, normalized campaign settings and records; achievement/daily calculations. | `LevelCatalog`, system clock. |
| `AudioManager` / `AdManager` | Procedural sound/haptics, and disabled monetization adapter. | OS audio/haptics and optional Godot singleton (not installed/verified). |

The coordinator is intentionally high-coupling: `GameManager` handles input routing, raycasts, progression, environment, persistence and feedback orchestration. Rules remain separately testable because `PuzzleGrid` is scene-free. There are two separate views of level definition state (logical grid and visual mapping); `Board` must keep them synchronized. Source comments explicitly state that logic mutation precedes visual animation in [PuzzleGrid](../../scripts/core/puzzle_grid.gd#L9) and [Board](../../scripts/game/board.gd#L64).

## Startup and runtime flow

1. Godot reads `project.godot`; main scene points to `scenes/main.tscn` ([settings](../../project.godot#L11)).
2. Godot creates the `Main` tree. When `GameManager._ready()` runs, it creates audio/ad manager nodes, configures the input node with the camera, installs the HUD hit-test callable, and connects board/HUD signals. See [GameManager setup](../../scripts/game/game_manager.gd#L30).
3. It loads `SaveManager.load_progress()` and applies sound/haptics booleans to audio and HUD. Invalid/missing fields fall back to defaults, but the underlying ConfigFile load error is not handled explicitly ([load](../../scripts/game/game_manager.gd#L65), [save manager](../../scripts/core/save_manager.gd#L32)).
4. `_start_level()` reads a copied `LevelDefinition` from `LevelCatalog`. Null or invalid data logs errors and falls back to hand-authored Level 1. It asks `Board.build()` to reconstruct all cubes, frames the camera, updates background and HUD labels/counters, hides completion, resets gestures and hover ([start](../../scripts/game/game_manager.gd#L78)).
5. `Board.build()` queues old views for deletion, creates a new `PuzzleGrid`, computes bounds center and instantiates one cube scene per remaining logical cube. Intro tweens are staggered; comments state colliders are live immediately ([Board](../../scripts/game/board.gd#L22)).
6. Pointer events classified as taps are mapped to a camera ray of length 500 against collision layer 1. A hit must be a cube body's parent `CubeView`; the resulting grid cell is sent to Board ([GameManager raycast](../../scripts/game/game_manager.gd#L299)).
7. Board requests authoritative `PuzzleGrid.try_remove()`. On success it deletes the logical occupancy first, removes the view lookup, starts fly-out, emits remaining count, and emits clear at zero ([Board](../../scripts/game/board.gd#L64)). A blocked attempt leaves the grid intact and cues the blocker visually.
8. `GameManager` reacts to removal by playing synthesized sound/haptics and updating HUD counts. On clear it saves campaign advancement/records or daily record, plays completion feedback, shows the overlay, then consults the ad manager ([completion](../../scripts/game/game_manager.gd#L269)).
9. “Next” increments campaign index if available, persists it and calls `_start_level()`; daily challenge exits to campaign instead. Restart rebuilds the same level. Selecting a level updates and saves current index.

No dedicated `_notification` pause/resume persistence hook was identified in `GameManager`; input cancels a pending gesture on focus loss, but this is not equivalent to an app lifecycle save policy. Exit/crash behavior is not runtime-verified.

## Data flow

```text
LevelCatalog ──LevelDefinition/GridCube──> Board ──PuzzleGrid (rules)
                                              └──CubeView instances (presentation)
Input ──screen point──> GameManager raycast ──cell──> Board ──result──> HUD/audio
HUD intent ──signals──> GameManager ──> camera / catalog / SaveManager
board cleared ──> GameManager ──> SaveManager records + completion overlay + AdManager no-op
```

## Potential architectural maintenance risks

- `GameManager` is a scene singleton in practice but not registered as an autoload; dependent systems are located by node paths. Scene hierarchy changes can break `$Board`, `$CameraRig`, `$InputController`, `$HUD`, `$WorldEnvironment` references.
- `LevelCatalog.get_level()` computes metadata and retains templates in a static dictionary. It duplicates a level on reads, reducing mutation leakage but increasing object/array allocation each call. The campaign catalog is only 100 levels, so material performance impact is unmeasured.
- `Directions` has camera-projection badge-yaw functions, but `CubeView` currently sets badge yaw from fixed `Directions.badge_yaw()`. This is unused-looking code and a visible indication that intended camera-correct arrow rendering is not wired up. See [direction projection helpers](../../scripts/core/directions.gd#L53) and [badge construction](../../scripts/game/cube_view.gd#L113).
- `AdManager` exposes reward completion while neither ad display hook is implemented; current `GameManager` does not request hints. This is a placeholder, not a functioning ad/hint architecture.
- UI is mostly built programmatically in one long `HUD` script. This simplifies scene setup but couples layout, style, navigation, and control state.

See [gameplay mechanics](03_GAMEPLAY_MECHANICS.md) for exact ray rules and [save/data](06_SAVE_AND_DATA_SYSTEMS.md) for persistence details.
