# Puzzle Rules Specification

Authoritative description of Phase 1 gameplay. Code must match this document;
`tests/` is the executable version of it.

## State

- The puzzle lives on an integer lattice. A cell is a `Vector3i`.
- A cube is `{ id, cell, exit_dir, palette_index }`.
- `+X/-X` run left/right, `+Y/-Y` up/down, `+Z/-Z` toward/away from the camera.
- The level declares inclusive integer bounds `[bounds_min, bounds_max]`.
- Occupancy is a set of cells: `occupied(c) <=> a cube exists at c`.

## Exit ray

For a cube at `c` with direction `d`, the exit ray is the sequence
`c + d, c + 2d, c + 3d, ...`, terminated as soon as the cell is outside the
declared bounds. The cube's own cell is never part of its ray.

## Blocking

A cube is **blocked** if any cell of its exit ray inside the bounds is occupied.
The first occupied cell along the ray is its **blocker**. A cube is **clear**
otherwise.

Consequences, all covered by tests:

- Empty cells inside the bounds never block.
- The boundary plane is the goal, not an obstacle: leaving the bounds is success.
- A cube never blocks itself.
- A cube that is not on the ray (different row/column/layer) does not block it.

## Bounds are fixed

Bounds come from the level definition and never change during play. They are not
recomputed from the currently occupied cells: after the outermost cube leaves, an
inner cube's ray must still be traced to the original boundary. Treating the
shrinking occupied extent as the boundary would silently change the rules as the
board empties.

## Removal

`try_remove(c)`:

| Condition | Result | State |
|---|---|---|
| No cube at `c` | `NO_CUBE` | unchanged |
| A blocker exists | `BLOCKED` | unchanged |
| Otherwise | `OK` | cube deleted |

Removal is the only mutation in Phase 1, and it happens atomically inside the
grid **before** any animation starts. Animation is presentation only; a mesh may
still be flying while its cell is already empty and its neighbours' paths are
already clear.

Because the grid drops the cube at commit time, a second tap on the same cube
returns `NO_CUBE`. That is the double-tap guard: it is structural, not a timer,
and it cannot drift out of sync with the visuals.

## Two properties that make the puzzle sound

1. **Monotonicity.** Removal only deletes occupancy, so it can never create a
   blocker. A clear cube stays clear until it is removed.
2. **Greedy solvability.** From (1), a level is fully clearable if and only if
   repeatedly removing every currently-clear cube empties the board; the order of
   equivalent moves does not matter. A dead board therefore requires a mutual
   dependency cycle, and `tests/test_level_01.gd` uses this greedy rule as its
   solvability check.

Levels must be validated before play: unique ids, unique cells, every cube inside
the bounds, non-empty, and `bounds_min <= bounds_max`.

## Level 1 - "First Light"

Bounds `min = (0,0,0)`, `max = (2,2,1)`; 10 cubes.

| ID | Cell | Exit | Blocked by |
|---|---|---|---|
| 0 | (2,2,0) | +X | - |
| 1 | (1,2,0) | +X | 0 |
| 2 | (0,2,0) | +X | 1 |
| 3 | (2,1,0) | +Y | 0 |
| 4 | (2,0,0) | +Y | 3 |
| 5 | (0,1,0) | +Y | 2 |
| 6 | (1,1,0) | -X | 5 |
| 7 | (1,0,0) | -Y | - |
| 8 | (0,0,0) | -Y | - |
| 9 | (1,1,1) | -Z | 6 |

Longest chain: `0 -> 1 -> 2 -> 5 -> 6 -> 9` (six removal rounds, all three axes).
Starting free set: `{0, 7, 8}`.

## Phase 2 extensions this contract already allows

- Any number of levels: `LevelDefinition` is pure data, bounds included.
- Procedural generation: generate entries and bounds, then reject any level that
  fails `validate()` or the greedy solvability check.
- New directions stay correct by extending `Directions` only.
