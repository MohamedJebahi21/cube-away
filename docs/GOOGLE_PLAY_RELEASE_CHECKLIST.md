# Google Play release preparation

Status: local preparation only. Nothing has been uploaded or published.

Repository preflight run on 2026-12-06 found the Android release preset, version, ABI, and store artwork valid. The only repository-side blocker is the intentionally blank public HTTPS privacy-policy URL.

## Project readiness

| Area | Current state |
| --- | --- |
| Store title | Exit Vector |
| Store subtitle | Exit Vector: Arrow Puzzle 3D |
| Android application ID | `com.mohamedjebahi.exitvector` (choose carefully; Play IDs cannot be changed after publication) |
| Version | `0.2.0` / version code `2` in both export presets; confirm the first public release version before upload |
| Android support | Minimum API 24, target API 36; arm64-v8a and x86_64 |
| Play category | Game |
| Debug package | Godot 4.7.2 exported `build/exit-vector-debug.apk` on 2026-12-06. `aapt2` confirmed ID `com.mohamedjebahi.exitvector`, label `Exit Vector`, min API 24, target API 36, and the declared vibration permission. This does not replace release AAB or device testing. |
| Release AAB | Preset exists; signing fields remain blank until an upload key is supplied to the temporary-project export helper |
| Launcher art | Main 192 px, adaptive foreground/background added and wired into both Android presets |
| Store art | 512 px listing icon and 1024 x 500 feature graphic added |
| Data handling observed in project | Progress, settings, and play records are stored in app-private `user://progress.cfg`; Android backup is enabled; no account/cloud sync is implemented |
| Ads / analytics | Ads are disabled in the current code; no analytics integration was found in the current project review |

The exported debug APK declares the vibration permission. Recheck the release AAB manifest after export, especially if plugins or SDKs are added later. The observations above describe the current code and build, not a completed Play Console Data safety declaration.

## Before a Play release

- [ ] Confirm the app name, package ID, version name/code, content rating, target audience, and ads declaration.
- [ ] Review the current build and every included third-party SDK/plugin; make Data safety declarations match what the shipped binary actually does.
- [ ] Publish a public, non-PDF privacy policy and link it in the store listing and in the app. Add the responsible publisher’s name and contact details to the policy.
- [ ] Set `application/config/playtest_enabled=false` in `project.godot` so the Playtest page is not in the store build (preflight fails while it is on).
- [ ] Set `application/config/privacy_policy_url` in `project.godot` to that public HTTPS URL; the home-screen policy button remains disabled while the setting is empty or not HTTPS.
- [ ] Complete the Play Console Data safety form, content rating questionnaire, app access details, and any required declarations.
- [ ] Complete the store listing text, contact details, 512 px store icon, feature graphic, and genuine phone/tablet screenshots. Capture screenshots from the final build; the feature graphic is not a substitute for screenshots.
- [ ] Create and securely back up an upload keystore outside the repository; use `scripts/release/export_release.py` to provide its path, alias and password without writing them into the tracked export preset. Do not commit keystores or secrets. Enroll in Play App Signing in the Play Console.
- [ ] Export a signed release AAB, inspect its manifest and signing state, then run an internal test with the final package on supported Android devices before production rollout.
- [ ] Confirm Play’s then-current API target, testing, and policy requirements on the release date.

## Official references

- [Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-UM)
- [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756?hl=en)
- [User Data, Data safety, and privacy policy requirements](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en)
- [Store listing preview assets](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en)
