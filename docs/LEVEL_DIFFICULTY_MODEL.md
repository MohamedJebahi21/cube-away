# Arrow Hunt difficulty model — checkpoint (not approved)

> **Update 2026-12-11:** step 1 below (generator fix) is done offline, see
> section 5. Sections 1–4 describe the first analysis of the runtime generator
> and are kept for comparison. The proposal to approve is now section 5.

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


## 5. Generator fix and revised proposal (2026-12-11)

### What changed
- New offline generator `tools/level_generator/partition_generator.gd`
  (never loaded by the game; the shipped runtime generator is unchanged).
  It splits each face into random paths that follow the game's own path-shape
  rules, picks each path's head so no two paths block each other in a loop,
  can search for longer dependency chains (`depth_bias`), then numbers arrows
  in topological order so the existing reverse-ID solution and solver apply.
- Knobs per candidate: `mean_length` 3.2–5.6 cells per arrow and
  `depth_bias` 0–1, drawn from the candidate's seed. Cube size per slot is the
  campaign's existing size curve.
- `bake_levels.gd -- --generator partition`; analysis with
  `analyze_candidates.py`; metrics in `analysis/partition_metrics.csv`.
- Test: `tests/test_partition_generator.gd` (rules + solver on sizes 4–10,
  determinism, seed variety).

### Results, 1,000 candidates (0 rejected by the hard rules)

| Size | Candidates | Distinct faces / faces | Same-size pairs sharing a face |
| --- | --- | --- | --- |
| 4 | 50 | 224 / 300 | 103 / 1,225 |
| 5 | 50 | 300 / 300 | 0 |
| 6 | 90 | 540 / 540 | 0 |
| 7 | 70 | 420 / 420 | 0 |
| 8 | 190 | 1,140 / 1,140 | 0 |
| 9 | 150 | 900 / 900 | 0 |
| 10 | 400 | 2,400 / 2,400 | 0 |

Before: 6 distinct 9×9 faces, one 8×8 face used 568 times, 72% of same-size
pairs sharing half their faces. 4×4 still repeats a little (only 16 cells);
the curator must reject 4×4 levels that share a face.

| Size | Arrows | Waves | Chain depth | Start blocked share |
| --- | --- | --- | --- | --- |
| 4 | 19–30 | 3–5 | 2–4 | 0.45–0.76 |
| 6 | 37–65 | 5–10 | 3–9 | 0.59–0.86 |
| 8 | 67–118 | 7–16 | 5–14 | 0.68–0.88 |
| 10 | 107–120 | 9–18 | 5–14 | 0.75–0.92 |

- **Planning depth now exists:** chain depth up to 14 (was ≤ 4), waves up to
  18 (was ≤ 5).
- **The top end is no longer flat:** size-10 candidates have 255 distinct
  metric combinations (was 1).
- **Build time:** median 1.0 s, max 3.3 s per level on desktop with 200
  sampled playthroughs (old generator 3.4 s median, 12.9 s max, without them).
- **Watch:** boards are more blocked at the start (median 0.81 vs 0.56), so a
  guessing player hits the 3-mistake limit sooner. Only human play can say
  whether that is fun or harsh. Lower `mean_length`/`depth_bias` in world 1
  if testers struggle.
- Redundant pairs (|r| ≥ 0.8): arrows ~ waves (0.92), waves ~ chain depth
  (0.87), blocked share ~ random progress (−0.86). Waves now carry both size
  and planning, which the equal-weight score already reflects.

### Revised proposal (for approval)

Same formula as section 2: `score = mean(percentile(arrows),
percentile(blocked_share), percentile(waves))`, 0–100 over the accepted pool.
World ranges are the score quintiles; on this pool:

| World | Score | Arrows | Cube sizes | Waves |
| --- | --- | --- | --- | --- |
| 1 | 0–22 | 19–93 | 4–8 | 3–10 |
| 2 | 22–42 | 36–116 | 5–10 | 6–13 |
| 3 | 42–58 | 58–120 | 7–10 | 9–15 |
| 4 | 58–72 | 90–120 | 8–10 | 10–17 |
| 5 | 72–94 | 100–120 | 8–10 | 13–18 |

Curation rules for the bake: 20 per world, sorted by score within a world;
no two levels share a face; no score drop of more than 5 points from one
level to the next within a world; levels 1–5 stay 4×4 tutorials.

### Still open before baking
1. Human sample (3–5 players, about 10 levels across the five worlds):
   time, blocked taps, quits. Re-fit weights if needed.
2. Owner approval of this formula and these ranges. **Nothing is baked or
   exported until then.**

### Playtest (2026-12-12)
The owner chose to playtest before approving. A 10-level pack (two levels per
proposed world, at the 5th–95th score percentiles) ships in the debug build
under Settings → Playtest and records tries, fails, mistakes, hints, time and a
1–5 felt-difficulty rating per level. How to run it and read the results:
[PLAYTEST.md](PLAYTEST.md). The model stays unapproved and the campaign
unbaked until the owner reviews the results.
