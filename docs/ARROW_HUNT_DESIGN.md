# Arrow Hunt design

**Checked against source:** 2026-12-17. Arrow Hunt is Exit Vector's main mode. Code wins if this page disagrees; the earlier long design record is in Git history (before commit `8e68e52`).

## The puzzle

- One cube, `N × N` cells per face (`N` = 4 to 10). Every face is covered by bent line arrows.
- A **line arrow** (`LineArrow`) is an orthogonal path of 2–9 cells on one face, stored tail first. Its head's last step gives its exit direction.
- Tap any cell of an arrow's body to select it.
- An arrow is **free** when every cell on the straight ray from its head to the face edge is empty (`ArrowHuntGrid.sweep`). A free arrow slides out head-first like a snake and leaves empty cells behind.
- A **blocked** arrow advances to the first blocker, flashes red and returns. Nothing in the model changes.
- The level ends when the last arrow leaves.

The model also supports wrap and double-ended arrows (`SurfaceArrow.ArrowType`); the shipped packs contain only standard line arrows.

## Stars, hints and assist

| Thing | Rule (`ArrowHuntScoring`) |
| --- | --- |
| Mistake stars | 3 per level. Each blocked tap removes one. |
| Out of stars | The 3rd blocked tap ends the run: *Retry* or *Home*. |
| Stars earned | Stars left at the end: 3 / 2 / 1. |
| Hints | 3 per level; a gold pulsing copy of one free arrow (no pulse with reduced motion). Restart refills them. |
| Assist | Optional, Settings, for that session. The Clear button removes a free arrow; an assisted clear earns 0 stars. |

Blocked taps are `moves − removed arrows`, so no extra save field is needed.

## Content

All shipped levels are fixed data, built and checked offline. The phone never generates a level.

| Pack | File | Levels | Notes |
| --- | --- | --- | --- |
| Campaign | `data/campaign/campaign_levels.json` | 100 | 5 worlds × 20, ordered by difficulty score |
| Daily | `data/daily/daily_levels.json` | 366 | Entry `day_number % 366` by UTC date; 6–10 cells per edge |
| Playtest | `data/playtest/playtest_levels.json` | 10 | Debug builds only, for calibrating difficulty |

| World | Cells per edge | Arrows |
| ---: | --- | --- |
| 1 | 4–6 | 21–63 |
| 2 | 5–8 | 36–105 |
| 3 | 7–8 | 54–113 |
| 4 | 8–9 | 84–119 |
| 5 | 8–10 | 101–120 |

Levels 1–5 are 4 × 4 tutorial cubes. How candidates were scored and picked is in [LEVEL_DIFFICULTY_MODEL.md](LEVEL_DIFFICULTY_MODEL.md); the tools are described in the [architecture guide](AI_TOOL_GUIDE.md#making-levels).

Checked by `tests/test_campaign_packs.gd` and `tests/test_face_variety.gd`: pack sizes (100 and 366), every level loads and the solver clears it, the campaign score never goes down, each world holds 20 levels, no face is used twice across the campaign and dailies, two days in a row never share a cube size, and a date always gets the same puzzle. When the packs were exported, arrows were re-headed so no face has more than 35% pointing one way.

## Look

- Opaque cube, camera-relative three tones (`shaders/cube_face_tone.gdshader`): white top, `#E9EDF2` and `#C9CEDD` sides. Soft floor shadow, warm background.
- Arrow ink plum `#2B2233` (skins: Classic, Mint, Coral, Gold). Strokes 0.30 cell, heads 0.90 cell, turn joins 0.12 cell, 0.12-cell inset from face edges.
- Default view fits the cube's projected corners to 88% of the safe play width, centred between the HUD and the bottom actions (`ArrowHuntFraming`).
- One-finger trackball rotation with no pitch limit; pinch zoom; Reset view.

## Flow

1. Home → **Play** opens the next unbeaten campaign level; **Level map** opens any unlocked level; **Daily** opens today's puzzle.
2. First run shows a short tutorial: rotate, find a free arrow, blockers, hints.
3. During play the HUD shows the level, mistake stars and arrows left at the top; Hint and Reset at the bottom; Pause holds Restart, Levels, Settings and Home.
4. Completion shows the stars and Next. Daily completion shows the streak and a spoiler-free Share.
5. Runs resume after pause or restart. Old run snapshots from an earlier format are discarded once; stars and unlocks stay.

## Open questions

- Real-phone touch feel, especially on 10 × 10 faces at 720 px wide.
- Whether players find World 5 too long; the playtest pack is there to measure it.
