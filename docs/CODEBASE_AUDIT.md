# Cube Away Codebase Audit

> Historical snapshot dated 2026-11-30. Use [the current AI architecture guide](AI_TOOL_GUIDE.md) and [implementation status](game-documentation/IMPLEMENTATION_STATUS.md) for current source. Findings and test evidence here were not rerun against later edits.

**Audit date:** 2026-11-30  
**Scope:** Godot 4.7.2 source, campaign generation, puzzle rules, HUD, persistence, and automated tests. No Android device or emulator was available.

## Summary

The campaign now contains 100 levels in five chapters. The original five layouts are preserved; the remaining 95 use deterministic connected-shape recipes. Each level was validated, checked for a unique layout and exit set, and cleared with the puzzle solver. The level selector, unlock state, chapter completion messaging, camera framing, and persisted preferences are wired into the game.

The arrow-to-flight mismatch was in the top-face badge projection. Cube removal already used the correct exit vector, but the badge solved its screen direction with camera-axis dot products that ignore perspective. It now derives the arrow yaw from projected exit, X, and Z vectors at the badge’s screen position.

## Findings

### P1 — Release configuration is incomplete

The Android release preset now uses Gradle, but it has no production keystore or launcher icons configured, and a signed release AAB has not been built. Install the Gradle build template, configure release credentials outside version control, supply final icons, export and inspect the AAB, and test it on target devices before publication.

### P2 — Device and accessibility review remain

The game is landscape-only. Automated desktop scene checks pass, but notch safe areas, touch accuracy, small-screen scaling, audio focus, and haptics have not been checked on hardware. Screen-reader labels, text scaling, and a reduced-motion option are also not implemented.

### P2 — Monetization adapter is a stub

`AdManager` has no provider calls; the rewarded callback can report completion without presenting an ad. It is disabled by default and should not be enabled or described as a live ad integration until a provider is integrated and tested.

### P3 — Save schema has no version field

Progress and preferences are local configuration data. Current loading validates values and campaign bounds, but future format changes should include a migration version.

## Confirmed strengths

- Puzzle rules are deterministic and independent of scene presentation. A blocked removal leaves the state unchanged; a successful removal commits before animation.
- Every level has a nontrivial starting set of clear cubes and solver-clears completely. Results and per-level cube, free-cube, and greedy-wave counts are listed in [LEVEL_CATALOG.md](LEVEL_CATALOG.md).
- Arrow direction and movement share `GridCube.exit_vector()`. The badge now accounts for perspective at each cube’s position, and tests cover all six directions and multiple camera angles.
- The generated campaign has a strictly increasing cube-count progression from 10 to 121, five stated motifs, fixed layouts, and no runtime randomness.
- Meshes and badge materials are shared or cached. The game remains small enough for the current target, though performance still needs device measurement.

## Changes in this pass

- Added a five-chapter 100-level campaign and level selector with current, completed, available, and locked states.
- Added progression persistence and chapter-completion messaging, while preserving the existing five authored levels.
- Added automatic camera framing for level bounds.
- Corrected perspective-aware arrow orientation; the removed cube continues to fly using the same exit vector as the arrow’s puzzle rule.
- Fixed the Godot parse error in camera framing (`sinf()` to `sin()`).
- Added campaign uniqueness, progression, initial-state, and greedy-solvability assertions; documented measured metrics for all 100 levels.
- Made tap-stress input dispatch deterministic in headless automation by sending synthetic events directly to `TapOrbitInput`. Gesture classification remains separately covered by `test_gestures.gd`.

## Verification

Executed with Godot 4.7.2 in a temporary project copy with isolated save data:

- `tests/run_tests.gd` — passed, including all 100 campaign levels and all six arrow directions at five camera yaws.
- `tests/smoke_gameplay.gd` — passed scene construction, raycast, removal, and completion overlay.
- `tests/test_gestures.gd` — passed tap/drag, hover, pinch, and reset behavior.
- `tests/test_tap_stress.gd` — passed 300 deterministic classifier-to-board taps and accounting checks. Native OS event injection still needs a device/emulator check.
- Android APK debug export — succeeded from the final source; package `com.cubeaway.game`, min SDK 24, target SDK 36. The verified APK is at `build/cube-away-debug-campaign.apk`; the existing project APK was not overwritten.
- `git diff --check` — passed; only Git's expected LF-to-CRLF conversion notices remain on edited text files.

Release AAB export and device testing have not been completed. Existing user save data and the pre-existing debug APK were not touched.

## Release checklist

1. Configure protected release signing and final launcher icons.
2. Export and inspect a signed AAB with the intended SDK/JDK/Gradle versions.
3. Test touch, notch-safe layout, audio, haptics, background/resume, and performance on representative Android devices.
4. Review screen-reader support, text scaling, reduced motion, and Play Console declarations.
5. Keep the ad adapter disabled until its actual behavior and consent flow exist.
