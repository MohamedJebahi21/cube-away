# Classic Blocks rules

Rules of the Classic Blocks mode (Arrow Hunt rules are in [ARROW_HUNT_DESIGN.md](ARROW_HUNT_DESIGN.md)). Code must
match this document; `tests/` is the executable verification of it.

## State

- The puzzle lives on an integer lattice. A cell is a `Vector3i`.
- A cube is `{ id, cell, exit_dir, palette_index, arrow_face }`.
- A level declares a rule mode. Campaign levels default to `LEGACY_CARDINAL`; their arrows use horizontal exits only: `+X/-X` (right/left) and `+Z/-Z` (forward/backward).
- The model also has an opt-in `MULTI_FACE` rule mode (all six exits, arrow on an exposed face). It is covered by tests; no shipped level uses it.
- The level declares inclusive integer bounds `[bounds_min, bounds_max]`.
- Occupancy is a set of cells: `occupied(c) <=> a cube exists at c`.

## Exit ray

For a cube at `c` with direction `d`, the exit ray is the sequence
`c + d, c + 2d, c + 3d, ...`, terminated as soon as the cell is outside the
declared bounds. The cube's own cell is never part of its ray.

In legacy mode, horizontal exits (+X, -X, +Z, -Z) are marked on the top-face badge.
In MultiFace mode, the arrow is mounted on its authored exposed face and points
along the corresponding world-space exit vector. The face normal and exit vector
must be perpendicular. MultiFace alone allows vertical exits (+Y up, -Y down).
Changing the camera never changes an exit direction.

## Rule modes

Shipped Classic levels use the legacy rule mode. The `MULTI_FACE` mode remains in
`LevelDefinition`/`PuzzleGrid` and in `tests/test_multiface_mode.gd` only; the old
internal 6-SIDE demo levels were removed on 2026-12-17.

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

Removal is the only mutation in the puzzle state, and it happens atomically inside
`PuzzleGrid` **before** any animation starts. Animation is presentation only; a mesh
may still be flying while its cell is already empty and its neighbours' paths are
already clear.

Because the grid drops the cube at commit time, a second tap on the same cube
returns `NO_CUBE`. That is the structural double-tap guard; it cannot drift out of sync.

## Two properties that make the puzzle sound

1. **Monotonicity.** Removal only deletes occupancy, so it can never create a
   blocker. A clear cube stays clear until it is removed.
2. **Greedy solvability.** From (1), a level is fully clearable if and only if
   repeatedly removing every currently-clear cube empties the board; the order of
   equivalent moves does not matter. A dead board therefore requires a mutual
   dependency cycle, and `tests/test_campaign.gd` uses this greedy rule as its
   solvability check.

Levels must be validated before play: unique ids, unique cells, every cube inside
the bounds, non-empty, and `bounds_min <= bounds_max`.

## Campaign Levels

The campaign contains 100 levels in five 20-level chapters:

| Chapter | Levels | Intended difficulty |
|---|---:|---|
| Getting Started | 1–20 | Very Easy to Easy+ |
| Building Skills | 21–40 | Easy to Medium+ |
| Advanced Thinking | 41–60 | Medium to Hard+ |
| Expert Challenges | 61–80 | Hard to Expert |
| Master Challenges | 81–100 | Very Hard to Expert |

Levels 1–5 preserve the original handcrafted configurations. Levels 6–100 are fixed,
deterministic connected-shape recipes. Each generated cube's arrow points toward a lower
dependency potential, which guarantees that the dependency graph has no cycles. The campaign
test also simulates legal removals and rejects a level if the board cannot be emptied. Every
recipe carries a motif description and difficulty label for the level-selection screen. See
`docs/LEVEL_CATALOG.md` for the full level list and solver results.
