# Arrow Hunt difficulty model — approved and baked

> **2026-12-14:** the owner approved the section 5 model without waiting for
> playtest results ("Approve model, bake levels"). The campaign and dailies are
> baked; see section 6. Sections 1–5 are kept as the record of how the model
> was reached.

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
  `analyze_candidates.py`; metrics in `tools/level_generator/analysis/partition_metrics.csv`.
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


## 6. Baked content (2026-12-14)

Approved by the owner on 2026-12-14 without human calibration; re-fit the
weights once playtest results come in (Settings → Playtest still ships in debug
builds).

**What the game ships**
- `data/campaign/campaign_levels.json`: 100 levels, 5 worlds of 20, IDs `w1-01`…`w5-20`.
- `data/daily/daily_levels.json`: 366 puzzles, IDs `d-001`…`d-366`. A date
  plays entry `day_number % 366`, so two days in a row always differ and the
  list repeats yearly.
- `ArrowHuntGenerator.build_level(i)` and `build_daily_level(date)` read these
  packs. The phone never generates a campaign or daily level. The generator is
  only used for explicit seeds (tests and tools), and as a backup if a pack is missing.
- `SaveManager.ARROW_HUNT_LEVEL_COUNT` is 100 (was 36). Progress stops at level
  100. Run snapshots moved to version 5, so a level that was in progress starts
  fresh once. Stars and unlocks are kept.

**How it was made (reproducible)**
1. `bake_levels.gd -- --generator partition` rebuilt the 1,000 scored
   candidates. They matched `tools/level_generator/analysis/partition_metrics.csv` exactly.
2. `curate_campaign.py` picks levels with the section 5 rules. It drops
   candidates with two identical faces, makes levels 1–5 4×4 tutorials, spreads
   20 levels evenly over each world's score range (preferring the smaller cube
   at similar scores, for bigger taps), and allows no shared face anywhere.
   Dailies are 366 unused 6×6–10×10 candidates with scores 15–65, spread over
   that band and shuffled so neighbouring days never repeat a cube size.
   Output: `tools/level_generator/analysis/curation.json`.
3. `export_pack.gd -- --balance` rebuilds each pick and re-heads arrows so no
   face has more than 35% of its arrows pointing one way. A third of the raw
   candidate faces broke that rule, up to 77% one way. It then checks the hard
   rules and the solver.
4. `finalize_packs.py` re-scores each level against the original pool. Head
   balancing moves blocked share a little, which shifts some scores by up to
   about 10. It keeps the tutorials first, sorts levels 6–100 by score, cuts
   them into worlds, and fails on any repeated face.

| World | Levels | Score | Arrows | Cube sizes |
| --- | --- | --- | --- | --- |
| 1 | 1–20 | 1–20 | 21–63 | 4, 5, 6 |
| 2 | 21–40 | 20–40 | 36–105 | 5, 6, 7, 8 |
| 3 | 41–60 | 40–54 | 54–113 | 7, 8 |
| 4 | 61–80 | 55–70 | 84–119 | 8, 9 |
| 5 | 81–100 | 71–93 | 101–120 | 8, 9, 10 |

Checked by `tests/test_campaign_packs.gd`. Every entry loads, validates and is
solver-solvable, scores never drop, no face is used twice across all 466
levels, a date always gets the same daily, and neighbouring dates differ.
`scripts/release/preflight.py` checks both packs and that the release preset
exports `data/*.json`.
