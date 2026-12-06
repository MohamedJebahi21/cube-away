# Exit Vector: Game Overview

## What the game is

Exit Vector is a **portrait-first 3D arrow puzzle for Android**, built with Godot 4.7.2 and GDScript. Arrow Hunt is the primary mode: rotate a compact shape and clear surface arrows with unobstructed exit paths. Classic Blocks is a secondary 100-level cube puzzle. The HUD adapts to portrait and landscape viewports.

The game belongs to the 3D directional puzzle genre: inspect arrows, find an unobstructed route off the shape, and remove them in an order that opens routes for others. This repository contains its own implementation, authored level data, procedural campaign recipes, materials, UI, audio, and shaders.

## Objective and challenge

In Arrow Hunt, clear arrows from the shape. Standard arrows exit along their face, wrap arrows transfer across an exposed edge, and double-ended arrows may leave from either end. Active arrows can block another arrow's path. Classic Blocks uses the same first-blocker idea on a fixed 3D cube grid. Removing an object cannot create a new blocker.

Levels vary in shape, number of occupied cells, initial clear cubes, and dependency depth. The campaign reports initial free-cube counts and rule-simulated removal waves. Difficulty labels come from a structural score combining dependency depth, initial-choice scarcity, path constraints, horizontal direction variety, and branching blockers. Human playtesting is still needed to calibrate how these estimates feel.

## Distinguishing features in this implementation

- A rules-only `PuzzleGrid` owns occupancy and validates moves independently of the scene.
- Five hand-authored layouts are followed by 95 deterministic, connected-shape campaign recipes.
- Opaque cubes use matte per-pixel lighting, one light body tone, and high-contrast top arrows.
- The sky uses procedural orbital bands and sparse stars in one fixed cool palette shared by every level.
- Arrow Hunt generates an endless deterministic campaign and a separate UTC-date daily puzzle. Its grid and renderer are separate from Classic Blocks.
- Arrow Hunt has Zen and Challenge modes, best-star records, arrow-style unlocks, and mid-run resume.
- Classic Blocks contains 100 authored/generated levels in five chapters and has a level selector and local records.
- Both player modes provide an alternate clear-move action. Keyboard/controller focus exists, but Android TalkBack has not been validated.
- The camera supports a continuous 360-degree horizontal orbit, a bounded tilt from near overhead to a shallow side view, pinch zoom, and recentering. Camera roll and under-board views are not enabled through normal gestures.
- Blocked moves slide the cube to the first blocker, turn its direction arrow red, and return it to its saved position.
- Cubes use one opaque body tone with matte, non-metallic materials; the optional high-contrast mode swaps in a stronger palette.
- A custom orbital gradient background is the same for every level.
- Audio cues and mobile haptics are synthesized or invoked in code; the ad adapter remains disabled and incomplete.

## Gameplay loop

1. The app loads the saved current level and preferences, or uses defaults.
2. `GameManager._start_level()` loads and validates a `LevelDefinition`, asks `Board.build()` to create the grid and cube views, frames the camera, updates the sky and HUD, and clears stale gesture state.
3. The player rotates or zooms the view and taps a visible cube.
4. `TapOrbitInput` classifies the gesture. A tap signal passes the screen position to `GameManager._cell_at_screen()`, which raycasts against cube colliders.
5. `Board.request_remove()` asks `PuzzleGrid.try_remove()` whether the selected cell is clear. A clear cube is removed from grid state and flies out. A blocked cube stays in the grid and plays the slide/red/return response.
6. The HUD count and progress bar update after successful removals. When occupancy reaches zero, the game saves progress, plays completion feedback, and shows a next-level or campaign-complete panel.
7. The player advances, replays, requests a hint, or closes the app. Progress and settings persist in `user://progress.cfg`; Arrow Hunt run snapshots restore cleared arrows and move count.

## Verified and unverified observations

The old 2026-12-02 test and Samsung SM-G991B results below are historical. On 2026-12-06, Godot 4.7.2 passed the full suite and scene-integrity checks, including level-selector/journal layouts at 720×1280, 1080×2400, and 1440×3200. A debug APK exported with the new package ID and label. Physical-device performance, TalkBack, audio/haptic quality, and the signed release AAB have not been validated.

See [GAMEPLAY_MECHANICS.md](GAMEPLAY_MECHANICS.md), [LEVEL_SYSTEM.md](LEVEL_SYSTEM.md), and [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md) for detail.
