# First 30 Levels: Blind Playtest Plan

## Purpose

Measure whether the first 30 campaign levels teach the rules clearly, feel distinct, and progress at a difficulty players can understand. Structural solver metrics are useful for screening, but they do not establish perceived difficulty or enjoyment.

## Current evidence

- Levels 1–5 are built by hand. Levels 6–30 repeat five generated motifs: Crossing Paths, Rising Staircase, Stacked Towers, Open Bridge, and Layered Core.
- The motif sequence repeats every five generated levels, so players may recognize the structure before the campaign reaches level 30.
- The catalog reports structural score drops at Level 12→13 (0.680→0.580), 22→23 (0.723→0.600), and 27→28 (0.700→0.622). These are hypotheses to test with players, not proof that those transitions feel easier.
- The current playable directions for Levels 1–5 have been materialized into their explicit level entries. Their former authored arrows differed from the playable arrows on 6/10, 12/14, 12/18, 13/22, and 18/26 cubes respectively. The original sets cleared only 7/10, 9/14, 8/18, 13/22, and 15/26 cubes. The catalog preserves Levels 1–5 and keeps the shared direction recipe for generated levels 6–100. The first five layouts still need blind player feedback before further redesign.

## Guardrails

- Keep the four horizontal exits (+X, -X, +Z, -Z).
- Do not alter puzzle rules, the grid, saved progress, level order, or campaign identifiers during baseline testing.
- Use disposable test profiles. Never let a participant's session overwrite the developer's save.
- Do not explain a level's intended solution. Give only the standard game instructions and observe silently.
- Record blocked cube taps separately from empty-space misses; a miss may be an input error rather than a puzzle decision.

## Sample

Recruit ten people who play mobile puzzle games, including both casual and frequent players. Each participant plays the same five anchor levels—1, 5, 6, 21, and 30—plus one two-level comparison pair:

| Pair | Levels | Question |
|---|---|---|
| A | 12, 13 | Does the measured difficulty drop feel obvious or confusing? |
| B | 22, 23 | Does the Chapter 2 transition create an unexplained step down? |
| C | 27, 28 | Does the repeated motif remain fresh after another difficulty drop? |
| D | 18, 20 | Does the chapter ending build difficulty at a comfortable pace? |
| E | 29, 30 | Does the chapter finish feel distinct and satisfying? |

Assign two participants to each pair. This gives every participant seven levels while covering all selected transitions twice.

## Session protocol

1. Start on a clean test profile and explain only that the goal is to clear the cubes.
2. Ask the participant to think aloud. Do not point out free cubes, blockers, or camera controls.
3. Observe the first clear, first blocked tap, first camera rotation, and any use of the hint.
4. Let the participant finish or stop after three minutes on a level. Do not rescue the session; ask what they expected the game to do.
5. After each level, ask for perceived difficulty (1–5), clarity of the arrows (1–5), and whether the layout felt familiar.
6. At the end, ask which level was most satisfying, most confusing, and most repetitive.

## Record for each level

- Participant and level IDs; device model, screen size, and orientation.
- Completion, abandonment, and elapsed time.
- Time to first successful removal; number of blocked cube taps; hints used.
- Arrow-direction misreads and camera movements immediately before them.
- Perceived difficulty, arrow clarity, familiarity, and participant comments.
- Whether the completion stars felt understandable, encouraging, or punitive.

## Decisions after testing

1. Compare human ratings and solve times with structural scores; document disagreements instead of tuning the metric to force agreement.
2. Review repeated-motif feedback and direction misreads before proposing new authored layouts.
3. Compare the now-explicit Level 1–5 direction sets with player direction-identification errors and completion behavior.
4. Only propose further level-data changes when player feedback identifies a specific problem; preserve level IDs and record before/after solver results.

## Sources

- [Puzzle rules](../PUZZLE_RULES.md)
- [Campaign catalog and structural metrics](../LEVEL_CATALOG.md)
- [Improvement roadmap](../project-reconstruction/09_IMPROVEMENT_ROADMAP.md)
