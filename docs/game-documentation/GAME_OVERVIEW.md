# Cube Away: Game Overview

## What the game is

Cube Away is a **portrait-first 3D directional cube-removal puzzle for Android**, built with Godot 4.7.2 and GDScript. The HUD adapts to portrait and landscape viewports. The player studies a compact stack of colored cubes. Each cube has a top-face arrow showing one of four horizontal exit directions: left/right on X or forward/back on Z.

The game takes inspiration from the directional block-removal puzzle format associated with *Cube Away 3D Puzzle*: inspect arrows, find an unobstructed route to the structure's edge, and remove cubes in an order that opens routes for others. This repository contains its own implementation, authored level data, procedural campaign recipes, materials, UI, audio, and shaders. The source does not establish any licensing or affiliation with another game's publisher.

## Objective and challenge

Clear every cube in a level. A cube may leave only if no other occupied grid cell lies on its straight exit ray before that ray crosses the level's fixed boundary. The challenge comes from reading routes through a three-dimensional arrangement and choosing cubes that expose new paths. The rule is monotonic: removing a cube cannot create a new blocker, so a valid level has no failure or dead-end state; invalid taps are feedback-only.

Levels vary in shape, number of occupied cells, initial clear cubes, and dependency depth. The campaign reports initial free-cube counts and rule-simulated removal waves. Difficulty labels come from a structural score combining dependency depth, initial-choice scarcity, path constraints, horizontal direction variety, and branching blockers. Human playtesting is still needed to calibrate how these estimates feel.

## Distinguishing features in this implementation

- A rules-only `PuzzleGrid` owns occupancy and validates moves independently of the scene.
- Five hand-authored layouts are followed by 95 deterministic, connected-shape campaign recipes.
- Opaque cubes use matte per-pixel lighting, one light body tone, and high-contrast top arrows.
- The sky uses procedural orbital bands and sparse stars in one fixed cool palette shared by every level.
- An optional daily puzzle is drawn from already unlocked campaign levels. It never changes the campaign position.
- The local player journal tracks clear totals, cubes removed, daily completions, and milestone achievements.
- The level selector groups 100 levels into five chapters and marks locked, current, ready, and completed levels.
- Arrow Hunt is a distinct 36-level mode with generated voxel shapes, surface arrows, its own logical grid and renderer, Zen/challenge play, stars, and cosmetic unlocks.
- Campaign/6-SIDE and Arrow Hunt both provide an accessible clear-move action; keyboard/controller focus is implemented in the HUD but Android TalkBack has not been validated.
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
7. The player advances, replays, chooses an unlocked level, or closes the app. Progress and sound/haptics preferences persist in `user://progress.cfg`.

## Verified and unverified observations

The rules and all 100 level definitions passed recorded Godot tests on 2026-12-02. A blocked move was also exercised on a Samsung SM-G991B through ADB in an earlier build. These are historical results and do not validate later changes in this working tree. A Godot 4.7.2 launch subsequently found parser issues in new helper references and Arrow Hunt HUD indentation; the code was corrected, but a clean project launch has not yet confirmed the fixes. Long-duration performance, audio quality, haptic feel, TalkBack behavior, and multiple Android screen sizes have not been systematically measured.

See [GAMEPLAY_MECHANICS.md](GAMEPLAY_MECHANICS.md), [LEVEL_SYSTEM.md](LEVEL_SYSTEM.md), and [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md) for detail.
