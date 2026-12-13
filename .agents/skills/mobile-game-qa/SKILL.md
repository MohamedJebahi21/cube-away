---
name: mobile-game-qa
description: Verify Godot mobile games through source checks, scene loading, gameplay, persistence, runtime logs, performance, and Android export/install tests. Use before release or after gameplay, UI, save, input, or export changes.
---

# Mobile Game QA

1. Inspect Git status and the requested change; preserve unrelated modifications.
2. Run the smallest relevant checks first, then `godot --headless --path . --script res://tests/run_tests.gd` for shared rules/progression. Run scene smoke checks for parser/UI changes.
3. Launch every affected scene and inspect runtime output. Check for parser errors, missing resources, invalid node paths, orphan growth, and shutdown diagnostics.
4. Exercise legal, blocked, reset, pause/resume, completion, hint, and save/restore paths. Verify model state and persistence, not only visuals.
5. For Android, verify templates and run a debug export, install with `adb`, collect logs, and test representative physical devices when available. Separate desktop, emulator, and device evidence.
6. Measure frame time/FPS, memory, draw calls, and startup behavior on the target class of hardware when claiming performance.
7. Never report a check as passed unless it ran on the current source. Record date, exact command, exit status, artifact path, environment, and remaining limitations.
