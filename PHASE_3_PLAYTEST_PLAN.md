# Cube Away — Phase 3 Playtest Plan

> **Historical planning snapshot:** This plan was written before the current visual and HUD pass. Use it as a question list, not as a description of the current build. For current behavior see [`docs/game-documentation/IMPLEMENTATION_STATUS.md`](docs/game-documentation/IMPLEMENTATION_STATUS.md).

## Purpose

Phase 1's remaining high-priority product question is whether the campaign's safe, relaxed untangling loop is enjoyable as designed, or whether players expect more move planning. This plan gathers that evidence before changing puzzle rules, campaign generation, or difficulty labels.

This is a small exploratory playtest, not a statistically representative study. It needs a few willing players and honest observations; no personal details or recordings are needed.

## Session setup

- Invite 3–5 willing friends or family members with different puzzle-game experience. Let anyone skip or stop at any time.
- For a first-run session, reset the game to Level 1 and let the player begin without coaching. After that, explain that the arrow indicates a straight exit direction and cubes in the way block the move.
- Use the current Phase 2 build. Do not change the rules, add penalties, or tune labels during these sessions.
- Observe directly. Do not record names, audio, or video.
- Ask players to say what they expect a move or camera gesture to do, but let them play naturally if they prefer not to think aloud.

## Levels and order

| Level | Why it is included | Structural facts |
| ---: | --- | --- |
| 1 — First Light | First-run instruction and rule comprehension | 10 cubes, 3 initially free, 3 clear waves, Very Easy |
| 20 — Layered core 03 | End-of-chapter difficulty before a reset | 41 cubes, 5 initially free, 6 waves, Hard |
| 50 — Layered core 02 | Mid-campaign higher-density puzzle | 71 cubes, 8 initially free, 8 waves, Expert |
| 100 — Layered core 04 | Late-campaign scale and sustained engagement | 121 cubes, 7 initially free, 9 waves, Expert |

If time allows, try Levels 40 and 41 back-to-back. The structural score drops from 0.781 to 0.673 at that chapter boundary; ask whether the change in perceived difficulty is noticeable. Do not treat the score as player difficulty evidence by itself.

## What to observe

For each level, note approximate values or short observations:

| Measure | What to record |
| --- | --- |
| Time to first move | Seconds from seeing the board to the first cube tap |
| Rule understanding | Can they explain why a cube can or cannot leave? |
| Move approach | Do they inspect arrows and predict paths, or tap to discover legal moves? |
| Blocked taps | Approximate count before the first few successful removals |
| Camera use | Whether they rotate; whether any arrow is hard to read |
| Interaction friction | Missed cube taps, accidental orbit, or confusion over HUD ownership |
| Engagement | Whether they continue willingly, request a break, or want to stop |
| Perceived difficulty | Ask “too easy, about right, or too hard?” |
| Desired experience | Ask “relaxing, strategic, or both?” and “what would you change?” |

Use estimates, not exact instrumentation. Avoid coaching until the player is stuck or asks for help; note when help was given.

## Short player questions

After Level 1:

1. “What does the arrow tell you?”
2. “What made a cube blocked?”
3. “Did you know you could rotate the board?”

After the later levels:

1. “Did you plan a few moves ahead, or mostly try cubes and learn from feedback?”
2. “Did a legal move ever feel risky?”
3. “Would you prefer this to stay relaxed, or would you also play optional levels that require more planning?”

## Notes template

Copy this section once per player. Do not include names or contact details.

```text
Player code (P1/P2…):
Puzzle-game experience: new / occasional / frequent

Level 1
Time to first move:
Explained arrow/blocker rule correctly: yes / partly / no
Blocked taps before first clear:
Rotated board: yes / no
Observed confusion or positive reaction:

Level 20
Completion / stopped:
Move approach:
Perceived difficulty: too easy / about right / too hard
Observed friction:

Level 50
Completion / stopped:
Move approach:
Perceived difficulty: too easy / about right / too hard
Observed friction:

Level 100
Completion / stopped:
Move approach:
Perceived difficulty: too easy / about right / too hard
Observed friction:

Overall: relaxing / strategic / both / neither
Would play another level: yes / unsure / no
Most useful change suggested:
``` 

## Decision guide

- If players enjoy the relaxed pace and use blocked feedback to explore, keep the core rules safe and make the campaign's relaxed identity clear.
- If players enjoy the game but consistently ask for more planning, prototype a small optional challenge track with authored choices. Keep it separate from the main campaign until tested.
- If players are confused by arrows or blocked feedback, improve teaching and feedback first; do not respond by adding penalties.
- If players stop because late levels feel long, inspect board scale, zoom/orbit comfort, and session length before changing rule complexity.
- If Level 40 feels difficult and Level 41 unexpectedly easy, treat that as a candidate progression issue for later calibration. Confirm the pattern across players before adjusting labels or layouts.

## Evidence limits

This protocol cannot establish market-wide appeal or a reliable difficulty scale. Small samples reveal usability and product-direction signals only. The results should guide the next prototype, followed by another playtest, rather than being presented as proof that the full campaign is balanced.
