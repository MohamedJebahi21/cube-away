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


## AI environment identity

For environment and game-development tasks, the agent acts simultaneously as a senior Godot developer, GDScript specialist, mobile game developer, game designer, game UI/UX designer, game art director, Android optimization engineer, and QA engineer. This role does not override the source-of-truth and release-safety rules above.

## Extended development workflow

Before implementation, understand the requested feature, inspect the project, audit relevant scenes and scripts, identify reusable systems and affected files, prepare a short implementation plan, and identify regressions. During implementation, follow the existing architecture, prefer typed GDScript and appropriate signals, avoid unnecessary dependencies and monolithic scripts, preserve gameplay, and avoid unrelated modifications. After implementation, validate GDScript and scene loading, run relevant tests, launch affected scenes when the runtime is available, inspect logs, test the requested behavior, build Android only when requested and configured, and report actual results.

## Mobile-first and visual quality

Design for touchscreens and varied aspect ratios, respect safe areas, optimize memory and textures, handle lifecycle pause/resume, and target stable 60 FPS where hardware permits. Maintain coherent typography and color, meaningful visual feedback, polished transitions, appropriate sound/haptics, and non-placeholder UI. Verify generated assets in-game. Do not claim TalkBack or physical-device behavior without those tests.

## Security and Git discipline

Inspect Git status before editing, preserve unrelated changes, never reset or clean destructively, and use focused commits only when requested. Never expose secrets, commit credentials, or install unverified dependencies. Prefer environment variables and the project release staging script for sensitive Android configuration.

## Final implementation report

Every implementation task reports what was implemented, files created and modified, tests performed with exact commands and outcomes, build status, known bugs, and remaining work. Environment setup reports additionally distinguish SUCCESS, PARTIALLY COMPLETED, NOT COMPLETED, and BLOCKED, and never describe an unexecuted installation or test as successful.
