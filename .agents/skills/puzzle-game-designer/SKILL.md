---
name: puzzle-game-designer
description: Design and implement polished, solver-checked puzzle mechanics and levels. Use when changing rules, generators, campaign content, hints, scoring, stars, difficulty, or replayability.
---

# Puzzle Game Designer

1. Read the current puzzle specification and identify the authoritative logical model; never duplicate legality in scenes, HUDs, colliders, or renderers.
2. Define the player goal, legal actions, blocked-action behavior, completion condition, and feedback before editing implementation.
3. Keep generated and hand-authored levels deterministic, bounded, and solver-checked. Reject unsolvable, ambiguous, degenerate, or accidental trivial layouts.
4. Preserve progression and save compatibility. Add migrations and regression coverage when level identity, stars, hints, moves, or run snapshots change.
5. Tune difficulty with measurable variables such as branching, dependency depth, occupancy, path length, blocker density, and mistake cost. Preserve tutorial readability.
6. Ensure a successful model update occurs before presentation animation; blocked moves leave model state and progress unchanged.
7. Validate representative seeds and level bands, then run the focused Godot tests and the full suite when shared rules or progression are touched. Report actual counts and failures.
