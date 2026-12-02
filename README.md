# Cube Away

A 3D directional cube-removal puzzle game for Android, built in Godot 4 with GDScript.

Tap a cube whose exit arrow points at open space. If another cube stands anywhere
along that arrow's path before the board edge, the cube is blocked and shakes.
Clear every cube to solve the puzzle and advance through the campaign.

Campaign arrows use a white badge on the cube's top face and leave only in the four
horizontal directions: +X, -X, +Z, and -Z. The optional 6-SIDE demo mode adds three
separate hand-authored puzzles whose arrows sit on exposed cube faces and may point
along any of the six world axes. The camera can orbit freely around the pack.

## Features

- **100-Level Campaign**: Five chapters with progressive difficulty, a level selector,
  completion states, unlocks, and deterministic structural motifs.
- **Save & Persistence**: Progress and settings automatically persist to
  `user://progress.cfg` via `SaveManager`, with graceful fallback for missing or corrupted data.
- **Audio & Haptic Feedback**: Procedural synthesized audio cues (`AudioManager`)
  for removals, blocked taps, and completions, with separate sound and haptics toggles.
- **Intuitive Controls**: Responsive one-finger orbit rotation, two-finger pinch zoom,
  quick-tap selection with gesture disambiguation, and a one-tap HUD Recenter button.
- **Clear Feedback**: The HUD shows level progress, explains the exit rule, and identifies
  why a blocked cube cannot move.
- **First-run guide**: A short, skippable tutorial introduces arrow reading, blockers,
  camera orbit, pinch zoom, and hints. Tutorial completion is saved locally.
- **Accessibility**: Optional color-blind-friendly cube colors, larger interface text,
  and reduced-motion controls are available and persist across launches.
- **Daily sharing**: After a daily clear, copy a spoiler-free result message to share in any chat.
- **6-SIDE demonstrations**: Three opt-in, hand-authored puzzles introduce face-mounted arrows and six-direction exits without changing campaign levels or saves.
- **Debug performance monitor**: Debug builds show live FPS, CPU frame time, scene-node count,
  draw calls, and memory so Android performance can be checked on-device.
- **Android Export Presets**: Android AAB and debug APK presets target SDK 36, min SDK 24,
  and use application ID `com.cubeaway.game`. Signing and launcher artwork still need configuration.
- **Monetization**: No ads or rewarded hint flow are active. The existing `AdManager` is a stub
  and is not a shippable ad integration.

## Opening Levels

| Level | Name | Cubes | Structure |
|---|---|---|---|
| 1 | First Light | 10 | Introductory slab with stacked core |
| 2 | Crossroads | 14 | Cross-axial interlocking paths |
| 3 | The Vault | 18 | Solid two-layer block with internal dependencies |
| 4 | Prism | 22 | Stepped pyramid structure with multi-directional exits |
| 5 | Monolith | 26 | Dense three-tier cube with deep dependency chains |

The complete campaign contains 100 levels across five 20-level chapters. Generated levels now
rotate across ten structural motifs rather than repeating the same five-motif cycle. Levels 1–5 retain
their original hand-authored layouts. Levels 6–100 use fixed, deterministic connected-shape
recipes across crossings, staircases, towers, bridges, and layered cores. Their arrow paths are
constructed acyclically and the campaign test solver checks every level. See
`docs/LEVEL_CATALOG.md` for all levels, design notes, difficulty labels, and solver metrics.

## Controls

| Action | Mouse | Touch |
|---|---|---|
| Select a cube | Left click | Tap |
| Orbit camera | Left drag | One-finger drag |
| Zoom | Mouse wheel | Two-finger pinch |
| Recenter view | Recenter button | Recenter button |
| Select a level | Levels button | Levels button |
| Open 6-SIDE demos | 6-SIDE button | 6-SIDE button |

A mouse press counts as a tap within an 8 px movement threshold and 700 ms. A touch
uses a 12 px threshold and 1200 ms. Once a gesture becomes an orbit drag, it cannot
also select a cube. A second finger always cancels a pending tap.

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
- **`TestCampaign`**: All 100 levels checked for structural validity, unique layouts,
  monotonic size progression, solvability, initial free counts,
  and `SaveManager` persistence.
- **`smoke_gameplay.gd`**: Real scene instantiation, level-selector unlock/current states,
  raycasting, removal animations, and completion overlay verification.
- **`test_gestures.gd`**: Drag-vs-tap disambiguation, pinch zoom, jitter tolerance,
  and touch cancellation.
- **`test_tap_stress.gd`**: 300 deterministic taps through the game input classifier,
  raycast, board, and puzzle rules, with removal-count and HUD consistency checks.
- **`TestMultiFaceMode`**: Six-axis clear/block checks, exposed/perpendicular arrow faces,
  solver validation for all three demos, arrow orientation bases, and frozen legacy campaign signatures.

## Android Export & Google Play

Export presets are defined in `export_presets.cfg`:

- **Preset 0: `Android AAB (Release)`**: Configured to generate an Android App Bundle (`.aab`),
  configured for `package/unique_name="com.cubeaway.game"`, `target_sdk="36"`, and `min_sdk="24"`.
- **Preset 1: `Android APK (Debug)`**: Generates debug APK for direct sideloading and ADB testing.

To build the release bundle after configuring Godot's Android export environment, a Gradle build, and a release keystore:
```bash
godot --headless --path . --export-release "Android AAB (Release)" build/cube-away-release.aab
```

To build the debug APK:
```bash
godot --headless --path . --export-debug "Android APK (Debug)" build/cube-away-debug.apk
```

The presets are configuration only; this repository is not yet release-ready. Configure a non-debug
keystore outside version control, provide production launcher icons, verify the generated AAB, and
complete Play Console declarations and testing before publication. See `docs/CODEBASE_AUDIT.md` for
the full audit and prioritized release gaps.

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
