# Cube Away — UX and Visual Audit

**Audit:** Phase 1 — independent gameplay and level quality  
**Date:** 2026-12-01  
**Scope:** HUD, controls, camera, materials, scenes, and visual-related code. No screenshot or Android build was rendered during this audit, so appearance scores are provisional and risks needing device validation are labeled.

## Summary

The visual language is coherent in source: ink-colored panels, warm brass accents, mineral cube colors, opaque low-specular materials, and a procedural orbital sky. Input feedback and core HUD states are implemented. The largest quality gap is not color polish; it is ensuring that the primary direction cue and touch controls remain dependable across camera angles, overlays, and phone sizes.

## Code-based quality scorecard

These scores reflect inspectable implementation and the absence of a current rendered/device review. They are not a WCAG certification.

| Dimension | Score / 4 | Finding |
| --- | ---: | --- |
| Accessibility | 1 | HUD buttons set `FOCUS_NONE`; no screen-reader/reduced-motion review is recorded. Visible button text exists, but accessible operation is unverified. |
| Performance | 2 | Shared meshes/materials and reduced mesh count help. The headless level-100 profile still has 363 mesh instances and 121 colliders; Android frame-time, memory, and thermal data are unavailable. |
| Responsive layout | 1 | Landscape is fixed, while selector and journal use large fixed minimum sizes and there is no explicit safe-area adaptation. Compact-device behavior is unverified. |
| Theming | 3 | Ink/jade/brass/terracotta colors are consistent, but the palette is hard-coded in several scripts instead of centralized as a theme resource. |
| Anti-patterns | 3* | No obvious generic web dashboard patterns are evident in the game UI source. *Provisional: no rendered screenshots were inspected, so visual anti-patterns cannot be fully judged.* |
| **Total** | **10 / 20** | **Acceptable; improve input/accessibility and small-screen resilience before release.** |

## Findings

### [P1] HUD controls and board share native touch ownership

**Location:** `scripts/input/tap_orbit_input.gd:44-52,108-161`; overlay roots in `scripts/ui/hud.gd:410,485,628`  
**Evidence:** Native touch is processed in `_input()` without checking UI hit-testing or overlay visibility. The overlays' `MOUSE_FILTER_STOP` affects GUI propagation but does not prevent the earlier touch callback from emitting a board tap.  
**Impact:** Taps on level, journal, close, replay, or completion controls can also be interpreted as board input; drags starting over UI can orbit the camera.  
**Recommendation:** Define touch ownership at gesture start, route Control-origin gestures only to the UI, and suspend board gestures while modal overlays are visible.  
**Automated verification:** Dispatch screen-touch sequences over each control and overlay; assert exactly one UI action and no board/camera change.  
**Device verification:** Confirm with native touch and Godot touch-to-mouse emulation on Android.

### [P1] Top-face arrows are not available at the underside camera angle

**Location:** `scripts/game/cube_view.gd:113-159`; `scripts/camera/orbit_camera.gd:14-15`; `tests/test_gestures.gd:102-111`  
**Evidence:** The arrow disc is on the top face; camera pitch can pass above and below the board.  
**Impact:** The game permits a viewpoint where its primary instruction cue is occluded. A player can see/select a cube but cannot read its exit direction.  
**Recommendation:** Preserve the broad orbit if desired, but supply a direction cue that remains attached and readable from the supported view range, or define a supported pitch range that keeps the arrow face visible.  
**Automated verification:** Render a camera-pitch/yaw matrix and compare visible arrow direction against the cube's `exit_vector()`.  
**Device verification:** Needed for readability and contrast on the phone screen.

### [P2] Camera drag threshold is 90 px and early movement is discarded

**Location:** `scripts/input/tap_orbit_input.gd:19-20,142-161`; `tests/test_gestures.gd:153-182`  
**Evidence:** Touch is considered a tap until displacement exceeds 90 px. While below that threshold, drag deltas are not accumulated; after crossing it, only the current event delta is applied to the camera. The tests check a 70 px path still taps and a one-step 130 px path orbits, but not a gradual drag.  
**Impact:** Small/slow drags can feel unresponsive and the camera can begin moving late with a jump. The large tolerance can also classify a long drift as a tap on its original cube.  
**Recommendation:** Use a smaller configurable slop, accumulate pending deltas, and apply them once drag intent is clear.  
**Automated verification:** Yes, including gradual, slow, just-under/over-threshold sequences.  
**Device verification:** Required to tune screen-density and finger feel.

### [P2] Opening animation exposes full colliders before cubes are visible

**Location:** `scripts/game/board.gd:30-39`; `scripts/game/cube_view.gd:207-215`  
**Evidence:** The entrance scales only the visual child; the `StaticBody3D` collider remains full-size and active. Large boards stagger arrivals for up to 0.85 seconds before each 0.30-second scale animation.  
**Impact:** A player can tap a cube while its visible mesh is still tiny, creating an unexpected blocked response or removal.  
**Recommendation:** Lock selection until the entrance finishes or shorten the stagger and expose the board only after it is ready.  
**Automated verification:** Yes, with early-tap tests during the intro.

### [P2] Fixed overlay dimensions risk clipping on compact landscape screens

**Location:** `scripts/ui/hud.gd:244-400,481-579,624-701`; `project.godot:18-22`  
**Evidence:** Base viewport is 1280×720 and landscape is forced. Level selector minimum panel is 880×570 with an 820×320 scroll region; journal minimum is 720×540. There is no visible code path for querying display safe areas or reducing columns/padding at narrow widths.  
**Impact:** At a short or narrow landscape viewport, the selector/journal can consume nearly all available space or extend beyond it, making close/level controls hard to reach. Notch/cutout overlap is possible.  
**Recommendation:** Use available viewport/safe-area bounds to choose a compact layout, reduce tab columns or use horizontal chapter navigation, and make panel content vertically scrollable. Keep primary touch controls at least 48 dp where practical.  
**Automated verification:** Run UI layout checks at several aspect ratios and simulate safe-area insets.  
**Device verification:** Required for actual cutouts, gesture bars, text scaling, and usable touch dimensions.

### [P2] Keyboard/controller focus and assistive access are disabled on controls

**Location:** `scripts/ui/hud.gd:293-304,357-384,460-474,521,548,667,685,748`  
**Evidence:** Buttons repeatedly set `focus_mode = Control.FOCUS_NONE`. No screen-reader labels, reduced-motion setting, or accessibility review is documented.  
**Impact:** Keyboard/gamepad focus cannot navigate the UI; accessibility service behavior is unknown. This limits alternate input and makes the app harder to use for players who need larger or non-visual controls.  
**Recommendation:** Preserve a visible focus path for keyboard/gamepad users and test the controls with Android accessibility services. Add a reduced-motion option if motion proves uncomfortable.  
**Automated verification:** Test focus order and state changes; source can also assert important controls have labels.  
**Human/device verification:** Required for screen reader, switch access, and motion comfort.

### [P2] First-level instruction relies on one line of text

**Location:** `scripts/ui/hud.gd:392-404`  
**Evidence:** The single instruction says “Follow an arrow to an open edge to clear a cube.”  
**Impact:** It does not demonstrate the straight-ray rule, explain blocked feedback, or show that the board can be rotated.  
**Recommendation:** Teach one clear move and one blocked move in a short optional first-level sequence.  
**Automated verification:** Validate tutorial state and skip/continue controls.  
**Human verification:** Required to confirm understanding without slowing returning players.

### [P3] Motion cannot be reduced

**Location:** `scripts/game/cube_view.gd:207-215,284-308`; `scripts/ui/hud.gd:98-115,172-242`  
**Evidence:** Intro, hover, fly-out, counter/progress, and completion motions are always active; no reduced-motion preference exists. Intro and completion use `TRANS_BACK` overshoot.  
**Impact:** This may be uncomfortable to some players and makes repeated board restarts more animated than necessary. No discomfort report or device test is available.  
**Recommendation:** Consider a reduced-motion setting after testing whether the current movement causes discomfort; replace unnecessary overshoot with a shorter, restrained easing.  
**Automated verification:** Assert the setting bypasses/shortens motion while preserving state.  
**Human verification:** Required for perceived comfort.

## Positive visual and interaction practices

- Opaque body materials explicitly disable transparency, metallic response, specular, emission, and rim light (`scripts/game/cube_view.gd:94-111`).
- Arrow badge has a high-contrast light disc and dark arrow; the arrow shaft/head are a single mesh surface (`scripts/game/cube_view.gd:113-205`).
- Blocked moves reuse the logical blocker position rather than estimating the collision from presentation (`scripts/game/board.gd:80-89`).
- Background color changes with the labeled difficulty and uses a short tween (`scripts/game/game_manager.gd:104-153`). This is cohesive, but because the difficulty score is not human-calibrated, the background may imply more reliable difficulty levels than the catalog can support.
- Main controls use 44–52 logical pixel minimums, with text labels; this is a useful base, but physical dp sizing is not confirmed (`scripts/ui/hud.gd:299-390`).

## Unknowns

No Android screenshot or rendered build was inspected during this audit. Therefore current text contrast in motion, arrow visibility threshold, safe-area fit, frame rate, GPU cost, and actual button target sizes are not verified. The existing headless profile is not visual or device performance evidence.
