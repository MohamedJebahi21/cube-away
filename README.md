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

Tap handling is covered by a stress test that fires 300 synthetic taps through
the real path (`Input.parse_input_event` -> viewport -> `_unhandled_input` ->
raycast -> `Board` -> `PuzzleGrid`) and checks the accounting invariant: at most
one removal per tap, only when that cube's exit is clear, with the counter
falling by exactly one each time. Outcomes are predicted by an independent rule
oracle, and the run clears the board five times. Takes about ten seconds:

```
F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_tap_stress.gd
echo $?
```

`Input.parse_input_event` takes window pixels, while the camera projects into
viewport space. Headless reports a 64x64 window with a stretched 1280x1280
viewport, so the test converts through `Viewport.get_final_transform()` - the
same transform a real device tap goes through.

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

## Android debug build

Toolchain on this machine (user-local, nothing on `PATH`):

| Tool | Path |
|---|---|
| JDK 17 (Temurin 17.0.21.1) | `F:\Tools\jdk17\jdk-17.0.21.1+2` |
| Android SDK | `F:\Tools\android-sdk` (platform-tools, build-tools 35.0.1, platform 35) |
| Export templates | `%APPDATA%\Godot\export_templates\4.7.2.stable` |
| Debug keystore | `%APPDATA%\Godot\keystores\debug.keystore` (alias `androiddebugkey`, pass `android`) |

Both SDK paths are set in Godot's Editor Settings under Export > Android.

Build the debug APK:

```
F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --export-debug "Android" build/cube-away-debug.apk
```

Install it on a USB-connected phone with debugging enabled:

```
F:\Tools\android-sdk\platform-tools\adb.exe install -r build\cube-away-debug.apk
```

The APK is `arm64-v8a` only, so it needs a 64-bit ARM phone (every recent Android
handset). Or copy `build\cube-away-debug.apk` to the phone and open it, allowing
"install unknown apps" for the file manager.

Export settings live in `export_presets.cfg` (package `com.cubeaway.prototype`,
debug keystore taken from Editor Settings). `build/` and `*.keystore` are
git-ignored.

### Emulator

The preset also enables `x86_64`, so the APK runs on an x86_64 emulator:

```
avdmanager create avd -n cube_test -k "system-images;android-35;google_apis;x86_64" -d pixel_5
emulator -avd cube_test -gpu host     # must be windowed, see caveat
adb install -r build/cube-away-debug.apk
```

Emulator caveats measured on this project (Godot 4.7.2, emulator 36.x, API 35):

- The Mobile (Vulkan) renderer cannot present in the emulator: `vkQueuePresentKHR`
  returns `VK_INCOMPLETE`, giving a black screen on every GPU backend (host,
  swiftshader, lavapipe) and even with the native-swapchain feature. Reproduced
  on both API 35 and API 33 images, so it is not an API-level regression.
- The Compatibility renderer only works in a **windowed** emulator with
  `-gpu host`. Headless or software GL caps `GL_MAX_FRAGMENT_UNIFORM_VECTORS` at
  256, and Godot's 2D canvas shader needs 261, so nothing draws.

Neither limitation is in this project's code; both are emulator limitations.
A real ARM64 phone is still the only place the shipped Mobile-renderer APK runs.

## Not included in Phase 1

Sound, level progression, save data, monetisation, release signing. See
`docs/PUZZLE_RULES.md` for the rule contract that later phases must preserve.
