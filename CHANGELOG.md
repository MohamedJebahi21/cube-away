# Changelog

All notable changes to Exit Vector. Versions match `version/name` in `export_presets.cfg`; each GitHub release uses the section with its version as release notes.

## [Unreleased]

### Added
- An *All rights reserved* `LICENSE`, with the third-party parts that keep their own licenses.

### Changed
- `main` is protected: changes arrive through pull requests with passing checks, and merged branches are deleted automatically.
- A monthly *Action updates* workflow replaces Dependabot and opens an issue when a GitHub Action has a newer version.

## [0.3.0] - 2026-12-19

The first test build with the finished campaign. Install it on a phone and try a full world.

### Added
- A fixed **100-level Arrow Hunt campaign** in 5 worlds of 20, from a 4×4 tutorial cube up to 10×10 faces. Every level was built and solver-checked offline; the phone only loads it.
- **366 daily puzzles**, picked by the UTC date, with a streak counter and spoiler-free sharing.
- A **world selector** on the level map to jump between worlds.
- **3 free hints per level** in Arrow Hunt and Classic.
- A 10-level **Playtest** pack with attempt logs, ratings and Copy results (test builds only).
- Soft Toy **store art**, a published [privacy policy](https://exit-vector-privacy-guide.lovable.app) and a real-phone test checklist.
- A pull-request check for broken Markdown links and file paths.

### Changed
- The game board: a clear three-tone white cube on a warm backdrop with a soft shadow, plum arrows with bold heads and sharp turns, and a camera that fits the cube to the screen.
- Every face has its own varied arrow layout; no two faces in the campaign or dailies repeat.
- Polished Home, level map and Skins screens.
- Challenge scoring uses three mistake stars; Assist levels earn no stars.
- Faster level loading and taps; progress is saved in batches instead of on every tap.

### Removed
- Zen mode. Existing campaign progress, stars and unlocks are kept; unfinished runs from older builds are discarded once.

### Fixed
- The Android Back button now closes overlays and returns to the previous screen.

## [0.2.0] - 2026-12-14

- Renamed the game to Exit Vector (`com.mohamedjebahi.exitvector`) with save migration from the old name.
- Soft Toy redesign of all screens and the Arrow Hunt line-arrow board.
- First Android APK release workflow.

[0.3.0]: https://github.com/MohamedJebahi21/exit-vector/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/MohamedJebahi21/exit-vector/releases/tag/v0.2.0
