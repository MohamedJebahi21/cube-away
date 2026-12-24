# Exit Vector

[![Godot checks](https://github.com/MohamedJebahi21/exit-vector/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/MohamedJebahi21/exit-vector/actions/workflows/godot-tests.yml)
[![Release Android APK](https://github.com/MohamedJebahi21/exit-vector/actions/workflows/release-apk.yml/badge.svg)](https://github.com/MohamedJebahi21/exit-vector/actions/workflows/release-apk.yml)
[![Latest Release](https://img.shields.io/github/v/release/MohamedJebahi21/exit-vector?label=Android%20APK)](https://github.com/MohamedJebahi21/exit-vector/releases/latest)
![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white)
![Android API 24+](https://img.shields.io/badge/Android-7.0%2B%20(API%2024%2B)-3DDC84?logo=android&logoColor=white)

<img src="assets/store/feature_graphic_1024x500.png" alt="Exit Vector — Clear the cube, one arrow at a time" width="640">

Exit Vector is a calm 3D arrow puzzle for Android, made with Godot 4.7.2 and GDScript. Turn a white cube covered in bent arrows, tap an arrow whose way out is clear, and watch it slide off. Clear every arrow to finish the level.

- **Package:** `com.mohamedjebahi.exitvector` · **Version:** 0.3.0 (code 3) · [Changelog](CHANGELOG.md)
- **Privacy policy:** <https://exit-vector-privacy-guide.lovable.app>
- **Offline, no ads, no accounts, no analytics.** Progress is saved on the device only.

## Download for Android

**[Download the latest APK](https://github.com/MohamedJebahi21/exit-vector/releases/latest)** (Android 7.0 or newer).

1. On your phone, open the link above and tap **`Exit-Vector-v….apk`** under **Assets**.
2. Open the downloaded file from the notification or **My Files → Downloads**.
3. When Android asks, allow your browser or **My Files** to **install unknown apps**, then tap **Install**.
4. If Play Protect warns that the app is unknown, tap **More details → Install anyway**. GitHub builds are not from the Play Store, so this is expected.

**Samsung Galaxy (One UI 6 or newer):** if the install is blocked, turn off **Auto Blocker** first (**Settings → Security and privacy → Auto Blocker**), install, then turn it back on.

**Updating:** install the new APK over the old one. If the phone says *App not installed* or *package conflicts*, the two builds were signed with different test keys. Uninstall the old version first (this resets progress) and install again. See [stable test signing](docs/RELEASE_SIGNING_GUIDE.md#stable-signing-for-github-test-apks) to stop this happening.

GitHub APKs are test (debug) builds for `arm64-v8a` and `x86_64` phones and include the Playtest page. Google Play builds are signed release AABs (`arm64-v8a` only) without Playtest. Every release has a `.sha256` checksum next to the APK.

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

**Making changes:** `main` only accepts pull requests whose checks pass. Create a branch (`git checkout -b fix-something`), commit, `git push -u origin fix-something`, open the pull request and merge it once the checks are green; the branch is deleted for you. A monthly *Action updates* workflow opens an issue when a GitHub Action used here has a newer version.

`tests/capture_layouts.gd` renders every screen at 720×1280, 1080×2400 and 1440×3200 into `docs/design/implemented/`. These are desktop renders; they do not replace testing on a phone ([phone checklist](docs/PHONE_TEST_CHECKLIST.md)).

## Build for Android

Both presets use the ID `com.mohamedjebahi.exitvector`, minimum API 24 and target API 36.

- **Debug APK** (for testers):
  ```powershell
  & '.\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --export-debug 'Android APK (Debug)' 'build/exit-vector-debug.apk'
  ```
  To publish a GitHub release: raise `version/name` and `version/code` in both presets, add a section to [CHANGELOG.md](CHANGELOG.md), then push a matching tag (`git tag v0.3.0 && git push origin v0.3.0`) or run the **Release Android APK** workflow. The workflow runs the tests, builds the APK, and attaches it with the changelog notes.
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

## License

Copyright (c) 2026 Mohamed Jebahi. All rights reserved. The code is public to read, but you may not copy, modify or republish the game or its content without written permission. You may install the builds from [Releases](https://github.com/MohamedJebahi21/exit-vector/releases) for personal use. See [LICENSE](LICENSE), including the third-party parts that keep their own licenses.
