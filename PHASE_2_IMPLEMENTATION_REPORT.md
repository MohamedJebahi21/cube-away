# Cube Away — Phase 2 Implementation Report

> **Historical implementation snapshot:** This report describes the state and decisions from its original phase. Its touch thresholds and camera constraints were later changed. For current behavior use [`docs/game-documentation/GAMEPLAY_MECHANICS.md`](docs/game-documentation/GAMEPLAY_MECHANICS.md); for current architecture use [`docs/AI_TOOL_GUIDE.md`](docs/AI_TOOL_GUIDE.md). Do not treat the old values below as current configuration.

## Summary

Phase 2 improves the three confirmed interaction problems: native touch ownership, delayed camera drags, and arrow readability at extreme camera pitches. Gameplay rules, cube exit directions, campaign generation, progression, advertising, and Android signing settings were not changed for this phase.

## Problems confirmed before implementation

- Native screen touches were processed in `TapOrbitInput._input()` without checking whether the initial press belonged to a HUD control or modal. Mouse events relied on Godot's GUI routing, so touch and mouse had different ownership behavior.
- Native touch movement was allowed to travel up to 90 viewport pixels before becoming an orbit. Movement accumulated before the threshold was discarded; only the event that crossed the threshold moved the camera.
- The camera pitch range included views below the board, where the top-mounted arrow badge could not be seen.
- The pre-existing QA logs showed the puzzle, campaign, gestures, smoke, and tap stress suites passing, but did not cover touch ownership, accumulated movement, or interrupted touches.

## Technical decisions

### Gesture ownership

`TapOrbitInput` now asks the HUD hit-test at touch or mouse press-down and keeps that owner until release. HUD ownership uses actual global rectangles for the level/status and action panels. A visible completion, level-select, or journal overlay owns the full viewport. A board-owned drag remains board-owned if it passes over the HUD. Mixed HUD/board multitouch is canceled until all contacts lift, avoiding ambiguous pinch or tap behavior. Native touch cancellation and application focus loss also clear the pending gesture. The touch-to-mouse duplicate guard remains in place.

The HUD hit-test is connected by `GameManager` through a `Callable`, avoiding global state and node-path checks. Native UI events are left in Godot's input flow so the controls can still handle them; gameplay only classifies events that began in board space. This follows Godot's normal GUI propagation model, where controls can stop GUI events before they reach `_unhandled_input` ([Control documentation](https://docs.godotengine.org/en/4.7/classes/class_control.html)).

### Drag classification

- Touch drag threshold: configurable `12 px` (`4–24 px` allowed in the Inspector).
- Mouse drag threshold: configurable `8 px` (`2–18 px` allowed).
- Movement is accumulated while a gesture remains a possible tap. On threshold crossing, all accumulated movement is applied once, then subsequent movement is applied normally.
- Movement below the threshold remains a tap and still targets the original press position. A drag cannot also emit a tap.
- Pinch zoom remains separate from orbit and tap classification.

The 12 px touch threshold is a practical compromise for this game's mobile viewport: it is substantially below the former 90 px delay while leaving a small tolerance for finger jitter. The value is configurable because device-scale and user feel still need confirmation on the target Android hardware.

### Arrow readability

I chose **camera constraints** over a second direction indicator. The badge and arrow are already attached to each cube and use the cube's exact horizontal exit vector. A second cue would duplicate information, add geometry, and create another visual representation that could disagree. The camera now stays between `-82°` and `-35°` pitch; yaw remains unrestricted. This keeps the top faces visible without adding nodes, draw calls, or per-frame visual work, at the cost of removing underside views and the very shallowest angles.

I inspected regular-renderer captures at the shallow angle. At `-24°`, arrows became compressed and some cues appeared to spill visually onto cube sides. At `-35°`, the top badges were clearer, so the shallow limit was tightened. Automated direction checks verify that each of the four horizontal badge vectors matches the puzzle exit vector at representative camera yaws and supported pitches. Those math checks do not replace device rendering or human readability checks on different screens.

## Files changed

- `scripts/input/tap_orbit_input.gd` — press-time ownership, UI hit-test callback, accumulated drag delta, configurable thresholds, mixed-touch cancellation, duplicate suppression, and cancellation/focus-loss cleanup.
- `scripts/ui/hud.gd` — hit-test covering visible modal overlays and the two actual top-bar control regions; stable names for journal controls used by integration checks.
- `scripts/game/game_manager.gd` — connects the input classifier to the HUD hit-test.
- `scripts/camera/orbit_camera.gd` — limits supported pitch to `-82°…-35°`.
- `tests/test_gestures.gd` — adds drag threshold, gradual and slow drag, UI ownership, mixed touch, focus-loss, duplicate mouse emulation, pitch bounds, and four-direction vector checks.
- `tests/smoke_gameplay.gd` — checks top HUD regions, selector tiles, journal controls, modal backgrounds, completion overlay suppression, and unchanged board state beneath overlays. Waits for the completion sound before shutdown to avoid leaving audio playback instances alive in the headless test process.

The repository already contained extensive user changes before Phase 2. Those changes remain in place; this report is new and does not overwrite the Phase 1 audit documents.

## Tests added and executed

| Suite | Result |
| --- | --- |
| `tests/run_tests.gd` | Passed puzzle, Level 01, campaign, and player-record tests. All 100 levels remained deterministic and solver-verified solvable. |
| `tests/test_gestures.gd` | Passed tap, threshold, gradual/slow drag, original press position, pinch, UI ownership, mixed-touch suppression, cancellation, focus loss, camera bounds, and direction-vector checks. |
| `tests/test_tap_stress.gd` | Passed 300 synthetic taps; 300 reached gameplay, 80 predicted removals matched, and 8 clears completed. |
| `tests/smoke_gameplay.gd` | Passed HUD/modal ownership, cube raycast, blocked/free removal, and complete-board flow. Exited cleanly after allowing its completion sound to finish. |
| `tests/performance_profile.gd` | Passed; no new gameplay nodes or per-frame direction-cue processing were added. Headless profile recorded 81 / 569 / 969 board nodes at levels 1 / 50 / 100. |
| Regular Godot renderer capture | Captured and visually inspected at the shallow `-35°` pitch; arrow badges remained visible on the tops of cubes. This was a manual visual inspection, not an automated image assertion. |

The existing `build/qa-*.txt` records show the corresponding pre-Phase-2 suites passing. Phase 2 keeps those baseline suites green and adds the interaction checks that were missing from the earlier records.

## Verification limits and remaining work

- No Samsung device was connected or used, consistent with the instruction to skip wireless debugging. Android touch feel, control taps, and rendering performance remain unverified on physical hardware.
- Headless Godot uses a dummy renderer and could not produce a 3D capture; the capture was rerun successfully with the regular renderer. Headless tests do not measure Android GPU frame time or real touch latency.
- The `12 px` threshold should be checked on the target phone. If taps still feel too sensitive or drags too hesitant, change the exported `touch_drag_threshold_px` rather than changing puzzle logic.

## Android device validation instructions

1. Export/install a fresh debug APK using the existing project configuration; no signing or package settings were changed.
2. Tap each top-bar button, open the level selector and journal, and use their tiles/buttons/close controls. Confirm no underlying cube is selected and the camera does not move.
3. Drag from a cube, including a slow drag and a short movement around 12 px. Confirm orbit begins smoothly and a drag never selects a cube.
4. Pinch to zoom, then move the app to the background during an in-progress touch and resume. Confirm no stale tap or camera drag occurs.
5. Rotate to both supported pitch limits and around the full yaw range. Check that all four exit-arrow directions remain legible and agree with the cube's path.
