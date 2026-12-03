# Cube Away — Final Technical Report

> Historical handoff snapshot dated 2026-12-01. This report's build, device, and store-preparation claims describe that source state. Check [current implementation status](game-documentation/IMPLEMENTATION_STATUS.md), [Android audit follow-up](audits/ANDROID_GAME_AUDIT.md), and [AI architecture guide](AI_TOOL_GUIDE.md) before relying on those claims for the current checkout.

**Report date:** 2026-12-01  
**Engine:** Godot 4.7.2  
**Scope:** Current project source, automated QA records, Android debug export inspection, and local Google Play preparation. This is a project handoff, not a Play policy certification.

## 1. Executive summary

Cube Away is a landscape 3D cube-removal puzzle. The project now contains a deterministic 100-level campaign across five chapters, a local daily puzzle and journal, polished cube and camera interactions, and a distinct visual identity. The earlier arrow/movement mismatch was corrected by deriving the arrow’s screen orientation from its exit direction; the movement rule and exit animation share the same world direction. Cube bodies remain opaque and non-reflective.

The automated puzzle, campaign, journal, interaction, and smoke suites passed in the latest recorded QA run. A headless structural profile reports 969 board nodes and 363 mesh instances at level 100. These are CPU/scene-structure measurements; Android GPU performance has not been measured in this phase.

Google Play assets and local preparation documents are now present. **The project is not ready for upload:** the release preset is unsigned, no signed AAB was built, store screenshots and publisher-specific declarations are outstanding, and final device validation remains open.

## 2. Architecture and technology

- Godot 4.7.2, GDScript, Android Mobile renderer; scene entry point is `scenes/main.tscn`.
- `PuzzleGrid` owns puzzle occupancy and legal-move checks. `Board` connects rule results to cube views and animation. `CubeView` owns cube materials and feedback. `GameManager` coordinates levels, screen raycasts, saves, HUD, and sky. `TapOrbitInput` and `OrbitCamera` own touch/mouse gestures and camera movement.
- `CampaignLevelBuilder` supplies deterministic layouts for generated levels; `LevelCatalog` returns isolated level definitions. `SaveManager` and `PlayerRecords` store progress, preferences, and local records.
- `AudioManager` synthesizes game feedback. `AdManager` remains a disabled placeholder, not a working ad integration.

## 3. Shipped game work in the current source

- **Rules and arrows:** Campaign moves are horizontal (`±X`, `±Z`). Blocker checks and exits use the same direction. Perspective-aware badge orientation resolves the prior visual mismatch.
- **Taps and camera:** Screen-space ray picking selects visible cube colliders. Tap/drag/pinch classification supports native touch, and the camera can orbit above and below the board. A tap targets the original press location.
- **Blocked and successful moves:** Blocked cubes slide up to the nearest blocker, show red feedback, and return; a successful removal commits puzzle state before its exit animation. Duplicate blocked animations on the same cube are guarded.
- **Campaign:** 100 deterministic levels in five chapters, 10–121 cubes, five repeating construction motifs, rule-derived difficulty labels, level selection, unlock progression, and automatic camera framing. All levels validate and clear under the greedy solver. Difficulty still needs human playtesting.
- **Retention:** Optional daily puzzle, player journal, local statistics, and six milestone achievements. No timer, lives, cloud account, or ad gate was added.
- **Visuals and performance work:** Solid opaque materials, procedural sky and difficulty palettes, hover/blocked/removal feedback, shared mesh/material resources, merged arrow geometry, capped intro staggering, and bounds-based exit travel.
- **Launch artwork:** Updated `icon.svg`, Android 192 px icon and adaptive layers, 512 px store icon, and 1024×500 feature graphic. Both Android presets now reference the launcher artwork.

## 4. Audit findings by severity

### P1 — Release signing and artifact are incomplete

The release AAB preset uses target API 36 and arm64-v8a/x86_64, but `package/signed=false` and release keystore fields are blank. A signed release AAB has not been produced or inspected. The launcher assets are now configured, closing the earlier icon gap.

### P2 — Device coverage, accessibility, and difficulty calibration remain

The latest automated results do not establish touch reliability across phone sizes/densities, safe-area behavior, screen-reader support, scalable text, reduced motion, audio focus, haptics, or low-end Android performance. Difficulty labels are solver-derived estimates, not player-calibrated ratings.

### P2 — Advertising must remain disabled

The ad manager has no provider implementation. Its rewarded placeholder can signal success without showing an ad if enabled. Do not enable it as a production feature until provider, consent, failure, and reward callbacks are implemented and verified.

### P3 — Save migration and content variety

Local saves record a schema version and keep a backup copy, but there is no migration path for older key layouts. Procedural content uses five repeating motif families; solver completeness does not measure perceived variety. Keep the schema version current before changing fields and use human playtests to tune levels.

## 5. Tests and checks recorded

Latest recorded files are under `build/qa-*.txt`:

- `qa-core.txt`: puzzle rules, 100-level campaign checks, and player-record/date/achievement checks passed.
- `qa-smoke.txt`: selector, journal, daily puzzle return-to-campaign, raycast, blocked action, successful removal, and completion flow passed.
- `qa-gestures.txt`: tap, jitter, drag, pinch, native touch, camera orbit, zoom, and reset checks passed.
- `qa-taps.txt`: 300 deterministic synthetic taps reached the input path; 80 removals and 8 board clears matched predictions. This is automated event dispatch, not a substitute for live OS touch testing.
- `qa-profile.txt`: level 100 measured 969 nodes, 363 mesh instances, 121 static bodies, and 121 collision shapes; warm level lookup averaged 0.160 ms in that headless desktop run. Headless mode cannot report Android draw calls or frame time.
- Artwork checks decoded each PNG at its intended dimensions and parsed `icon.svg` as XML.
- Android manifest inspection of the existing debug APK found package `com.cubeaway.game`, min API 24, target API 36, Game category, and no declared permissions.

## 6. Android build and store status

- Existing debug APK: `build/cube-away-debug.apk` (57,174,520 bytes; exported 2026-12-01 00:25). It predates the launcher-art preset wiring, so the new assets have not yet been confirmed in a newly exported APK.
- A prior debug export log noted Android build-tools 35.0.1 fallback while targeting API 36.
- No release AAB was exported in this phase. The AAB preset is unsigned.
- The current project code stores progress/settings/records locally in `user://progress.cfg`; the debug manifest declares no Android permissions. Ads are disabled. Recheck the final release binary and every included plugin before making Play Data safety declarations.
- No Play Console upload, public privacy-policy publication, or release signing was performed.

## 7. Remaining release checklist

1. Decide and lock the publisher-owned app identity and release version/code.
2. Use an upload key managed outside the repository; configure and protect signing credentials, export a signed AAB, and inspect its manifest and signing state.
3. Export a fresh APK/AAB with the new artwork and verify the launcher icon on target devices.
4. Capture genuine phone/tablet screenshots from the release candidate; finalize store listing text and contact information.
5. Review the privacy draft against the release binary and all SDKs, publish it at a public URL, and complete Data safety, content rating, audience, ads, and other required Play Console declarations.
6. Test the release candidate on supported Android devices, including actual touch gestures, safe areas, small screens, background/resume, audio/haptics, and performance at large levels.
7. Keep ads disabled until a complete provider and consent flow exists.

See [Google Play release checklist](GOOGLE_PLAY_RELEASE_CHECKLIST.md), [privacy policy draft](PRIVACY_POLICY_DRAFT.md), [100-level catalog](LEVEL_CATALOG.md), and [codebase audit snapshot](CODEBASE_AUDIT.md). Official Play references are linked in the checklist.

## 8. Limits of this report

This report consolidates evidence already recorded in the project and current local artifact inspection. It does not certify Play policy compliance, human-rated level quality, performance on a device matrix, or functionality of a signed release build. The Samsung debugging requested earlier was skipped for this phase; the historic one-device check described in the documentation is not release validation for the current candidate.
