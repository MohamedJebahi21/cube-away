# Branch `agent/zen-perf` — TODO with evidence

Baseline: `0dc07ac` (main). Commits on this branch: `eaa2f2a` (code + tests), `4458b38` / `3e6b577` / `2f23076` (cleanup),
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
- [x] Audio fallback synthesis guard — `eaa2f2a`. Fallback cues are Callables run only when no recorded file ships, cached across scene reloads (`scripts/game/audio_manager.gd`).
- [x] Home cube idle spin — `eaa2f2a`. Spin and hero-viewport rendering stop while a page covers Home and while the app is backgrounded (`scripts/ui/home_menu.gd`).
- [x] Typed result classes — `4458b38`. `ArrowHuntSweep`, `ArrowHuntRemoval`, `ArrowHuntSolveResult` replace the gameplay-path dictionaries. Proof: full suite passes; `tests/test_arrow_hunt_data.gd` reads the typed fields.
- [x] Unused ad stub removed — `3e6b577`. `scripts/monetization/ad_manager.gd` deleted; Hint calls the hint directly. The 6-SIDE demo catalog is not unused (it drives the 6-SIDE mode) and stays.
- [x] Largest script split — `2f23076`. `hud.gd` 1,821 → 1,454 lines plus `hud_style.gd` (78) and `hud_level_select.gd` (305); a script check confirmed every function, var, const and signal moved exactly once.
- [ ] Still large, left as is: `arrow_hunt_generator.gd` (1,369), `arrow_hunt_hud.gd` (1,201), `home_menu.gd` (979). Splitting them is cosmetic and riskier than its value before launch.

## Difficulty analysis (checkpoint)
- [x] Offline tools `tools/level_generator/` (never loaded by the game) — `a1c07e2`.
- [x] 1,000 candidates measured; CSV at `tools/level_generator/analysis/candidate_metrics.csv` — `a1c07e2`. Raw layouts are git-ignored (`tools/level_generator/out/`).
- [x] `docs/LEVEL_DIFFICULTY_MODEL.md` with formula, five ranges and blocking findings — `938aa61`.
- [x] Generator fix (offline `tools/level_generator/partition_generator.gd`): 1,000 new candidates, 0 rejected, no 5×5–10×10 face repeats, chain depth up to 14, size-10 metrics vary. Proof: `docs/LEVEL_DIFFICULTY_MODEL.md` section 5, `analysis/partition_metrics.csv`, `tests/test_partition_generator.gd`.
- [ ] Human calibration — not done (needs 3–5 players).
- [x] **Final 100-level campaign and 366 daily puzzles baked** after the owner approved the model on 2026-12-14. Evidence: `data/campaign/campaign_levels.json`, `data/daily/daily_levels.json`, `tests/test_campaign_packs.gd`, LEVEL_DIFFICULTY_MODEL.md section 6.

## Verification (on the final tree)
- `godot --headless --script res://tests/run_tests.gd` → `RESULT: all ... tests passed`.
- `tests/test_scene_integrity.gd` → `RESULT: scene integrity and layout checks passed`.
- Gameplay smoke test → `RESULT: gameplay smoke test passed`.
- Screenshot captures were not refreshed on this branch.
