# Exit Vector repository guide

Exit Vector is a Godot 4.7.2 GDScript puzzle game for Android, aimed at a broad Google Play audience. Changes should keep touch play readable and move the game toward a polished, accessible release.

## Start here

1. Read [docs/AI_TOOL_GUIDE.md](docs/AI_TOOL_GUIDE.md) for the architecture, data flow, commands and known limits.
2. Before changing rules or level data, read the matching spec: [Arrow Hunt design](docs/ARROW_HUNT_DESIGN.md), [difficulty model](docs/LEVEL_DIFFICULTY_MODEL.md) or [Classic Blocks rules](docs/PUZZLE_RULES.md).
3. Inspect the current implementation and its call sites before editing. Source code wins over any document.

## Architecture rules

- `ArrowHuntGrid` decides Arrow Hunt legality; `PuzzleGrid` decides Classic Blocks legality. Scenes, colliders, HUDs and renderers show or select state; they never re-implement rules.
- Arrow Hunt runs through `ArrowHuntMode` + `ArrowHuntGrid` + `ArrowHuntRenderer`; Classic Blocks runs through `GameManager` + `Board` + `PuzzleGrid`. Keep their level indices and saves separate.
- Shipped Arrow Hunt levels come from the fixed packs in `data/campaign/` (100) and `data/daily/` (366). The game must never generate levels on the phone. Pack changes go through `tools/level_generator/` and the difficulty model.
- Keep models and data in `scripts/core/`, coordinators in `scripts/game/`, input in `scripts/input/`, camera in `scripts/camera/`, and presentation in `scripts/ui/` or `scripts/visuals/`.
- Persist only through `SaveManager` and `PlayerRecords`. There are no accounts, cloud sync, analytics or ads; do not claim them.
- Reference new shared helpers with `preload("res://...")` constants. Do not rely on a new `class_name` already being in Godot's class cache. The palette (`ui/theme/palette.gd`) deliberately has no `class_name`.
- Update the matching docs in the same change when behaviour, settings, save fields, input or export steps change.

## Android and release safety

- Export settings live in `export_presets.cfg` (min SDK 24, target SDK 36). Check current Play requirements before submitting.
- `application/config/privacy_policy_url` points to the published policy at https://exit-vector-privacy-guide.lovable.app. Keep the in-app link, the policy and the Play data-safety form consistent if data practices change.
- The Playtest page is debug-only. `scripts/release/export_release.py` strips it from release builds and `scripts/release/preflight.py` checks this; keep both safeguards.
- `config/quit_on_go_back=false` hands Android Back to the game. Every screen must handle Back itself.
- Keep upload keystores and passwords out of version control, chat, command-line arguments and tracked presets. Use the release exporter, which stages them in a temporary copy.
- Do not claim TalkBack support from focus navigation or accessibility labels alone; it needs a device test.

## Validation

Run the focused checks for what you changed, then the CI set when verifying:

```sh
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/smoke_gameplay.gd
godot --headless --path . --script res://tests/test_gestures.gd
godot --headless --path . --script res://tests/test_tap_stress.gd
godot --headless --path . --script res://tests/test_scene_integrity.gd
python3 scripts/release/preflight.py
python3 scripts/ci/check_markdown_links.py   # after editing docs or moving files
```

For visual changes, also run `tests/capture_layouts.gd` and look at the images. Mobile claims need the debug APK on a real phone ([phone checklist](docs/PHONE_TEST_CHECKLIST.md)). Report exact commands and results; a source review is not a runtime test.

## Working style

Before implementing: understand the request, inspect the affected scenes and scripts, reuse existing systems, plan briefly and list regression risks. While implementing: follow the existing architecture, use typed GDScript and signals, avoid new dependencies and giant scripts, and leave unrelated code alone. Afterwards: run the relevant tests, launch affected scenes when possible, read the logs and report what actually happened.

Design for touch and varied aspect ratios, respect safe areas, handle pause/resume, and aim for a steady 60 FPS. Keep typography, colour and feedback consistent with the Soft Toy look ([design notes](docs/design/soft_toy_ui.md)).

Inspect `git status` before editing, keep unrelated changes, never reset or clean destructively, and never commit secrets.

## Git and pull requests

`main` is protected: nobody pushes to it directly. Work on a branch, open a pull request, and merge it (squash) only after the `test` and `Markdown links and file paths` checks pass; GitHub deletes the branch after merging. Mohamed Jebahi is the repository's only author and contributor: commit as `Mohamed Jebahi <mohamed.jebahi21@gmail.com>` and never add `Co-authored-by:`, `Signed-off-by:` or "Generated with …" lines to commit messages.

## Reporting

Each implementation report lists what changed, files touched, commands run with their results, build status, known issues and remaining work. Never describe an unrun install, build or test as successful.

## Documentation entry points

- [Documentation index](docs/README.md)
- [Architecture guide](docs/AI_TOOL_GUIDE.md)
- [Google Play release checklist](docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md)
