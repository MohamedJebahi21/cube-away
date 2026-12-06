# Exit Vector Soft Toy UI

This is the shared visual language for the mobile UI redesign. Game rules and
progression remain in their existing models and persistence helpers.

## Source assets

The complete user-provided reference set and UI kit are stored in
[`screens/`](screens/README.md). Screenshot numbers are examples only; screens
must display values from `SaveManager` and `PlayerRecords`.

## Tokens and theme

- `res://ui/theme/palette.gd` is the shared color, spacing, radius, type scale,
  and pressed-edge token source.
- `res://ui/theme/exit_vector_theme.tres` is the project default GUI theme.
- `scripts/ui/soft_toy_ui.gd` installs the named control variations and builds
  reusable raised-block controls. Screens should use this helper instead of
  introducing local colors, radii, or font sizes for shared UI elements.
- `ui/ui_gallery.tscn` is a developer-only component reference. It is not linked
  from the player navigation.

The project uses the variable Fredoka font supplied by Google Fonts under the
SIL Open Font License. The font and its license are in `assets/fonts/`.

## Visual rules

Use the warm cream background, cocoa text, white lifted cards, and coral, mint,
butter, and sky accents. Buttons and tiles have a darker bottom edge that
contracts while pressed. Keep controls large, preserve visible focus, and use
cocoa text on mint, butter, and sky fills. Reduce Motion disables decorative
movement without hiding status or feedback.

## Implemented navigation

The boot route is `scenes/splash.tscn` → `scenes/home_menu.tscn`. Home puts
Arrow Hunt on the primary one-tap action and builds Daily, Level map, Classic,
Journal, Skins, and Settings as in-place pages. Level selections are passed to
the game coordinator as transient `SaveManager.pending_*` values; they are not
stored in `user://progress.cfg` and do not change the save schema.

Screens bind values to the current local systems: stars and unlocks from
`SaveManager`, daily dates/streaks and milestones from `PlayerRecords`, and
level shapes from the Arrow Hunt generator. The Classic selector does not show
per-level star dots because campaign stars are not stored. The Skins page uses
the existing four palettes and their existing star unlock thresholds.

## Feature boundary

Every displayed setting or action must be backed by current source. The
redesign does not add undo, limited hint inventory, separate music/effects
mixers, drag inversion, cloud backup, or new gameplay systems. See the release
guide and source for the actual persistence and device limitations.

The current settings page exposes the master volume, sound, haptics, high
contrast Classic palette, larger text, reduced motion, and saved default mode.
It hides the privacy link while the configured URL is blank, and reads the
version from the Android export preset. It omits rotation sensitivity, invert
drag, a larger tap target preference, Arrow Hunt color-shape glyph modes,
separate music/effects sliders, move-limit display preference, and manual
backup restore because those controls are not implemented.
