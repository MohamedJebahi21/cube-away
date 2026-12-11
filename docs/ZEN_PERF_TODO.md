# Branch `agent/zen-perf` — TODO with evidence

Baseline: `0dc07ac` (main). Commits on this branch: `eaa2f2a` (code + tests),
`a1c07e2` (offline level tools + metrics), `938aa61` (docs), this file.
Engine: Godot 4.7.2, headless, desktop Linux. No Android device run.

## Zen removal
- [x] Zen toggle, "Finish in Zen", Zen HUD state and Zen scoring removed — `eaa2f2a`. Proof: `grep -rni zen scripts scenes` only matches the sky shader's `zenith_color` and the legacy-key cleanup list in `save_manager.gd`.
- [x] Old saves: Zen keys dropped on load, stars/unlocks kept — `eaa2f2a`. Proof: `tests/test_save_durability.gd` ("the removed mode's keys are dropped on the next save").
- [x] Failure card offers only Retry/Home — `eaa2f2a`. Proof: `tests/test_scene_integrity.gd` ("out-of-stars card has no second-mode button"), `tests/test_arrow_hunt_failure_flow.gd`.
- [x] Run snapshot bumped to v3; older in-progress runs discarded — `eaa2f2a`.
- [x] Docs updated — `938aa61`. Historical TODO files (`FOLLOW_UP_TODO.md`, `ARROW_HUNT_TODO.md`) and the Settings/Daily mockup PNGs still mention Zen as history.

## Performance (before `0dc07ac` → after, same benchmark file)
- [x] Opening level N no longer builds levels 1..N−1 — `eaa2f2a`. Level 36: ~6.7 s → 255 ms. Proof: `tests/test_level_independence.gd` (clears the cache, asserts only one level built, layout unchanged).
- [x] Level map labels derived without generating levels — `eaa2f2a`.
- [x] Tap recolour touches only changed arrows — `eaa2f2a`. `tests/benchmark_arrow_hunt.gd`: level 12 282 → 3 µs, level 36 734 → 9 µs.
- [x] Fly-out frame reuses meshes — level 12 110 → 92 µs, level 36 144 → 82 µs.
- [x] Grid lookups use integer keys — `is_free` level 36 10.2 → 6.3 µs (level 12 noise: 4.3 → 9.1 µs, both negligible).
- [x] Run-save writes batched (2 s) with flush on pause, background, failure, Settings, exit — `eaa2f2a`. Proof: `tests/test_run_save_batching.gd`.

## Code quality
- [x] Duplicate `scripts/ui/ui_palette.gd` removed in favour of `ui/theme/palette.gd` — `eaa2f2a`.
- [x] Developer-only save note removed from level map; empty HUD stars higher contrast — `eaa2f2a`.
- [ ] Not done (left for a later pass, to keep this branch reviewable): splitting the large scripts (`arrow_hunt_mode.gd`, `save_manager.gd`), typed result classes instead of dictionaries, removing unused ad/demo stubs, audio-fallback synthesis guard, Home cube idle spin.

## Difficulty analysis (checkpoint)
- [x] Offline tools `tools/level_generator/` (never loaded by the game) — `a1c07e2`.
- [x] 1,000 candidates measured; CSV at `tools/level_generator/analysis/candidate_metrics.csv` — `a1c07e2`. Raw layouts are git-ignored (`tools/level_generator/out/`).
- [x] `docs/LEVEL_DIFFICULTY_MODEL.md` with formula, five ranges and blocking findings — `938aa61`.
- [x] Generator fix (offline `tools/level_generator/partition_generator.gd`): 1,000 new candidates, 0 rejected, no 5×5–10×10 face repeats, chain depth up to 14, size-10 metrics vary. Proof: `docs/LEVEL_DIFFICULTY_MODEL.md` section 5, `analysis/partition_metrics.csv`, `tests/test_partition_generator.gd`.
- [ ] Human calibration — not done (needs 3–5 players).
- [ ] **STOP: final 100-level campaign and daily puzzles NOT baked or exported.** Waiting for the owner's explicit approval.

## Verification (on the final tree)
- `godot --headless --script res://tests/run_tests.gd` → `RESULT: all ... tests passed`.
- `tests/test_scene_integrity.gd` → `RESULT: scene integrity and layout checks passed`.
- Gameplay smoke test → `RESULT: gameplay smoke test passed`.
- Screenshot captures were not refreshed on this branch.
