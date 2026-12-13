# Playtest: calibrating the difficulty model

The 100-level campaign is not made until the owner approves the difficulty
model in [LEVEL_DIFFICULTY_MODEL.md](LEVEL_DIFFICULTY_MODEL.md). This playtest
checks the model against real players first.

## The pack

`data/playtest/playtest_levels.json`: 10 levels from the offline partition
generator, two from each proposed world, picked at the 5th, 15th, … 95th
percentile of the difficulty score over the 1,000 measured candidates.

| Level | World | Score | Cube | Arrows | Candidate |
| --- | --- | --- | --- | --- | --- |
| 1 | 1 | 4.9 | 5×5 | 36 | 208 |
| 2 | 1 | 15.6 | 5×5 | 34 | 605 |
| 3 | 2 | 25.9 | 7×7 | 70 | 424 |
| 4 | 2 | 37.6 | 7×7 | 60 | 721 |
| 5 | 3 | 47.4 | 9×9 | 96 | 55 |
| 6 | 3 | 55.0 | 9×9 | 97 | 51 |
| 7 | 4 | 62.0 | 10×10 | 120 | 193 |
| 8 | 4 | 68.5 | 10×10 | 119 | 482 |
| 9 | 5 | 75.5 | 10×10 | 116 | 492 |
| 10 | 5 | 82.9 | 10×10 | 120 | 873 |

Rebuild it (same candidates give the same levels):

```
godot --headless --path . --script res://tools/level_generator/export_pack.gd -- \
    --kind playtest --candidates 208,605,424,721,55,51,193,482,492,873 \
    --out res://data/playtest/playtest_levels.json
```

The export re-checks every level against the game's rules and the solver and
writes nothing if any fails. `tests/test_level_pack.gd` checks the shipped file.

## Running it

1. Build the debug APK (README → Android export) and install it on each
   tester's phone. A fresh install shows the first-run tutorial first, which is
   what a new player sees.
2. Ask 3–5 people who have not played the game to open Settings → Playtest
   and play levels 1 to 10 in order. Don't help them; three mistakes end a
   level, and they can Try again or move on.
3. After each level they tap how hard it felt: 1 easy … 5 too hard.
4. When they are done (or give up), they tap **Copy results** and send you the
   text.

## What gets recorded

Per level: tries, clears, out-of-stars fails, quits (Restart, Next or Home
before the end, after at least one move or hint), best stars, first-clear try
and time, mistakes, hints used, Assist use, total time and the 1–5 rating.
Stored in the `playtest` save section only; campaign stars, unlocks and the
saved campaign run are untouched. Settings → Playtest → Reset results clears it.

## Reading the results

Signs the model needs changing before the bake:

- World 1 levels (1–2) not cleared on the first or second try, or rated 4–5:
  the start is too harsh (the new boards start more blocked). Lower
  `mean_length` and `depth_bias` for world 1.
- Ratings or tries not rising from level 1 to 10: the score does not match what
  players feel; reweight the formula.
- Levels 7–10 rated 1–2: the top end is too easy.
- Heavy hint use on a level: it relies on guessing.
