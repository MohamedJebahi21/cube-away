# Follow-up implementation checklist

Source: the post-audit follow-up list (2026-12-06). Status is updated as work lands.

| # | Item | Status |
|---|------|--------|
| 1 | Release path: preflight, signing, policy URL, internal test | **Partial** — preflight passes, policy URL live, Playtest stripped from release exports, Android Back fixed; upload keystore, signed AAB and internal test remain with the publisher (see `docs/PHONE_TEST_CHECKLIST.md`) |
| 2 | Automated guardrails: scene integrity, layout invariants, layout captures, CI | **Done** |
| 3 | Performance: cut per-level and per-removal work | **Done** — hybrid-cue board scans and side labels have been removed. The optional debug performance overlay remains off by default. Device measurement still open |
| 4 | Progression integrity: zen star award, mastery meaning | **Done** — Zen was later removed entirely (2026-12-10); stars come only from mistake stars |
| 5 | Confirm leaving a level instead of silently discarding it | **Done** |
| 6 | First-session clarity: guided first move after the tutorial | **Done** |
| 7 | Save expectations: Android auto-backup, schema-version migration | **Done** |
| 8 | Localization foundation | **Partial** — string inventory + catalog documented; translations are content work |
| 9 | Accessibility hardening: contrast, reduced-motion coverage, volume | **Partial** — contrast, reduced-motion sky tween and master volume done; TalkBack validation needs a device |
| 10 | Daily loop: streak tracking and sharing | **Partial** — streak, 7-day milestone, journal line and share text done; per-level playtest telemetry is not implemented |
| 11 | Audio: bus volume, pause on focus loss | **Done** — music is still not implemented |
| 12 | Content variety: signature levels and previews | **Deferred** — level authoring is design work, not a code change |
| 13 | Monetization readiness: rewarded-hint callback path | **Done** — still disabled until a consent-aware provider exists |
| 14 | Cleanups: duplicate block, release ABI, debug overlay, mouse guard | **Done** |

Blocked items are called out explicitly rather than marked complete.
