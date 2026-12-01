# Technical Quality, Tests and Android Readiness

## Test inventory and what tests cover

| Test | Purpose in source | Current audit result |
|---|---|---|
| `tests/test_puzzle_grid.gd` | Pure rule checks: clear rays, nearest blocker, off-axis cells, empty cells, deletion/unblocking, invalid/double removal, fixed/negative bounds, definition validation and arrow math. | Passed in safe headless invocation. |
| `tests/test_level_01.gd` | Level 1 content validity, deterministic construction, 3 starting moves, greedy solvability, dependency waves and repeated-removal guard. | Passed in safe headless invocation. |
| `tests/test_player_records.gd` | Pure date parsing/daily index and achievement thresholds. | Passed in safe headless invocation. |
| `tests/test_campaign.gd` | Catalog size/chapter metadata/count progression, labels, computed solvability, unique signatures, initial-choice counts, greedy solver, rising chapter-average score, directions, cached-copy independence, exit travel and arrow mesh. **Also writes active save values and ends by resetting current/highest progression to 0.** | Not run; unsafe for the user's save. |
| `tests/test_gestures.gd` | Mouse/touch gestures, orbit, zoom, thresholds, hover, pinch, UI ownership, cancellation and direction badge visibility. | Executed headlessly; `RESULT: 8 failure(s)`. Seven mouse assertions fail because helper invokes missing `_unhandled_input`; one assertion says the top badge is not visible at supported camera pitches. Touch tests in the same run mostly pass. |
| `tests/test_tap_stress.gd` | Integration tap selection/raycast/removal/stress scenarios and blocked feedback. Its event helpers also invoke `_pointer._unhandled_input()`, which is absent from current code. | Not run; does extensive interactive removal/completion and could modify save. Likely to fail at obsolete callback before its stated assertions. |
| `tests/smoke_gameplay.gd` | Instantiates real scene, checks board/raycast/blocked/free actions, UI ownership, journal and a full greedy clear. It calls `daily_challenge_level()` and gameplay completion can save player records/progression. | Not run; writes daily selection and completion to active save. |
| `tests/performance_profile.gd` | Headless level-catalog load timings and scene node/mesh/body/shape counts at levels 1/50/100. The script notes no GPU draw/frame metrics in headless. | Executed; measurements below. |
| `tests/run_tests.gd` | Runs puzzle-grid, Level 1, campaign and player-record suites in sequence. | Not run because it includes the save-mutating campaign test. Its comments document exit code policy. |

Safe tests were invoked with Godot 4.7.2 and helper scripts in the OS temp directory, not created in the project. Puzzle-grid, Level 1 and player-record methods returned zero failures. A separate read-only helper queried all catalog levels, called `validate()` and repeated clear-move removal; output: `count=100 invalid_definitions=0 solver_failures=0`. This helper did not exercise runtime input, campaign save, UI or Android.

### Gesture test failure detail

Current `TapOrbitInput` defines `_input(event)` at line 63 and does not define `_unhandled_input`. `test_gestures.gd` dispatches all synthetic mouse events by calling `_pointer._unhandled_input(event)` at line 355. The run logs invalid-call errors and fails the mouse tap, jitter, orbit, hover and wheel expectations. This is a test harness/source contract mismatch; it prevents those tests from proving the live mouse callback behavior. A separate failure is `supported camera pitches keep the top-face badge visible`, which reflects a real angle/readability gap in the test’s expected supported range. See [gesture test](../../tests/test_gestures.gd#L351) and [input handler](../../scripts/input/tap_orbit_input.gd#L63).

## Static review and observed code quality

Positive properties:

- Rule decisions are deterministic and concentrated in a scene-independent model (`PuzzleGrid`).
- Per-level content validation and a greedy clear algorithm are implemented.
- Level templates are copied to reduce mutation leakage between consumers.
- Runtime tap picking and logical rule validation are separate steps.
- Cube removal disables collider before animation; board cleanup uses `queue_free()`.
- Save values are type-checked/clamped and unknown settings are rejected.
- The mobile renderer and Android compressed textures are configured.

Gaps:

- Automated gesture coverage is stale and currently fails.
- Campaign runner will mutate the active profile even if all checks pass.
- Camera projection-aware badge yaw helpers are unused by cube rendering.
- Save load errors and schema versioning/recovery are absent.
- Godot theme/layout is hardcoded in a long HUD script; no font/safe area/reduced-motion system.
- Ads are stubs; no native plugin is evidenced.
- No Godot export was performed in this audit; templates, Gradle/SDK environment and signing were not verified.

No invalid node paths or missing scene resources were found through source inspection and the safe scene-building performance run. This is not a formal static analyzer report. No network service, analytics SDK or in-app purchase integration appeared in the current project source/config. A complete audit of dependencies inside exported APKs was outside scope.

## Performance profile (headless only)

The repository's `performance_profile.gd` was run once under Godot 4.7.2:

| Level | Cubes | Cold catalog load ms | Warm mean ms | Scene nodes | MeshInstance3D | Static bodies | Collision shapes |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 10 | 0.261 | 0.018 | 81 | 30 | 10 | 10 |
| 50 | 71 | 7.341 | 0.092 | 569 | 213 | 71 | 71 |
| 100 | 121 | 17.211 | 0.170 | 969 | 363 | 121 | 121 |

These are a single machine's headless timings and node counts, not stable performance benchmarks. The script labels mesh count as an estimated mesh draw count, but true draw calls depend on renderer batching/materials and were unavailable without GPU tooling. No Android frame-time, memory, battery, thermal, touch latency or device-specific renderer measurement was captured. 121 static bodies at the largest level is a reasonable profiling target, not evidence of a performance defect by itself.

## Android export configuration

Both presets use package `com.cubeaway.game`, display name `Cube Away`, version code 2 / version name `0.2.0`, arm64-v8a and x86_64, immersive mode, support for small through extra-large screens, no custom permissions, and backup disabled ([release](../../export_presets.cfg#L21), [debug](../../export_presets.cfg#L90)). The app is landscape and uses the mobile renderer ([project](../../project.godot#L19)).

| Capability | Current evidence | Readiness |
|---|---|---|
| Debug APK | Debug APK preset exists at `build/cube-away-debug.apk`; an APK file is present. Preset has debug signing enabled but blank keystore fields, which is typical of engine debug signing, not production signing. | Configured/artifact present; not rebuilt in this audit. Physical device compatibility not verified here. |
| Release APK | No dedicated release APK preset/path found. | Not established. |
| Release AAB | AAB preset is configured, Gradle build enabled, output path `build/cube-away-release.aab`. `package/signed=false` and release keystore/user/password are blank. No `.aab` artifact is present. | Not Play-ready until release signing is configured and actual export validated. |
| Minimum API | 24. | Configuration only; template/dependency compatibility not tested. |
| Target API | 36. | Meets Google Play's new-app/update target API minimum stated for submissions from Aug 31, 2026; policy can change, and actual exported manifest was not inspected. See [official Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en). |
| Permissions | `custom_permissions` is empty. | No custom permission requirement is configured; exported manifest not inspected. |
| Store presentation | Launcher/adaptive icon PNGs and 512 icon/1024×500 feature graphic exist. | Assets present; visual quality, localization, screenshots, listing text and policy declarations not reviewed. |

Technically: a debug export is configured and debug APKs exist, but install/run state for the exact current source was not verified. Signed release APK/AAB readiness is not met by the present preset. Play submission also needs account/listing/testing/privacy declarations and artifact validation, none of which can be inferred from source configuration alone.

## Monetization and commercial readiness

`AdManager.ads_enabled` defaults false. It checks for a named native singleton; when ads are enabled and detected, `_show_interstitial()` is still `pass`. `_show_rewarded()` immediately emits completion. Thus there are only placeholder APIs/test AdMob IDs, not working AdMob/interstitial/rewarded/banner ads ([AdManager](../../scripts/monetization/ad_manager.gd#L14)). No hint UI actually consumes the rewarded signal. No IAP, analytics, consent SDK or banner path was found.

Commercial path should keep the relaxing puzzle uninterrupted. If a real optional hint is designed, a player-initiated rewarded ad after requesting a clue is less disruptive than interrupting a puzzle. Avoid inserting interstitials during active solving; if ever used, place at explicit level boundaries, keep conservative caps, and measure retention. In the EEA/UK/Switzerland, AdMob personalized-ad serving has current consent management requirements; review Google’s [official CMP/consent guidance](https://support.google.com/admob/answer/7666519?hl=en) before integration. A privacy policy and accurate Play Data safety declarations must match actual SDK and data behavior.

No revenue, retention, conversion, ARPDAU or session metrics exist in the code that could support commercial forecasting. Monetization remains optional and premature until the core camera/direction readability and input test confidence are addressed.
