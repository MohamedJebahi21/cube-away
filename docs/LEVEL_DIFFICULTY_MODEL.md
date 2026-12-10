# Arrow Hunt difficulty model — checkpoint (not approved)

Status: **analysis only. No campaign has been baked or exported.** This file is
the stop point. Final 100-level baking waits for the owner's explicit approval
of the model below, and the findings in section 3 should be fixed first.

## 1. What was measured

- Tool: `tools/level_generator/` (offline only, never loaded by the game).
  `bake_levels.gd` builds candidates with the existing `ArrowHuntGenerator`,
  `difficulty_metrics.gd` measures them, `candidate_rules.gd` applies the
  generator's own validity rules (solvable, ≤120 arrows, ≥95% face coverage
  on faces larger than 4×4, valid path shapes).
- 1,000 candidates, seeds `hash("exitvector-candidate-N")`, size slot `N % 100`
  spread over levels 1–100. Plus the current levels 1–60 for comparison.
- Per level: solver waves and dependency-chain depth, arrow count, density,
  path length and bends, share of arrows free at the start, and 200 seeded
  random playthroughs (a tapper picking any remaining arrow) giving average
  choices per step, forced-move share, blocked-tap rate and how far a random
  tapper gets before the third mistake.
- Metrics per candidate: `tools/level_generator/analysis/candidate_metrics.csv`.
  Raw layouts: `tools/level_generator/out/candidates_*.jsonl`,
  `current_levels.jsonl` (generated, not shipped).

Measured (all 1,000 passed the hard rules):

| Metric | Min | Median | Max |
| --- | --- | --- | --- |
| Arrows | 19 | 120 | 120 |
| Cube size | 4 | 9 | 10 |
| Start free share | 0.25 | 0.40 | 0.86 |
| Chain depth | 1 | 3 | 4 |
| Solver waves | 2 | 4 | 5 |
| Avg choices per step | 4.6 | 23.3 | 26.3 |
| Random blocked-tap rate | 0.12 | 0.56 | 0.61 |
| Random progress at 3rd mistake | 1% | 2% | 56% |
| Build time (desktop) | 0.13 s | 3.4 s | 12.9 s |

Redundant metrics (|r| ≥ 0.9): arrows ≈ cube size (0.98); waves ≈ chain depth
(0.91); start-free share ≈ random blocked rate (−0.95) ≈ random progress (0.76).
So three independent signals remain: **size** (arrows), **guessing penalty**
(share blocked at the start) and **planning depth** (waves).

## 2. Proposed formula (for approval)

`score = mean(percentile(arrows), percentile(blocked_share), percentile(waves))`
over the candidate pool, 0–100. Equal weights because there is no human data
yet to justify anything else; weights must be re-fit after the human sample.

Proposed world ranges are the score quintiles of the accepted pool. On the
current pool they come out as:

| World | Score | Arrows | Cubes |
| --- | --- | --- | --- |
| 1 | 3–33 | 19–95 | 4–8 |
| 2 | 33–34 | 54–97 | 6, 8 |
| 3 | 34–65 | 22–120 | 4, 8–10 |
| 4 | 65 | 120 | 10 |
| 5 | 65–72 | 120 | 9–10 |

These ranges are **not usable yet**, for the reasons below.

## 3. Findings that block a good campaign

1. **Face layouts repeat.** Normalising each face for rotation and mirroring,
   the 1,000 candidates contain only 17 distinct 6×6 faces, 7 distinct 7×7,
   10 distinct 8×8 and 6 distinct 9×9. One 8×8 face appears 568 times. The
   random face search rarely succeeds at these sizes and the deterministic
   tiled/macro fallback takes over. 72% of same-size candidate pairs share at
   least half their faces. The current campaign has the same problem: 351 of
   353 same-size level pairs share at least one identical face; levels 13, 15
   and 18 share all six.
2. **The top end is flat.** All 400 size-10 candidates have identical metrics
   (120 arrows, 65% blocked, 4 waves, score 65.2). Worlds 4 and 5 would feel
   the same.
3. **Planning depth is shallow.** Chain depth never exceeds 4 and waves never
   exceed 5, so difficulty comes from board size and visual search, not
   planning.
4. **The current campaign is not monotonic.** Level 7 scores 4, level 1 scores
   27; levels 13–19 all score 32.6.
5. **Small tap targets** on 9×9 and 10×10 cubes (≈38–48 px at 720×1280) were
   left out of scope by the owner but limit how hard late worlds can be.
6. **No human calibration.** No human play sample exists. The random tapper
   measures how punishing guesses are, not how hard a level feels.

## 4. Recommended next steps (each needs the owner's go-ahead)

1. Fix the generator fallback so large faces vary: randomise tiling offsets,
   macro choice and per-face rotation/mirror, then re-run 1,000 candidates and
   re-check distinct faces (target: no face used in more than one level).
2. Vary the late game on something other than size, for example mixing a
   lower arrow cap with deeper chains, so worlds 4–5 differ from world 3.
3. Collect a human sample: 3–5 players, levels at five score points, record
   time, blocked taps and quits. Re-fit the weights.
4. Then approve the formula and ranges, and bake.

Approve this model, or approve the generator fix in step 1 first.
