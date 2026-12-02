# Levels, Modes and Progression

## Modes that exist in this source

### Campaign

The campaign is a fixed 100-level catalog split into five chapters of 20 levels. `LevelCatalog.get_level(index)` creates one of five authored levels for indices 0–4 and calls the deterministic builder for indices 5–99; it derives chapter/difficulty metadata without replacing level directions. Cached templates are duplicated on retrieval, including cube entries ([catalog](../../scripts/core/level_catalog.gd#L7)). There is no runtime random level generation.

### Daily puzzle

Daily challenge uses a local system date key (`YYYY-MM-DD`) and deterministically selects a campaign index within the highest unlocked level using `posmod(day * 37 + 11, highest_unlocked + 1)`. The selected date/level is saved and re-used for that day where valid. It uses the same campaign rules and board, is not a separate generated mechanic, and awards a once-per-date daily clear stat ([selection](../../scripts/core/player_records.gd#L15), [save/daily logic](../../scripts/core/save_manager.gd#L70)). It is offline and device-local.

### Other progression features

- Level selector with chapter tabs and locked/unlocked levels, limited by highest unlocked progression.
- Journal panel shows daily challenge, aggregate stats and achievements.
- Six achievement rules: first unique campaign clear, 10/25/50 unique levels, all 100 campaign levels, and first daily clear ([PlayerRecords](../../scripts/core/player_records.gd#L5)).
- No separate endless, timed, tutorial, challenge-room, multiplayer, or hint mode was found. `AdManager.request_rewarded_hint()` is currently unused and does not power an in-game hint control.

## Level data and generation

`LevelDefinition` includes inclusive min/max `Vector3i` bounds, a cube array, name/chapter/difficulty/metric metadata and design note. A cube has id, integer cell, exit enum and palette index. Validation checks inverted bounds, empty level, null cube, out-of-bounds cell, invalid or vertical direction, duplicate ID and duplicate cell ([definition validation](../../scripts/core/level_definition.gd#L31)).

Levels 1–5 come from `Level01` through `Level05` scripts and now store their solver-verified playable arrows explicitly. Their previous authored arrows were deadlocked under the horizontal-exit rules. Levels 6–100 are created from chapter dimensions, fixed count schedule, motif and variation indices. Chapter dimensions are 4×4×3, 4×4×4, 5×5×4, then 5×5×5 for the final two chapters; generated counts begin at 27, 42, 62, 82 and 102 and add one per level ([builder schedule](../../scripts/core/campaign_level_builder.gd#L11)).

Generation has no RNG or runtime state. It starts from a variation-selected corner, repeatedly builds the six-neighbor frontier inside bounds, and chooses the candidate minimizing a motif score with a deterministic tie-break. The five scoring shapes favor crossing arms, diagonal staircase, vertical columns, bridge rails, or a centered layered core ([shape recipe](../../scripts/core/campaign_level_builder.gd#L83)). Despite these names, the generator does not run a visual-distinctness or player-experience test; these are mathematical construction motifs.

Exit assignment is horizontal only. Each Y layer receives one of four signed X/Z potential orientations. For each cell, the algorithm considers directions that decrease its layer potential, prefers those with an occupied blocker along that ray (to create dependencies), and deterministically selects among them. If none is currently blocked, it selects one decreasing direction anyway. Since every move reduces a layer-local potential and there are no cross-layer arrows, each layer is acyclic and has a removal ordering ([exit recipe](../../scripts/core/campaign_level_builder.gd#L162)).

`LevelMetrics.analyze()` simulates rounds of all currently clear cubes, counts starting choices, wave widths/depth, occupied ray constraints/density, axis direction variety, blocker fan-out, exposed faces, interior voids and a lower-bound ordering entropy. The `solvable` flag is whether this repeated-removal process reaches zero remaining cubes. `difficulty_score()` is a weighted structural index: normalized depth .40, scarcity of initial choices .25, blocker density .15, direction variety .10, branching density .10; labels use fixed thresholds from Very Easy below .50 through Expert at .79+ ([metrics and score](../../scripts/core/level_metrics.gd#L7)). These are not time-to-solve, mistake rates, or player-tested difficulty.

## Current generated inventory (all 100)

Grid order is X×Y×Z. `Start` is number of initially clear cubes. `Depth` is the metric wave-depth (waves minus one), and `Constraints` counts occupied cells encountered along cube exit rays, not unique blockers. `Score` is the exact current deterministic score rounded to three decimals. The generator was queried against current source with Godot 4.7.2. A separate read-only audit script called `LevelDefinition.validate()` and ran the same greedy legal-removal pattern used by `TestCampaign`: all 100 definitions had zero validation errors and all 100 cubes cleared for every level. This is evidence for static solvability/shape validity, not human difficulty or UI playtesting.

| # | Chapter | Cubes | Grid | Difficulty (score) | Start | Depth | Constraints |
|---:|---|---:|:---:|---|---:|---:|---:|
| 1 | Getting Started | 10 | 3×3×2 | Very Easy (.478) | 3 | 2 | 10 |
| 2 | Getting Started | 14 | 3×3×2 | Easy (.542) | 4 | 3 | 14 |
| 3 | Getting Started | 18 | 3×3×2 | Easy (.570) | 3 | 3 | 19 |
| 4 | Getting Started | 22 | 3×3×3 | Easy (.549) | 4 | 3 | 24 |
| 5 | Getting Started | 26 | 3×3×3 | Medium (.642) | 3 | 4 | 34 |
| 6 | Getting Started | 27 | 4×4×3 | Easy (.582) | 7 | 4 | 34 |
| 7 | Getting Started | 28 | 4×4×3 | Medium (.615) | 6 | 5 | 31 |
| 8 | Getting Started | 29 | 4×4×3 | Easy (.578) | 7 | 4 | 34 |
| 9 | Getting Started | 30 | 4×4×3 | Medium (.660) | 6 | 5 | 42 |
| 10 | Getting Started | 31 | 4×4×3 | Medium (.662) | 6 | 5 | 40 |
| 11 | Getting Started | 32 | 4×4×3 | Easy (.588) | 7 | 4 | 39 |
| 12 | Getting Started | 33 | 4×4×3 | Medium (.680) | 5 | 5 | 46 |
| 13 | Getting Started | 34 | 4×4×3 | Easy (.580) | 8 | 4 | 40 |
| 14 | Getting Started | 35 | 4×4×3 | Medium (.654) | 7 | 5 | 47 |
| 15 | Getting Started | 36 | 4×4×3 | Medium (.643) | 7 | 5 | 47 |
| 16 | Getting Started | 37 | 4×4×3 | Medium (.643) | 5 | 4 | 53 |
| 17 | Getting Started | 38 | 4×4×3 | Medium (.677) | 5 | 5 | 54 |
| 18 | Getting Started | 39 | 4×4×3 | Medium (.676) | 6 | 5 | 55 |
| 19 | Getting Started | 40 | 4×4×3 | Medium (.674) | 6 | 5 | 56 |
| 20 | Getting Started | 41 | 4×4×3 | Hard (.695) | 5 | 5 | 61 |
| 21 | Building Skills | 42 | 4×4×4 | Hard (.750) | 4 | 6 | 65 |
| 22 | Building Skills | 43 | 4×4×4 | Hard (.723) | 6 | 6 | 65 |
| 23 | Building Skills | 44 | 4×4×4 | Medium (.600) | 9 | 4 | 64 |
| 24 | Building Skills | 45 | 4×4×4 | Hard (.732) | 6 | 6 | 71 |
| 25 | Building Skills | 46 | 4×4×4 | Hard (.742) | 5 | 6 | 72 |
| 26 | Building Skills | 47 | 4×4×4 | Hard (.722) | 7 | 6 | 72 |
| 27 | Building Skills | 48 | 4×4×4 | Hard (.700) | 9 | 6 | 72 |
| 28 | Building Skills | 49 | 4×4×4 | Medium (.622) | 8 | 4 | 75 |
| 29 | Building Skills | 50 | 4×4×4 | Hard (.732) | 7 | 6 | 78 |
| 30 | Building Skills | 51 | 4×4×4 | Hard (.742) | 6 | 6 | 78 |
| 31 | Building Skills | 52 | 4×4×4 | Hard (.733) | 7 | 6 | 83 |
| 32 | Building Skills | 53 | 4×4×4 | Hard (.738) | 6 | 6 | 85 |
| 33 | Building Skills | 54 | 4×4×4 | Hard (.737) | 7 | 6 | 84 |
| 34 | Building Skills | 55 | 4×4×4 | Hard (.737) | 7 | 6 | 87 |
| 35 | Building Skills | 56 | 4×4×4 | Hard (.750) | 6 | 6 | 95 |
| 36 | Building Skills | 57 | 4×4×4 | Hard (.755) | 6 | 6 | 98 |
| 37 | Building Skills | 58 | 4×4×4 | Hard (.728) | 8 | 6 | 94 |
| 38 | Building Skills | 59 | 4×4×4 | Hard (.757) | 6 | 6 | 102 |
| 39 | Building Skills | 60 | 4×4×4 | Hard (.770) | 5 | 6 | 106 |
| 40 | Building Skills | 61 | 4×4×4 | Hard (.781) | 4 | 6 | 112 |
| 41 | Advanced Thinking | 62 | 5×5×4 | Medium (.673) | 9 | 5 | 100 |
| 42 | Advanced Thinking | 63 | 5×5×4 | Hard (.725) | 9 | 6 | 109 |
| 43 | Advanced Thinking | 64 | 5×5×4 | Medium (.687) | 10 | 5 | 112 |
| 44 | Advanced Thinking | 65 | 5×5×4 | Expert (.794) | 9 | 7 | 117 |
| 45 | Advanced Thinking | 66 | 5×5×4 | Expert (.792) | 7 | 7 | 109 |
| 46 | Advanced Thinking | 67 | 5×5×4 | Expert (.794) | 8 | 7 | 118 |
| 47 | Advanced Thinking | 68 | 5×5×4 | Hard (.762) | 11 | 7 | 108 |
| 48 | Advanced Thinking | 69 | 5×5×4 | Hard (.691) | 10 | 5 | 126 |
| 49 | Advanced Thinking | 70 | 5×5×4 | Expert (.797) | 9 | 7 | 125 |
| 50 | Advanced Thinking | 71 | 5×5×4 | Expert (.807) | 8 | 7 | 129 |
| 51 | Advanced Thinking | 72 | 5×5×4 | Expert (.808) | 8 | 7 | 133 |
| 52 | Advanced Thinking | 73 | 5×5×4 | Hard (.784) | 8 | 7 | 126 |
| 53 | Advanced Thinking | 74 | 5×5×4 | Medium (.686) | 10 | 5 | 128 |
| 54 | Advanced Thinking | 75 | 5×5×4 | Expert (.802) | 9 | 7 | 140 |
| 55 | Advanced Thinking | 76 | 5×5×4 | Expert (.800) | 9 | 7 | 139 |
| 56 | Advanced Thinking | 77 | 5×5×4 | Expert (.803) | 9 | 7 | 145 |
| 57 | Advanced Thinking | 78 | 5×5×4 | Hard (.788) | 10 | 7 | 144 |
| 58 | Advanced Thinking | 79 | 5×5×4 | Hard (.751) | 9 | 6 | 142 |
| 59 | Advanced Thinking | 80 | 5×5×4 | Expert (.805) | 9 | 7 | 152 |
| 60 | Advanced Thinking | 81 | 5×5×4 | Expert (.806) | 9 | 7 | 153 |
| 61 | Expert Challenges | 82 | 5×5×5 | Hard (.748) | 9 | 6 | 155 |
| 62 | Expert Challenges | 83 | 5×5×5 | Expert (.844) | 9 | 8 | 159 |
| 63 | Expert Challenges | 84 | 5×5×5 | Hard (.729) | 13 | 6 | 161 |
| 64 | Expert Challenges | 85 | 5×5×5 | Expert (.862) | 9 | 8 | 175 |
| 65 | Expert Challenges | 86 | 5×5×5 | Expert (.854) | 8 | 8 | 163 |
| 66 | Expert Challenges | 87 | 5×5×5 | Expert (.800) | 10 | 7 | 167 |
| 67 | Expert Challenges | 88 | 5×5×5 | Expert (.838) | 11 | 8 | 164 |
| 68 | Expert Challenges | 89 | 5×5×5 | Hard (.740) | 12 | 6 | 170 |
| 69 | Expert Challenges | 90 | 5×5×5 | Expert (.861) | 10 | 8 | 187 |
| 70 | Expert Challenges | 91 | 5×5×5 | Expert (.867) | 8 | 8 | 179 |
| 71 | Expert Challenges | 92 | 5×5×5 | Expert (.805) | 10 | 7 | 182 |
| 72 | Expert Challenges | 93 | 5×5×5 | Expert (.863) | 8 | 8 | 188 |
| 73 | Expert Challenges | 94 | 5×5×5 | Hard (.747) | 11 | 6 | 184 |
| 74 | Expert Challenges | 95 | 5×5×5 | Expert (.861) | 10 | 8 | 197 |
| 75 | Expert Challenges | 96 | 5×5×5 | Expert (.868) | 9 | 8 | 201 |
| 76 | Expert Challenges | 97 | 5×5×5 | Expert (.858) | 10 | 8 | 199 |
| 77 | Expert Challenges | 98 | 5×5×5 | Expert (.851) | 11 | 8 | 196 |
| 78 | Expert Challenges | 99 | 5×5×5 | Hard (.765) | 9 | 6 | 200 |
| 79 | Expert Challenges | 100 | 5×5×5 | Expert (.863) | 10 | 8 | 206 |
| 80 | Expert Challenges | 101 | 5×5×5 | Expert (.865) | 10 | 8 | 210 |
| 81 | Master Challenges | 102 | 5×5×5 | Expert (.875) | 8 | 8 | 212 |
| 82 | Master Challenges | 103 | 5×5×5 | Expert (.896) | 6 | 8 | 228 |
| 83 | Master Challenges | 104 | 5×5×5 | Hard (.761) | 10 | 6 | 211 |
| 84 | Master Challenges | 105 | 5×5×5 | Expert (.868) | 10 | 8 | 225 |
| 85 | Master Challenges | 106 | 5×5×5 | Expert (.874) | 8 | 8 | 223 |
| 86 | Master Challenges | 107 | 5×5×5 | Expert (.882) | 8 | 8 | 231 |
| 87 | Master Challenges | 108 | 5×5×5 | Expert (.873) | 9 | 8 | 230 |
| 88 | Master Challenges | 109 | 5×5×5 | Expert (.875) | 9 | 8 | 232 |
| 89 | Master Challenges | 110 | 5×5×5 | Expert (.879) | 9 | 8 | 238 |
| 90 | Master Challenges | 111 | 5×5×5 | Expert (.896) | 6 | 8 | 245 |
| 91 | Master Challenges | 112 | 5×5×5 | Expert (.882) | 8 | 8 | 245 |
| 92 | Master Challenges | 113 | 5×5×5 | Expert (.907) | 5 | 8 | 261 |
| 93 | Master Challenges | 114 | 5×5×5 | Expert (.886) | 8 | 8 | 253 |
| 94 | Master Challenges | 115 | 5×5×5 | Expert (.894) | 7 | 8 | 258 |
| 95 | Master Challenges | 116 | 5×5×5 | Expert (.901) | 6 | 8 | 262 |
| 96 | Master Challenges | 117 | 5×5×5 | Expert (.889) | 8 | 8 | 259 |
| 97 | Master Challenges | 118 | 5×5×5 | Expert (.895) | 7 | 8 | 265 |
| 98 | Master Challenges | 119 | 5×5×5 | Expert (.905) | 6 | 8 | 276 |
| 99 | Master Challenges | 120 | 5×5×5 | Expert (.905) | 6 | 8 | 278 |
| 100 | Master Challenges | 121 | 5×5×5 | Expert (.898) | 7 | 8 | 276 |

## Progression and quality observations

Cube count strictly increases across the catalog, but it is a poor stand-in for puzzle difficulty. The structural labels reverse sharply at transitions (for example 22 Hard → 23 Medium; 40 Hard → 41 Medium; 52 Hard → 53 Medium; 62 Expert → 63 Hard). Several chapters contain many recipes with the same dimensions and motif family, making visual repetition likely. The exact geometry has not been inspected with a 100-image gallery or human blind playtest in this audit.

The `TestCampaign` source asserts each level validates, has a unique signature, has at least one but not all cubes free initially, clears with a greedy solver, and that chapter mean score rises; it also checks the four horizontal directions ([campaign test](../../tests/test_campaign.gd#L9)). That test runner is **not reported as run**. The independent temporary audit covered only per-level validation and greedy clearing, not uniqueness, difficulty progression, initial-choice criterion, or all test assertions.

Chapter-level access comes from current level and highest unlocked indices. Completion unlocks at most the next level; replaying older levels does not remove prior unlocks. Campaign progress advances only on campaign completion. Daily completion is separately tracked by date. The UI provides chapter tabs, progress label and level buttons; no separate explicit tutorial mode is wired.

## Difficulty caveat

The score is deterministic code math and labeled for content organization. It has no player solve time, retry count, perceived complexity, age/accessibility setting, or trained model. A player could find an Expert shape easy if it has many visible choices, while another medium-labeled one may be hard to read from the camera. Validate intended sequencing with players before using those labels as promises.
