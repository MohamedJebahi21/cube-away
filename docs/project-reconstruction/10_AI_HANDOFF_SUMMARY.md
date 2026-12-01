# Cube Away — Independent AI Handoff

This is a self-contained technical handoff written from the current checkout, not from earlier reports. Repository: `F:\My Own Games\cube away`; snapshot: 2026-12-01. Project files were not edited by the audit. The only repository additions are this `docs/project-reconstruction/` documentation set.

## 1. What the game is

Cube Away is a Godot 4.7.2, single-player 3D landscape puzzle. A player selects cubes whose top-face arrows encode a horizontal exit direction. A cube can leave only when its complete grid ray to the level boundary is free. Clearing all cubes completes the board. It is calm, deletion-only puzzle play: no clock, lives, move penalties or mandatory ads.

There is a 100-level campaign, five chapters, daily challenge reusing catalog levels, chapter level selector, completion/replay UI, journal, aggregate stats, six achievements, sound/haptics toggles and camera reset. Many expected commercial/mobile systems are absent or placeholders: no tutorial scene, no pause/menu flow, no real hint/ad/IAP/analytics/cloud save/music, and no production signing configuration.

## 2. Architecture

`project.godot` starts `scenes/main.tscn`. Main owns `GameManager`, `WorldEnvironment`, two directional lights, `Board`, `CameraRig/Camera3D`, `InputController`, and `HUD`. `GameManager` creates `AudioManager` and `AdManager` at runtime and connects signals.

Core data/rules:

- `Directions`: enum mapped to six unit grid vectors; valid campaign data disallows vertical exits.
- `GridCube`: id, cell, direction, palette index.
- `LevelDefinition`: inclusive 3D bounds, cube list and metadata; validates bounds/content/duplicate ids/cells/directions.
- `PuzzleGrid`: authoritative `Dictionary[Vector3i,GridCube]`; scene-free. Scans an exit ray to bounds and atomically erases a valid cube.
- `LevelCatalog` plus `CampaignLevelBuilder`: five authored layouts and 95 deterministic recipe levels. It computes metadata through `LevelMetrics` and returns copied templates.
- `Board`: bridges rule state to instantiated `CubeView`s; handles cell/world transforms, animations and signals.
- `GameManager`: central orchestrator for startup, input raycast, saves, campaign/daily flow, backgrounds, UI and feedback.
- `TapOrbitInput` and `OrbitCamera`: gesture classifier and smoothed orbital camera.
- `HUD`: most UI is dynamically generated in one script; no separate menu scene.
- `SaveManager`/`PlayerRecords`: local ConfigFile persistence and date/achievement calculations.

Source reading map is [architecture](02_ARCHITECTURE.md); key code: [game manager](../../scripts/game/game_manager.gd), [rules](../../scripts/core/puzzle_grid.gd), [builder](../../scripts/core/campaign_level_builder.gd), [HUD](../../scripts/ui/hud.gd).

## 3. Exact gameplay rule

For cube cell `c` and direction unit step `d`, scan `c+d`, `c+2d`, etc. while inside the fixed inclusive level bounds. First occupied cell blocks. Empty cells do not. When scan exits bounds, the move succeeds and occupancy erases `c`. No side-axis, diagonal or physics collision blocks. Removing a cube can free any ray that crossed it. Because the only logical mutation removes occupied cells, every initially solvable board clears under any sequence of currently legal removals; legal removals cannot create a deadlock.

The selected cube is found by a 500-unit camera physics ray against collision layer 1. Its collider's parent must be `CubeView`; manager reads its cell and asks `Board`, which asks `PuzzleGrid`. Physics selects the cube; it does not determine legal movement. Valid removal changes logical occupancy first, then disables collision and animates the view outward. Blocked selection leaves state untouched and gives red slide-return feedback.

## 4. Levels and difficulty

Chapters are 1–20 Getting Started, 21–40 Building Skills, 41–60 Advanced Thinking, 61–80 Expert Challenges, 81–100 Master Challenges. Generated dimensions are chapter-banded; count grows from 10 to 121. First five layouts are scripted; all 100 get deterministic horizontal exit assignment. Levels 6+ build connected shapes by deterministic frontier expansion and five motif scoring functions. Exits decrease a signed X/Z potential within each horizontal layer, making a clear order.

`LevelMetrics` computes starting choices, deletion waves/depth, occupied ray constraints, density, direction count, blocker fan-out, exposed faces, voids and solution-order lower-bound bits. The weighted score is a heuristic index, not observed human difficulty. Sharp adjacent label drops exist, including levels 22→23 (Hard→Medium), 40→41 (Hard→Medium), 52→53 (Hard→Medium), and 62→63 (Expert→Hard).

Current live source query and an isolated audit helper verified that all 100 catalog levels have zero `LevelDefinition.validate()` problems and clear via greedy legal removals. The full campaign test was not run because its last section changes the active user save. Full inventory and metrics are in [04_LEVELS_AND_PROGRESSION.md](04_LEVELS_AND_PROGRESSION.md).

## 5. Camera and input — the urgent inconsistency

Camera starts yaw −32°, pitch −46°, distance 5.9; distance 4.6–14; pitch −89°..89°; damping-based interpolation; one-finger orbit, pinch/wheel zoom. Touch threshold is 12 px/≤1200 ms, mouse is 8 px/≤700 ms; native touch suppresses emulated mouse duplicate for 1 s. HUD ownership is tested at initial press and mixed UI/board multitouch is suppressed.

**Important verified defect:** current `TapOrbitInput` has `_input(event)` and no `_unhandled_input`. `test_gestures.gd` and `test_tap_stress.gd` call `_pointer._unhandled_input(...)`. Headless gesture suite fails 8 assertions: seven mouse route assertions fail due missing method; the remaining failure is top-face badge readability over supported camera pitches. The test harness mismatch does not prove real Android input is broken, but it means the mouse test results are not useful until repaired. Native touch assertions mostly passed. Samsung was not connected/retested in this audit.

The arrow is fixed-yaw on the cube top, even though camera-projection badge calculation exists in `Directions`. Supported camera range includes near-side/under views where a top-only cue cannot remain visible. There is a real design conflict between unrestricted orbit and readable directional cue; resolve intentionally and physically retest.

## 6. UI, feedback and systems

HUD includes top status/action bar, bottom-left instruction, completion, level selector and journal/daily/achievement overlay. It uses fixed minimum sizes and no explicit safe-area/breakpoint/reduced-motion path. No interactive onboarding/tutorial beyond a text instruction.

Cubes are six opaque matte colors, bevelled mesh, ivory disc and dark arrow. World background is procedural sky plus vignette, two lights; GameManager varies background color by difficulty. No floor node. Cubes have intro, hover, blocked and exit animations. `AudioManager` synthesizes short 22.05 kHz PCM cues; no imported music/SFX. Mobile-only haptics can be toggled.

`SaveManager` stores local `user://progress.cfg`: current/highest campaign index, sound/haptics settings, unique cleared levels, total clears, cubes removed, daily counts/date and daily level cache. Reads clamp/typesafe fields but ignores ConfigFile load error; there is no schema version/migration/backup/cloud. Android backup is disabled. Completion and settings write immediately. Daily challenge uses device local date.

`AdManager` is disabled by default, checks native singleton, but both actual show hooks are placeholders; rewarded signal may complete immediately without an ad. No ads, IAP, analytics, or consent system is functioning.

## 7. Audit execution/results

- Godot executable discovered at `F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe`; version `4.7.2.stable.official.ed1daf0bf`.
- Safe pure test calls (PuzzleGrid, TestLevel01, PlayerRecords): zero failures.
- `test_gestures.gd`: run headless; `RESULT: 8 failure(s)` for reasons above.
- Isolated current-source level audit: 100 levels, zero invalid definitions, zero solver failures.
- `performance_profile.gd` headless: Level 100 had 969 scene nodes, 363 MeshInstance3D, 121 bodies/shapes; load times from one machine. Not Android rendering or frame rate.
- `run_tests.gd`, `test_campaign.gd`, smoke and tap stress were intentionally not run because they call SaveManager/write progression and/or complete boards.
- No Android build/export, physical Samsung, APK provenance/signature, Play Console or GPU/frame-time test in this audit.

## 8. Android/release state

`project.godot` uses mobile renderer, landscape orientation, 1280×720 expand canvas-items. Android presets: package `com.cubeaway.game`, v0.2.0/code 2, min API 24, target API 36, arm64-v8a+x86_64, immersive mode, no custom permissions. The release preset points to AAB but `package/signed=false` and release keystore fields are blank. No AAB exists; two debug APK artifacts do exist. So this is **not release-signed or Play-ready**. Current Google Play target API rule for new apps/updates from Aug 31, 2026 is API 36, which the preset configures, but the exported manifest was not inspected ([Google official policy](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)).

## 9. Highest priorities

1. Make the test harness represent actual input callbacks and protect user save data in automated tests.
2. Fix arrow readability/input verification at every supported camera angle; validate real Samsung interaction.
3. Human-playtest onboarding and all five chapters; tune difficulty/repetition from solve-time and confusion data rather than score alone.
4. Add safe-area/resolution/accessibility review and test across Android hardware.
5. Version/recover saves; decide local vs backup/cloud promise.
6. Configure production signing, export/inspect AAB, internal-track test, and complete store/privacy declarations.
7. Keep monetization optional until the core is solid; only implement real ad/consent/hint flows if product data justifies them.

## 10. Repository state and document map

Checkout is `master` at `ae7bb05`; local `origin/master` ref is one commit ahead, and the working tree has many pre-existing modifications/untracked files. Do not discard them. This audit did not edit source/build/config/Git. Read:

- [01 Project overview](01_PROJECT_OVERVIEW.md)
- [02 Architecture](02_ARCHITECTURE.md)
- [03 Gameplay mechanics](03_GAMEPLAY_MECHANICS.md)
- [04 Levels and progression](04_LEVELS_AND_PROGRESSION.md)
- [05 UI/UX and visuals](05_UI_UX_AND_VISUALS.md)
- [06 Saves and data](06_SAVE_AND_DATA_SYSTEMS.md)
- [07 Technical quality and Android](07_TECHNICAL_QUALITY_AND_ANDROID.md)
- [08 Issues and risks](08_ISSUES_AND_RISKS.md)
- [09 Improvement roadmap](09_IMPROVEMENT_ROADMAP.md)

Use [08_ISSUES_AND_RISKS.md](08_ISSUES_AND_RISKS.md) and Phase 0 in [09_IMPROVEMENT_ROADMAP.md](09_IMPROVEMENT_ROADMAP.md) before asking for feature implementation. Full campaign tests should be made save-isolated before they are run.
