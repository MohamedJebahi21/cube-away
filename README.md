# Exit Vector

[![Godot checks](https://github.com/MohamedJebahi21/cube-away/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/MohamedJebahi21/cube-away/actions/workflows/godot-tests.yml)
[![Release Android APK](https://github.com/MohamedJebahi21/cube-away/actions/workflows/release-apk.yml/badge.svg)](https://github.com/MohamedJebahi21/cube-away/actions/workflows/release-apk.yml)
[![Latest Release](https://img.shields.io/github/v/release/MohamedJebahi21/cube-away?label=Android%20APK)](https://github.com/MohamedJebahi21/cube-away/releases/latest)
![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white)
![Android API 24+](https://img.shields.io/badge/Android-7.0%2B%20(API%2024%2B)-3DDC84?logo=android&logoColor=white)

Exit Vector is a 3D arrow puzzle for Android, built with Godot 4.7.2 and GDScript. Rotate a faceted shape, read each arrow’s exit path, and remove arrows in an order that opens routes through the puzzle.

## Download for Android

1. Open the [**Releases**](https://github.com/MohamedJebahi21/cube-away/releases/latest) page on your Android phone.
2. Download the **`Exit-Vector-v*.apk`** file from **Assets**.
3. Open the downloaded `.apk` and allow **Install unknown apps** if prompted.

> **Note:** Sideloaded GitHub APKs are signed with the project debug key (`arm64-v8a` and `x86_64`, Android 7.0+ / API 24+) and include the Playtest page. Google Play builds use the separate signed release AAB pipeline (`arm64-v8a` only, no Playtest).

## Modes

- **Arrow Hunt** is the main mode: a fixed campaign of 100 levels in 5 worlds of 20 (`data/campaign/campaign_levels.json`), picked offline from about 1,000 solver-checked candidates. A daily puzzle comes from a fixed pack of 366 (`data/daily/daily_levels.json`), chosen by the UTC date. The phone loads stored arrow paths and never generates levels.
- **Classic Blocks** is a secondary 100-level cube campaign with five chapters, a level selector, and local completion records.

The modes have separate rule grids and progression. A clear path removes an arrow or cube; the first occupied position along its path blocks it. In-progress Arrow Hunt runs resume after app pause or restart. Daily runs resume only on the same UTC date.

## Player features

- One-finger orbit, two-finger pinch zoom, tap selection, three free hints per level (Restart refills them), and a clear-move action.
- Three-mistake-star Challenge play, unlockable arrow styles, and daily streaks in Arrow Hunt.
- Sound, haptics, reduced-motion, high-contrast colors, and larger text settings.
- Local save backups and Android platform backup. No accounts, cloud sync, analytics, or active ads are implemented.

Keyboard focus and alternate clear-move actions are implemented. Android TalkBack support has not been validated on a device and is not claimed here.

## Controls

| Action | Mouse | Touch |
| --- | --- | --- |
| Select a clear arrow/cube | Click | Tap |
| Rotate the shape/board | Drag | One-finger drag |
| Zoom | Mouse wheel | Two-finger pinch |
| Find a legal move | HUD clear-move action | HUD clear-move action |
| Ask for a hint | HUD hint action | HUD hint action |
| Restart or return home | HUD action | HUD action |

Arrow Hunt and Classic Blocks use separate input handlers and puzzle rules. The game targets a portrait 720 × 1280 design viewport, adapts to landscape, and accounts for mobile safe-area insets.

## Project layout

| Path | Responsibility |
| --- | --- |
| `scripts/core/` | Puzzle models, generators, solvers, level definitions, and persistence |
| `scripts/game/` | Runtime coordinators, boards, Arrow Hunt mode, audio, and effects |
| `scripts/input/` | Touch thresholds and campaign gesture classification |
| `scripts/camera/` | Campaign camera and Arrow Hunt trackball rotation |
| `scripts/ui/` | Home menu, HUDs, and shared UI palette |
| `scripts/visuals/` | Arrow Hunt surface renderer and arrow-path geometry |
| `scenes/` | Home, Classic Blocks, Arrow Hunt, and component scenes |
| `tests/` | Rule, persistence, generation, input, and scene-layout checks |
| `docs/AI_TOOL_GUIDE.md` | Architecture map and instructions for AI coding tools |

Read [AGENTS.md](AGENTS.md) and [docs/AI_TOOL_GUIDE.md](docs/AI_TOOL_GUIDE.md) before changing code. `PuzzleGrid` owns Classic Blocks legality; `ArrowHuntGrid` owns Arrow Hunt legality. HUDs and renderers present model state and must not implement puzzle rules.

## Local saves

Progress and settings are stored in `user://progress.cfg` under the stable custom user-data directory `exit_vector`. On the first run after the rename, `SaveManager` imports an existing save from the previous default project-name directory if one is present. Saves remain on-device; Android backup is enabled in both export presets.

## Playtest pack

Settings → Playtest opens 10 pre-made levels, from easy to hard, for calibrating the difficulty model before the campaign is made. Testers play them in order, tap how hard each felt (1–5), then tap **Copy results** and send the text. Playtest runs never change campaign stars, unlocks or the saved campaign run. See [docs/PLAYTEST.md](docs/PLAYTEST.md).

The levels live in `data/playtest/playtest_levels.json` and are rebuilt on the phone from stored arrow paths, with no generation. The page only appears in debug builds (the editor and the debug APK). Store builds made with `scripts/release/export_release.py` never contain it; `scripts/release/preflight.py` checks this.

## Run and test

Open the project in Godot 4.7.2 or run it from the project root:

```powershell
& '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe' --path .
```

Run the full headless suite and the separate scene/layout checks:

```powershell
& '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd
& '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/test_scene_integrity.gd
```

The scene check loads project scripts/scenes and checks the home, Classic Blocks, and Arrow Hunt views at 360×640, 720×1280, 1080×2400, 1440×3200, and 1280×720. It opens the level selector and player journal at the three larger portrait sizes. These viewport checks do not replace physical-device testing.

## Android export

Both Android presets use application ID `com.mohamedjebahi.exitvector`, display name `Exit Vector`, minimum API 24, and target API 36. The release preset produces an AAB; the debug preset produces an APK.

To export a debug APK locally:

```powershell
& '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --export-debug 'Android APK (Debug)' 'build/exit-vector-debug.apk'
```

To publish an APK to **GitHub Releases**, push a version tag (for example `git tag v0.2.0 && git push origin v0.2.0`) or run the **Release Android APK** workflow manually in GitHub Actions.

To produce a signed release AAB, install Godot’s Android export template and Android SDK, keep the upload keystore outside the repository, then run:

```powershell
python scripts/release/export_release.py
```

The script prompts for key details locally and stages them in a temporary project. Never place signing passwords or keystores in the repository, command history, or chat. Run `python scripts/release/preflight.py` and review [docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md](docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md) before release. A successful desktop export is not a substitute for physical-device testing or Play Console review.

The public privacy-policy URL remains blank until the publisher provides a finalized HTTPS policy. The game has no ads. The repository contains Android export presets only; it has no iOS or desktop export presets.
