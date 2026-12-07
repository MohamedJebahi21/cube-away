# Implementation Status

Status reflects source inspection and checks run through 2026-12-07. Earlier export and device notes are historical; the line-arrow renderer has desktop runtime/capture checks, while Android interaction still needs device verification. Viewport checks do not replace physical-device evidence. “Verified” applies only to the specific behavior and check stated here.

| Feature | Status | Evidence and limit |
|---|---|---|
| Density-aware touch threshold | **Implemented in source; runtime verification pending** | `TouchMetrics.drag_threshold()` converts an 8 dp target using screen DPI and viewport dimensions, with a 12 viewport-unit fallback. Used by campaign and Arrow Hunt input. |
| Keyboard/controller focus and alternate moves | **Implemented in source; device/accessibility verification pending** | UI controls are focusable with visible focus styles; modal focus is moved and restored; both modes offer a clear-move action. This does not demonstrate Android TalkBack semantics. |
| Shared UI palette | **Implemented in source** | `scripts/ui/ui_palette.gd` provides semantic constants and is explicitly preloaded by consumers. Some specialized colors remain local. |
| Idle camera processing | **Implemented in source; profiling pending** | Campaign and Arrow Hunt camera smoothing stop processing after settling and wake on relevant input. Android frame time, memory and thermals are unmeasured. |
| Android identity and debug export | **Verified by debug export** | Both Android presets use title `Exit Vector` and ID `com.mohamedjebahi.exitvector`. Godot exported `build/exit-vector-debug.apk`; `aapt2` confirmed ID, label, min API 24, target API 36, and vibration permission. No signed AAB was created. |
| Arrow Hunt run resume | **Implemented and tested** | Version 2 active snapshots store level, removed IDs, move count, mode, and daily date. Old single-tile snapshots are discarded while stars and unlocked levels remain. Wrong-date daily runs do not resume. The progress schema stays at version 1; physical pause/kill testing remains open. |
| Arrow Hunt line data, rules, cube generation, rendering, movement, picking, and hints | **Implemented in source; Android touch validation pending** | `LineArrow` validates tail-to-head orthogonal paths, `ArrowHuntGrid` indexes every body cell, and seeded 4×4–10×10 cube face paths are replayed by the solver. The white cube and pale-blue presentation draw near-black bent paths. Clear taps animate the whole line off the face; blocked taps advance, turn red, and bounce back. Per-cell hit boxes map to the line and ray selection prefers the nearest visible hit. Hint pulses the full free line in gold. Challenge displays moves left; Zen displays moves used. Physical touch and Android validation remain open. |
| Stable user-data directory | **Implemented and tested** | `exit_vector` is configured as the custom user directory; a save from the prior project-name directory is imported if present. The migration helper test preserves unlock data. |
| Portrait overlay layout | **Passed viewport checks** | Level selector and player journal remain in the viewport at 720×1280, 1080×2400, and 1440×3200. Device-specific safe-area insets still need physical-device validation. |
| Release exporter | **Prepared; signed artifact not created** | `scripts/release/export_release.py` stages signing values in a temporary project copy. Release fields are blank; a private upload key and signed AAB are not available in this checkout. |
| Policy link | **UI implemented; release data missing** | Home menu reads `application/config/privacy_policy_url` and enables the link only for HTTPS. The setting remains blank pending a finalized public policy. |

**Current verification note:** On 2026-12-07, Godot 4.7.2 passed `tests/run_tests.gd` after the line-arrow regression suite was expanded and the suite was rerun after the capture-harness update. It validates and solver-checks 300 seeds in each of four progression bands (1,200 generated samples), checks blocked/free rules, snake length and order, every body-cell hit box, mode-specific move counters, the full hint mesh, and legacy run discard while retaining stars/unlocks with schema version 1. `tests/test_scene_integrity.gd` passed after the preceding HUD and hint update; the scene check does not simulate an in-game tap or hint pulse. The desktop capture harness was rerun after the line-arrow migration: 39 images at 720×1280, 1080×2400, and 1440×3200 plus 720×720 board crops for levels 1, 12, 27, and 36. The diagnostic cell sizes range from 47.7 px minimum at 720×1280 on levels 27 and 36 to 195.2 px at 1440 wide on level 1; these are not touch-target measurements. The capture process exited successfully but logs the known SubViewport resize and shutdown resource-leak diagnostics. The earlier Android debug APK export is historical; no signed AAB or current Android device verification was produced.
| Cardinal direction data and exit-ray rule | **Fully implemented** | `PuzzleGrid` tests cover directions, first blocker, fixed bounds, off-axis cells, empty cells, and removal result. Campaign gameplay only allows X/Z exits. |
| Successful cube removal | **Fully implemented** | Grid commit, board signal, count update, fly-out; smoke and 300-tap stress tests verify accounting. |
| Blocked movement response | **Fully implemented** | Safe distance to first blocker, 0.22 s slide, 0.22 s red arrow hold, 0.24 s return, exact-position and arrow-material tests; physically exercised on Samsung with unchanged count. |
| Duplicate blocked animation prevention | **Fully implemented per selected cube** | `_blocked_active` ignores a second request to that same view; automated test confirms the guard. Another cube is not globally locked during this animation. |
| Opaque/matte cube body | **Fully implemented** | Body material properties are explicitly set; the runtime stress test checks transparency, metallic, roughness, specular mode and restored color, including during blocked feedback. Android screenshots show solid surfaces. |
| Bottom-row ray selection from below | **Automated ray-pick only** | `test_tap_stress.gd` places the camera at +75° directly and checks a bottom-row center. Normal gesture controls clamp pitch to -82°…-8°, so players cannot reach that underside camera angle. |
| Camera orbit/zoom/recenter | **Implemented with bounded tilt** | Yaw is continuous through full horizontal turns. Gesture pitch is limited to -82°…-8°; roll and under-board views are not user-accessible. Gesture tests cover configured limits and zoom. Current APK still needs device drag verification. |
| Directional cues | **Top-face arrows only** | The hybrid side-label/fallback-cue prototype was removed from current source on 2026-12-06. The 2026-12-02 screenshots and measurements below describe that historical prototype only and are not evidence for current builds. |
| 100-level catalog and level validity | **Fully implemented** | `TestCampaign` validates all 100, uniqueness, increasing cube count, initial free set, and greedy solver completion. Generated levels rotate through ten structural motifs; chapter difficulty and solver checks pass. |
| Difficulty progression | **Implemented with a proxy** | Labels now derive from solver metrics; human playtesting is still needed to calibrate perceived difficulty. |
| Arrow type variants | **Implemented and solver-tested; phone visual review pending** | Standard, wrap, and double-ended arrows have separate model rules in `ArrowHuntGrid`, generated unlock thresholds, distinct meshes, and one-time persisted explanations. Tests cover edge transfer, adjacent-face blocking, secondary/primary direction choice, generation around levels 40/80, and solver completion. |
| Optional daily challenge | **Implemented and tested in current run** | Arrow Hunt uses the UTC `YYYYMMDD` date as its deterministic seed and a fixed medium template independent of campaign levels. Daily completion, cleared-arrow total, and consecutive-day streak persist locally. The completion screen copies spoiler-free text with the streak; current-date, idempotency, generation, and live scene/HUD checks pass. No timer, lives, online account, or ad gate. |
| Achievements and personal stats | **Implemented locally** | Unique campaign clears, total clears, cubes removed, daily completions, and six milestone badges persist in `user://progress.cfg`. |
| Level selection and unlocks | **Fully implemented** | HUD selector states and smoke-test checks; persisted indices are clamped. |
| Persistence | **Implemented for campaign indices and settings** | Tests read back and clamp campaign values and verify sound, haptics, reduced motion, high-contrast palette, large text, and tutorial completion settings. Saves record `meta/schema_version` (currently 1), write through a temporary file, keep the previous file as `.bak`, and recover from an unreadable primary file. Partial cube layouts, camera view, and cloud backup are not persisted. |
| UI / UX | **Partially implemented** | Main HUD, first-run tutorial, directional hints, selector, completion panel, progress, portrait layout, reduced motion, and persistent color-blind/large-text options exist. Safe areas and screen-reader semantics still need review. |
| Body material shading | **Implemented** | Cubes retain opaque, nonreflective materials with per-pixel face lighting and a slightly stronger bevel for depth cues. |
| Intro/hover/removal/blocked/completion animation | **Fully implemented** | Code values and blocked response tested; a phone screenshot from an earlier build captured a red state and normal return. No loading transition; menu visibility changes are immediate. |
| Audio synthesis | **Implemented; device quality unverified** | Generated 16-bit PCM and player calls exist. No recorded listening test or audio-focus/background test is available. |
| Haptic feedback | **Implemented; hardware feel unverified** | Uses `Input.vibrate_handheld()` behind toggle on mobile. Intensity/timing was not measured on Samsung. |
| Sky shader | **Implemented** | Procedural orbital bands and sparse stars use one fixed cool palette for every level; the values tween in over 0.48 s when a level loads. Android visual preview remains pending. |
| Ad monetization | **Not implemented; fail-closed** | `AdManager.ads_enabled` defaults false. Disabled ads grant hints directly; enabled rewarded requests remain pending because no real provider callback is connected. Keep disabled until a consent-aware provider is integrated. |
| Release signing / store readiness | **Partially prepared; not release-ready** | Launcher and store artwork are present and wired into both Android presets. The AAB preset remains unsigned with blank release credentials; no signed AAB, final screenshots, or Play declarations are complete. See `docs/FINAL_TECHNICAL_REPORT.md`. |
| Android build | **Current debug APK exported** | `build/exit-vector-debug.apk` exported on 2026-12-06. `aapt2` confirmed the new application ID/name, API 24 minimum, API 36 target, and vibration permission. Not installed or tested on a phone. |
| Large-level performance | **Partially measured** | Latest isolated profile at level 100 reports 969 board nodes, 363 mesh instances, and 121 cubes. Desktop visual capture measured 5.78 ms mean full-board refresh for hybrid cues versus 0.002 ms baseline and 665 versus 623 mean 3D draw calls; this is not a mobile benchmark. Android frame time, memory, battery, thermal, and long-session performance remain unverified. |
| Accessibility / localization | **Partially implemented / unverified** | Reduced motion, a color-friendly cube palette, and larger text are saved and applied on the home menu, campaign HUD, and Arrow Hunt HUD. The shared UI palette now covers the menu, and touch metrics convert 48 dp targets plus Android safe-area insets to viewport units. Localization, TalkBack, and physical-device layout/text scaling still need review. |
| Debug performance checks | **Debug-only, opt-in** | Debug builds expose a `PERF: OFF` toggle; the metrics stay hidden and are not sampled until enabled. Release builds omit the control. Headless structural profile remains available. Current source still needs measurement on a physical Android device. |

## Test inventory

- `tests/run_tests.gd`: covers puzzle rules, Classic Blocks level clearability, Arrow Hunt shape and generated-level validity, special-arrow rules, progression, scoring, player records, schema/backup/corrupt-save durability, legacy save migration, and in-progress run snapshots.
- `tests/smoke_gameplay.gd`: current run passed on 2026-12-02. It verifies the first-run tutorial and replay, accessibility controls and persistence, directional hint text, journal/daily return and sharing, selector and modal input ownership, raycasts, blocked and successful actions, cube-removal accounting, and completion.
- `tests/test_gestures.gd`: current run passed on 2026-12-02. It covers mouse/native touch routing, drag, pinch, jitter, reset, supported pitch limits, arrow vectors, and bounded zoom limits.
- `tests/test_tap_stress.gd`: 300 taps, 82 removals, 8 clears on the current run. It also verifies underside blocked feedback, safe blocker distance, blocker immobility, exact return, the red arrow override and its restoration, and body material properties during and after blocked feedback.
- `tests/test_indicator_prototype.gd`: updated on 2026-12-06 to assert that cue switching is absent and the performance overlay is debug-only and off by default. The older 2026-12-02 Level 1/83/100 cue sweep and Level 100 captures are retained as historical prototype evidence only; the capture script now reports that the hybrid-cue experiment is retired.
- `tests/performance_profile.gd`: reports level-build timings and board node/mesh/collider counts with isolated test storage. Latest Level 100 profile reports 969 board nodes, 363 mesh instances, and 121 cubes. Use the in-game debug monitor on Android for render and frame measurements.
- Android on-device: a prior APK was installed and launched; a blocked cube turned red, HUD warned, count stayed `35 / 35`, and the cube returned to its initial pose. This is historical evidence for an earlier build. Current source changes, including the room-shell camera fix, have not been verified on a physical phone.

## Known discrepancies in existing documentation/comments

Some older audit text predates the current source. Existing comments in `Directions` describe camera-projected badge helpers, but current `CubeView` uses fixed `badge_yaw()`. This knowledge base follows current executable source and tests.

## Follow-up implementation (2026-12-06)

Source changes and automated checks added after the 2026-12-06 audit. No item
below has been re-verified on a physical Android device.

| Area | State | Evidence and limit |
|---|---|---|
| Cube-removal effect pool | **Fixed** | `Board._clear_views()` previously freed the `RemovalEffectPool` on the first level build, so the burst particles never played. It now frees only `CubeView` children. Verified with a probe (pool valid, removal emits one burst) and the smoke suite. |
| Save recovery with a missing primary | **Fixed** | A process kill between backup rotation and the temporary rename leaves no primary and an intact `.bak`; the loader now recovers from it instead of resetting. `TestSaveDurability` covers the interruption case. |
| Save schema migration | **Implemented in source** | `meta/schema_version` is read on load. Legacy (version 0) saves keep their data and are stamped on the next save; a save from a newer build is left untouched and warned about. |
| Android auto-backup | **Enabled in both presets** | `user_data_backup/allow=true`, so platform backup can restore local progress. The Play Data safety declaration must match this. |
| Daily streak | **Implemented locally** | `daily_streak` and `daily_streak_date` update on the first daily clear of a date; a missed day restarts at one. The 7-day milestone, journal line and share text use it. |
| Master volume and audio focus | **Implemented in source** | Four volume steps in the accessibility sheet, persisted as `settings/master_volume`, applied to the Master bus. Cues stop on `APPLICATION_PAUSED` / `FOCUS_OUT`. There is still no music. |
| Leave-level confirmation | **Implemented in source** | Back during a campaign level opens a confirm panel instead of silently discarding the board; daily and multi-face modes still return directly. Not device-verified. |
| Zen star award | **Fixed** | Zen clears award one star instead of three, so skins still require Challenge-mode clears. |
| First-move guidance | **Implemented in source** | Closing the first-run tutorial on campaign level 1 triggers the existing hint pulse and copy instead of leaving the player to guess. |
| Reduced-motion coverage | **Extended** | The sky colour tween is skipped when reduced motion is on, in addition to the existing animation and particle gates. |
| Home-menu accessibility | **Improved** | Progress labels use the body colour instead of the accent, compact layouts keep the bottom controls on screen at 360×640, and disabled policy/privacy styling is legible. |
| Layout guardrail | **Implemented and passed** | `tests/test_scene_integrity.gd` loads every script and scene, checks all entry scenes at 360×640, 720×1280, 1080×2400, 1440×3200 and 1280×720, and opens the Classic level selector/journal at the three larger portrait sizes. |
| CI | **Added** | `.github/workflows/godot-tests.yml` runs the unit, smoke, gesture, tap-stress and scene-integrity checks on push and pull request. It has not been executed on GitHub yet. |
| Release preflight | **Added** | `python scripts/release/preflight.py` reports repository-side blockers. It currently fails only on the missing public privacy policy URL. |
| Localization | **Foundation only** | `scripts/release/ui_strings_report.py` inventories 124 UI strings into `build/ui_strings.csv`; see `docs/LOCALIZATION.md`. No locale is translated. |

## Arrow Hunt line-arrow rendering (2026-12-07)

The fifth line-arrow migration step adds `scripts/visuals/line_arrow_mesh.gd` and
updates `ArrowHuntRenderer`/`scenes/arrow_hunt.tscn`: 0.30-cell near-black
strokes, rounded bends, square tails, triangular heads, a small-bevel white
cube, neutral lighting with AgX tonemapping, and a `#DCEBF8` background. The
sixth step animates clear lines along their bent paths and gives blocked lines a
red advance-and-bounce response. The data suite checks fractional snake motion
and moving mesh bounds. Desktop checks do not verify Android performance or
haptic feel. Classic source was not changed.
