# Gameplay Mechanics and Interaction Rules

## Player objective and move rule

The goal is to remove every cube from a finite integer grid. Every cube has one exit direction. A selected cube can be removed only if the ray from the immediately adjacent cell through the rest of the level bounds contains no occupied cells. Empty cells do not block; cells outside the inclusive level bounds are the exit. This is the rule implemented by `PuzzleGrid`, not a 3D physics collision test ([rule comment and blocker loop](../../scripts/core/puzzle_grid.gd#L5)).

Precisely, for cube `c` and integer direction step `d`:

```text
if c is not occupied:                  return NO_CUBE
probe = c + d
while probe is inside inclusive bounds:
    if probe is occupied:              return BLOCKED (first blocker)
    probe = probe + d
erase c from occupancy                 return OK
```

`find_blocker()` checks the first occupied cell along this one-axis ray; `try_remove()` mutates only after the clear check ([PuzzleGrid](../../scripts/core/puzzle_grid.gd#L60)). On a blocked tap, Board leaves state unchanged and animates the selected view toward the blocker and back. On a valid tap, grid occupancy disappears before visual animation begins. The actual cube view flies out along the same `GridCube.exit_vector()` used by the rule and loses collision layer, preventing repeat selection ([Board result path](../../scripts/game/board.gd#L64), [fly-out](../../scripts/game/cube_view.gd#L283)).

### Consequences of the rule

- Removing a cube may unblock any other cubes whose exit rays passed through its cell. The occupancy map is re-checked on every move, so this is dynamic.
- A blocked tap is recoverable: it does not consume a move, life, timer, or resource. There is no timer, life count, move penalty, or hint button in the current gameplay UI.
- The mathematical puzzle state only loses occupancy. Therefore a legal move cannot create a new blocker or make a previously clear exit become blocked. Any initial board with at least one clear move can be fully cleared by repeatedly taking a clear cube. Arbitrary removal order can change the sequence and visible experience, but cannot produce a logical deadlock. This conclusion follows from monotonic deletion and the implemented occupancy-only rule; it is not a claim about presentation bugs.
- The builder additionally creates an acyclic direction scheme per horizontal layer, so its generated recipes have a construction-based route to clear. `LevelMetrics` computes waves and `solvable`; `TestCampaign` contains a greedy solver intended to verify all levels. The campaign test was not run here because it writes over `user://progress.cfg` ([builder](../../scripts/core/campaign_level_builder.gd#L162), [campaign test save mutation](../../tests/test_campaign.gd#L85)).

## Directions, coordinates, and arrow relationship

`Directions.Dir` has six enum entries `PX,NX,PY,NY,PZ,NZ` and maps each to a unit `Vector3i` ([mapping](../../scripts/core/directions.gd#L8)). `LevelDefinition.validate()` rejects `+Y` and `-Y` exit directions, so valid level content is restricted to four horizontal axes, although the shared enum and view helpers can represent vertical directions ([validation](../../scripts/core/level_definition.gd#L31)).

Grid coordinate axes are the same axes used in world coordinates: cell X moves left/right, Y is the vertical layer, and Z is board depth. `Board.cell_to_world()` centers the bounds and maps one integer step to one world unit ([conversion](../../scripts/game/board.gd#L119)). The exit ray and fly-out vector use `Directions.vector()` directly; they are not rotated by camera yaw. This is essential: camera rotation changes only view projection, not rule direction.

Each cube has a fixed arrow on its top face. `CubeView` sets `badge.rotation.y = Directions.badge_yaw(exit_dir)` ([CubeView](../../scripts/game/cube_view.gd#L113)); direction projection helpers exist in `Directions`, but the visible badge path does not call them. The badge is consequently a fixed world-axis symbol and can become edge-on or hidden as camera pitch changes. The top-face badge also is not visible from below. The gesture suite explicitly expects visibility across supported camera pitches and currently fails that check. This is a verified presentational gap; whether the apparent direction is wrong on a particular phone needs device testing.

## Board representation and hit testing

- Level bounds are inclusive and remain fixed even when boundary cubes leave. The boundary is the exit condition, not occupancy-derived bounds ([LevelDefinition](../../scripts/core/level_definition.gd#L5)).
- Occupancy is `Dictionary[Vector3i, GridCube]` in `PuzzleGrid`. Cell lookup is direct; blocker search steps along the direction until bounds end. It does not use physics raycasting.
- Physics is used only to pick a visible cube from the screen. `GameManager` raycasts 500 world units against layer 1, then resolves the `StaticBody3D` collider's parent to `CubeView` and reads its logical cell ([raycast](../../scripts/game/game_manager.gd#L299)). A visual misalignment, disabled collision or incorrect owner relationship can therefore make tapping fail even when the rules permit a move.
- Cube bodies have layer 1 and mask 0; rule blocker checks ignore the physics world and use grid occupancy ([cube scene](../../scenes/cube.tscn#L11)).
- Board rebuild queues all mapped cube views for deletion, replaces the logical grid and creates new views. There is no pooling. For a maximum of 121 cubes, exact runtime cost was not measured.

## Cube visuals and feedback

Cube views use a six-color palette, generated beveled mesh and opaque `StandardMaterial3D` with transparency disabled, roughness 1, metallic 0 and specular disabled. This is intended to produce matte solid colors; blocked feedback temporarily changes material to red/emissive. Palette, material and badge implementation are in [CubeView](../../scripts/game/cube_view.gd#L31) and mesh construction in `scripts/game/cube_mesh.gd`.

The view contains an independent visual child so intro/hover scaling does not scale the collider. Intro uses staggered scale animation while colliders are active from creation; hover slightly scales/lifts the visual; blocked taps move toward the blocking cube and return with red feedback; valid removal disables collision, flies in the rule direction, shrinks/twists and frees the node. These behaviors are statically evident in [CubeView](../../scripts/game/cube_view.gd#L207); actual timing/render quality can differ by device.

## Camera and gesture controls

`OrbitCamera` starts at yaw −32°, pitch −46°, distance 5.9; distance range 4.6–14; pitch range −89°..89°; orbit sensitivity 0.34 degrees/pixel; wheel/pinch zoom is multiplicative at 1.12 per step; damping 11 uses exponential interpolation ([settings](../../scripts/camera/orbit_camera.gd#L8)). `frame_bounds()` chooses an initial distance from board bounds/FOV; it does not impose a permanent maximum distance for a specific board.

`TapOrbitInput` processes input in `_input(event)`. Mouse and native touch begin at a screen point; a touch beginning over HUD is UI-owned, while a board touch is classified as tap or orbit according to 12 px threshold and duration ≤1200 ms. Mouse uses 8 px and ≤700 ms. Movement accumulated before crossing the threshold is applied when it becomes a drag. One finger rotates; two touches pinch; a second touch cancels a pending tap; mixed UI/board multitouch is suppressed. Wheel changes zoom. After a native touch event the script ignores mouse-emulated duplicates for one second. See [input classifier](../../scripts/input/tap_orbit_input.gd#L63).

`GameManager` supplies HUD ownership using a hit-test that treats full overlays as blocked and selected top-bar/action controls as UI-owned ([HUD method](../../scripts/ui/hud.gd#L164)). In actual application flow, `_input` can receive the event before GUI unhandled processing, and it calls `set_input_as_handled()` for its owned event. The test scripts instead call a nonexistent `_unhandled_input` method; that test failure does not by itself prove real Android touch routing is broken. Native touch cases mostly pass in the gesture suite; physical Samsung interaction was not re-tested in this audit.

## Interaction risk summary

1. **Test/API mismatch:** all mouse helper events in the gesture tests fail to reach current `_input` callback; this leaves mouse tap/hover/wheel coverage invalid until aligned.
2. **Arrow/readability:** camera accepts near-horizon and near-under-board views, but arrow is top-mounted, fixed-yaw, and the pitch visibility assertion fails. User can inspect a cube from an angle where its direction cue is obscured.
3. **Intro overlap:** colliders are live immediately while cubes animate in, so taps during the intro can reach cubes that have not visually settled. That is code-commented behavior, not a proven user defect.
4. **Small-screen selection:** hit testing relies on 3D cube body collider dimensions and screen-space projection; no Android pixel-target audit was run.

See [issues](08_ISSUES_AND_RISKS.md) for severity, reproduction and recommended next investigations.
