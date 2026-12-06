# Codebase Architecture

## Repository map

| Path | Responsibility |
|---|---|
| `project.godot` | Project identity, main scene, Godot feature level, Mobile renderer |
| `export_presets.cfg` | Android release AAB and debug APK export settings |
| `scenes/home_menu.tscn` | Main menu and route selection |
| `scenes/main.tscn` | Main 3D scene, lights, sky environment, board, camera, input, HUD |
| `scenes/arrow_hunt.tscn` | Separate Arrow Hunt game scene |
| `scenes/cube.tscn` | One cube's picking body and collision box; `CubeView` builds meshes in code |
| `scenes/hud.tscn` | HUD CanvasLayer root; controls are dynamically built in `HUD` |
| `scripts/core/` | Direction vectors, cube/level data, puzzle rules, campaign catalog, persistence |
| `scripts/game/` | Runtime board/views, session coordinators, audio, removal effects |
| `scripts/camera/` | Campaign orbit rig and Arrow Hunt trackball math |
| `scripts/input/` | Tap/drag/pinch classification and physical touch metrics |
| `scripts/ui/` | Home menu, two HUDs, overlays, shared semantic palette |
| `scripts/visuals/` | Arrow Hunt batched renderer and generated arrow-path geometry |
| `scripts/monetization/` | Disabled/incomplete ad adapter |
| `shaders/` | Sky gradient and UI vignette |
| `tests/` | Rules, campaign, scene smoke, gestures, and tap stress checks |
| `docs/` | Puzzle specification, catalog/audit notes, and this knowledge base |

There are no declared third-party GDScript libraries or plugin dependencies in the gameplay path. Android export uses Godot's Android export support and the configured Android SDK/build tools. `AdManager` probes for known engine singletons but does not implement a provider call.

## Main scene and ownership

`Main` (`scenes/main.tscn`) owns the runtime coordinator `GameManager`. It references `Board`, `OrbitCamera`, `TapOrbitInput`, `HUD`, and `WorldEnvironment`. `GameManager._ready()` creates `AudioManager` and `AdManager` child nodes, connects signals, loads persistence, then starts the saved level.

`Board` owns one `PuzzleGrid` and a dictionary mapping each live `Vector3i` cell to its `CubeView`. It instantiates `scenes/cube.tscn`, calls `setup(GridCube)`, assigns the centered world position, and calls `play_intro()`. It commits removals through the grid before animating the view.

`CubeView` owns presentation and its local `StaticBody3D`; it never decides puzzle legality. `PuzzleGrid` owns the authoritative occupancy dictionary and has no scene dependencies. `GridCube` and `LevelDefinition` are `RefCounted` data objects, so rules and levels can be tested headlessly.

## Data and signal path

```mermaid
flowchart TD
  Save[SaveManager / user://progress.cfg] --> GM[GameManager]
  Catalog[LevelCatalog] --> GM
  Builder[CampaignLevelBuilder] --> Catalog
  GM -->|build(level)| Board
  Board -->|occupancy + rules| Grid[PuzzleGrid]
  Board -->|cell to CubeView| Views[CubeView instances]
  Pointer[TapOrbitInput] -->|tap screen point| GM
  GM -->|camera raycast| Board
  GM -->|selected cell| Board
  Board -->|try_remove / find_blocker| Grid
  Grid -->|OK or BLOCKED| Board
  Board -->|cube_removed / cleared| GM
  GM --> HUD[HUD]
  GM --> Audio[AudioManager]
  GM --> Save
  GM --> Sky[WorldEnvironment shader parameters]
```

## Runtime modules

- **Rules and data**: `Directions`, `GridCube`, `LevelDefinition`, `PuzzleGrid`.
- **Campaign**: `Level01`–`Level05`, `CampaignLevelBuilder`, `LevelCatalog`.
- **Rendering and interaction**: `Board`, `CubeView`, `CubeMesh`, `OrbitCamera`, `TapOrbitInput`.
- **Coordination**: `GameManager` wires input, raycast, Board events, HUD actions, audio, background, and saves.
- **Interface**: `HUD` creates the top status card/actions, blocked/missed-tap text, completion dialog, and scrollable five-chapter selector at runtime.
- **Services**: `SaveManager` is static configuration persistence; `AudioManager` creates PCM cues and handheld haptics; `AdManager` is a disabled stub.

## Architectural boundaries

The strongest boundary is that `PuzzleGrid` decides legality and mutates state before the presentation changes. `Board` translates between cells and nodes but delegates rules. `CubeView` receives the blocker cell position/vector and only animates that result. `GameManager` coordinates but does not calculate the exit ray itself. These separations make rule tests independent of rendering.

Some data is accessed across component boundaries through underscored members in tests (for example `Board._grid` and `CubeView._body_material`); this is test instrumentation, not a public API. The project has no service container, event bus, runtime scene transition manager, cloud persistence layer, analytics, or real monetization provider.

## Current second mode and shared helpers (2026-12-03)

Arrow Hunt runs through `ArrowHuntMode`, not `GameManager`. Its content path is `ArrowHuntGenerator` → `ArrowHuntLevel`/`ArrowHuntShape` → `ArrowHuntGrid`; `ArrowHuntGrid` is the rules authority. `ArrowHuntPicking` resolves the visual selection, `ArrowHuntRenderer` batches repeated board/arrow geometry, and `ArrowHuntHUD` emits user actions. `ArrowHuntTrackball` handles orientation math. The renderer and input must not calculate legal removals. Shared touch conversion is implemented by `scripts/input/touch_metrics.gd`; shared semantic colors are in `scripts/ui/ui_palette.gd`.

There are no project autoloads in `project.godot`. `HomeMenu` launches Arrow Hunt as the primary mode and Classic Blocks as the secondary mode. Internal MultiFace examples are not routed from the player menu. `SaveManager` and `PlayerRecords` hold local configuration and record methods; mode coordinators create runtime audio and effect services.

New utility scripts are explicitly preloaded by path when used by multiple scripts. This avoids relying on the editor having refreshed its global `class_name` cache immediately after a new file is added. The shared palette intentionally does not declare a global class name.
