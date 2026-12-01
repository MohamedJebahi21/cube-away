# Phase 0A/0B — Read-only Preflight and Proposed Change Plan

**Status:** Preflight complete; implementation is not authorized and no code changes were made. Scope is limited to test-save isolation (0A) and input test correctness (0B). Level 1–5 direction authorship and all other gameplay/content work remain out of scope.

## 1. Preflight snapshot

- Current working branch: `master`, HEAD `ae7bb05`.
- Locally stored `origin/master`: `d23e32f`, one commit ahead. No fetch or Git operation that changes refs/worktree was performed.
- Working tree remains dirty with 28 tracked paths plus existing untracked work. `SaveManager`, test runner, campaign test, gesture test, tap-stress test and smoke test are already modified in the user's worktree. Their current diffs contain hundreds of lines of user work; future edits must be applied on top of those exact working files and must preserve that work.
- The headless tests were not executed again for this preflight. Prior current-tree evidence remains in [11_PHASE_0_TESTING_INFRASTRUCTURE_AUDIT.md](11_PHASE_0_TESTING_INFRASTRUCTURE_AUDIT.md).

## 2. 0A findings — test save isolation

`SaveManager` has one fixed `const SAVE_PATH := "user://progress.cfg"`; both `_load_config()` and `_save_config()` use that constant ([save path and IO](../../scripts/core/save_manager.gd#L5), [load/save helpers](../../scripts/core/save_manager.gd#L136)). The dirty-worktree changes added record/daily methods but did not add a test storage boundary.

The standard `tests/run_tests.gd` calls `TestCampaign.run()` ([runner](../../tests/run_tests.gd#L10)). `TestCampaign` writes current/highest progress, sets haptics false and then true, writes clamped maximum values, and finally resets progress to `(0,0)` ([mutations](../../tests/test_campaign.gd#L85)). It does not save and restore the prior user profile.

The separately launched scene tests also write saves:

- Smoke scene calls `SaveManager.daily_challenge_level()`, enters daily mode and clears that puzzle. This updates the daily selection cache and completion records ([smoke flow](../../tests/smoke_gameplay.gd#L96), [daily write](../../scripts/core/save_manager.gd#L75), [completion write](../../scripts/core/save_manager.gd#L90)).
- Tap stress selects campaign index 0 before testing, and the game manager persists level selection. Its later completion path can record campaign progress ([stress setup](../../tests/test_tap_stress.gd#L50), [selection handler](../../scripts/game/game_manager.gd#L186)).
- Those scripts are not called by `run_tests.gd`, but users may run them using their documented standalone commands. They need the same storage isolation.

### Proposed 0A change

Keep production behavior unchanged by default (`user://progress.cfg`). Add a narrowly named test-storage override in `SaveManager`; route only `_load_config()` and `_save_config()` through the active path. Reject the production path when a test override is requested. A small shared test fixture should choose a unique per-process path, for example `user://progress.test-<pid>.cfg`, before the first manager/main-scene call.

Configure this fixture at the top of `run_tests.gd`, `smoke_gameplay.gd`, and `test_tap_stress.gd` before any test code invokes SaveManager or adds the main scene. The campaign test may keep testing save/load/clamping semantics because it will write only its disposable test profile. Remove its “reset user save to level zero” cleanup assumption; test-profile cleanup should remove only the fixture path. Cleanup is best-effort; safety comes from all writes using the distinct path even if a test process exits early.

The main app code should never opt into test storage. `SAVE_PATH` remains the production default, and a regression assertion should check that the active test path differs from it before the suite begins.

### 0A acceptance checks

- SaveManager defaults to `user://progress.cfg` in ordinary game startup.
- Every test command selects a unique test path before its first save read/write.
- A sentinel test profile can round-trip progress, haptics and daily/record data through existing methods.
- The ordinary test runner finishes with its test file cleaned up (or safely left isolated after an abnormal exit).
- Smoke and tap-stress commands run against the same isolated mechanism.
- No test cleanup writes `(0,0)` or any other value back to the production path.

## 3. 0B findings — gesture event routing

The current game input node handles all event families in `_input(event)` ([handler](../../scripts/input/tap_orbit_input.gd#L63)). It uses a custom HUD hit-test and calls `Viewport.set_input_as_handled()` for board-owned gestures. Current `test_gestures.gd` routes screen-touch/drag events to `_input`, but its mouse branch calls the absent `_unhandled_input` ([test dispatcher](../../tests/test_gestures.gd#L351)). Current tap-stress press and release helpers also call absent `_unhandled_input` ([press/release helpers](../../tests/test_tap_stress.gd#L352)). The input worktree migration and its tests are out of sync.

`smoke_gameplay.gd` calls `_input()` directly for synthetic touch ownership checks ([smoke touches](../../tests/smoke_gameplay.gd#L155)). This reaches the current method, but it does not exercise the full Viewport → `_input` → `Control._gui_input` event sequence.

Godot's documented event order is `_input()`, then Control GUI handling, followed by unhandled stages if the event remains unconsumed. `Viewport.push_input(event, true)` provides a way to send a synthetic event through that viewport-local order; see the official [Node input documentation](https://docs.godotengine.org/en/stable/classes/class_node.html) and [Viewport.push_input documentation](https://docs.godotengine.org/en/stable/classes/class_viewport.html). `push_input()` does not synthesize mouse events from touch according to project emulation settings, so duplicate-touch suppression should use an explicit paired native-touch/emulated-mouse fixture. Physical Android validation remains separate.

### Proposed 0B change

1. Update the gesture helper to send mouse and native touch through one correct mechanism. Prefer `root.push_input(event, true)` for viewport-routed cases after verifying the test viewport has the expected local size/coordinate transform. This avoids directly calling an absent engine callback and exercises the current `_input()` stage.
2. Keep a small direct classifier-level helper only if it has a clear purpose; route every event type through the same current classifier entry point and label those checks as unit-level classification rather than end-to-end input.
3. Convert mouse tap/jitter/drag/hover/wheel cases to the same route and retain native-touch threshold, cancellation, pinch, mixed HUD/board ownership and duplicate-event cases.
4. Add viewport-routed cases for a board-owned mouse press, a board-owned touch, a HUD-owned touch/button, a drag that begins on board and crosses the HUD, and a cancelled/duplicate event. Assert tap/orbit signals and board state rather than directly invoking the callback.
5. Update the tap-stress mouse injection helper to use the current route. It should continue to verify one tap → correct screen-to-cell ray → at most one logical removal, with isolated save configured first.
6. Either route smoke test synthetic UI touches through the Viewport or label those direct `_input()` cases as classifier ownership checks and add a separate viewport GUI integration assertion. Do not claim real Control propagation coverage from direct method calls.
7. Leave `scripts/input/tap_orbit_input.gd` unchanged unless the tests expose a reproducible production defect. Changing `_input()` to `_unhandled_input()` solely to satisfy stale helpers is outside the proposed repair.

### 0B acceptance checks

- Gesture suite completes with no “Nonexistent function `_unhandled_input`” errors.
- Mouse tap, small jitter, drag/orbit, hover and wheel checks all execute against current `_input()` semantics.
- Native touch tests continue to cover tap, drag thresholds, cancellation, pinch, UI ownership, mixed touches and duplicate emulated mouse.
- At least one test proves actual Viewport event routing and GUI ownership; direct signal tests are identified separately.
- The report records automated results as headless simulation. Android/Samsung remains pending a manual device check, not marked as passing from this suite.

## 4. Proposed implementation file scope

| File | Planned change | Existing local modifications to preserve |
|---|---|---|
| `scripts/core/save_manager.gd` | Add test-path override/default routing for ConfigFile IO. | Existing local campaign clamp, daily challenge, records, validation and error handling are substantial (`126` insertions, `32` deletions vs HEAD). |
| `tests/test_support.gd` (new) | Shared unique-path fixture, production-path guard and cleanup helper. | New file; keep purpose limited to test isolation. |
| `tests/run_tests.gd` | Configure fixture before `TestCampaign` and clear only the disposable test save. | Existing local addition of `TestPlayerRecords.run()` must remain. |
| `tests/test_campaign.gd` | Keep persistence assertions against isolated path; remove production-save reset assumption. | Existing 100-level solver/catalog coverage is substantial and stays intact. |
| `tests/smoke_gameplay.gd` | Configure isolated storage before instantiating Main; decide which synthetic touches are viewport-routed. | Existing selector, journal/daily and HUD ownership coverage must be preserved. |
| `tests/test_tap_stress.gd` | Configure isolated storage first; route mouse events correctly; preserve oracle/stress and blocked-feedback checks. | Existing raycast-under-board and blocked-animation probes stay intact. |
| `tests/test_gestures.gd` | Fix callback dispatch, add viewport-routed checks, preserve current touch coverage. | Existing expanded gesture matrix stays intact. |

Expected production-code change is limited to the SaveManager test storage boundary. No changes are proposed to project settings, export settings, scene files, camera, cube rendering, level definitions, builder, or `origin/master`.

## 5. Proposed verification sequence after approval

1. Run pure `run_tests.gd` under its isolated test profile; confirm catalog/SaveManager tests pass and the production save path is never selected.
2. Run the gesture suite; require zero script errors and zero mouse/touch assertion failures except any separately documented arrow-readability assertion, which belongs to a later gameplay phase.
3. Run smoke gameplay and tap stress one at a time, each with its own isolated process profile; verify expected completion and no active-save path.
4. Run a forced-failure test once to prove an early failure cannot write to production `progress.cfg`.
5. Record Godot version, exact command, exit code and output. Keep the current branch/ref and dirty working tree unchanged except for the specifically approved code/test paths.
6. Physical Samsung testing can only be reported after a user/device test occurs. Headless suite completion is not a device pass.

## 6. Explicit exclusions and decision point

This proposal does not change Levels 1–5, direction recipes, difficulty weights, camera behavior, visual cues, Android signing, monetization, or Git synchronization. Those belong to later phases. The prior content-integrity finding stays documented in [11_PHASE_0_TESTING_INFRASTRUCTURE_AUDIT.md](11_PHASE_0_TESTING_INFRASTRUCTURE_AUDIT.md), but is not mixed into this work.

Review the 0A/0B file scope and acceptance checks. Implementation should begin only after approval of this concrete plan; the current turn remains read-only.
