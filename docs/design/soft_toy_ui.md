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

## Feature boundary

Every displayed setting or action must be backed by current source. The
redesign does not add undo, limited hint inventory, separate music/effects
mixers, drag inversion, cloud backup, or new gameplay systems. See the release
guide and source for the actual persistence and device limitations.
