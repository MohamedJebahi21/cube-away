# Cube Away — Level Design Audit

**Audit:** Phase 1 — independent gameplay and level quality  
**Date:** 2026-12-01  
**Scope:** All 100 catalog rows in `docs/LEVEL_CATALOG.md`, generator and metric source, campaign tests, and design claims in the technical report. No project source or test files were changed.

## Verdict

The campaign is complete in the narrow technical sense: the source defines 100 deterministic levels, all levels have at least one initially clear and one initially blocked cube, and the previously recorded campaign suite reports a greedy clear for each. This proves a clear path under the implemented rules. It does not prove player enjoyment, fair teaching, human-calibrated difficulty, visual uniqueness, or meaningful move-order planning.

The current content is generated from five recurring structural recipes. Cube count rises every level, and the mean structural score rises chapter by chapter, but local difficulty jumps are frequent. Under the current puzzle rule, all legal moves are safe, so the primary challenge is finding an available move, not choosing a move order that avoids failure.

## Campaign structure from source

- `LevelCatalog` declares 100 levels, 20 per chapter, and preserves five authored layouts (`scripts/core/level_catalog.gd:7-18,24-41`).
- Levels 6–100 use five motif names. `recipe_index % 5` cycles them and `recipe_index / 5` selects a variation (`scripts/core/campaign_level_builder.gd:27-41,49-62`). There are 19 instances of each generated motif across 95 levels. Motif names/variations restart at chapter boundaries, so names like “Crossing paths 01” recur.
- Generated shapes expand from one start through a six-neighbor frontier; this guarantees connectivity for levels built by this function (`scripts/core/campaign_level_builder.gd:83-130`). The five authored layouts were separately checked for six-neighbor connectivity in a source-extracted static calculation during this audit; `LevelDefinition.validate()` itself does not enforce connectivity.
- Cube counts increase by exactly one from level 1 through level 100 (10 to 121), with chapter dimensions growing to 5×5×5 (`scripts/core/campaign_level_builder.gd:11-25,43-58`; `docs/LEVEL_CATALOG.md`). Increasing count increases visual workload and scan time; it is not itself a difficulty measure.
- Exit assignment chooses from two signed horizontal directions per layer and only uses decreasing signed potentials (`scripts/core/campaign_level_builder.gd:162-190`). This prevents dependency cycles, but also constrains the range of possible dependency structures.

## Catalog data analysis

The following values were calculated from the 100 rows in `docs/LEVEL_CATALOG.md`; they are not new runtime measurements. “Free” is the catalog's initial available-move count, “waves” is its simultaneous greedy-removal depth measure, and score is the current hand-weighted structural index.

| Chapter | Score mean | Score range | Mean initial choices | Mean waves | Label mix |
| --- | ---: | ---: | ---: | ---: | --- |
| Getting Started | 0.619 | 0.478–0.695 | 5.5 | 5.2 | 1 Very Easy, 7 Easy, 11 Medium, 1 Hard |
| Building Skills | 0.728 | 0.600–0.781 | 6.5 | 6.8 | 2 Medium, 18 Hard |
| Advanced Thinking | 0.768 | 0.673–0.808 | 9.0 | 7.5 | 3 Medium, 6 Hard, 11 Expert |
| Expert Challenges | 0.824 | 0.729–0.868 | 9.8 | 8.4 | 5 Hard, 15 Expert |
| Master Challenges | 0.882 | 0.761–0.907 | 7.5 | 8.9 | 1 Hard, 19 Expert |

Across the full campaign, the labels are 1 Very Easy, 7 Easy, 16 Medium, 31 Hard, and 45 Expert. The chapter averages rise in order, which is what the campaign test checks. But 42 of the 99 adjacent score transitions are downward, so the per-level score is not a smooth ramp.

Large local reversals are visible in the catalog:

- Level 4 scores 0.549 after level 3 at 0.570 (`docs/LEVEL_CATALOG.md:14-15`).
- Level 40 scores 0.781; level 41 drops to 0.673 and changes from Hard to Medium (`docs/LEVEL_CATALOG.md:55,61`).
- Level 52 scores 0.784; level 53 drops to 0.686 and changes from Hard to Medium (`docs/LEVEL_CATALOG.md:72-73`).
- Level 60 scores 0.806; level 61 drops to 0.748 and changes from Expert to Hard (`docs/LEVEL_CATALOG.md:80,86`).

The chapter averages hide these boundaries and rebounds. They should not be treated as player-validated difficulty.

## What the current solver proves — and misses

### It proves

- Each authored/generated level definition validates under the implemented bounds, IDs, cells, and direction rules.
- At least one, but not all, cubes have a clear exit at the start.
- Repeatedly removing currently clear cubes reaches an empty board for every recorded campaign test.
- Campaign signatures are unique when both cell coordinates and arrow directions are included (`tests/test_campaign.gd:26-58,113-120`).

### It does not prove

- That two levels have different occupied shapes. `_level_signature()` includes both cells and exits, so two identical shapes with different arrow assignments would pass the uniqueness check.
- That players perceive five motifs as distinct after repeated use, or can recognize them at the game's camera angles.
- How many total legal move sequences exist. `solution_order_lower_bound_bits` only sums `log2(width!)` for greedy wave widths; it is explicitly a lower bound, not a count of all valid sequences (`scripts/core/level_metrics.gd:48-87,122-127`).
- Whether a player understands the next move without trying a blocked cube, or how long each level takes.
- Whether level difficulty as labeled matches blind player ratings, solve time, retries, or perceived effort.

## Difficulty metric review

`LevelMetrics.analyze()` measures initial clear choices, a greedy wave profile, number of direction values used, ray occupancy density, blocker fan-out, surface faces, voids, and layer count (`scripts/core/level_metrics.gd:7-87`). The difficulty score then weights normalized dependency depth 40%, initial-choice scarcity 25%, blocked-constraint density 15%, direction variety 10%, and branching density 10% (`scripts/core/level_metrics.gd:90-108`). Label cutoffs are fixed at 0.50, 0.59, 0.69, and 0.79 (`scripts/core/level_metrics.gd:110-120`).

Concerns:

1. The weights and cutoffs have no player calibration evidence.
2. Wave depth is a structural peeling measure. It does not capture screen occlusion, visual search time, or whether arrows can be seen from the default camera.
3. Initial choices are an absolute count and a ratio; neither indicates whether choices are visually easy to identify.
4. `blocked_constraints` and `dependent_counts` count occupied cells along each exit ray, not only the first blocker returned by `PuzzleGrid.find_blocker()`. These measurements are useful geometric descriptors but are not a direct graph of the player's immediate blocker relationships (`scripts/core/level_metrics.gd:25-42`; `scripts/core/puzzle_grid.gd:60-73`).
5. The “solution order lower bound” is not a difficulty score and should not be presented to players as a solution-space measurement.
6. Each valid removal only deletes occupancy. It cannot create a new blocker. Since the generated campaign has no cycles and every start has a clear cube, any legal move sequence remains completable. Cube count and wave depth therefore measure scan/workload and dependency layering, not risk of a wrong legal decision.

## Recommended level-quality measurement

Before redesigning all 100 levels, collect a small blind playtest sample across chapters. For each level, record completion time, blocked taps, time to first clear, moves before completion, voluntary camera rotations, and a 1–5 perceived-difficulty rating. Record whether a player can predict why a chosen cube is blocked before seeing feedback.

Add these offline analyses to the existing catalog pipeline:

- **Shape-only uniqueness and similarity:** hash occupied coordinates independent of arrows; compare normalized 3D occupancy with rotations/reflections considered; report nearest prior-level similarity.
- **Arrow-pattern similarity:** compare direction distribution by layer and local neighborhood, not just the full coordinate+exit signature.
- **Choice profile:** record available-move count at every solver state and the frequency of one-choice/low-choice states.
- **Dependency graph:** distinguish nearest blockers from farther occupied cells on a ray, then report longest chain, fan-out, and independent components.
- **Solution space:** count exact linear extensions only for small dependency graphs; use declared estimates/sampling for larger graphs and never label an estimate exact.
- **Visual search burden:** evaluate whether a clear cue is visible from the default camera, identify occluded arrow count, and record needed rotations in human playtests.
- **Chapter onboarding:** ensure each chapter deliberately changes a visual or dependency concept, then tests whether players notice it.

## Tests and unknowns

No Godot test suite was executed during this audit. The pre-existing `build/qa-core.txt` records passing campaign validation and solver checks. Source-extracted connectivity analysis during this audit found all five authored layouts connected; generated layouts are grown by a connected frontier. No human playtest, rendered visual comparison, solution-order enumeration, or Android device test was conducted.

The next content decision should come from player observations: preserve the relaxed “untangle” promise if players enjoy safe discovery, or create a curated challenge track if they want more prediction and decision-making. Do not infer the answer from the score formula.
