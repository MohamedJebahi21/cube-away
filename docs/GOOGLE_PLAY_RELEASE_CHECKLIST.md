# Google Play release preparation

Status: local preparation only. Nothing has been uploaded or published.

Repository preflight (`python scripts/release/preflight.py`) passes as of 2026-12-17: privacy-policy URL, Playtest gating, release preset, version, fixed level packs and store artwork are all in place. What remains is publisher-side: the upload keystore, the signed AAB, phone testing and the Play Console forms.

## Project readiness

| Area | Current state |
| --- | --- |
| Store title | Exit Vector |
| Store subtitle | Exit Vector: Arrow Puzzle 3D |
| Android application ID | `com.mohamedjebahi.exitvector` (choose carefully; Play IDs cannot be changed after publication) |
| Version | `0.2.0` / version code `2` in both export presets. Raise version code by at least 1 for every upload; consider `1.0.0` for the first public release |
| Android support | Minimum API 24, target API 36; release AAB ships arm64-v8a only (covers current Play phones; 32-bit-only and x86 devices are not supported) |
| Play category | Game |
| Debug package | Godot 4.7.2 exported `build/exit-vector-debug.apk` on 2026-12-06. `aapt2` confirmed ID `com.mohamedjebahi.exitvector`, label `Exit Vector`, min API 24, target API 36, and the declared vibration permission. This does not replace release AAB or device testing. |
| Release AAB | Preset exists; signing fields remain blank until an upload key is supplied to the temporary-project export helper |
| Launcher art | Soft Toy coral icon: main 192 px and adaptive foreground/background, wired into both Android presets |
| Store art | 512 px listing icon, 1024 × 500 feature graphic and six framed screenshots, rebuilt by `tools/store_art/make_store_art.py` |
| Data handling observed in project | Progress, settings, and play records are stored in app-private `user://progress.cfg`; Android backup is enabled; no account/cloud sync is implemented |
| Ads / analytics | Ads are disabled in the current code; no analytics integration was found in the current project review |

The exported debug APK declares the vibration permission. Recheck the release AAB manifest after export, especially if plugins or SDKs are added later. The observations above describe the current code and build, not a completed Play Console Data safety declaration.

## Before a Play release

- [ ] Confirm the app name, package ID, version name/code, content rating, target audience, and ads declaration.
- [ ] Review the current build and every included third-party SDK/plugin; make Data safety declarations match what the shipped binary actually does.
- [x] Privacy policy published at https://exit-vector-privacy-guide.lovable.app (publisher Mohamed Jebahi, contact mohamed.jebahi21@gmail.com). Also paste this link into the Play Console store listing.
- [x] Playtest page kept out of store builds: it only appears in debug builds (`OS.is_debug_build()`), and `scripts/release/export_release.py` also turns `playtest_enabled` off and removes `data/playtest/` in its staged copy. Leave `playtest_enabled=true` in the project so testers' debug APKs keep the page. Preflight checks both safeguards.
- [x] `application/config/privacy_policy_url` in `project.godot` is set to that URL, so the policy button works.
- [ ] Complete the Play Console Data safety form, content rating questionnaire, app access details, and any required declarations.
- [x] Store art in the Soft Toy look: 512 px icon, launcher and adaptive icons, 1024 × 500 feature graphic, six framed 1080 × 1920 phone screenshots (`docs/store/screenshots/`), and a draft full description in `docs/STORE_LISTING.md`.
- [ ] Replace the screenshot source captures with phone screenshots of the release build and rerun `tools/store_art/make_store_art.py`.
- [ ] Run every section of `docs/PHONE_TEST_CHECKLIST.md` on at least one real phone.
- [ ] Create and securely back up an upload keystore outside the repository; use `scripts/release/export_release.py` to provide its path, alias and password without writing them into the tracked export preset. Do not commit keystores or secrets. Enroll in Play App Signing in the Play Console.
- [ ] Export a signed release AAB, inspect its manifest and signing state, then run an internal test with the final package on supported Android devices before production rollout.
- [ ] Confirm Play’s then-current API target, testing, and policy requirements on the release date.

## Official references

- [Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-UM)
- [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756?hl=en)
- [User Data, Data safety, and privacy policy requirements](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en)
- [Store listing preview assets](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en)
