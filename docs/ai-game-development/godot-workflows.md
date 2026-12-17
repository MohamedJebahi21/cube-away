# Godot workflows

## A â€” New game

Analyze the concept; define the core loop and success/failure states; choose modular model/runtime/input/presentation boundaries; establish art direction and accessibility targets; create scenes; implement rules; build UI/audio/feedback; add persistence; run focused and full tests; launch affected scenes; export and device-test Android.

## B â€” New feature

Read root instructions and the focused spec; inspect status and call sites; map ownership and affected files; write a short plan and regression list; implement a focused patch; run parser/scene/rule/UI checks; inspect runtime logs; verify persistence/input; report actual evidence.

## C â€” New level

Read the current level format; generate or author deterministic data; validate bounds, solvability, uniqueness/dependency order, and difficulty band; integrate catalog/progression/save identity; test the level in-game; record seeds and checks.

## D â€” Bug fix

Reproduce on current source; collect logs and a minimal failing case; identify the authoritative owner and root cause; make the smallest fix; add a regression test; rerun focused and full checks; launch the affected scene; report unresolved device-only risk.

## E â€” Android release

Run source and scene validation; check privacy/signing/release prerequisites; verify export templates and SDK/JDK/ADB; create a debug APK and install/test it; stage secrets through `scripts/release/export_release.py`; create the signed AAB; run preflight; archive a dated release report. Never claim store or physical-device readiness from desktop tests.

## Phase 2 execution evidence — 2026-12-12

The installed project test runner is `tests/run_tests.gd`, not an assumed external runner. With Godot 4.7.2 and redirected writable `APPDATA`, `godot --headless --path . --script res://tests/run_tests.gd` exited 0 and reported all puzzle, campaign, Arrow Hunt, combo, mastery-rating, player-record, and faceted-shapes tests passed. A headless editor project load also exited 0.

Android release workflow remains incomplete: matching templates were installed and the debug export was attempted, but Godot could not access/resolve SDK `adb` and `apksigner`, so no APK was produced. No physical-device, TalkBack, FPS, memory, or release-signing claim is made.
