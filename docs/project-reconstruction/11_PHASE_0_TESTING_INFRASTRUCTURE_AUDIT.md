# Phase 0 — Testing Infrastructure Audit and Repair Plan

**Scope:** Read-only investigation of the current working tree as of 2026-12-01. No game source, tests, project configuration, export configuration, or Git refs were changed. A 100-level SVG gallery and this report are documentation artifacts under this directory.

## Executive findings

1. The eight failures in the current gesture test run are explained by a **worktree callback migration that the tests only partly followed**. `TapOrbitInput` changed from `_unhandled_input()` at committed HEAD to `_input()` in the current uncommitted source. The gesture helper now calls `_input()` for native touch events but still calls the nonexistent `_unhandled_input()` for mouse events. The tap-stress helper still calls the missing method for both mouse press and release. This is a test/API mismatch. It does **not**, by itself, establish that Android native touch is broken.
2. The standard test runner is unsafe against the developer's live profile. `TestCampaign` overwrites progress and settings and then resets progress to the defaults instead of restoring the old values. Smoke and tap-stress tests also write daily or campaign records/progression.
3. The current worktree is a substantial local variant. Local `origin/master` is one commit ahead of HEAD, and nine paths changed by that commit are also modified locally. The two versions contain overlapping but different input, cube-feedback, lifecycle and Android-export work. Do not pull, reset, merge, rebase or cherry-pick before reviewing the exact local diff.
4. Levels 1–5 retain hand-authored **cell layouts**, but their hand-entered exit directions are replaced by a deterministic horizontal recipe. The source makes that explicit. A current-source probe reconstructed the original entries: 6/10, 12/14, 12/18, 13/22 and 18/26 arrows differ in the catalog output. Raw Level 2–5 arrow sets fail the current greedy-clear metric, while the transformed catalog levels solve. The transformation therefore appears to repair solvability while changing the authored puzzle logic; comments describing the old arrow chains are stale.
5. A gallery of every current catalog level is available at [LEVEL_VISUAL_GALLERY.svg](LEVEL_VISUAL_GALLERY.svg). It shows every Y slice with the actual catalog arrows. All 100 levels were validated and solver-cleared by a read-only audit script in the preceding reconstruction pass.
6. The structural difficulty score tracks dependency depth very closely in this generated set (Pearson `r = 0.9827`, measured across the 100 current catalog entries). This is a relationship between two source-derived numbers, **not** evidence that the score correlates with human-perceived difficulty. No human playtest or solve-time data exists in the repository evidence examined here.

## 1. Input test mismatch: source evidence and meaning

### Current source and tests

Current `TapOrbitInput` defines:

```gdscript
func _input(event: InputEvent) -> void:
    # Handles native touch, mouse, pinch/wheel and HUD ownership.
```

See [tap_orbit_input.gd](../../scripts/input/tap_orbit_input.gd#L63). There is no `_unhandled_input()` function in the current file.

Current `test_gestures.gd` has a split dispatcher:

```gdscript
if event is InputEventScreenTouch or event is InputEventScreenDrag:
    _pointer._input(event)
else:
    _pointer._unhandled_input(event)
```

See [test_gestures.gd](../../tests/test_gestures.gd#L351). The second branch is invalid for this working-tree `TapOrbitInput`. It causes the logged “Nonexistent function `_unhandled_input`” errors. Mouse click, jitter, drag/orbit, hover and wheel checks then fail because their synthetic events never reach the classifier. Touch tests call `_input()` directly and mostly passed.

The separate stress test also dispatches mouse events to `_pointer._unhandled_input()` at [press](../../tests/test_tap_stress.gd#L352) and [release](../../tests/test_tap_stress.gd#L362). Its comments say it directly injects into the classifier, but its target method is stale. It was not run in the preceding reconstruction because it can mutate live save data and complete a board.

### Root cause is visible in Git history versus the worktree

At committed `HEAD` (`ae7bb05`), `TapOrbitInput` used `_unhandled_input()`. The dirty worktree replaces that method with `_input()` to receive native screen-touch events directly and mark board-owned events handled before GUI propagation. The worktree's gesture test was partially migrated: touch and drag now call `_input()`, mouse still calls `_unhandled_input()`. The stress helper was not migrated. This accounts for the exact failure pattern. The worktree change and the tests that consume it have drifted apart.

It matters that Godot treats these callbacks as different stages. The official [Node input documentation](https://docs.godotengine.org/en/stable/classes/class_node.html) describes `_input()` as the early callback and says `_unhandled_input()` runs only after earlier input and GUI processing leave the event unconsumed. The [Viewport.push_input documentation](https://docs.godotengine.org/en/stable/classes/class_viewport.html) describes the full callback order and provides a viewport-level route for injecting a synthetic event. The current test calls a callback method directly; that bypasses viewport dispatch, GUI arbitration, and the full event lifecycle.

This distinction leads to three separate conclusions:

- **Verified:** current mouse tests call a missing method and cannot test mouse classification.
- **Not established:** actual mouse or Samsung touch is broken in the running game. Current runtime `_input()` is present and current native-touch tests exercise it directly.
- **Still untested:** real viewport/Control propagation, event-consumed behavior, window-to-viewport coordinates, touch emulation, and device-specific Android interaction. Direct method calls are classifier tests, not end-to-end platform tests.

### Previous measured run

The current-tree gesture suite had already been run with Godot `4.7.2.stable.official.ed1daf0bf` during the reconstruction. It printed `RESULT: 8 failure(s)`: seven mouse assertions encountered the callback error; the eighth was `supported camera pitches keep the top-face badge visible`. This phase did not rerun that suite because the relevant source and test files have not changed since that recorded run.

The separate badge assertion is not part of the callback mismatch. It tests readability: a top-face cue cannot remain visible from every pitch the camera allows. It belongs in Phase 1 gameplay/readability verification, not in the Phase 0 test-harness patch.

## 2. Save contamination: exact side effects

The active save path is `user://progress.cfg` in [SaveManager](../../scripts/core/save_manager.gd#L5). There is one static path and no test-only storage injection.

### `run_tests.gd` → `TestCampaign.run()`

The standard runner calls `TestCampaign.run()` ([runner](../../tests/run_tests.gd#L10)). That suite writes these production-profile values ([save test](../../tests/test_campaign.gd#L85)):

1. `save_progress(2, 3)` changes current/highest progression.
2. `save_setting(haptics, false)` then sets it to `true`, without restoring its prior value.
3. `save_progress(999, 999)` verifies clamping to level 100.
4. The final “reset” calls `save_progress(0, 0)`.

Therefore, a normal successful run overwrites the user's campaign position/unlock with 0/0 and forces haptics on. It preserves other ConfigFile keys only because each save reloads and writes the same file. A script/runtime error before the final reset may leave an intermediate test value. The test neither snapshots nor restores the prior whole profile.

### Smoke and tap-stress tests

- `smoke_gameplay.gd` creates the real main scene. Its journal setup calls `SaveManager.daily_challenge_level()`, which persists a daily date/index if needed ([smoke path](../../tests/smoke_gameplay.gd#L96), [daily cache write](../../scripts/core/save_manager.gd#L75)). It then calls `_on_daily_play_pressed()` and greedily clears the daily board. Completion calls `record_completion()` and persists total clears, cubes removed, daily count/date and achievements-by-derivation ([smoke continuation](../../tests/smoke_gameplay.gd#L110), [completion writes](../../scripts/core/save_manager.gd#L90)).
- `test_tap_stress.gd` starts the actual main scene and calls `_on_level_selected(0)` to force a deterministic fixture ([stress setup](../../tests/test_tap_stress.gd#L50)). The manager handler saves selected progression ([level selection](../../scripts/game/game_manager.gd#L186)). Its stress phase attempts to clear the campaign board, which can record a completion. The current harness hits the stale callback before meaningful tap stress, but its save write occurs during setup.
- `performance_profile.gd` constructs the game and starts levels without selecting/completing them; source inspection shows no save call from the profiling path. It was run in the previous audit and did not change tracked project files.
- `TestPuzzleGrid`, `TestLevel01`, and `TestPlayerRecords` are pure checks and did not call `SaveManager`; those methods passed in the preceding safe run.

Do not run `tests/run_tests.gd`, `tests/smoke_gameplay.gd` or `tests/test_tap_stress.gd` against the user's ordinary Godot profile until isolated storage is in place.

## 3. Phase 0 repair plan (no implementation performed)

### A. Pick one declared input contract

The current `_input()` callback is part of the native-touch design and has explicit custom hit-testing: UI-origin touch/mouse is allowed to continue to the HUD, board-origin input is marked handled, and native touch suppresses emulated mouse duplicates. Do not mechanically rename this back to `_unhandled_input()` just to satisfy stale tests; that would change callback ordering and UI ownership.

For a future controlled change, test in two layers:

1. **Classifier tests:** send touch and mouse events to the same deliberate classifier entry point. If tests call a helper directly, name it as direct classifier coverage and assert emitted tap/orbit/zoom signals. Test every mouse branch through the actual current callback contract; never call `_unhandled_input()` unless the production script implements that contract.
2. **Viewport integration tests:** use Godot's `Viewport.push_input(event, true)` in an instantiated scene to exercise `_input()`, `Control._gui_input()`, handled state, viewport coordinates and subsequent callbacks in engine order. Cover a HUD button press, board press, board drag, overlay ownership, release and duplicate-touch behavior. The API's `in_local_coords=true` means test event positions use viewport-local coordinates.

Keep at least one physical Android test pass for native touch, slow drags, pinch, HUD buttons and missed/blocked cube taps. Headless input tests cannot verify Samsung digitizer behavior.

### B. Make save storage isolated before running integration suites

Preferred design for a later authorized implementation:

1. Allow the save backend/path to be supplied by a test fixture before any `SaveManager` call, while keeping `user://progress.cfg` as production default.
2. Have `run_tests.gd`, smoke and tap-stress use a dedicated disposable test profile. Tests should never point at the developer's profile.
3. Put temporary-path setup/cleanup around the full test lifecycle, including failures; avoid relying on “reset to default” as cleanup.
4. Seed the test profile with non-default current/highest values, haptics off, unique-level records and daily data. Verify all are unchanged outside the test profile after success **and after forced failure**.
5. Add a smoke assertion that the production path is not selected by test mode. Keep test profile cleanup narrow and deterministic.

The installed Godot CLI help did not expose a `--user-data-dir` override, so the plan should not assume one. Path injection in `SaveManager` or a controlled temp project/app identity is more reliable. No active user save was read or changed during this phase.

### C. Re-establish a baseline

After the two repairs, run in an isolated test profile in this order:

1. Pure `TestPuzzleGrid`, `TestLevel01`, `TestPlayerRecords`.
2. `TestCampaign` and level catalog, ensuring 100 validation/solver checks and preservation of the seeded test profile.
3. Gesture classifier suite with mouse and native touch.
4. Viewport/GUI integration suite.
5. Smoke gameplay and tap stress, isolated.
6. Performance profile as measurement-only, distinguishing headless counts/timings from Android rendering.

Record Godot version, exact source hashes/branch plus dirty-worktree note, full command, exit code, failures, and test profile. Do not report a test as passing unless that exact current source/test pair ran.

### Phase 0 acceptance criteria

- No test calls a callback method absent from production code.
- Mouse, touch, drag, pinch, zoom and HUD ownership have both classifier coverage and at least one viewport-routed integration case.
- Full test runner passes with no script errors.
- A seeded, non-default profile is byte-for-byte/semantically unchanged when the suite finishes; an intentionally failed run is also safe.
- Test output distinguishes simulation from native-device verification.
- The repo's existing dirty diff is recorded and preserved; no synchronization operation occurs as a side effect of testing.

## 4. Levels 1–5: authored layout versus runtime arrow data

`LevelCatalog.get_level()` dispatches to `Level01`…`Level05` or the campaign builder, then unconditionally invokes `CampaignLevelBuilder.apply_horizontal_exits(level, index)` at [level_catalog.gd](../../scripts/core/level_catalog.gd#L30). `CampaignLevelBuilder` documents this as applying a directional recipe to the five authored layouts and assigns `cube.exit_dir` for every cube at [builder](../../scripts/core/campaign_level_builder.gd#L72).

Level 1 calls the same recipe inside its own `build()` immediately after adding its entries ([Level01](../../scripts/core/level_01.gd#L17)). Catalog subsequently applies it a second time. Because the recipe is deterministic/idempotent for a fixed index/layout, the second call leaves the same arrows. It does mean the explicit directions in Level 1's local `entries` array never become the returned directions.

The other four scripts create cubes with direction values in their `entries`, but direct `Level02.build()`…`Level05.build()` returns those values. Normal runtime calls go through `LevelCatalog`, where those arrows are overwritten. The positions/IDs remain the same; only exit directions change.

| Level | Changed entries vs raw source directions | Raw metric solver result | Catalog metric depth / starting free |
|---:|---:|---|---:|
| 1 | 6 / 10 | false | 2 / 3 |
| 2 | 12 / 14 | false | 3 / 4 |
| 3 | 12 / 18 | false | 3 / 3 |
| 4 | 13 / 22 | false | 3 / 4 |
| 5 | 18 / 26 | false | 4 / 3 |

These counts came from a temporary Godot audit script that reconstructed Level 1's literal `entries` and compared all five raw entry sets to `LevelCatalog.get_level(0..4)`. It did not touch production saves. `raw metric solver false` means the existing `LevelMetrics` repeated-clear analysis did not remove all cubes under the source arrow sets. The transformed catalog versions were already included in the separate 100-level check and all cleared.

This is probably an intentional **layout-authored, arrows-recipe-generated** strategy to ensure solvability, rather than preserving fully authored puzzle logic. It avoids shipping five unsolvable arrow sets, but it makes the old direction entries misleading/unneeded. Level 1's comments describe dependency chains `0→1→2→5→6→9` and `0→3→4`; the current catalog blocker edges are `0→1, 1→2, 4→7, 5→6, 6→3, 7→8, 9→6`, and its computed wave depth is 2 (three removal waves). So those comments do not describe the actual current puzzle. A later content decision should either explicitly bless layout-only authorship and remove stale directional claims, or treat the desired arrow graph as authored data and validate/generate it without rewriting it. No such code/content decision is made here.

## 5. All-level shape and direction view

Open [LEVEL_VISUAL_GALLERY.svg](LEVEL_VISUAL_GALLERY.svg) for 100 catalog cards. Each card shows all layers as compact X-by-Z occupancy grids; an arrow indicates the actual catalog exit direction. This is a visualisation of current runtime data, not a screenshot of the 3D camera and not the raw pre-catalog arrow list for Levels 1–5. The SVG is an authored-by-script documentation artifact and includes no game behavior.

Static observations from source and gallery:

- The five generator motif names are `Crossing paths`, `Rising staircase`, `Stacked towers`, `Open bridge`, and `Layered core`; recipes cycle motifs and flip axes according to variation ([motif/scoring code](../../scripts/core/campaign_level_builder.gd#L27), [shape score](../../scripts/core/campaign_level_builder.gd#L132)). This creates intentional geometric families. The gallery is the right evidence to select pairs for a visual-similarity review; code similarity alone cannot determine player-perceived repetition.
- The 100 recipes are deterministic and not random. The current gallery can be regenerated from `LevelCatalog`; it does not assert player engagement or artistic quality.
- Recommend reviewing by adjacent pairs and within-motif groups, asking whether silhouette, open passages, layer changes and first-visible choices meaningfully change. Do not rebuild the generator simply because five motifs exist.

## 6. Difficulty score: what it proves and what it cannot

The score's documented terms are depth (40%), initial-choice scarcity (25%), blocked-constraint density (15%), direction variety (10%) and branching density (10%) in [LevelMetrics](../../scripts/core/level_metrics.gd#L90). In the actual 100 generated catalog entries:

- Pearson correlation between `dependency_depth` and final structural score is `0.9827`.
- Mean dependency depth is `6.370`; mean score is `0.764`.
- All 100 levels use four horizontal directions, so the direction-variety term is constant and contributes the same 0.10 to every score. It does not rank or separate this current catalog.
- Chapter/adjacent label transitions still have noticeable decreases (see [level table](04_LEVELS_AND_PROGRESSION.md)).

This shows the score is almost a depth ordering for these current recipes. It does not show that a player perceives deeper levels as proportionally harder. The score is a deterministic content heuristic and has no solve time, error rate, confidence, playtest rating or demographic adjustment. To answer human correlation, run a small blind-playtest sample spanning each motif/depth/choice combination, then compare per-level median solve time, blocked taps, retries and perceived difficulty with score. Preserve the data; only retune weights or labels if evidence indicates a useful relation.

## 7. Repository state: current checkout versus local `origin/master`

Read-only Git inspection found:

- `HEAD` / `master`: `ae7bb058abe41552e61226ce5acc9ed21dce4a70` — “Implement campaign progression, save system, audio feedback, release export preset, and tests.”
- Locally stored `origin/master`: `d23e32f76e24f2b13eac9eb40b456866e2850d35` — “Audit remediation: fix blocked-tap drift, vertical badge ambiguity, audio pop, lifecycle handling, and Android export.”
- `git rev-list --left-right --count HEAD...origin/master` reports `0 1`: origin ref is one commit ahead. No fetch was performed, so this is the local ref state, not a fresh server check.
- The worktree has 28 tracked modifications plus many untracked files/directories. `git stash list` was empty. The exact starting state was recorded in the preceding [project overview](01_PROJECT_OVERVIEW.md); this investigation did not clean or stage it.

The ahead commit changes 11 paths. Nine overlap the already-dirty worktree: README, puzzle rules, export presets, project config, Board, CubeView, GameManager, TapOrbitInput and `tests/run_tests.gd`. The commit's two paths not dirty locally are `scripts/game/audio_manager.gd` and its new `tests/test_blocked_drift.gd`.

Notable actual differences:

| Area | Current dirty worktree | Ahead commit | Consequence |
|---|---|---|---|
| Input API | Migrated to `_input()` with native touch/UI hit-test architecture. | Based on the earlier `_unhandled_input()` design; its input change adjusts a move threshold only. | Test migrations are incomplete; do not mix files without reconciling event stage. |
| Blocked feedback | Current Board supplies blocker position/direction for a contact slide and return animation. | Adds a rest-position/reset-to-origin shake and adds `test_blocked_drift.gd`. | These are competing feedback implementations/tests; compare desired behavior and adapt the regression test to current API rather than copying blindly. |
| Lifecycle/back | Current dirty GameManager has no pause-save/back handler. | Adds pause/focus save and Android back handling. | Potentially useful behavior is present only in the ahead commit. It still needs focused tests before adoption. |
| Audio | Current audio manager matches HEAD, with no mute-triggered `stop_all()` or fade-tail adjustment. | Adds stop behavior, polyphony and an 8 ms tail fade. | Changes are remote-ref-only and should be separately reviewed. |
| Android export | Current AAB preset has `package/signed=false`; custom permission list is empty. | Sets `package/signed=true` and adds `android.permission.VIBRATE`. | This is an attempted signing/permission change, not proof of production signing. The commit's keystore entries are still blank; signing and the haptics manifest need an actual export check. |
| Vertical badge | Current valid level content rejects vertical exits; catalog arrows are horizontal. | Adds a visual distinction for vertical arrows. | This may be defense-in-depth for utility/test cases, but it is not exercised by current campaign levels. |

The overlap means an automatic fast-forward, merge, or blanket cherry-pick would be unsafe: files with user changes would be replaced/combined. Keep refs/worktree as they are. Before any future integration, review each remote patch against current working files and decide file-by-file. No Git synchronization or mutation was performed during this audit.

## 8. Next decision gate

Do not begin gameplay/content implementation yet. The next authorized engineering slice should be narrowly scoped to (1) aligning input tests with the chosen event stage and adding one real viewport-routed case, and (2) isolating all save-writing tests. Preserve the current worktree and use a dedicated test profile. After that baseline is green and save-safe, evaluate the direction cue on-device and use the gallery to choose a small human level-playtest sample. The original relaxing deletion-only mechanic can stay intact while these reliability and evidence gaps are addressed.
