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

## Arrow Hunt game view

The live board keeps `ArrowHuntGrid` as the only source for legality and move
state. The renderer draws the generated shape as a warm white 3D form and
places rounded, shallow candy tiles with white directional glyphs on its exposed
faces. The default look cycles coral, mint, butter, and sky by face; the existing
Mint, Coral, and Gold skins tint all tiles with their selected palette. Materials
remain rough, nonmetallic, and lightly lit against the cream world background.

The HUD reads the current shape name, moves, and arrows removed from the live
level/grid. Its lower actions are Hint (the existing unlimited hint) and Reset
(returns the camera to its starting orientation and zoom). The Clear action is
inserted only while the session's optional accessibility assist is enabled.
Undo and a hint counter are omitted because the game has no undo history or
limited hint inventory. The standard hint text remains visible during play; it
is not currently stored as a one-time display preference.

Clearing arrows continues to use the existing removal animation and completion
scoring. A blocked tap now adds a short squash and return while the existing
audio/haptic response plays. Moving arrows leave a brief dotted visual trail;
Reduce Motion suppresses that decoration and the scale overshoot.

## Classic Blocks game view

Classic uses the same warm cream world, Fredoka typography, cocoa text, lifted
white cards, and coral/mint/butter/sky accents as the rest of the Soft Toy UI.
Campaign cubes cycle those four pastel colors and carry one bold, straight arrow
on the authored face. The arrow still points according to `GridCube.exit_dir`;
colors and mesh styling are presentation only and do not affect `PuzzleGrid`.
Its gameplay chrome now follows Arrow Hunt: a circular pause control, centered
level title, moves pill, and arrow progress strip across the header; the moves
pill counts removed cubes and blocked taps for the current session. Hint and
Reset view are the two centered round controls below the board instructions.
Restart, level selection, journal, settings, mode switch, and home actions are
available from Pause so they stay off the persistent play surface.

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

## Mockup comparison

The implementation and its 39 desktop captures are indexed in
[`implemented/README.md`](implemented/README.md). The capture harness uses a
separate test save file, unlocks Arrow Hunt level 27 and Classic level 58, and
renders every supplied screen at 720×1280, 1080×2400, and 1440×3200. Screens
show values read from the current save and player-record APIs; the result and
tutorial overlays are positioned directly through the existing HUD for visual
review. Captures are from Godot 4.7.2 on desktop Vulkan, not Android devices.

### Changed from the mockups

- Home keeps the existing Arrow Hunt campaign as the primary Play action. The
  adjacent progression card opens the real level map; it does not invent an
  Endless score.
- Daily and level-map previews use the current deterministic daily generator
  and campaign level definitions. The current generator's level 27 is a wedge
  with a phone-friendly arrow count, while the sample art shows a smaller
  pyramid board.
- Classic tiles show the actual chapter and unlock state. The campaign save
  does not retain per-level stars, so those dots cannot be shown accurately.
- Journal values come from local `SaveManager` and `PlayerRecords` data. A new
  test profile therefore shows zeros rather than the example totals in the art.
- The in-game Arrow Hunt board retains its real shape, arrows, move counts,
  input, and scoring. Soft Toy geometry and colors are presentation changes.
- Arrow Hunt generation follows the requested count curve as a target. Its
  canonical 720×1280 projection sizes tiles to at least 96 px; levels with less
  surface capacity use fewer arrows, and every generated board remains
  solvable by construction.

### Missing features

- The reference's Endless mode/high score is not present in the current game.
- The reference skin list has six named themes; the game currently has four
  palettes with existing star thresholds. There is no separate skin currency.
- Classic level stars, cloud backup/restore, separate music and effects
  sliders, rotation sensitivity, drag inversion, and the mock's full settings
  inventory are not implemented. The privacy URL remains blank until the
  publisher supplies a public policy.
- Challenge starts with three mistake stars. Each blocked arrow tap removes one,
  and the third blocked tap ends the run. Zen has no blocked-tap loss. Completion
  reward stars equal the mistake stars left: 3 with no blocked taps, 2 after one,
  and 1 after two. Assist clears award 0; Zen completions award 1. There is no
  Challenge move budget.
  After failure, campaign players can retry or continue in Zen for at most one
  completion star. The HUD preview is synthetic.
- TalkBack and Android touch behavior still need physical-device validation.
- The Accessibility setting “Assist: remove an arrow” is off by default and applies
  only for the current app session. When enabled, it reveals one free arrow removal
  in the Arrow Hunt HUD. Using it makes that level's star result zero. Assisted
  runs are not resumed after relaunch so the existing save schema remains unchanged.

### Added beyond the mockups

- The interface uses one palette/theme helper across the home menu, progression
  pages, settings, splash, and Arrow Hunt HUD, including focus styles and
  accessibility names for the dynamic controls.
- Arrow Hunt round controls and home icon controls use a 104 px base size, 34 px
  glyphs, and 22 px captions. Shape names on the level map use ink text for contrast.
- The home hero reflects the selected palette, and the daily page renders the
  current generated puzzle inside a rounded card, framed to use about 85% of
  the card. “Daily puzzles played” is shown as a large count with a small label.
- Arrow Hunt frames the exact shape bounds to 90% of the space between the top
  gameplay HUD and bottom actions. The fit follows the camera's `KEEP_WIDTH`
  field of view on portrait devices, centers the shape in that play area, and is
  reused by Reset view and viewport resize handling.
- When Clear is hidden, its action column is removed and the Hint/Reset pair is
  centered. Reset stays on one line. The out-of-stars actions use a 16 px gap
  and a centered Zen caption.
- Pause, completion, failure, and tutorial cards wrap their visible content.
  The first three center vertically; the tutorial card stays attached to the
  bottom safe area.
- Capture-only result samples are generated without touching the user's normal
  `user://progress.cfg` save.
