# Exit Vector

[![Godot checks](https://github.com/MohamedJebahi21/cube-away/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/MohamedJebahi21/cube-away/actions/workflows/godot-tests.yml)
[![Release Android APK](https://github.com/MohamedJebahi21/cube-away/actions/workflows/release-apk.yml/badge.svg)](https://github.com/MohamedJebahi21/cube-away/actions/workflows/release-apk.yml)
[![Latest Release](https://img.shields.io/github/v/release/MohamedJebahi21/cube-away?label=Android%20APK)](https://github.com/MohamedJebahi21/cube-away/releases/latest)
![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white)
![Android API 24+](https://img.shields.io/badge/Android-7.0%2B%20(API%2024%2B)-3DDC84?logo=android&logoColor=white)

<img src="assets/store/feature_graphic_1024x500.png" alt="Exit Vector — Clear the cube, one arrow at a time" width="640">

Exit Vector is a calm 3D arrow puzzle for Android, made with Godot 4.7.2 and GDScript. Turn a white cube covered in bent arrows, tap an arrow whose way out is clear, and watch it slide off. Clear every arrow to finish the level.

- **Package:** `com.mohamedjebahi.exitvector` · **Version:** 0.2.0 (code 2)
- **Privacy policy:** <https://exit-vector-privacy-guide.lovable.app>
- **Offline, no ads, no accounts, no analytics.** Progress is saved on the device only.

## Download for Android

1. Open the [**Releases**](https://github.com/MohamedJebahi21/cube-away/releases/latest) page on your Android phone.
2. Download the **`Exit-Vector-v*.apk`** file from **Assets**.
3. Open the downloaded `.apk` and allow **Install unknown apps** if asked.

GitHub APKs are debug builds (`arm64-v8a` and `x86_64`, Android 7.0+) and include the Playtest page. Google Play builds are signed release AABs (`arm64-v8a` only) without Playtest.

## What's in the game

**Arrow Hunt** (main mode)
- A fixed campaign of **100 levels in 5 worlds of 20**, from a 4×4 tutorial cube up to 10×10 faces with 120 arrows.
- A **daily puzzle** from a fixed set of 366, picked by the UTC date, with a streak counter and spoiler-free sharing.
- Every level was built and checked offline. The phone only loads stored arrow paths; it never generates or searches for a level.
- Three mistake stars per level: each blocked tap costs one, and the third ends the run. Three free hints per level (Restart refills them). An optional Assist button (Settings → Assist, for that session) removes a free arrow; an assisted clear earns 0 stars.
- Four arrow skins (Classic, Mint, Coral, Gold) that unlock as you earn stars (5, 20 and 45).
- Runs resume after the app is paused or closed. Daily runs resume only on the same UTC day.

**Classic Blocks** (secondary mode)
- 100 cube levels in five chapters, with a level picker and local records.

**Everywhere**
- One-finger rotate, pinch zoom, tap to select.
- Sound, haptics, reduced motion, high-contrast colours and larger text.
- Android Back closes the open page or opens Pause; it does not quit the game mid-level.
- Local save backups plus Android platform backup.

Keyboard focus and alternate actions are implemented. TalkBack has not been tested on a phone yet, so it is not claimed.

| Action | Touch | Mouse |
| --- | --- | --- |
| Remove a clear arrow or cube | Tap | Click |
| Rotate | One-finger drag | Drag |
| Zoom | Two-finger pinch | Mouse wheel |
| Hint / Restart | HUD buttons | HUD buttons |
| Pause, levels, settings, home | Pause button or Back | Pause button |

## Run and test

Open the folder in Godot 4.7.2, or from the project root (Windows):

```powershell
& '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe' --path .
```

After pulling new scripts, run one import so Godot refreshes its class list:

```powershell
& '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --editor --quit-after 200
```

The same checks that run on every push (see `.github/workflows/godot-tests.yml`):

```sh
godot --headless --path . --script res://tests/run_tests.gd          # rules, levels, saves, scoring
godot --headless --path . --script res://tests/smoke_gameplay.gd     # play through real scenes
godot --headless --path . --script res://tests/test_gestures.gd      # touch and mouse gestures
godot --headless --path . --script res://tests/test_tap_stress.gd    # rapid-tap safety
godot --headless --path . --script res://tests/test_scene_integrity.gd  # layouts at 5 screen sizes
python3 scripts/release/preflight.py                                 # release blockers
```

Pull requests also run `python3 scripts/ci/check_markdown_links.py` (`.github/workflows/docs-links.yml`), which fails on broken Markdown links, missing heading anchors and repository paths in docs that no longer exist.

`tests/capture_layouts.gd` renders every screen at 720×1280, 1080×2400 and 1440×3200 into `docs/design/implemented/`. These are desktop renders; they do not replace testing on a phone ([phone checklist](docs/PHONE_TEST_CHECKLIST.md)).

## Build for Android

Both presets use the ID `com.mohamedjebahi.exitvector`, minimum API 24 and target API 36.

- **Debug APK** (for testers):
  ```powershell
  & '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --export-debug 'Android APK (Debug)' 'build/exit-vector-debug.apk'
  ```
  Pushing a tag such as `v0.2.0` (or running the **Release Android APK** workflow) publishes the APK to GitHub Releases.
- **Signed release AAB** (for Google Play): keep the upload keystore outside the repository, then run
  ```sh
  python scripts/release/export_release.py
  ```
  It runs the preflight, asks for the key details locally, removes the Playtest page and builds from a temporary copy, so no secret touches the repository. See the [signing guide](docs/RELEASE_SIGNING_GUIDE.md) and the [Google Play checklist](docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md).

Store graphics (icon, feature graphic, six framed screenshots) are in `assets/store/` and `docs/store/screenshots/`, rebuilt with `tools/store_art/make_store_art.py`.

## Making levels (offline)

`tools/level_generator/` builds about 1,000 candidate levels, scores them with the [difficulty model](docs/LEVEL_DIFFICULTY_MODEL.md), rejects look-alikes, and writes the packs in `data/campaign/` and `data/daily/`. `data/playtest/` holds a 10-level calibration pack ([playtest guide](docs/PLAYTEST.md)). Changing a pack changes the shipped levels, so re-run the tests afterwards.

## Project layout

| Path | What it holds |
| --- | --- |
| `scenes/` | Splash, home menu, Arrow Hunt, Classic Blocks and component scenes |
| `scripts/core/` | Puzzle models, solvers, level packs, saves and player records |
| `scripts/game/` | Mode coordinators, board, audio and effects |
| `scripts/input/`, `scripts/camera/` | Gestures, touch thresholds, camera and trackball |
| `scripts/ui/`, `ui/theme/` | Home menu, HUDs and the Soft Toy palette |
| `scripts/visuals/`, `shaders/` | Arrow Hunt renderer, arrow meshes, face and sky shaders |
| `scripts/release/` | Preflight, signing check and release exporter |
| `data/` | Campaign, daily and playtest level packs |
| `tools/` | Offline level generator and store-art builder |
| `tests/` | Headless tests, smoke tests and the screenshot harness |
| `docs/` | Design, rules, release and contributor docs ([index](docs/README.md)) |

Contributors and AI coding tools: read [AGENTS.md](AGENTS.md) and the [architecture guide](docs/AI_TOOL_GUIDE.md) first.

## Before the Google Play launch

- [ ] Create and back up the upload keystore, then build the signed AAB.
- [ ] Run the [phone test checklist](docs/PHONE_TEST_CHECKLIST.md) on at least one real phone, including TalkBack.
- [ ] Replace the store screenshots with captures from a phone running the release build.
- [ ] Fill in the Play Console data-safety and content-rating forms ([checklist](docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md)).
