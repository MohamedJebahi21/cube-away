# UI, UX, Visuals, Audio and Accessibility

## HUD and navigation

`HUD._ready()` constructs a vignette, gameplay top bar, completion panel, level selector and journal overlay programmatically ([HUD build](../../scripts/ui/hud.gd#L60)). Gameplay top bar includes level/chapter name, current number/selector, journal, remaining count/progress bar, camera recenter, restart, sound and haptics. A lower-left instruction label provides the main rule/gesture prompt. The completion overlay has next/replay actions and chapter/daily completion messaging.

The level selector is a full overlay with five chapter tabs and a grid of 100 level buttons; buttons are enabled only through the highest unlocked index. The journal presents today's daily challenge, campaign/clear/cube/daily stats, and six achievements. Daily play enters the same board flow, and a return action exits to campaign. There is no full title menu, settings screen, pause menu, credits, tutorial screens, or onboarding sequence implemented as a separate scene. Sound/haptics are exposed as buttons rather than a settings page.

`HUD.blocks_gameplay_input_at()` defines a hit-test used by `TapOrbitInput`; overlays block game interaction, while specific gameplay regions own the press. Input begins ownership at the press location, so a drag that starts on the board remains board-owned as it crosses controls, and a HUD drag does not rotate the camera. The implementation is present but its mouse pathway is not correctly tested due the `_input`/`_unhandled_input` mismatch ([hit test](../../scripts/ui/hud.gd#L164), [gesture tests](../../tests/test_gestures.gd#L351)).

## Visual identity

The style uses a dark green/blue background, warm ivory text, muted secondary text, gold accent and coral warning. The world background is a shader-based sky with palette values and a procedural vignette, lit by warm key and cool fill directional lights. No floor mesh appears in `main.tscn`. The GameManager switches sky/horizon/ground/arc shader parameters using the structural difficulty label ([environment update](../../scripts/game/game_manager.gd#L105)); it is a color-grade change, not a new level-specific illustration.

Cubes are beveled, use six saturated palette colors, and use opaque rough, non-metallic material. Each top face carries a flat ivory disc and dark arrow. The arrow is matte/opaque and uses a fixed local yaw based on world exit direction. Because it is only on the top face, it can be difficult to read at shallow or below-board views; current camera supports pitches from −89 to +89 degrees and one test explicitly fails its visibility expectation. The existence of projection-aware direction functions does not mean they're applied by `CubeView`.

Animations include board intro stagger, slight hover lift/scale, blocked red slide-return, cube fly-out/twist/shrink and HUD number/progress changes. This gives basic feedback, but reduced-motion settings are absent and intro colliders are live before visuals settle. See [CubeView](../../scripts/game/cube_view.gd#L207) and [HUD](../../scripts/ui/hud.gd#L99).

## Typography, layout and responsive behavior

UI is built from Godot `Control` nodes and theme defaults; no bundled custom font is present. The viewport uses 1280×720, canvas-items stretch and `aspect="expand"`, with landscape orientation ([project settings](../../project.godot#L19)). This supports size scaling at a basic viewport level, but is not evidence of robust adaptation to notches, gesture navigation, unusual aspect ratios, tablets, or large system font settings.

Some controls use fixed minimum pixel sizes: top status 430×92, action buttons about 124×52, journal 720×540, selector 880×570, level buttons 148×62 ([HUD layouts](../../scripts/ui/hud.gd#L258)). A selector panel wider than a small landscape viewport can clip or crowd; no safe-area inset code or breakpoint layout was found. Physical-device testing across display cutouts and text scales is outstanding.

## Onboarding and accessibility

- There is a brief in-game instruction label, but no multi-step tutorial, interactive demonstration, or explicit first-level coaching flow was found.
- Blocked and missed taps provide HUD feedback; removal/blocked/completion also have synthesized sound and optional vibration. Clear accessible status announcements, haptic controls at system level, color-independent directional cues, or screen reader labels were not verified.
- Cube direction is represented by arrow shape as well as color, which is good for color independence, but camera-angle visibility is a known issue.
- No reduced-motion preference, subtitles, contrast mode, remappable control, scalable type setting, or assistive technology integration was found.
- No explicit safe-area handling was found. Android accessibility support cannot be claimed from native buttons alone; it needs testing with TalkBack and platform UI scaling.

These are source inspections; accessibility was not evaluated on an Android device. Given this is a native 3D game, web WCAG scoring is not directly applicable. The audit skill's broad accessibility/layout checks were adapted to the platform rather than assigning a misleading browser score.

## Audio and haptics

`AudioManager` creates three `AudioStreamPlayer` nodes and synthesizes 16-bit mono PCM at 22.05 kHz for an 880 Hz removal cue, 150 Hz blocked cue and a short ascending three-note completion cue. There are no imported music/audio assets or background-music loop. Sound and haptics default on and can be toggled and persisted. Haptics call `Input.vibrate_handheld()` only when `OS.has_feature("mobile")`; no amplitude or Android permission/device verification was performed ([implementation](../../scripts/game/audio_manager.gd#L20)).

No audio bus/volume mixer or volume slider is exposed. Procedural wave generation occurs during subsystem `_ready()`; buffers are small, but startup cost and audio feel were not measured. The ad-manager's reward signal emits immediately when ads are disabled and also from its placeholder `_show_rewarded()`; that is not an actual rewarded-ad flow.

## UX conclusions

The game has a coherent single gameplay screen, restrained palette, direct feedback and useful replay/level access. Main polish risks are the absence of true onboarding; arrow occlusion at legal camera angles; fixed-dimension overlays/no safe-area work; unclear accessibility affordances; and a test suite that currently does not model mouse events through the input API actually used. Prioritize making a legal move legible and reliable before adding more modes or monetization. See [roadmap](09_IMPROVEMENT_ROADMAP.md).
