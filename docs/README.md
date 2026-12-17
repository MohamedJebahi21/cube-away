# Exit Vector documentation index

Use this page to choose the current source of truth. Older audit and reconstruction files are valuable history, but check their dates and compare claims with source before acting on them.

## For maintainers and AI coding tools

- [Repository instructions](../AGENTS.md) — short, shared workflow and invariants.
- [AI tool and architecture guide](AI_TOOL_GUIDE.md) — game map, data flow, tool setup, validation, and known limits.
- [Current game documentation](game-documentation/MASTER_GAME_DOCUMENTATION.md) — mechanics and technical handoff.
- [Implementation status](game-documentation/IMPLEMENTATION_STATUS.md) — implementation, test evidence dates, and open work.
- [Follow-up checklist](FOLLOW_UP_TODO.md) — the post-audit follow-up list and what remains blocked.
- [Localization foundation](LOCALIZATION.md) — string inventory, catalog format and locale workflow.

## Game and level design

- [Puzzle rules](PUZZLE_RULES.md)
- [Level catalog](LEVEL_CATALOG.md)
- [Arrow Hunt design](ARROW_HUNT_DESIGN.md)
- [Game documentation collection](game-documentation/)
- [Soft Toy UI implementation](design/soft_toy_ui.md), [provided design references](design/screens/README.md), and [implemented screen captures](design/implemented/README.md)

## Release, privacy, and testing

- [Google Play store listing draft](STORE_LISTING.md) — title, description draft, and the store graphics list.
- [Store screenshots](store/screenshots/) — six framed 1080 × 1920 phone screenshots; rebuild with `tools/store_art/make_store_art.py`.
- [Phone test checklist](PHONE_TEST_CHECKLIST.md) — touch, Back, saving, settings, speed, screen shapes and TalkBack on a real phone.
- [Google Play release checklist](GOOGLE_PLAY_RELEASE_CHECKLIST.md)
- [Release preflight](../scripts/release/preflight.py) — repository-side blockers before an upload.
- [Android signing guide](RELEASE_SIGNING_GUIDE.md)
- Privacy policy: published at https://exit-vector-privacy-guide.lovable.app (the [draft](PRIVACY_POLICY_DRAFT.md) is kept for history).
- [Android game audit](audits/ANDROID_GAME_AUDIT.md) — original findings plus a dated remediation follow-up.
- [Audit index](audits/README.md) — dates and scope of the audit snapshots.
- [Playtest guide](PLAYTEST.md) and [plan](../PHASE_3_PLAYTEST_PLAN.md)

## Historical records

`project-reconstruction/`, phase reports, and dated visual-validation artifacts preserve the reasoning and evidence from earlier work. Some use the former product name or Android application ID because they describe that dated build. Treat their results as snapshots, not a claim that the current working tree was rerun or re-profiled.

The dated [codebase audit](CODEBASE_AUDIT.md), [final technical report](FINAL_TECHNICAL_REPORT.md), [technical audit](game-documentation/TECHNICAL_AUDIT.md), and Arrow Hunt design/TODO documents also contain historical findings or design targets. Their headers point to current source documents where a later change superseded them.


## AI Android game development environment

- [Environment audit](ai-game-development/environment-audit.md)
- [Installed upstream and custom skills](ai-game-development/installed-skills.md)
- [Custom skills](ai-game-development/custom-skills.md)
- [MCP configuration](ai-game-development/mcp-configuration.md)
- [Android toolchain](ai-game-development/android-toolchain.md)
- [Reusable Godot workflows](ai-game-development/godot-workflows.md)
- [Troubleshooting](ai-game-development/troubleshooting.md)
- [Installation report](ai-game-development/installation-report.md)
