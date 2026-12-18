# Localization foundation

Status: infrastructure only. The game ships in English; no locale has been
translated or reviewed.

## Approach

All HUD, menu and Arrow Hunt strings are literal English text assigned to
Control properties. That is deliberate: Godot's auto-translation uses the
original text as the catalog key, so adding a locale does not require rewriting
call sites. The source English remains the fallback when a key is missing.

1. Generate the current catalog:

   ```sh
   python scripts/release/ui_strings_report.py
   ```

   This writes `build/ui_strings.csv` with `keys,en,fr,es,de,pt_BR`. The `build/`
   folder is Git-ignored, so review the file before committing a copy as
   `assets/i18n/ui.csv`. <!-- path-check: ignore -->

2. Translate the added columns. Keep the `keys` and `en` columns unchanged.
3. Import the CSV in Godot (it imports as a `Translation`), then add each locale
   to **Project Settings → Localization → Translations**. No script changes are
   required.
4. Test a locale by launching with `--language fr` and walking the home menu,
   campaign HUD, accessibility sheet, level select, journal, tutorial and the
   Arrow Hunt HUD. Strings rendered by `Label3D` (direction labels) are short
   direction words and need the same check.

## Constraints

- Strings are concatenated in a few places (`"LEVEL " + number`,
  `"%d / %d arrows"`). Keep locale columns to the same format placeholders the
  English text uses; do not translate the placeholders themselves.
- The layout guardrail (`tests/test_scene_integrity.gd`) checks containment at
  360×640, so expanded translations that overflow a card are caught as layout
  failures rather than shipping silently.
- Code comments and `docs/` prose are English by convention. The remaining
  French comments in `scripts/camera/orbit_camera.gd`,
  `scripts/core/arrow_hunt_solver.gd` and `scripts/core/surface_arrow.gd` are
  documentation debt, not user-facing strings.
