# Installed skills

## Upstream collection

Source: `https://github.com/gamedev-skills/awesome-gamedev-agent-skills`
License verified from the repository README: Apache-2.0.
The repository reports 80 skills at install time and supports plain Agent Skills across Codex, Cursor, Gemini CLI, GitHub Copilot, and other clients.

Installed and verified by the Windows `npx.cmd` installer on 2026-12-12:

`router`, `create-game-assets`, `game-feel`, `game-ui-ux`, `input-systems`, `level-design`, `performance-optimization`, `procedural-gen`, `save-systems`, `puzzle`, `godot-animation`, `godot-audio`, `godot-export`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-nodes-scenes`, `godot-resources`, `godot-shaders`, `godot-signals-groups`, and `godot-ui-control`.

Location: `.agents/skills/<skill-name>/SKILL.md`.

The installer’s security assessment reported no generated-code or socket alerts. `create-game-assets` received a medium Snyk advisory; review it before use. A global install was attempted but the managed `C:\Users\DELL\.agents\skills` path rejected directory creation with EPERM, so no global install is claimed.

## Custom skills

- `.agents/skills/godot-project-auditor/SKILL.md`
- `.agents/skills/android-game-specialist/SKILL.md`
- `.agents/skills/puzzle-game-designer/SKILL.md`
- `.agents/skills/game-art-director/SKILL.md`
- `.agents/skills/mobile-game-qa/SKILL.md`

The official Python initializer was attempted but was blocked because no Python installation is available. The five files were created manually with valid Agent Skills frontmatter and were checked by source inspection; the official validator still requires Python and remains unrun.

## Phase 2 validation addendum — 2026-12-12

The repository contains 25 project-local skills: the 20 upstream skills listed above plus the five custom skills. A source audit found `name` and `description` frontmatter in all 25 `SKILL.md` files. The official Python validator remains **NOT COMPLETED** because no installed Python interpreter is available; frontmatter validation was performed by source inspection only.

The router was source-reviewed against the requested cases and resolved as follows: Godot scene creation ? `godot-nodes-scenes`; puzzle level design ? `puzzle` + `level-design` with Godot scene/data skills as needed; Android performance ? `android-game-specialist` + `performance-optimization`; GDScript debugging ? `godot-gdscript`; game UI ? `game-ui-ux` + `godot-ui-control`; APK export ? `godot-export` + `android-game-specialist`. These are routing checks, not claims that every workflow was run.
