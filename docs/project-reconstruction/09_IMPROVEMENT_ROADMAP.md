# Prioritized Improvement Roadmap

This roadmap aims to keep Cube Away calm and direct. It does not presume that timers, lives, currencies, or ads are needed. Recommendations should be validated against the project's intended feel.

## Phase 0 — Restore a trustworthy verification loop

**Why first:** Current gesture suite is red and the full campaign test overwrites the active save. Until tests are safe and relevant, later input/level work cannot be confidently checked.

| Item | Detail |
|---|---|
| Change | Reconcile gesture dispatch with `TapOrbitInput._input`; make test storage isolated/injectable; make campaign test restore the full prior profile or use disposable data. |
| Player/developer benefit | Mouse/touch regressions become detectable without corrupting local progress. |
| Priority / complexity | Essential / Low–Medium. |
| Dependencies / risks | Test harness changes; risk of testing a different callback than Android/GUI actually uses. Must retain real OS-like event route coverage. |
| Acceptance | Pure grid/level/player suite passes; gesture suite has zero script errors/failures; running the full test command leaves active save byte-for-byte unchanged. |
| Measures | CI result, number of gesture assertions covering mouse/touch/UI, save hash before/after. |

## Phase 1 — Make the core direction cue readable and interaction verifiable

| Item | Detail |
|---|---|
| Change | Design and test an arrow cue that stays visible and maps consistently at every supported camera angle; alternatively constrain pitch to angles where that cue can be read. Evaluate cube sides/edge visibility and avoid relying on color alone. |
| Why | Direction is the primary rule. Current top badge fails the supported-pitch expectation. |
| Priority / complexity | Essential / Medium. |
| Dependencies / risks | Camera, `CubeView`, `Directions`, visual QA. Unrestricted 360° camera and a top-only arrow conflict; choose a product behavior intentionally. |
| Acceptance | Four horizontal arrows remain visually unambiguous at every permitted yaw/pitch, near/far board cells and all palette colors; visual test screenshots and real-device taps agree with rule vectors. |
| Measures | Zero arrow/rule disagreement in automated mapping tests; player direction-identification accuracy and mistaken taps. |

Also test taps during cube intro, rapid double taps and blocked feedback at low-end device frame rates. The current scene separates collider from scaling visual, which should remain true.

## Phase 2 — Prove onboarding, readability and responsive UI

| Item | Detail |
|---|---|
| Change | Observe first-time players, then add a short, skippable teach-by-doing sequence only for confusion points; make HUD/modal layout adapt to safe areas, aspect ratio and text scale; define reduced-motion/audio behavior. |
| Why | Current instruction is one label; fixed modal sizes and no safe-area logic may fail on phones. |
| Priority / complexity | Essential for broad release / Medium. |
| Dependencies / risks | Device/resolution matrix and localization plan. Avoid over-tutorializing a simple relaxing mechanic. |
| Acceptance | New players can identify a blocked cube, remove a free cube, rotate and zoom without help; all controls/modal content fit tested phone/tablet/cutout layouts and touch targets remain usable. |
| Measures | First-session task completion, time-to-first-clear, mis-tap rate, viewport clipping defects, accessibility review findings. |

## Phase 3 — Human level quality and difficulty tuning

| Item | Detail |
|---|---|
| Change | Blind-playtest a representative sample from all five chapters, gather solve times, perceived difficulty, confusion and repeated-layout feedback; tune recipe diversity/order/labels based on data. |
| Why | Current solver proves a clear path, not human interest, novelty or a satisfying difficulty curve. Structural metrics show substantial adjacent reversals. |
| Priority / complexity | Essential for a polished campaign / Medium–High. |
| Dependencies / risks | Recruit testers and define target audience. Changing levels affects current saves only if IDs/order change; preserve stable campaign identifiers. |
| Acceptance | Every level has a human-validated intended difficulty band; abrupt progression spikes/reversals are understood; repeated motifs show acceptable recognition/novelty; no unsolvable or ambiguous layout reported. |
| Measures | Median/percentile solve time, failed interpretation rate, completion/quit rate per level, repeat-pattern survey, chapter retention. |

## Phase 4 — Persistence and progression durability

| Item | Detail |
|---|---|
| Change | Add versioned schema and migration tests; handle corrupt/missing saves intentionally; offer reset with confirmation; decide backup/cloud policy; isolate automated storage. |
| Why | Current ConfigFile has no version/recovery and Android backup is disabled. |
| Priority / complexity | Essential before public progression commitment / Medium. |
| Dependencies / risks | Product decision on local-only vs cloud. Cloud introduces account/privacy/support cost and should not be added automatically. |
| Acceptance | Upgrade from each supported schema preserves progress; corrupt file recovery is user-safe; reinstall/restore behavior matches published promise; tests never touch developer profile. |
| Measures | Save migration test coverage, save-load error rate, support incidents for lost progress. |

## Phase 5 — Performance and device certification

| Item | Detail |
|---|---|
| Change | Profile exact exported build on low/mid/high Android hardware; measure frame time, GPU, memory, touch latency, heat and battery at Levels 1 and 100; capture device/OS/renderer matrix. |
| Why | The current headless profile reaches 969 scene nodes but gives no device performance data. |
| Priority / complexity | Essential before launch / Medium. |
| Dependencies / risks | Signed test builds and devices. Avoid premature pooling/mesh merging without profiling. |
| Acceptance | Stable frame pacing at chosen target (e.g. 60 fps where hardware supports), responsive taps and no growth/leaks after replaying levels, acceptable thermal/battery profile. |
| Measures | 95th percentile frame time, memory peak, tap latency, thermal throttling and crash-free test sessions. |

## Phase 6 — Release engineering and store readiness

| Item | Detail |
|---|---|
| Change | Create secure signing process, export reproducible AAB, inspect manifest/dependencies, install from internal Play track and validate Play listing, privacy/data safety, content rating, localization and screenshots. |
| Why | Current AAB preset is unsigned; debug APK existence does not imply publishable release. |
| Priority / complexity | Essential for submission / Medium. |
| Dependencies / risks | Keystore custody, Play Console account, current target API policy, privacy/legal review. Never commit signing keys. |
| Acceptance | Signed bundle accepted by Play Console internal test; install/upgrade tested; policy declarations accurately match binaries; target API remains compliant at submission date. As of Dec 1 2026, Google says new mobile submissions/updates must target API 36 from Aug 31 2026 ([official requirement](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)). |
| Measures | Reproducible build/source hash, Play Console validation, install and upgrade pass rate. |

## Phase 7 — Optional engagement and monetization (only after core quality)

Start with measuring campaign completion and daily return. Consider optional clue/hint support only if players ask for it. If monetizing, an opt-in rewarded ad for a real hint is preferable to breaking active solving; if interstitials are evaluated, show only at natural completion boundaries and measure retention impact. Implement ad SDK, regional consent, privacy choices and disclosures before enabling ads. No ads are currently functional, so this is optional, not a prerequisite for a polished puzzle game.

| Change | Why / acceptance |
|---|---|
| Implement one genuinely helpful optional hint first, independent from advertising. | Verify it teaches a next legal move and preserves agency; acceptance: players understand its effect and can finish without purchasing or watching. |
| Only then A/B test opt-in rewarded clue. | Compare completion/retention with no-ad control; do not degrade UX or block progress. Ensure consent flows for regions where required and a privacy-settings path. |
| Evaluate interstitials conservatively and independently. | Never interrupt board-solving; cap frequency and require no meaningful retention/session-completion regression. |

## Recommended next three actions

1. Fix test strategy/input callback mismatch and protect user saves.
2. Resolve the conflict between unrestricted orbit and readable direction badges, then verify on the Samsung.
3. Run structured human level/onboarding/layout playtests before adding more mechanics or monetization.
