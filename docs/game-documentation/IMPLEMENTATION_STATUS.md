# Implementation Status

Status reflects current source and recorded QA, plus local Android/store preparation through 2026-12-01. Historic device evidence is identified separately; this report is not release-candidate device validation. “Verified” means the specific behavior below was exercised; it does not imply exhaustive device certification.

| Feature | Status | Evidence and limit |
|---|---|---|
| Cardinal direction data and exit-ray rule | **Fully implemented** | `PuzzleGrid` tests cover directions, first blocker, fixed bounds, off-axis cells, empty cells, and removal result. Campaign gameplay only allows X/Z exits. |
| Successful cube removal | **Fully implemented** | Grid commit, board signal, count update, fly-out; smoke and 300-tap stress tests verify accounting. |
| Blocked movement response | **Fully implemented** | Safe distance to first blocker, 0.22 s slide, 0.22 s red hold, 0.24 s return, exact-position/material tests; physically exercised on Samsung with unchanged count. |
| Duplicate blocked animation prevention | **Fully implemented per selected cube** | `_blocked_active` ignores a second request to that same view; automated test confirms the guard. Another cube is not globally locked during this animation. |
| Opaque/non-reflective cube body | **Fully implemented** | Body material properties are explicitly set; runtime test checks transparency, metallic, specular and restored color. Android screenshots show solid surfaces. |
| Bottom-row ray selection from below | **Fully implemented in automated test** | `test_tap_stress.gd` sets camera to +75° and checks raycast center of a bottom-row cell. Manual phone screenshot confirmed under-board view on earlier install; this specific blocked tap test was automated at underside angle. |
| Camera orbit/zoom/recenter | **Fully implemented** | Gesture suite verifies yaw/pitch above and below, pinch, mouse wheel, recenter target. ADB viewing verified the 3D board on a Samsung; exhaustive drag precision/device-size testing remains open. |
| 100-level catalog and level validity | **Fully implemented** | `TestCampaign` validates all 100, uniqueness, increasing cube count, initial free set, and greedy solver completion. |
| Difficulty progression | **Implemented with a proxy** | Labels now derive from solver metrics; human playtesting is still needed to calibrate perceived difficulty. |
| Optional daily challenge | **Implemented** | A stable local-date puzzle is selected from unlocked levels, can be replayed, and returns to the saved campaign position. No timer, lives, online account, or ad gate. |
| Achievements and personal stats | **Implemented locally** | Unique campaign clears, total clears, cubes removed, daily completions, and six milestone badges persist in `user://progress.cfg`. |
| Level selection and unlocks | **Fully implemented** | HUD selector states and smoke-test checks; persisted indices are clamped. |
| Persistence | **Fully implemented for campaign indices and two toggles** | Campaign tests read back and clamp values. Partial cube layouts, camera view, and cloud backup are not persisted. Schema has no version migration. |
| UI / UX | **Partially implemented** | Main HUD, blocked/missed copy, selector, completion panel and progress use a unified ink-and-brass palette with visible keyboard focus. Safe areas, small screens, screen-reader semantics, and reduced-motion options still need review. |
| Body material shading | **Implemented** | Cubes retain opaque, nonreflective materials with per-pixel face lighting and a slightly stronger bevel for depth cues. |
| Intro/hover/removal/blocked/completion animation | **Fully implemented** | Code values and blocked response tested; phone screenshot captured red state and normal return. No loading transition; menu visibility changes are immediate. |
| Audio synthesis | **Implemented; device quality unverified** | Generated 16-bit PCM and player calls exist. No recorded listening test or audio-focus/background test is available. |
| Haptic feedback | **Implemented; hardware feel unverified** | Uses `Input.vibrate_handheld()` behind toggle on mobile. Intensity/timing was not measured on Samsung. |
| Sky shader and difficulty colors | **Implemented** | Procedural orbital bands and sparse stars accompany four warm difficulty palettes; palette shifts tween over 0.48 s. Android visual preview remains pending. |
| Ad monetization | **Not implemented** | `AdManager.ads_enabled` defaults false; provider functions are placeholders. Rewarded stub can emit completion without showing an ad if enabled with plugin. Do not enable as a production feature. |
| Release signing / store readiness | **Partially prepared; not release-ready** | Launcher and store artwork are present and wired into both Android presets. The AAB preset remains unsigned with blank release credentials; no signed AAB, final screenshots, or Play declarations are complete. See `docs/FINAL_TECHNICAL_REPORT.md`. |
| Android build | **Debug export verified; current artwork export pending** | `build/cube-away-debug.apk` was exported previously; its manifest has target API 36. That APK predates the launcher-art preset wiring. Android export previously fell back to build tools 35.0.1. |
| Large-level performance | **Partially measured** | Headless profile at level 100: 969 board nodes, 363 mesh instances, 121 static bodies, 121 colliders; level-template warm lookup about 0.17 ms on desktop. Android frame time, memory, battery, thermal, and long-session performance remain unverified. |
| Accessibility / localization | **Not implemented or unverified** | No localization catalog, screen-reader audit, text scaling, or reduced-motion setting was found. |

## Test inventory

- `tests/run_tests.gd`: `TestPuzzleGrid`, `TestLevel01`, `TestCampaign`, and `TestPlayerRecords`; all passed after current implementation.
- `tests/smoke_gameplay.gd`: opens the journal, starts the daily mode, confirms campaign position is preserved/restored, then verifies normal level tap/removal/completion behavior; passed.
- `tests/test_gestures.gd`: mouse/native touch tap, drag, pinch, jitter, camera range, reset; passed.
- `tests/test_tap_stress.gd`: actual scene/raycast/board path with deterministic synthetic classifier events; latest recorded run: 300 taps, 80 removals, 8 clears; passed. It also verifies underside blocked feedback, safe blocker distance, blocker immobility, exact return, red state, color restoration, and body material properties.
- `tests/performance_profile.gd`: reports level-build timings and board node/mesh/collider counts; run headless, so render metrics are structural only.
- `tests/smoke_gameplay.gd`: separately runs scene, journal/daily return, selector, raycast, blocked/successful actions, and completion checks.
- Android on-device: debug APK installed and launched; a blocked cube turned red, HUD warned, count stayed `35 / 35`, and the cube returned to its initial pose. This is one manual interaction on one Samsung model, not full compatibility testing.

## Known discrepancies in existing documentation/comments

Some existing README/audit text predates the current source. In particular, README describes tap thresholds as 10 px/350 ms, while current `TapOrbitInput` constants are 18 px/700 ms for mouse and 90 px/1200 ms for native touch. Existing comments in `Directions` describe camera-projected badge helpers, but current `CubeView` uses fixed `badge_yaw()`. This knowledge base follows current executable source and tests.
