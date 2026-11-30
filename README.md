# Cube Away Prototype

Phase 1 of an original Android 3D cube-removal puzzle game, built in Godot 4.7.2 with GDScript.

Tap a cube whose exit arrow points at open space. If another cube stands anywhere
along that arrow's path before the board edge, the cube is blocked and shakes.
Clear every cube to finish the level.

The exit arrow is a white badge on each cube's top face (a flat arrow for
`+X/-X/+Z/-Z`, an upright or inverted cone for `+Y/-Y`), so the direction stays
readable from the camera even when the exit face is pressed against a neighbour.

## Requirements

- Godot **4.7.2 stable**, standard (non-.NET) Windows build.
  This machine: `F:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`.
- No plugins, no external assets, no network access at runtime.

## Run

```
F:\Tools\Godot\Godot_v4.7.2-stable_win64.exe --path .
```

Or open the project folder in the Godot editor and press F5.

## Controls

| Action | Mouse | Touch |
|---|---|---|
| Select a cube | Left click | Tap |
| Orbit camera | Left drag | One-finger drag |
| Zoom | Mouse wheel | Two-finger pinch |

A press only counts as a tap if it moves less than 10 px and lasts under 350 ms,
so orbiting never selects a cube. A second finger always cancels a pending tap.

## Tests

Rules are tested headlessly; the tests print each check and set the exit code.

```
F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
echo $?
```

Covered: obstruction along all six directions, nearest-blocker reporting,
off-axis cubes, empty-cell traversal, boundary exit, blocked removal rejection,
double removal rejection, fixed bounds, negative coordinates, level validation,
level determinism, solvability and dependency depth.

The scene is covered by a separate integration smoke test (build, raycast to
cell, blocked tap, removal, win overlay):

```
F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/smoke_gameplay.gd
echo $?
```

Gestures are covered by synthetic input events driven through the real
classifier and camera rig - tap, jitter, long press, drag, hover, wheel zoom,
two-finger tap cancellation, pinch zoom and restart reset:

```
F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_gestures.gd
echo $?
```

## Structure

| Path | Responsibility |
|---|---|
| `scripts/core/` | Pure puzzle logic, no scene tree: directions, cube data, level data, rules |
| `scripts/game/` | `Board` (visuals + animation), `CubeView`, `GameManager` (wiring) |
| `scripts/camera/` | `OrbitCamera` damped rig |
| `scripts/input/` | `TapOrbitInput` gesture classification |
| `scripts/ui/` | `HUD` |
| `scenes/` | `main.tscn`, `cube.tscn`, `hud.tscn` |
| `tests/` | Headless rule and content tests |
| `docs/PUZZLE_RULES.md` | The authoritative rule specification |

## Not included in Phase 1

Android export (needs Android SDK + JDK 17 + export templates), sound, level
progression, save data, monetisation. See `docs/PUZZLE_RULES.md` for the rule
contract that later phases must preserve.
