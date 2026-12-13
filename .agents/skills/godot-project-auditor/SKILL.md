---
name: godot-project-auditor
description: Audit an existing Godot project before implementation. Use when a task changes scenes, scripts, project settings, saves, input, or Android export and requires an evidence-based architecture and regression plan.
---

# Godot Project Auditor

1. Read the repository root `AGENTS.md`, `docs/AI_TOOL_GUIDE.md`, and the focused game specification before changing anything.
2. Inspect `project.godot`, `export_presets.cfg`, scene entry points, autoloads, scripts, tests, and current Git status.
3. Map ownership: rules in the logical grid/model, runtime coordination in game scripts, input in input scripts, camera behavior in camera scripts, and presentation in UI/visual scripts.
4. Trace definitions and call sites for every signal, save key, class, scene route, and setting affected by the request.
5. Record engine version, renderer, viewport assumptions, Android settings, dependencies, known historical evidence, technical debt, and likely regressions.
6. Produce a short implementation plan with affected files, reusable systems, validation commands, and explicit source-only versus runtime/device claims.

Audit-only mode is read-only: never edit, delete, rename, reformat, or regenerate project files. Preserve unrelated user changes and never infer runtime success from static inspection.
