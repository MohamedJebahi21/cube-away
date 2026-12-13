# Custom skills

These five project-local skills extend the generic upstream collection for Exit Vector and future Godot Android projects. Each is a standalone Agent Skills directory with a complete `SKILL.md` file under `.agents/skills/`.

| Skill | Location | Purpose |
|---|---|---|
| `godot-project-auditor` | `.agents/skills/godot-project-auditor/SKILL.md` | Read-only architecture, dependency, scene, save, and regression audit before edits. |
| `android-game-specialist` | `.agents/skills/android-game-specialist/SKILL.md` | Touch, safe areas, lifecycle, performance, device compatibility, and APK/AAB workflow. |
| `puzzle-game-designer` | `.agents/skills/puzzle-game-designer/SKILL.md` | Solver-checked mechanics, levels, progression, hints, stars, and difficulty. |
| `game-art-director` | `.agents/skills/game-art-director/SKILL.md` | Consistent visual direction, asset validation, UI quality, and in-game review. |
| `mobile-game-qa` | `.agents/skills/mobile-game-qa/SKILL.md` | Current-source parser, scene, gameplay, persistence, runtime, Android, and release verification. |

The official Python initializer was attempted but could not run because the machine has no installed Python interpreter. The files were therefore authored manually with the same required `name`/`description` frontmatter shape and concise procedural bodies. Run the official `quick_validate.py` after Python is installed.

## Phase 2 validation addendum — 2026-12-12

All five custom `SKILL.md` files were present and had valid `name`/`description` frontmatter by source inspection. The Android specialist was read for export/device-safety requirements and the router was read for the requested routing matrix. The official Python `quick_validate.py` remains **NOT COMPLETED** because Python is unavailable.
