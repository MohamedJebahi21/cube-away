# Exit Vector repository guide

This is a Godot 4.7.2 GDScript Android puzzle game. The audience is a broad Google Play market; changes should preserve readable touch gameplay and work toward a polished, accessible mobile release.

## Start here

1. Read [docs/AI_TOOL_GUIDE.md](docs/AI_TOOL_GUIDE.md) for architecture, source-of-truth order, workflows, and tool-specific notes.
2. Read the relevant focused spec before changing rules or level data: [puzzle rules](docs/PUZZLE_RULES.md), [Arrow Hunt design](docs/ARROW_HUNT_DESIGN.md), or [game documentation](docs/game-documentation/MASTER_GAME_DOCUMENTATION.md).
3. Inspect the current implementation and call sites before editing. Some reports describe historical snapshots; their dates and evidence limits matter.

## Architecture rules

- `PuzzleGrid` is authoritative for campaign/6-SIDE occupancy and move legality. `ArrowHuntGrid` is authoritative for Arrow Hunt legality. Scenes, colliders, HUDs, and renderers present or select data; they must not duplicate puzzle rules.
- Keep model/data code under `scripts/core/`, runtime coordination under `scripts/game/`, input under `scripts/input/`, camera behavior under `scripts/camera/`, and presentation under `scripts/ui/` or `scripts/visuals/`.
- Campaign, daily, and 6-SIDE play use `GameManager` + `Board`; Arrow Hunt uses the separate `ArrowHuntMode` + `ArrowHuntGrid` + `ArrowHuntRenderer` path.
- Use `SaveManager` and `PlayerRecords` for local persistence. Do not claim cloud sync, analytics, accounts, or active ads; none are implemented.
- New shared GDScript helpers should be referenced with explicit `preload("res://...")` constants where practical. Do not assume a newly created `class_name` is already present in Godot's global class cache. The shared palette intentionally has no `class_name` and is explicitly preloaded.
- Update source-linked documentation in the same change when behavior, settings, save fields, input, or export steps change. Preserve dated test/device evidence as historical; do not re-label it as verification of newer source.

## Android and release safety

- Android export settings are in `export_presets.cfg`; min SDK is 24 and target SDK is 36 in the current preset. Confirm current Play requirements before submission.
- `application/config/privacy_policy_url` is intentionally blank until the publisher provides a finalized public HTTPS policy. Keep the in-app policy control behavior aligned with that setting.
- Keep upload keystores and passwords outside version control. Use `python scripts/release/export_release.py` to stage secrets in a temporary project; never put passwords in chat, source, command-line arguments, or tracked presets.
- Ads are not integrated. `AdManager` is a stub and must remain disabled until a real provider, consent flow, and store disclosures are implemented.
- Do not claim Android screen-reader support from focus navigation or accessibility labels alone. Validate TalkBack on a device and the selected production Godot version.

## Validation commands

Run the focused checks for changed systems, then the full suite when the task calls for verification:

```sh
godot --headless --path . --script res://tests/run_tests.gd
```

For a visual/runtime change, launch the project with the installed Godot 4.7.2 editor/runtime and check both `scenes/main.tscn` and `scenes/arrow_hunt.tscn` as applicable. Use the Android debug export and physical-device matrix for mobile-specific claims. Report commands and outcomes accurately; a static source review is not a runtime test.

## Documentation entry points

- [Documentation index](docs/README.md)
- [AI tool and architecture guide](docs/AI_TOOL_GUIDE.md)
- [Current game brief](docs/game-documentation/MASTER_GAME_DOCUMENTATION.md)
- [Implementation status](docs/game-documentation/IMPLEMENTATION_STATUS.md)
- [Google Play release checklist](docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md)
