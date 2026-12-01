# Cube Away — Prioritized Roadmap

**Based on:** Phase 1 independent gameplay and level quality audit, 2026-12-01.  
**Constraint:** This roadmap recommends work only; no implementation changes were made during the audit.

## Recommended next implementation phase

**Phase 2 — Reliable touch ownership and readable move cues.** Fix and verify touch/UI arbitration, drag response, and arrow readability over the intended camera range before expanding content or polishing retention features. These directly affect whether players can inspect and act on the puzzle.

## P0 — Critical

No P0 correctness defect was confirmed in the current source review.

## P1 — High

### 1. Give each native touch gesture one owner

**Evidence:** `TapOrbitInput._input()` processes screen touch globally, emits board taps without UI/overlay checks, and can rotate the camera from a touch drag that began on a control (`scripts/input/tap_orbit_input.gd:44-52,108-161`). HUD overlays rely on GUI `mouse_filter` (`scripts/ui/hud.gd:410,485,628`).

**Work:** Determine gesture ownership at press-down. Route Control-origin gestures to the HUD; route board-origin gestures to the board/camera; suppress board input under modal overlays. Accumulate drag movement while the tap candidate is pending.

**Acceptance checks:**
- Touch every button, close control, level tile, and modal background while cubes are underneath; board count must not change unless a board cube was the gesture owner.
- A touch on each control emits its intended action exactly once.
- A drag beginning on a button never orbits the camera.
- A drag beginning on open board area rotates from the accumulated movement without a delayed jump; a stationary tap still hits its original press point.

**Verification:** Automated input-routing tests plus a Samsung/Android manual check before release.

### 2. Keep arrow information readable in every supported camera state

**Evidence:** Badge is top-mounted (`scripts/game/cube_view.gd:113-159`) while camera pitch reaches ±89° (`scripts/camera/orbit_camera.gd:14-15`), and tests intentionally orbit underneath (`tests/test_gestures.gd:102-111`).

**Work:** Choose a supported view contract: either constrain pitch to preserve the top cue, or add a second cue that stays on the cube and remains legible from below. Verify direction and movement together; do not make the arrow rotate independently from the exit rule.

**Acceptance checks:** For all four horizontal exit directions, rendered arrow direction matches exit motion across representative yaw/pitch angles and is still readable when cubes overlap in depth.

**Verification:** Rendered orientation tests and human review on device.

### 3. Validate the intended challenge with players before changing the rule set

**Evidence:** `PuzzleGrid` only deletes occupancy; legal moves cannot add blockers. There is no failure state. The campaign builder avoids cycles. Thus wrong legal ordering cannot strand a board.

**Work:** Playtest representative early, middle, and late levels with new and experienced puzzle players. Observe whether they predict paths, rotate to inspect, or tap until a clear cube is revealed. Capture time-to-first-move, blocked taps, completion time, camera turns, and perceived difficulty.

**Decision gate:** Keep the safe, relaxed untangle loop if players enjoy it. If players want more planning, create a small authored challenge track with intentional choice pressure and test it before changing the main campaign.

**Verification:** Human playtest required; automation can validate rules but not interest.

## P2 — Medium

### 4. Rework difficulty labels and catalog analytics

**Evidence:** 42/99 adjacent structural scores fall. The chapter average increases but resets are visible at levels 40→41 (0.781→0.673), 52→53 (0.784→0.686), and 60→61 (0.806→0.748). Existing test checks only rising chapter averages (`tests/test_campaign.gd:61-68`).

**Work:** Calibrate score weights against playtest results. Track per-level choice profiles and closest-shape similarity; separate nearest-blocker dependency edges from every occupied cell on the ray. Avoid presenting proxy labels as proven difficulty until calibrated.

**Verification:** Unit tests for metric calculation; playtest ratings and solve-time correlation for calibration.

### 5. Improve first-run teaching and opening input readiness

**Evidence:** The first-level HUD supplies one persistent sentence; no visual rule demonstration exists (`scripts/ui/hud.gd:392-404`). Colliders are active while staggered cubes are still tiny (`scripts/game/board.gd:30-39`; `scripts/game/cube_view.gd:207-215`).

**Work:** Add one skippable tutorial beat and make visible readiness agree with selection readiness. Keep the rest of campaign uninterrupted.

**Verification:** Automated state/skip/input tests plus first-time-player comprehension testing.

### 6. Make HUD overlays adapt to compact landscape and safe areas

**Evidence:** Selector min size 880×570, journal 720×540, base viewport 1280×720, fixed landscape, no safe-area adaptation found (`scripts/ui/hud.gd:502,645-696`; `project.godot:18-22`).

**Work:** Use device safe-area/view dimensions, switch selector layout at narrow widths, and verify scroll/close behavior with larger text.

**Verification:** Automated layout probes at multiple aspect ratios, then physical-device checks.

### 7. Restore alternate-input and accessibility affordances

**Evidence:** HUD buttons set `FOCUS_NONE`; no reduced-motion setting is present (`scripts/ui/hud.gd` button setup; `scripts/game/cube_view.gd` animation methods).

**Work:** Add visible focus states and test keyboard/gamepad/Android accessibility. Add reduced motion only if the interaction design can preserve clear feedback without the animation.

**Verification:** Automated focus/state tests and accessibility-service review on device.

## P3 — Low / maintenance

### 8. Add save schema versioning before future format changes

**Evidence:** Saves are local `ConfigFile` data at `user://progress.cfg` with no schema version (`scripts/core/save_manager.gd:5-19,136-148`).

**Work:** Add a version key and migration tests before altering persisted fields. Do not reset existing player records during a migration.

### 9. Tune transitions and motion after primary usability is stable

**Evidence:** Level rebuilds are immediate; intro/completion use overshoot easing; no motion preference exists. Current discomfort or abruptness is unknown.

**Work:** Evaluate on-device timing and add only motion that clarifies state. Respect a future reduced-motion option.

## Top three improvements by expected player value

1. **Correct touch ownership and make drags responsive.** Prevent hidden board actions under UI and reduce ignored camera movement.
2. **Keep direction cues readable while the player orbits.** The arrow is the core rule display; unavailable arrows undermine the entire move decision.
3. **Playtest strategic depth and difficulty, then revise content selectively.** Use human evidence to decide whether the current gentle “untangle” loop is the intended product or whether a distinct challenge track is warranted.

## Test status for this roadmap

No tests were executed during the audit. Existing `build/qa-core.txt`, `qa-smoke.txt`, `qa-gestures.txt`, and `qa-taps.txt` are prior QA records; they report passing results but do not cover the P1 UI/touch ownership and under-camera arrow visibility concerns above.
