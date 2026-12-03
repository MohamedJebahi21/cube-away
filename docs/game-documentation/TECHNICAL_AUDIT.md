# Technical Audit and Improvement Opportunities

> Historical audit snapshot. It predates the 2026-12-03 touch-metric, focus-navigation, and release-helper edits. Its fixed-threshold discussion is no longer current; use [GAMEPLAY_MECHANICS.md](GAMEPLAY_MECHANICS.md) and [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md) for the current source state. No prior performance profile validates the current working tree.

This audit separates confirmed code facts from issues that need broader testing. Severity uses P1 (release blocker), P2 (material user/reliability issue), and P3 (quality/maintainability opportunity).

## Confirmed issues

### P1 — Release configuration is not production-ready

`export_presets.cfg` has a release AAB preset with `package/signed=false`, blank release credentials, and blank launcher icon paths. The debug APK was exported and installed, but a signed production AAB has not been produced. Android export logged a fallback to build tools 35.0.1 although the preset target SDK is 36. Configure/reconcile the release toolchain, signing, icons, and verify a release artifact before distribution.

### P2 — Difficulty labels are not calibrated against puzzle difficulty

`LevelCatalog.get_difficulty_name()` assigns labels from chapter and index thresholds. `CampaignLevelBuilder` increases cube count monotonically and cycles five motifs, while measured free counts and greedy waves vary irregularly. Labels may not match the actual reasoning burden. Use solver metrics and human playtesting to tune labels and the recipe parameters.

### P2 — Touch thresholds trade precision for forgiving taps

`TapOrbitInput` accepts native touch movement up to 90 px for 1200 ms as a tap. This can help finger drift but could classify a short, slow camera movement as a cube tap. The 90 px value is in viewport pixels and may feel different across device density/resolution/scaling. Test with slow drags, small screens, and real device input; consider calibrated gesture thresholds or density-aware handling.

### P2 — Fixed level selector dimensions and safe areas need device review

`HUD._build_level_select_overlay()` uses fixed minimum sizes (panel 880×570, scroll 820×320, buttons 148×62) and `main.tscn` has no explicit notch/safe-area handling. Current Samsung landscape screenshot fits the primary game HUD, but this does not establish usability on compact phones, tablets, display cutouts, or accessibility font scaling. Check those configurations and make the panel adapt or scroll where needed.

### P2 — Ads are a stub with a misleading rewarded-success path

`AdManager` defaults `ads_enabled` false and `_show_interstitial()` is `pass`. `_show_rewarded()` immediately emits `rewarded_hint_completed()` without an ad. This is harmless while disabled, but enabling it would grant a reward without showing content and would not be a real consent-aware integration. Keep it disabled until provider callbacks, consent, failure states, and tests exist.

### P3 — Runtime body colors are flat rather than softly shaded

`CubeView._build_body()` chooses `SHADING_MODE_UNSHADED` to guarantee solid color and avoid specular/reflection. This meets opacity and color-consistency goals, but faces lack lighting gradients that could clarify shape. A safe improvement is subtle baked/per-face color variation or a non-metallic rough lit material with tested ambient settings; preserve opacity and verify cross-device visibility.

### P3 — Android GPU and frame-time profile remains open

The headless structural profile confirms that level 100 creates 969 board nodes, including 363 mesh instances, 121 static bodies, and 121 collision shapes. Cube body meshes/materials and badge materials are shared or cached where animation permits; each arrow shaft and head are now one surface. The headless renderer reports no draw calls/frame time, so performance still needs device profiling. Keep cube collision enabled for ray selection; measure on hardware before considering MultiMesh or collision changes.

### P3 — Exit flight and level entrance duration

Exit travel now derives from the cube's distance to the board edge and the intro stagger is capped across larger levels. The automated campaign and gameplay smoke checks exercise the boundary calculation and removal path; animation readability still needs device review.

### P3 — Save format has no explicit schema version

`SaveManager` validates and clamps current fields, but `progress.cfg` has no format version or migration logic. Add versioning before changing key meanings or data layout so future releases can migrate old saves deliberately.

### P3 — Projection helper APIs and runtime arrow setup are inconsistent

`Directions` includes `badge_yaw_for_camera()`, `badge_yaw_from_projected_vectors()`, and `badge_yaw_at_camera_point()` with comments about perspective projection; tests exercise related calculations. `CubeView._build_exit_badge()` actually uses `Directions.badge_yaw()` for fixed horizontal world axes. The present runtime mapping is direct and appropriate for X/Z exits, but the unused helpers/comments invite confusion and can drift. Remove stale helpers/comments or add an integration test documenting the chosen fixed-world arrow behavior.

## Confirmed strengths

- `PuzzleGrid` is independent of presentation and is the only occupancy mutation point.
- `LevelCatalog` caches immutable level templates and returns independent copies so repeated selector/preview loads avoid rebuilding the solver metrics.
- On this headless runner, level 100 first load measured about 16.6 ms before template caching; after caching the first request included generation and later warm requests were about 0.17 ms. These are desktop CPU timings, not Android performance numbers.
- Merging the arrow shaft/head reduced level-100 mesh instances from 484 to 363 (25% fewer); board nodes went from 1,090 to 969.
- Blocker search returns the nearest occupied cell along the ray, and bounds stay fixed.
- Campaign generation is deterministic, grows connected cell sets, and assigns layer-specific X/Z directions that point toward decreasing potential. All four horizontal arrow directions appear across the campaign.
- All 100 levels pass validation, uniqueness checks, initial clear-set checks, and a greedy solver.
- Blocked animation uses the rule system's blocker and body size to avoid overlap; same-view taps cannot duplicate it.
- The body, badge disc, and arrow materials explicitly disable transparency and reflection.
- The current Samsung check confirms blocked red feedback and return; tests verify the underside picking/animation path.

## Hypotheses that need evidence

- Frame rate, memory use, and battery/thermal behavior at levels 80–100 on low-, mid-, and high-tier Android hardware.
- Audio focus and haptic behavior when system navigation, calls, mute, background/resume, or accessibility settings are involved.
- Touch feel across different screen densities and OS versions; one Samsung model is not representative.
- Whether repeated motif recipes remain engaging over 100 levels; solver metrics alone do not measure perceived variety or difficulty.
- Whether blocked movement remains visually readable at the closest and farthest zoom and from pitch near ±89°.
- Whether all user-facing HUD controls remain reachable around gesture play zones, notches, and system gesture bars.

## Recommended order

1. Complete production Android signing/toolchain/icon work and create a release validation checklist.
2. Run a structured Android device matrix for safe areas, touch, audio, haptics, frame time, and thermal behavior.
3. Playtest difficulty labels and recipe variety; adjust structural metric weights and recipe shapes against observed player experience.
4. Evaluate touch thresholds and the level-selector layout on compact and high-density screens.
5. Resolve stale arrow projection comments/helpers and keep validating the edge-aware exit animation on device.
6. Add a versioned save schema before future state migrations; keep the ad stub disabled until a real provider exists.
