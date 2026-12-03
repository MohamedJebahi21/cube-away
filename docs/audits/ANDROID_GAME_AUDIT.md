# Cube Away Android Game Audit

**Audit date:** 2026-12-03  
**Scope:** Static review of the current Godot project configuration, gameplay input, HUD, Android export settings, privacy/store readiness, persistence and rendering paths. The intended audience is a broad Google Play puzzle-game market, with the goal of competing for attention alongside established viral games. Existing project documentation and current official Google Play policy pages were used as supporting evidence. No tests, Android build, emulator session, Play Console review, or device profiling were run for this audit.

## Health score

| Dimension | Score / 4 | Key finding |
|---|---:|---|
| Accessibility | 2 | Useful palette, larger-text and reduced-motion options exist; interactive controls disable focus throughout the HUD. |
| Performance | 2 | Shared/cached assets and batched Arrow Hunt rendering are positives, but Android frame-time and thermal behavior remain unmeasured. |
| Responsive design | 2 | HUD switches between portrait and landscape, but multiple overlays enforce minimum widths that can exceed narrow viewports. |
| Theming | 2 | Cohesive, intentional game palette; most interface colors are hard-coded in scripts rather than centralized tokens. |
| Anti-patterns | 4 | The visual language is game-specific and deliberate; no strong generic AI interface tells found in the reviewed implementation. |
| **Total** | **12 / 20** | **Acceptable — address release and mobile usability gaps before a broad launch.** |

## Executive summary

- **Issues:** 2 P1, 5 P2, 1 P3.
- The release AAB preset is configured as signed, but release keystore fields are blank. A distributable signed release artifact is therefore not ready.
- The privacy policy is still a draft with publisher contact placeholders, and the reviewed app screens contain no privacy-policy entry point. Google Play requires a public policy link in the listing and a policy link or text within the app, even when no personal data is collected.
- Small portrait screens can be given HUD panels wider than the viewport because several minimum-width clamps bottom out at 280 px even when the available width is smaller.
- Touch drag distance is measured in viewport pixels (12 px) with a 1200 ms tap window. The code does not normalize the threshold for density or physical screen size; real-device feel remains unverified.
- Buttons across the main menu, gameplay HUD, and Arrow Hunt HUD explicitly set `FOCUS_NONE`, preventing focus-based navigation and its visible focus state.
- Existing project documentation records campaign correctness and prior debug APK/device checks. Those checks are not repeated here; the latest broad Android device matrix, accessibility review, and performance profile remain open.
- A playtest plan exists, but no player results are included. Solver-clearable levels establish rule validity, not whether the campaign onboarding, pacing and challenge are competitive or retain a broad audience.

## Anti-patterns verdict

**Pass — no obvious AI-generated interface aesthetic.** The game uses a consistent dark mineral palette, direct game-specific controls and procedural 3D presentation. The code does hard-code many colors, but this is a maintainability concern rather than a visual anti-pattern by itself. No repeated marketing-card layout, decorative gradients, or generic dashboard patterns were evident in the reviewed screens.

## Detailed findings

### [P1] Privacy policy is unpublished and not accessible in the app

- **Location:** [PRIVACY_POLICY_DRAFT.md](/F:/My%20Own%20Games/cube%20away/docs/PRIVACY_POLICY_DRAFT.md) explicitly labels itself a draft and has a publisher contact placeholder; [home_menu.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/home_menu.gd) and the gameplay HUD have no policy link or policy text entry point in the reviewed UI.
- **Category:** Google Play release readiness / privacy
- **Impact:** Google Play requires a privacy policy in the Play Console listing and a link or text within the app, including for apps that do not access personal or sensitive user data. The current policy is not publication-ready, so this is a submission blocker.
- **Standard:** [Google Play User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en) and [Prepare your app for review](https://support.google.com/googleplay/android-developer/answer/9859455?hl=en).
- **Recommendation:** Identify the publisher and privacy contact, confirm every statement against the final exported binary and bundled SDKs, publish a globally accessible HTTPS policy page, and add a reachable in-app link or text. Complete the Play Console Data safety declaration from the same final data inventory.
- **Suggested command:** `/clarify` for the in-app disclosure and `/polish` after release setup.

### [P1] Release signing is not configured

- **Location:** [export_presets.cfg](/F:/My%20Own%20Games/cube%20away/export_presets.cfg) — release preset options, `keystore/release`, `keystore/release_user`, and `keystore/release_password` are empty while `package/signed=true`.
- **Category:** Android release readiness
- **Impact:** The project cannot produce a properly signed production AAB from the checked-in configuration. This blocks store submission until a protected upload key is configured and the resulting artifact is inspected.
- **Standard:** Android App Bundle signing / Google Play upload requirements.
- **Recommendation:** Configure the release upload keystore through the existing signing workflow, keep it and its password outside version control, then export and inspect the signed AAB. The project release checklist already tracks this work.
- **Suggested command:** `/polish` after configuring release signing and validating the artifact.

### [P2] Narrow portrait layouts can overflow their viewport

- **Location:** [hud.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/hud.gd:212) (also lines 230, 234, 237, 243, 247, 251); [home_menu.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/home_menu.gd:517).
- **Category:** Responsive design
- **Impact:** Level selection, journal, completion, tutorial and accessibility panels use a 280 px minimum width even when the viewport minus margins is narrower. On compact devices or split-screen windows, panel edges can clip or force horizontal overflow. The main menu has its own viewport-aware scroll sizing, so review both screen families when adjusting this.
- **Recommendation:** Derive overlay maximum width from the available safe-area width, allow content to scroll vertically, and check a narrow portrait viewport with large text enabled.
- **Suggested command:** `/adapt`.

### [P2] Touch gesture thresholds are not density-aware

- **Location:** [tap_orbit_input.gd](/F:/My%20Own%20Games/cube%20away/scripts/input/tap_orbit_input.gd:17) and [tap_orbit_input.gd](/F:/My%20Own%20Games/cube%20away/scripts/input/tap_orbit_input.gd:20).
- **Category:** Accessibility / interaction reliability
- **Impact:** Touch movement is classified using a fixed 12 viewport-pixel threshold while a touch may remain a tap for up to 1200 ms. Depending on viewport scaling and device density, the same physical finger drift can become either a cube selection or a camera orbit. Prior project notes also identify slow-drag and device-matrix checks as outstanding.
- **Recommendation:** Validate short, slow drags and intentional taps on compact, high-density and low-density Android devices; tune the threshold against Godot's actual viewport scaling or a physical-distance equivalent. Keep the rule that a gesture cannot both orbit and select.
- **Suggested command:** `/adapt`.

### [P2] HUD controls opt out of focus navigation

- **Location:** [hud.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/hud.gd:709), with the same pattern on gameplay actions (lines 820–874), overlays, and level tiles; [home_menu.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/home_menu.gd:279); [arrow_hunt_hud.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/arrow_hunt_hud.gd:319).
- **Category:** Accessibility
- **Impact:** Buttons cannot be reached through Godot's normal keyboard/controller focus navigation and cannot display their configured focus style. This excludes players using a keyboard, controller or switch-like input for menus. The main game board also has no alternate keyboard selection path evident in the reviewed input code.
- **Recommendation:** Restore focus to menu actions and provide a clear focus order/indicator. Add a keyboard/controller path for selecting cubes or document the game as touch-only while still keeping menus navigable. Separately verify Android screen-reader semantics on device; source inspection alone cannot establish TalkBack behavior.
- **Standard:** WCAG 2.1.1 Keyboard (for keyboard-accessible UI); platform accessibility review.
- **Suggested command:** `/adapt`.

### [P2] Android runtime performance is not yet evidenced

- **Location:** [board.gd](/F:/My%20Own%20Games/cube%20away/scripts/game/board.gd) builds per-cube scene objects; [hud.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/hud.gd:304) exposes a debug performance monitor. The existing [technical audit](/F:/My%20Own%20Games/cube%20away/docs/game-documentation/TECHNICAL_AUDIT.md) records 969 board nodes for level 100 and explicitly says the headless renderer cannot provide Android frame-time evidence.
- **Category:** Performance
- **Impact:** The monitor is useful, but there is no current device matrix establishing frame pacing, memory, battery or thermal behavior for the largest campaign levels and Arrow Hunt mode. Desktop/headless timings cannot validate Android GPU performance.
- **Recommendation:** Profile representative low-, mid- and high-tier Android hardware at early and late campaign levels and in Arrow Hunt. Record sustained frame time, memory and thermal behavior before making optimization claims.
- **Suggested command:** `/optimize` after collecting device measurements.

### [P2] Campaign appeal and difficulty have no player evidence yet

- **Location:** [PHASE_3_PLAYTEST_PLAN.md](/F:/My%20Own%20Games/cube%20away/PHASE_3_PLAYTEST_PLAN.md) describes exploratory player sessions and explicitly says the evidence is still to be collected; [LEVEL_CATALOG.md](/F:/My%20Own%20Games/cube%20away/docs/LEVEL_CATALOG.md) documents structural and solver metrics.
- **Category:** Product quality / progression
- **Impact:** Deterministic solvability confirms puzzles can be cleared, but it does not show whether first-session comprehension, difficulty labels, late-level length, or novelty compare well with established mobile puzzle games. Launching to a large audience without even a small usability sample leaves retention and review quality uncertain.
- **Recommendation:** Complete the planned small playtest before release. Observe first-move comprehension, missed taps, level completion/abandonment, perceived difficulty and willingness to continue. Treat the results as directional evidence, then tune and re-test; do not treat a small sample as market validation.
- **Suggested command:** `/critique` after player observations are available.

### [P3] UI palette values are scattered through scripts

- **Location:** [home_menu.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/home_menu.gd:53) and [hud.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/hud.gd) define many inline `Color` values; cube colors are separately defined in [cube_view.gd](/F:/My%20Own%20Games/cube%20away/scripts/game/cube_view.gd:39).
- **Category:** Theming / maintainability
- **Impact:** The palette looks intentional, but colors and state treatments have no shared token source. Future contrast or palette changes can drift across the home menu, gameplay HUD and secondary mode.
- **Recommendation:** Centralize shared semantic colors (surface, primary text, secondary text, action, warning, success) and audit contrast for small labels against their rendered backgrounds. Keep the distinct cube palette where color carries game identity.
- **Suggested command:** `/colorize`.

## Patterns and systemic issues

- `FOCUS_NONE` is applied broadly, not only to a single button; focus navigation needs a consistent policy across every screen and overlay.
- Fixed minimum panel widths recur across overlays, while portrait/landscape layout logic otherwise adapts. Test dimensions at the minimum supported viewport and with the larger-text option.
- The game has meaningful reduced-motion and color-friendly options, but those options do not replace keyboard/controller navigation or platform screen-reader validation.
- Mobile rendering evidence is the main performance blind spot; headless scene counts are useful complexity signals, not a substitute for device frame-time data.

## Positive findings

- Puzzle occupancy and rules are separated from presentation, and the project documentation reports campaign solver checks and gameplay smoke coverage.
- Gesture handling separates touch from emulated mouse events, cancels pending taps on a second finger, and clears gesture state when focus is lost.
- Portrait and landscape HUD layouts are both implemented; most primary action buttons are at least 44 px high in their landscape sizing, and portrait action sizing is explicitly adjusted.
- The accessibility settings include a high-contrast/color-friendly cube palette, larger text, and reduced motion; tutorial and haptics settings are also persisted.
- Android presets target arm64 and x86_64, declare vibration permission for haptics, and have launcher icon paths configured. The release checklist correctly distinguishes local preparation from actual store readiness.
- The release preset targets API 36, matching Google Play's requirement for new mobile apps from 31 August 2026. Verify again at submission time because Play requirements can change. [Official target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB_ALL).
- Arrow Hunt renderer uses a `MultiMesh` path for repeated board geometry, and removal effects are pooled, which are appropriate choices for reducing per-cube rendering and allocation overhead.

## Recommended actions

1. **[P1] `/clarify`** — Finalize and publish the privacy policy, add an in-app entry point, and complete consistent Play Console disclosures.
2. **[P1] `/polish`** — Configure release signing securely and validate a signed AAB.
3. **[P2] `/adapt`** — Fix overlay sizing at compact portrait dimensions and restore accessible focus navigation.
4. **[P2] `/adapt`** — Validate touch thresholds across Android density and viewport configurations.
5. **[P2] `/critique`** — Review campaign appeal and onboarding after the planned player sessions.
6. **[P2] `/optimize`** — Profile frame time, memory and thermal behavior on representative Android hardware.
7. **[P3] `/colorize`** — Centralize semantic interface colors and verify text contrast.
8. **`/polish`** — Final review after fixes.

You can ask me to run these one at a time, all at once, or in any order you prefer.

## Remediation follow-up — 2026-12-03

This section supersedes the original issue status above where they describe the pre-fix code. The 12/20 score and finding count are the baseline audit, not a score for the remediated working tree.

### Addressed in source

- **Responsive sizing:** menu controls adapt their column count and width; gameplay panels, status layout and level tiles now size against the viewport instead of retaining a fixed 280 px minimum. Compact Android rendering still needs a physical-device check.
- **Touch scale:** touch movement uses an 8 dp threshold converted to viewport coordinates using device DPI and viewport dimensions. Slow drags and accidental selections still need device validation.
- **Focus navigation:** buttons are focusable across the home menu, gameplay, and Arrow Hunt, with visible focus styling. Modal entry and exit now moves and restores focus. Both game modes expose a repeatable “clear a clear-path cube” action so board progress is possible without tapping a cube.
- **Idle camera work:** orbit camera and Arrow Hunt smoothing stop processing once settled and resume on input. This removes idle per-frame work; it does not establish Android frame-time, memory, battery, or thermal results.
- **Palette maintenance:** shared semantic UI colors now live in [ui_palette.gd](/F:/My%20Own%20Games/cube%20away/scripts/ui/ui_palette.gd) and are used by common UI components. Some component-specific colors remain by design; small-text contrast has not been measured.
- **Signing workflow:** the tracked preset remains blank of secrets. [export_release.py](/F:/My%20Own%20Games/cube%20away/scripts/release/export_release.py) stages credentials in a temporary copy and prompts for the password without echoing it. A signed bundle has not been produced because this workspace has no supplied upload key or credentials. Run `python scripts/release/export_release.py` locally when ready; never send the password in chat.
- **Policy entry point:** a Privacy Policy control is present in the home menu and stays disabled until a public HTTPS URL is configured in `application/config/privacy_policy_url`. The draft still needs the publisher’s legal name, privacy contact, final data-practice review, and publication at a stable public URL.

### Still requires external evidence or decisions

- **Publication blockers:** Google Play requires both a public policy in the listing and a policy link or text inside the app. The in-app link is implemented, but cannot work until the publisher supplies a valid URL and the draft is finalized. The official [Google Play User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en) describes this requirement.
- **Android screen-reader support:** focus navigation and Godot accessibility names/descriptions are added, but that is not equivalent to TalkBack support. The project targets stable Godot 4.5-compatible APIs; Android screen-reader integration is in the Godot 4.8 development line, which is not suitable to treat as a production-ready dependency yet. Validate TalkBack with the chosen stable engine before making accessibility claims.
- **Performance and interaction:** profile representative low-, mid-, and high-tier Android devices, including the largest campaign board and Arrow Hunt, and test compact viewport sizing, touch feel, keyboard/controller operation, and TalkBack.
- **Audience fit:** the requested market is Google Play and hundreds of users or more, competing with viral games. The existing [playtest plan](/F:/My%20Own%20Games/cube%20away/PHASE_3_PLAYTEST_PLAN.md) has no player evidence. Run the planned sessions and gather first-session comprehension, completion/abandonment, difficulty, and willingness-to-continue observations; source review cannot substitute for those results.

No tests, Godot export, emulator session, or device profiling were run during these remediations.
