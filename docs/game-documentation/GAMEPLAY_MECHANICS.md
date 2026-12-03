# Gameplay Mechanics

## Cube data, grid, and identity

`GridCube` in `scripts/core/grid_cube.gd` is data only. It stores `id`, `cell: Vector3i`, `exit_dir: Directions.Dir`, and `palette_index`. The integer cell coordinate is the cube's logical location. X and Z are the two permitted exit axes; Y is the vertical stack axis. Adjacent cells differ by one in exactly one coordinate (Manhattan distance one). Cells can be empty; an empty cell never blocks movement.

Each `LevelDefinition` declares inclusive `bounds_min` and `bounds_max` and an array of cubes. `PuzzleGrid` maps each occupied `Vector3i` to its `GridCube` in `_cells`. A cube's identity is its `id` for level data, while live lookups and view mapping use its cell coordinate. The board centers the inclusive bounds and maps a cell center to world space with `(cell + (0.5, 0.5, 0.5) - center) * CELL_SIZE`, where `CELL_SIZE` is 1.0.

Campaign cubes have no special gameplay types. Their palette index selects one of six fixed colors, modulo palette length. The palette is presentation; color does not affect rules. Body alpha is set to 1, transparency is disabled, metallic is zero, specular is disabled, and roughness is 1.0. The body uses unshaded rendering, so the chosen solid color remains stable rather than reflecting or being strongly changed by lights.

## Directions and exact movement rule

`Directions.Dir` defines six cardinal vectors, but `LevelDefinition.validate()` rejects vertical exits. All playable campaign levels assign only `+X`, `-X`, `+Z`, or `-Z`; levels 1–5 store explicit directions and generated levels assign them in `CampaignLevelBuilder`. `Directions.vector()` maps the enum to an integer step.

For cube cell `c`, direction `d`, and fixed level bounds `B`, the exit ray checks `c+d`, `c+2d`, and so on while each probe remains in `B`:

- If any probed cell is occupied, the first occupied cell is the blocker and the move is `BLOCKED`.
- If the ray reaches a cell outside the fixed bounds with no occupied cell first, the move is clear and succeeds.
- The boundary is the goal; it is not itself an obstacle.
- Bounds do not shrink as cubes are removed.

This rule is implemented by `PuzzleGrid.find_blocker()`, `is_exit_clear()`, and `try_remove()`. It does not use 3D rigid-body contact to decide legality. Collision shapes are for picking; occupancy is authoritative.

## Successful and blocked selections

`GameManager._cell_at_screen()` projects a ray through the tapped viewport coordinate, intersects only collision layer 1, and resolves the `StaticBody3D` parent to its `CubeView` and cell. `Board.request_remove()` then asks `PuzzleGrid` for the result.

On `OK`, `PuzzleGrid` erases the cell before presentation begins. `Board` removes the view from its dictionary, calls `CubeView.fly_out()` with `GridCube.exit_vector()`, and emits `cube_removed`. The HUD updates the remaining count. The cube flies in its exit direction for a fixed three world units, shrinks, rotates, then is freed. This is a visual removal, not a physics simulation.

On `BLOCKED`, occupancy and count remain unchanged. `PuzzleGrid.find_blocker()` supplies the first blocker. `CubeView.play_blocked()` measures the blocker-to-cube separation along the exit direction and sets travel to `max(0, separation - SIZE)`, with `SIZE = 0.98`. The cube body and collider therefore reach the blocker face without crossing it. A single-cube `_blocked_active` guard prevents restarting that cube's animation. Separate cubes can animate independently.

Blocked response, all relative to the existing cube position:

1. Slide toward the first blocker for 0.22 s using cubic easing out.
2. Set the selected cube's body albedo to red and enable a restrained red emission for 0.22 s.
3. Return to the exact saved position for 0.24 s using cubic ease-in-out.
4. Restore its normal color (or hover-lightened color) and disable red emission.

The blocker is not animated. This movement is scripted from the occupancy result; no physics collision response or separate movement rule is introduced.

## Tap, drag, pinch, and hover

`TapOrbitInput` handles native Android `InputEventScreenTouch` and `InputEventScreenDrag` in `_input()`. It handles mouse events in `_unhandled_input()` and suppresses the emulated mouse duplicate for one second after touch input.

- Mouse tap: left press/release, movement below the configured 8 px drag threshold, duration no more than 700 ms; selection uses the original press position.
- Native campaign touch tap: movement below the threshold returned by `TouchMetrics.drag_threshold()`, duration no more than 1200 ms; selection uses the original contact point. The threshold targets 8 dp, converts physical pixels through DPI and viewport size, and falls back to 12 viewport units when device metrics are unavailable or the platform is not mobile.
- A touch drag beyond the converted touch threshold or mouse drag beyond the configured 8 px threshold orbits the camera and cannot also tap.
- A second touch cancels the pending tap and starts pinch tracking. Pinch ratio updates zoom.
- Unpressed mouse motion requests hover feedback; native-touch hover is not implemented.

Arrow Hunt is intentionally handled separately by `ArrowHuntMode`: a one-finger drag orbits immediately, a two-finger drag pinches, and a tap selects a surface arrow if accumulated movement stays below `TouchMetrics`' threshold. Its mouse path uses a 12 px movement fallback and does not share the campaign's 700 ms tap timeout.

The campaign accessibility overlay and Arrow Hunt HUD expose a “clear move” button. Each action chooses the first rule-legal clear cube/arrow from the logical model; it does not simulate a camera raycast or bypass the puzzle rules.

`GameManager._on_tap_requested()` displays “Tap directly on a visible cube.” when the ray hits no cube, and displays “Path blocked. Clear the cube ahead first.” on an occupied blocker. `CubeView.set_hovered()` lightly brightens the body and scales/lifts its visual child. HUD buttons are in a `CanvasLayer`; the game scene does not use a separate input mode for menus beyond Control mouse filters and visibility.

## Camera

`OrbitCamera` is a pivot `Node3D` with a `Camera3D` child at local `+Z`; rotating the pivot orbits the board. Yaw is unbounded for a full horizontal orbit. Pitch is clamped from -82° to -8°, allowing views from near overhead to a shallow side angle. Normal gestures do not roll the camera or move it under the board. Drag sensitivity is 0.34 degrees per pixel. Two-finger pinch and mouse wheel zoom multiply the distance, clamped from 4.6 to 26.0 world units. `frame_bounds()` estimates a fit from the level's full 3D bounds, camera field of view, and half-diagonal, then clamps to the same zoom range. `_process()` eases yaw, pitch, and distance toward targets using exponential damping (11.0).

## Completion and failure

There is no failure state, life counter, timer, score, or penalty. The puzzle is complete when `PuzzleGrid.remaining_count()` reaches zero; `Board` emits `cleared`, and `GameManager._on_board_cleared()` saves unlock progress, plays completion audio/haptics, and asks the HUD to show level, chapter, or campaign completion. The monotone-removal rule means a valid level always remains solvable after any legal move.

## Animation and interruption limits

Cube introduction scales the `Visual` child from 0.02 to 1.0 over 0.30 s with a per-cube stagger of 0.035 s; the collider is live immediately. Hover scales to 1.055 and lifts 0.022 over 0.09 s. Successful exit lasts 0.26 s, with a 0.07 s visual pop. HUD completion fades over 0.22 s and pops its panel over 0.24 s. Camera motion is damped continuously rather than tweened.

There is no global animation lock. A repeated blocked request on the same `CubeView` is ignored while `_blocked_active`; other cubes may be tapped while it animates. Starting a new level rebuilds cube views. Menu transitions are visibility changes; no dedicated loading screen or level-transition animation exists.
