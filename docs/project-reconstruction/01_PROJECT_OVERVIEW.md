# Cube Away — Current Project Overview

**Evidence snapshot:** 2026-12-01, local checkout `master`, HEAD `ae7bb058abe41552e61226ce5acc9ed21dce4a70`. This describes the working tree including its pre-existing changes; it is not a clean-commit-only description.

## What the game is

Cube Away is a single-player 3D directional-removal puzzle for landscape Android and desktop testing. The player taps a cube; the cube leaves only when every occupied grid cell on its indicated horizontal ray is clear through the level boundary. The campaign catalog currently exposes 100 deterministic puzzles in five 20-level chapters. The same board rules are used for a date-based daily puzzle. The app is built as a Godot project; the active main scene is `scenes/main.tscn`.

The current project does **not** contain a full main-menu/pause flow, imported music, active ad integration, cloud saves, or in-app purchases. Its navigable features are gameplay, level selection, a journal with stats/achievements and daily challenge, completion/replay controls, sound/haptics toggles, and camera reset. These are actual source-backed features, not assumptions based on earlier design documents.

## Stack and runtime configuration

- Godot `4.7.2.stable.official.ed1daf0bf` (located at `F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe`).
- GDScript; 3D scene rendering with the `mobile` renderer; Vulkan/device behavior and frame rates were not measured in this audit.
- Project viewport 1280×720, canvas-items stretch, expand aspect and landscape orientation; Android export presets target API 36, minimum API 24, arm64-v8a and x86_64. See [project settings](../../project.godot#L9) and [export presets](../../export_presets.cfg#L1).
- Main entry scene: `res://scenes/main.tscn`, with an environment shader, two directional lights, board, orbit camera rig, input controller, and HUD. There is no floor node in the main scene hierarchy. See [main scene](../../scenes/main.tscn#L31).
- Assets found: Android launcher/adaptive icons and two store graphics under `assets/`. No imported font, music, or sound-effect assets are present in the source tree; sound cues are synthesized by `AudioManager`.

## Current source tree by responsibility

| Area | Main files | Role |
|---|---|---|
| Project and scenes | `project.godot`, `scenes/main.tscn`, `scenes/cube.tscn`, `scenes/hud.tscn` | Runtime configuration and scene roots. |
| Rules/data | `scripts/core/directions.gd`, `grid_cube.gd`, `level_definition.gd`, `puzzle_grid.gd` | Grid directions, level data/validation, authoritative occupancy and move rules. |
| Levels/progression | `level_01.gd`–`level_05.gd`, `campaign_level_builder.gd`, `level_catalog.gd`, `level_metrics.gd`, `player_records.gd`, `save_manager.gd` | Five authored layouts, deterministic campaign recipes, structural scoring, daily selection, offline records. |
| Runtime presentation | `scripts/game/game_manager.gd`, `board.gd`, `cube_view.gd`, `cube_mesh.gd`, `audio_manager.gd` | Orchestration, grid-to-scene bridge, cube rendering/feedback, procedural audio/haptics. |
| Camera and input | `scripts/camera/orbit_camera.gd`, `scripts/input/tap_orbit_input.gd` | Smoothed orbit/zoom and pointer/touch classification. |
| UI/monetization | `scripts/ui/hud.gd`, `scripts/monetization/ad_manager.gd` | Dynamically built HUD/overlays; disabled AdMob adapter placeholder. |
| Rendering | `shaders/orbit_sky.gdshader`, `shaders/vignette.gdshader` | Procedural sky and screen-edge vignette. |
| Tests | `tests/*.gd` | Pure rules, campaign/player-record checks, gesture/smoke/tap/performance scripts. Some tests conflict with current input API; see [technical quality](07_TECHNICAL_QUALITY_AND_ANDROID.md). |

## Repository state and version lineage

The branch is `master`, HEAD is `ae7bb05` (“Implement campaign progression, save system, audio feedback, release export preset, and tests”). The local `origin/master` ref is one commit ahead at `d23e32f` (“Audit remediation: fix blocked-tap drift, vertical badge ambiguity, audio pop, lifecycle handling, and Android export”). The local worktree already contains numerous modified tracked files and untracked assets, scripts and reports. No stash entries were listed. This audit did not reset, stash, checkout, merge, or otherwise change Git state. The differing HEAD and dirty working tree mean branch history alone does not represent the complete current project.

There are two APKs in the existing `build/` directory (`cube-away-debug.apk`, timestamp Dec 1 00:25; and `cube-away-debug-campaign.apk`, Nov 30 22:42). No AAB was present. These files pre-existed the documentation work; their presence does not prove that they were built from the exact current source revision or that the release preset is publishable.

## Current status

The project is a feature-bearing prototype with a clear logical rules core and a broad campaign/data layer, but it is not release-ready. The most urgent evidence-backed concern is a mismatch between the current pointer event callback and test harness, which caused eight failures in the gesture suite. Static generation says all 100 current levels are solvable and valid according to the structural solver, but these levels have not received human playtest validation in this audit. Camera pitch allows orientations where the top-face arrow loses readability; one gesture test currently fails that expectation. The Android release AAB preset has unsigned release configuration and blank keystore fields; the existing outputs are debug APKs.

## Evidence and limitations

The documentation is based on current source/scenes/settings and one safe headless gesture-suite run. A temporary script outside the repository queried the existing `LevelCatalog` and computed its current metrics for the inventory; it did not write to the game save. The suite run did not modify tracked files. The campaign runner was deliberately not executed because it writes the user's `user://progress.cfg` (it saves test values and resets progress afterward). No device, Play Console, signed release artifact, analytics, FPS, draw-call or memory measurements were available.

See [AI handoff](10_AI_HANDOFF_SUMMARY.md) for the concise technical brief; [architecture](02_ARCHITECTURE.md), [mechanics](03_GAMEPLAY_MECHANICS.md), [levels](04_LEVELS_AND_PROGRESSION.md), and [issues](08_ISSUES_AND_RISKS.md) for details.
