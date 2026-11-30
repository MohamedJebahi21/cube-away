# Cube Away

A 3D directional cube-removal puzzle game for Android, built in Godot 4 with GDScript.

Tap a cube whose exit arrow points at open space. If another cube stands anywhere
along that arrow's path before the board edge, the cube is blocked and shakes.
Clear every cube to solve the puzzle and advance through the campaign.

The exit arrow is a white badge on each cube's top face, pointing the way the cube
will leave, keeping the direction readable from the camera even when the exit face
is pressed against a neighbour. Vertical exits (+Y UP and -Y DOWN) feature a distinct
base cross-bar beneath the arrow, eliminating visual ambiguity with horizontal Z-axis exits.

## Features

- **Campaign Progression**: 5 handcrafted levels ranging from introductory puzzles
  to complex multi-tier structures (`LevelCatalog`).
- **Save & Persistence**: Progress and settings automatically persist to
  `user://progress.cfg` via `SaveManager`, with graceful fallback for missing or corrupted data.
- **Audio & Haptic Feedback**: Procedural real-time synthesized audio cues (`AudioManager`)
  for removals, blocked taps, and completions, with mobile vibration support and instant mute toggle.
- **Intuitive Controls**: Responsive one-finger orbit rotation, two-finger pinch zoom,
  quick-tap selection with gesture disambiguation, and a one-tap HUD Recenter button.
- **Google Play Release Ready**: Formatted for Android App Bundle (AAB), target SDK 36,
  min SDK 24, production application ID `com.cubeaway.game`, and compliance with Google Play requirements.
- **Monetization Architecture**: Clean `AdManager` adapter designed around Better Ads Experience
  and Google Play policy (interstitials strictly capped at level completions, opt-in rewarded hints, test ad units).

## Campaign Levels

| Level | Name | Cubes | Structure |
|---|---|---|---|
| 1 | First Light | 10 | Introductory slab with stacked core |
| 2 | Crossroads | 14 | Cross-axial interlocking paths |
| 3 | The Vault | 18 | Solid two-layer block with internal dependencies |
| 4 | Prism | 22 | Stepped pyramid structure with multi-directional exits |
| 5 | Monolith | 26 | Dense three-tier cube with deep dependency chains |

## Controls

| Action | Mouse | Touch |
|---|---|---|
| Select a cube | Left click | Tap |
| Orbit camera | Left drag | One-finger drag |
| Zoom | Mouse wheel | Two-finger pinch |
| Recenter view | Recenter button | Recenter button |

A press only counts as a tap if it moves less than 10 px and lasts under 350 ms,
so orbiting never selects a cube. A second finger always cancels a pending tap.

## Tests

Run the full automated test suite headlessly:

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

Covered suites:
- **`TestPuzzleGrid`**: Obstruction along all six directions, nearest-blocker reporting,
  off-axis cubes, empty-cell traversal, boundary exit, blocked removal rejection,
  double removal rejection, fixed bounds, and negative coordinates.
- **`TestLevel01`**: Level 1 determinism, solvability, and dependency depth.
- **`TestCampaign`**: Levels 1–5 validation, solvability, initial free counts,
  and `SaveManager` persistence.
- **`smoke_gameplay.gd`**: Real scene instantiation, raycasting, removal animations,
  and completion overlay verification.
- **`test_gestures.gd`**: Drag-vs-tap disambiguation, pinch zoom, jitter tolerance,
  and touch cancellation.
- **`test_tap_stress.gd`**: High-frequency synthetic tap storm auditing accounting invariants.

## Android Export & Google Play

Export presets are defined in `export_presets.cfg`:

- **Preset 0: `Android AAB (Release)`**: Generates Google Play-compliant Android App Bundle (`.aab`),
  configured for `package/unique_name="com.cubeaway.game"`, `target_sdk="36"`, and `min_sdk="24"`.
- **Preset 1: `Android APK (Debug)`**: Generates debug APK for direct sideloading and ADB testing.

To build the release bundle:
```bash
godot --headless --path . --export-release "Android AAB (Release)" build/cube-away-release.aab
```

To build the debug APK:
```bash
godot --headless --path . --export-debug "Android APK (Debug)" build/cube-away-debug.apk
```

## Structure

| Path | Responsibility |
|---|---|
| `scripts/core/` | Pure puzzle logic, level catalog, save manager, level definitions |
| `scripts/game/` | `Board`, `CubeView`, `CubeMesh`, `GameManager`, `AudioManager` |
| `scripts/camera/` | `OrbitCamera` damped rig |
| `scripts/input/` | `TapOrbitInput` gesture classification |
| `scripts/ui/` | `HUD` responsive overlay and top bar |
| `scripts/monetization/` | `AdManager` policy-compliant monetization adapter |
| `shaders/` | Screen-space vignette drawn behind the HUD |
| `scenes/` | `main.tscn`, `cube.tscn`, `hud.tscn` |
| `tests/` | Headless unit, integration, gesture, and stress tests |
| `docs/PUZZLE_RULES.md` | Authoritative puzzle and campaign specification |
