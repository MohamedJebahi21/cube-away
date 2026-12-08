extends CanvasLayer
## Touch-first interface for Arrow Hunt.

const UI_PALETTE := preload("res://scripts/ui/ui_palette.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const SOFT_TOY_UI := preload("res://scripts/ui/soft_toy_ui.gd")
const P := preload("res://ui/theme/palette.gd")
const SCORING := preload("res://scripts/core/arrow_hunt_scoring.gd")

class _ProgressRing extends Control:
	const PALETTE := preload("res://ui/theme/palette.gd")
	var progress := 0.0

	func _draw() -> void:
		var radius := minf(size.x, size.y) * 0.39
		var center := size * 0.5
		draw_arc(center, radius, 0.0, TAU, 64, PALETTE.SURFACE_SUNK, 18.0, true)
		if progress > 0.0:
			draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 64, PALETTE.MINT, 18.0, true)

	func set_progress(cleared: int, total: int) -> void:
		progress = clampf(float(cleared) / float(maxi(total, 1)), 0.0, 1.0)
		queue_redraw()


class _TutorialSpotlight extends Control:
	const PALETTE := preload("res://ui/theme/palette.gd")
	var center := Vector2.ZERO
	var reduced_motion := false
	var phase := 0.0

	func _process(delta: float) -> void:
		if not visible or reduced_motion:
			return
		phase += delta
		queue_redraw()

	func _draw() -> void:
		var radius := 44.0 if reduced_motion else 44.0 + sin(phase * 5.0) * 4.0
		draw_arc(center, radius, 0.0, TAU, 48, PALETTE.BUTTER, 7.0, true)
		draw_line(center + Vector2(32, 30), center + Vector2(61, 55), PALETTE.SURFACE, 7.0, true)
		draw_circle(center + Vector2(61, 55), 8.0, PALETTE.SURFACE)

signal hint_requested
signal accessible_clear_move_requested
signal restart_requested
signal home_requested
signal pause_requested
signal resume_requested
signal settings_requested
signal reset_view_requested
signal sound_toggled(enabled: bool)
signal haptics_toggled(enabled: bool)
signal finish_in_zen_requested
signal star_landed
signal tutorial_step_changed(step: int)
signal next_requested
signal zen_mode_toggled(enabled: bool)
signal style_selected(skin_index: int)
signal tutorial_completed
signal daily_share_requested

var _level_label: Label
var _count_label: Label
var _move_label: Label
var _mode_button: Button
var _style_button: Button
var _star_label: Label
var _completion_copy: Label
var _fail_overlay: Control
var _fail_panel: PanelContainer
var _fail_content: VBoxContainer
var _style_overlay: Control
var _style_buttons: Array[Button] = []
var _hint_button: Button
var _bottom_actions: HBoxContainer
var _assist_clear_action: Control
var _top_panel: PanelContainer
var _top_buttons: Array[Button] = []
var _complete_overlay: Control
var _complete_panel: PanelContainer
var _complete_content: VBoxContainer
var _complete_title: Label
var _tutorial_overlay: Control
var _tutorial_panel: PanelContainer
var _tutorial_content: VBoxContainer
var _tutorial_title: Label
var _tutorial_body: Label
var _tutorial_button: Button
var _type_intro_overlay: Control
var _type_intro_title: Label
var _type_intro_body: Label
var _tutorial_step := 0
var _next_button: Button
var _daily_share_button: Button
var _pause_overlay: Control
var _pause_panel: PanelContainer
var _pause_content: VBoxContainer
var _pause_actions: GridContainer
var _pause_toggles: GridContainer
var _pause_summary: Label
var _completion_reward: Label
var _completion_best: Label
var _completion_reward_chip: PanelContainer
var _completion_best_chip: PanelContainer
var _completion_moves: Label
var _completion_actions: HBoxContainer
var _complete_replay_button: Button
var _complete_home_button: Button
var _fail_ring: _ProgressRing
var _fail_counter: Label
var _fail_move_label: Label
var _fail_level_label: Label
var _tutorial_step_count: Label
var _tutorial_skip_button: Button
var _tutorial_spotlight: _TutorialSpotlight
var _tutorial_dots: Array[PanelContainer] = []
var _star_nodes: Array[Label] = []
var _progress_bar: ProgressBar
var _progress_copy: Label
var _sound_button: Button
var _haptics_button: Button
var _unlocked_level := 0
var _large_text := false
var _large_targets := false
var _reduced_motion := false
var _sound_enabled := true
var _haptics_enabled := true
var _is_daily := false
var _zen_mode := true
var _total_stars := 0
var _selected_skin := 0
var _arrows_total := 0
var _shape_name := ""


static func move_counter_text(zen_mode: bool, move_count: int, blocked_taps: int = 0) -> String:
	return "%d moves" % maxi(0, move_count) if zen_mode else challenge_stars_text(blocked_taps)


static func move_counter_accessibility_description(zen_mode: bool, move_count: int, blocked_taps: int = 0) -> String:
	return "Moves used: %d" % maxi(0, move_count) if zen_mode else challenge_stars_accessibility_description(blocked_taps)


static func challenge_stars_text(blocked_taps: int) -> String:
	var remaining := SCORING.challenge_stars_left(blocked_taps)
	var spent := SCORING.CHALLENGE_MISTAKE_STARS - remaining
	return "★".repeat(remaining) + "☆".repeat(spent)


static func challenge_stars_accessibility_description(blocked_taps: int) -> String:
	var remaining := SCORING.challenge_stars_left(blocked_taps)
	return "Challenge mistake stars remaining: %d of %d. Each blocked arrow tap removes one star." % [remaining, SCORING.CHALLENGE_MISTAKE_STARS]


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_large_text = bool(progress.get("large_text_enabled", false))
	_large_targets = bool(progress.get("large_tap_targets_enabled", false))
	_reduced_motion = bool(progress.get("reduced_motion_enabled", false))
	_sound_enabled = bool(progress.get("sound_enabled", true))
	_haptics_enabled = bool(progress.get("haptics_enabled", true))
	_build()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func set_level(level_index: int, total: int, remaining: int, unlocked_level: int, zen_mode: bool = true, move_count: int = 0, daily: bool = false, date_key: String = "", shape_name: String = "", blocked_taps: int = 0) -> void:
	_unlocked_level = unlocked_level
	_is_daily = daily
	_arrows_total = total
	_shape_name = shape_name
	_level_label.text = "DAILY ARROW HUNT  ·  %s" % date_key if daily else "Level %d · %s" % [level_index + 1, shape_name]
	_progress_copy.text = "Arrows"
	_complete_panel.visible = remaining <= 0
	if _complete_overlay != null: _complete_overlay.visible = remaining <= 0
	_next_button.visible = not daily and level_index + 1 <= unlocked_level
	_daily_share_button.visible = daily and remaining <= 0
	set_mode_state(zen_mode, move_count, blocked_taps)
	set_remaining(remaining, total, move_count, blocked_taps)
	_complete_overlay.visible = remaining <= 0
	_fail_overlay.visible = false
	if _tutorial_overlay != null and _tutorial_overlay.visible:
		_complete_overlay.visible = false
	_schedule_overlay_panel_layout()


func set_remaining(remaining: int, total: int, move_count: int = 0, blocked_taps: int = 0) -> void:
	var removed := clampi(total - remaining, 0, maxi(0, total))
	_count_label.text = "%d / %d" % [removed, total]
	_progress_bar.max_value = maxi(1, total)
	_progress_bar.value = removed
	set_mode_state(_zen_mode, move_count, blocked_taps)


func set_mode_state(zen_mode: bool, move_count: int, blocked_taps: int = 0) -> void:
	_zen_mode = zen_mode
	if _move_label != null:
		_move_label.text = move_counter_text(zen_mode, move_count, blocked_taps)
		_move_label.tooltip_text = "Moves used" if zen_mode else "Challenge mistake stars"
		_move_label.accessibility_name = "Move counter" if zen_mode else "Challenge mistake stars"
		_move_label.accessibility_description = move_counter_accessibility_description(zen_mode, move_count, blocked_taps)


func set_failed(blocked_taps: int, remaining: int = -1) -> void:
	_fail_overlay.visible = true
	_complete_overlay.visible = false
	if _move_label != null:
		_move_label.text = challenge_stars_text(blocked_taps)
		_move_label.tooltip_text = "Challenge mistake stars"
		_move_label.accessibility_name = "Challenge mistake stars"
		_move_label.accessibility_description = challenge_stars_accessibility_description(blocked_taps)
	var label := _fail_overlay.get_node_or_null("Panel/Content/Copy") as Label
	if label != null:
		var cleared_copy := _arrows_total - remaining if remaining >= 0 else 0
		label.text = "You cleared %d of %d arrows" % [clampi(cleared_copy, 0, _arrows_total), _arrows_total]
	var cleared := _arrows_total - maxi(0, remaining)
	if _fail_move_label != null:
		_fail_move_label.text = "%d / %d mistake stars left" % [SCORING.challenge_stars_left(blocked_taps), SCORING.CHALLENGE_MISTAKE_STARS]
	if _fail_counter != null:
		_fail_counter.text = "%d / %d" % [clampi(cleared, 0, _arrows_total), _arrows_total]
	if _fail_ring != null:
		_fail_ring.set_progress(cleared, _arrows_total)
	if _fail_level_label != null:
		_fail_level_label.text = _level_label.text
	var zen_button := _fail_overlay.get_node_or_null("Panel/Content/FinishZen") as Button
	if zen_button != null:
		zen_button.visible = not _is_daily
	_schedule_overlay_panel_layout()


func continue_in_zen(move_count: int) -> void:
	_fail_overlay.visible = false
	set_mode_state(true, move_count)


func set_pause_audio_state(sound_enabled: bool, haptics_enabled: bool) -> void:
	_sound_enabled = sound_enabled
	_haptics_enabled = haptics_enabled
	if _sound_button != null:
		_sound_button.text = "Sound: On" if _sound_enabled else "Sound: Off"
	if _haptics_button != null:
		_haptics_button.text = "Haptics: On" if _haptics_enabled else "Haptics: Off"


func set_assist_clear_enabled(enabled: bool) -> void:
	if _assist_clear_action == null or _bottom_actions == null:
		return
	if enabled:
		if _assist_clear_action.get_parent() != _bottom_actions:
			var current_parent := _assist_clear_action.get_parent()
			if current_parent != null:
				current_parent.remove_child(_assist_clear_action)
			_bottom_actions.add_child(_assist_clear_action)
			_bottom_actions.move_child(_assist_clear_action, 0)
		_assist_clear_action.visible = true
		return
	_assist_clear_action.visible = false
	if _assist_clear_action.get_parent() == _bottom_actions:
		_bottom_actions.remove_child(_assist_clear_action)
	var hud_root := get_node_or_null("SoftToyArrowHuntHUD") as Control
	if _assist_clear_action.get_parent() == null and hud_root != null:
		hud_root.add_child(_assist_clear_action)


func show_pause() -> void:
	set_pause_audio_state(_sound_enabled, _haptics_enabled)
	if _pause_summary != null:
		_pause_summary.text = "%s · %s" % [_level_label.text, _move_label.text]
	_pause_overlay.visible = true
	_layout_overlay_panels()


func is_pause_visible() -> bool:
	return _pause_overlay != null and _pause_overlay.visible


func _toggle_sound() -> void:
	_sound_enabled = not _sound_enabled
	set_pause_audio_state(_sound_enabled, _haptics_enabled)
	sound_toggled.emit(_sound_enabled)


func _toggle_haptics() -> void:
	_haptics_enabled = not _haptics_enabled
	set_pause_audio_state(_sound_enabled, _haptics_enabled)
	haptics_toggled.emit(_haptics_enabled)


func set_completion(stars: int, total_stars: int, was_zen: bool = false, daily: bool = false, daily_streak: int = 0, move_count: int = 0, gained_stars: int = 0, new_best: bool = false) -> void:
	_total_stars = total_stars
	var safe_stars := clampi(stars, 0, 3)
	if not _star_nodes.is_empty():
		for index in _star_nodes.size():
			var star := _star_nodes[index]
			star.text = "★" if index < safe_stars else "☆"
			star.add_theme_color_override("font_color", P.STAR if index < safe_stars else P.EDGE_SOFT)
			star.scale = Vector2.ONE if _reduced_motion else Vector2(0.75, 0.75)
			var animation := star.create_tween()
			animation.tween_interval(float(index) * 0.12)
			if not _reduced_motion:
				animation.tween_property(star, "scale", Vector2(1.13, 1.13), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				animation.tween_property(star, "scale", Vector2.ONE, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			animation.tween_callback(func() -> void: star_landed.emit())
	else:
		_star_label.text = "★".repeat(safe_stars) + "☆".repeat(3 - safe_stars)
	_star_label.tooltip_text = "%d total stars" % total_stars
	if _completion_moves != null:
		_completion_moves.text = "%d moves · par %d" % [move_count, _arrows_total]
	if _completion_reward != null:
		_completion_reward.text = "+%d ★" % gained_stars
		_completion_reward_chip.visible = not daily
	if _completion_best != null:
		_completion_best_chip.visible = new_best and not daily
	if _completion_copy != null:
		_completion_copy.text = ("A new daily arrives at 00:00 UTC · %d-day streak" % daily_streak) if daily else ("Zen clear · one star max" if was_zen else "Every route is clear.")
	if _complete_title != null:
		_complete_title.text = "Daily cleared!" if daily else "Cleared!"
	_daily_share_button.visible = daily
	_refresh_styles()
	_schedule_overlay_panel_layout()


func show_daily_share_feedback() -> void:
	if _daily_share_button != null:
		_daily_share_button.text = "RESULT COPIED"


func set_style_progress(total_stars: int, selected_skin: int) -> void:
	_total_stars = total_stars
	_selected_skin = selected_skin
	_refresh_styles()


func show_first_run_tutorial() -> void:
	_tutorial_step = 0
	_update_tutorial_step()
	_tutorial_overlay.visible = true
	_schedule_overlay_panel_layout()


func show_arrow_type_intro(arrow_type: int) -> void:
	if _type_intro_overlay == null:
		return
	if arrow_type == SurfaceArrow.ArrowType.WRAP:
		_type_intro_title.text = "WRAP ARROWS"
		_type_intro_body.text = "The curled tail marks an arrow that follows an exposed edge onto the adjacent face. A blocker on that face stops it."
	else:
		_type_intro_title.text = "DOUBLE-ENDED ARROWS"
		_type_intro_body.text = "This arrow can leave through either end. It uses its primary direction when both paths are clear."
	_type_intro_overlay.visible = true
	var close_button := _type_intro_overlay.get_node_or_null("Panel/Content/Continue") as Button
	if close_button != null:
		close_button.grab_focus()


func is_type_intro_visible() -> bool:
	return _type_intro_overlay != null and _type_intro_overlay.visible


func dismiss_type_intro() -> void:
	if is_type_intro_visible():
		_type_intro_overlay.visible = false


func _advance_tutorial() -> void:
	if _tutorial_step < 2:
		_tutorial_step += 1
		_update_tutorial_step()
		return
	_tutorial_overlay.visible = false
	clear_tutorial_target()
	tutorial_completed.emit()


func _skip_tutorial() -> void:
	_tutorial_overlay.visible = false
	clear_tutorial_target()
	tutorial_completed.emit()


func _update_tutorial_step() -> void:
	var steps: Array[Dictionary] = [
		{"title": "Rotate the shape", "body": "Drag anywhere to inspect all six sides. Arrows stay attached to their faces."},
		{"title": "Tap an arrow with a clear path", "body": "It slides out. The glowing arrow is ready to launch."},
		{"title": "Clear the blocker", "body": "Blocked arrows bounce back. Remove the arrow in their way, then try again."},
	]
	_tutorial_title.text = str(steps[_tutorial_step].title)
	_tutorial_body.text = str(steps[_tutorial_step].body)
	_tutorial_button.text = "GOT IT" if _tutorial_step == steps.size() - 1 else "NEXT"
	_tutorial_step_count.text = "%d of %d" % [_tutorial_step + 1, steps.size()]
	for index in _tutorial_dots.size():
		var color := P.CORAL if index == _tutorial_step else P.SURFACE_SUNK
		_tutorial_dots[index].add_theme_stylebox_override("panel", SOFT_TOY_UI.block_style(color, P.CORAL_EDGE if index == _tutorial_step else P.EDGE_SOFT, P.RADIUS_PILL, P.EDGE_CARD))
	tutorial_step_changed.emit(_tutorial_step)
	_schedule_overlay_panel_layout()


func set_tutorial_target(screen_position: Vector2) -> void:
	if _tutorial_spotlight == null:
		return
	_tutorial_spotlight.center = screen_position
	_tutorial_spotlight.reduced_motion = _reduced_motion
	_tutorial_spotlight.visible = true
	_tutorial_spotlight.queue_redraw()


func clear_tutorial_target() -> void:
	if _tutorial_spotlight != null:
		_tutorial_spotlight.visible = false


func _refresh_styles() -> void:
	var thresholds: Array[int] = SaveManager.ARROW_HUNT_SKIN_UNLOCKS
	var labels: Array[String] = ["Navy", "Mint", "Coral", "Gold"]
	for index in _style_buttons.size():
		var button := _style_buttons[index]
		var unlocked := _total_stars >= thresholds[index]
		button.disabled = not unlocked
		button.text = ("✓ " if index == _selected_skin else "") + labels[index] + ("" if unlocked else " · %d★" % thresholds[index])


func _build() -> void:
	var root := Control.new()
	root.name = "SoftToyArrowHuntHUD"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	SOFT_TOY_UI.configure(root)
	var pause := SOFT_TOY_UI.button("Ⅱ", &"IconButton", func() -> void: pause_requested.emit(), Vector2(P.ICON_BUTTON_SIDE, P.ICON_BUTTON_SIDE))
	pause.name = "PauseButton"
	pause.accessibility_name = "Pause game"
	pause.add_theme_font_size_override("font_size", P.ICON_GLYPH_SIZE)
	root.add_child(pause)
	_level_label = SOFT_TOY_UI.heading("Level 1 · Shape", 28, P.INK)
	_level_label.name = "LevelShapeLabel"
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_label.clip_text = true
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root.add_child(_level_label)
	var move_pill := SOFT_TOY_UI.panel(P.SURFACE, P.BORDER, P.RADIUS_PILL, false)
	move_pill.name = "MoveCounterPill"
	_move_label = SOFT_TOY_UI.heading("0 / 0", 22, P.INK)
	_move_label.name = "MoveCounter"
	_move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_move_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_move_label.accessibility_name = "Move counter"
	_move_label.tooltip_text = "Moves used"
	move_pill.add_child(_move_label)
	root.add_child(move_pill)
	var progress_row := HBoxContainer.new()
	progress_row.name = "ArrowProgressRow"
	progress_row.anchor_left = 0.05
	progress_row.anchor_top = 0.105
	progress_row.anchor_right = 0.95
	progress_row.anchor_bottom = 0.14
	root.add_child(progress_row)
	_progress_copy = SOFT_TOY_UI.meta("Arrows")
	_progress_copy.add_theme_font_size_override("font_size", P.SIZE_META)
	progress_row.add_child(_progress_copy)
	_count_label = SOFT_TOY_UI.heading("0 / 0", 22, P.INK)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(_count_label)
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ArrowProgress"
	_progress_bar.anchor_left = 0.05
	_progress_bar.anchor_top = 0.145
	_progress_bar.anchor_right = 0.95
	_progress_bar.anchor_bottom = 0.16
	_progress_bar.show_percentage = false
	_progress_bar.max_value = 1
	_progress_bar.add_theme_stylebox_override("background", SOFT_TOY_UI.track_style(P.SURFACE_SUNK))
	_progress_bar.add_theme_stylebox_override("fill", SOFT_TOY_UI.track_style(P.MINT))
	root.add_child(_progress_bar)
	var instruction := SOFT_TOY_UI.meta("Drag to rotate · Tap to launch")
	instruction.name = "BoardInstruction"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 19)
	instruction.anchor_left = 0.08
	instruction.anchor_right = 0.92
	instruction.anchor_top = 0.81
	instruction.anchor_bottom = 0.85
	root.add_child(instruction)
	var bottom := HBoxContainer.new()
	bottom.name = "BottomActions"
	bottom.anchor_left = 0.10
	bottom.anchor_right = 0.90
	bottom.anchor_top = 0.855
	bottom.anchor_bottom = 0.995
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 20)
	root.add_child(bottom)
	_bottom_actions = bottom
	_assist_clear_action = _action_column("✓", "CLEAR", "Remove a free arrow", func() -> void: accessible_clear_move_requested.emit())
	_assist_clear_action.visible = false
	var hint_action := _action_column("✦", "HINT", "Highlight a free arrow", func() -> void: hint_requested.emit())
	_hint_button = hint_action.get_node("ActionButton") as Button
	bottom.add_child(hint_action)
	var reset_action := _action_column("⟳", "RESET", "Return the shape to its starting view", func() -> void: reset_view_requested.emit())
	reset_action.name = "ResetAction"
	bottom.add_child(reset_action)
	_build_completion_overlay(root)
	_build_result_overlay(root, false)
	_build_first_run_tutorial(root)
	_build_type_intro(root)
	_build_pause_overlay(root)
	_apply_text_size(root)


func _build_completion_overlay(root: Control) -> void:
	var ui_scale := _responsive_scale()
	_complete_overlay = Control.new()
	_complete_overlay.name = "CompleteOverlay"
	_complete_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_complete_overlay.visible = false
	_complete_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_complete_overlay)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = P.OVERLAY
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_complete_overlay.add_child(backdrop)
	if not _reduced_motion:
		var confetti_colors: Array[Color] = [P.CORAL, P.BUTTER, P.MINT, P.SKY]
		var confetti_positions: Array[Vector2] = [Vector2(0.06, 0.10), Vector2(0.34, 0.08), Vector2(0.79, 0.09), Vector2(0.93, 0.18), Vector2(0.08, 0.80), Vector2(0.87, 0.82)]
		for index in confetti_positions.size():
			var confetti := ColorRect.new()
			confetti.color = confetti_colors[index % confetti_colors.size()]
			confetti.size = Vector2(26, 26) * ui_scale
			confetti.position = Vector2(get_viewport().get_visible_rect().size) * confetti_positions[index]
			confetti.rotation = float(index * 17) * PI / 180.0
			confetti.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_complete_overlay.add_child(confetti)
	_complete_panel = PanelContainer.new()
	_complete_panel.anchor_left = 0.06
	_complete_panel.anchor_top = 0.02 if ui_scale < 0.8 else 0.12
	_complete_panel.anchor_right = 0.94
	_complete_panel.anchor_bottom = 0.98 if ui_scale < 0.8 else 0.91
	_complete_panel.visible = false
	_complete_panel.add_theme_stylebox_override("panel", _scaled_card_style(P.BG, P.BORDER, P.RADIUS_CARD, true, ui_scale))
	_complete_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete_overlay.add_child(_complete_panel)
	var complete_row := VBoxContainer.new()
	_complete_content = complete_row
	complete_row.alignment = BoxContainer.ALIGNMENT_CENTER
	complete_row.add_theme_constant_override("separation", roundi(8 * ui_scale))
	_complete_panel.add_child(complete_row)
	_complete_title = SOFT_TOY_UI.heading("Cleared!", roundi(P.SIZE_DISPLAY * ui_scale), P.CORAL)
	_complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	complete_row.add_child(_complete_title)
	var stars_row := HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", roundi(10 * ui_scale))
	complete_row.add_child(stars_row)
	for index in 3:
		var star := SOFT_TOY_UI.heading("☆", roundi((64 if index != 1 else 80) * ui_scale), P.EDGE_SOFT)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star.custom_minimum_size = Vector2(70, 90) * ui_scale
		stars_row.add_child(star)
		_star_nodes.append(star)
	_star_label = _star_nodes[1]
	_completion_moves = SOFT_TOY_UI.heading("0 moves · par 0", roundi(P.SIZE_BODY * ui_scale), P.INK)
	_completion_moves.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	complete_row.add_child(_completion_moves)
	_completion_best_chip = SOFT_TOY_UI.panel(P.MINT, P.MINT_EDGE, P.RADIUS_PILL, false)
	_completion_best_chip.custom_minimum_size = Vector2(190, 58) * ui_scale
	_completion_best_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_completion_best = SOFT_TOY_UI.heading("New best", roundi(P.SIZE_META * ui_scale), P.INK)
	_completion_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_completion_best_chip.add_child(_completion_best)
	_completion_best_chip.visible = false
	complete_row.add_child(_completion_best_chip)
	_completion_reward_chip = SOFT_TOY_UI.panel(P.BUTTER, P.BUTTER_EDGE, P.RADIUS_PILL, false)
	_completion_reward_chip.custom_minimum_size = Vector2(160, 62) * ui_scale
	_completion_reward_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_completion_reward = SOFT_TOY_UI.heading("+0 ★", roundi(P.SIZE_H2 * ui_scale), P.INK)
	_completion_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_completion_reward_chip.add_child(_completion_reward)
	complete_row.add_child(_completion_reward_chip)
	_completion_copy = SOFT_TOY_UI.meta("Every route is clear.")
	_completion_copy.add_theme_font_size_override("font_size", roundi(P.SIZE_META * ui_scale))
	_completion_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_completion_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_completion_copy.autowrap_mode = TextServer.AUTOWRAP_OFF
	complete_row.add_child(_completion_copy)
	_daily_share_button = _button("Copy daily result", false)
	_daily_share_button.visible = false
	_daily_share_button.pressed.connect(func() -> void: daily_share_requested.emit())
	complete_row.add_child(_daily_share_button)
	_next_button = _button("Next level  ▶", true)
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	complete_row.add_child(_next_button)
	_completion_actions = HBoxContainer.new()
	_completion_actions.add_theme_constant_override("separation", roundi(10 * ui_scale))
	complete_row.add_child(_completion_actions)
	_complete_replay_button = _button("↻  Replay", false)
	_complete_replay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_complete_replay_button.pressed.connect(func() -> void: restart_requested.emit())
	_completion_actions.add_child(_complete_replay_button)
	_complete_home_button = _button("⌂  Home", false)
	_complete_home_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_complete_home_button.pressed.connect(func() -> void: home_requested.emit())
	_completion_actions.add_child(_complete_home_button)


func _action_column(icon: String, caption: String, description: String, callback: Callable) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "%sAction" % caption.replace(" ", "")
	column.custom_minimum_size.x = 112.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	var button := SOFT_TOY_UI.button(icon, &"IconButton", callback, Vector2(P.ICON_BUTTON_SIDE, P.ICON_BUTTON_SIDE))
	button.name = "ActionButton"
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.accessibility_name = caption.capitalize()
	button.accessibility_description = description
	button.add_theme_font_size_override("font_size", P.ICON_GLYPH_SIZE)
	column.add_child(button)
	var label := SOFT_TOY_UI.meta(caption)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", P.ICON_CAPTION_SIZE)
	column.add_child(label)
	return column


func _build_pause_overlay(root: Control) -> void:
	var ui_scale := _responsive_scale()
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_pause_overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = P.OVERLAY
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(dim)
	_pause_panel = SOFT_TOY_UI.panel(P.BG, P.BORDER, P.RADIUS_CARD, true)
	_pause_panel.name = "PausePanel"
	_pause_panel.anchor_left = 0.04 if ui_scale < 0.8 else 0.08
	_pause_panel.anchor_top = 0.08 if ui_scale < 0.8 else 0.20
	_pause_panel.anchor_right = 0.96 if ui_scale < 0.8 else 0.92
	_pause_panel.anchor_bottom = 0.92 if ui_scale < 0.8 else 0.80
	_pause_panel.add_theme_stylebox_override("panel", _scaled_card_style(P.BG, P.BORDER, P.RADIUS_CARD, true, ui_scale))
	_pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.add_child(_pause_panel)
	var content := VBoxContainer.new()
	_pause_content = content
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", roundi(12 * ui_scale))
	_pause_panel.add_child(content)
	content.add_child(SOFT_TOY_UI.heading("Ⅱ", roundi(40 * ui_scale), P.BUTTER_EDGE))
	content.add_child(SOFT_TOY_UI.heading("Paused", roundi(P.SIZE_DISPLAY * ui_scale), P.CORAL))
	_pause_summary = SOFT_TOY_UI.meta("Level · moves")
	_pause_summary.add_theme_font_size_override("font_size", roundi(P.SIZE_META * ui_scale))
	_pause_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_pause_summary)
	var resume := SOFT_TOY_UI.button("▶  RESUME", &"PrimaryButton", func() -> void: _close_pause(), Vector2(0, 104 * ui_scale))
	resume.add_theme_font_size_override("font_size", roundi(P.SIZE_BUTTON * ui_scale))
	resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(resume)
	_pause_actions = GridContainer.new()
	_pause_actions.name = "PauseActions"
	_pause_actions.columns = 3
	_pause_actions.add_theme_constant_override("h_separation", roundi(8 * ui_scale))
	_pause_actions.add_theme_constant_override("v_separation", roundi(8 * ui_scale))
	content.add_child(_pause_actions)
	for item in [["Restart", restart_requested.emit], ["Settings", settings_requested.emit], ["Home", home_requested.emit]]:
		var action := SOFT_TOY_UI.button(item[0], &"SecondaryButton", item[1], Vector2(0, P.TOUCH_TARGET * ui_scale))
		action.add_theme_font_size_override("font_size", roundi(P.SIZE_BUTTON * ui_scale))
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pause_actions.add_child(action)
	_pause_toggles = GridContainer.new()
	_pause_toggles.name = "PauseAudioToggles"
	_pause_toggles.columns = 2
	_pause_toggles.add_theme_constant_override("h_separation", roundi(8 * ui_scale))
	_pause_toggles.add_theme_constant_override("v_separation", roundi(8 * ui_scale))
	content.add_child(_pause_toggles)
	_sound_button = SOFT_TOY_UI.button("Sound: On", &"SecondaryButton", _toggle_sound, Vector2(0, P.TOUCH_TARGET * ui_scale))
	_sound_button.add_theme_font_size_override("font_size", roundi(P.SIZE_BUTTON * ui_scale))
	_sound_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_toggles.add_child(_sound_button)
	_haptics_button = SOFT_TOY_UI.button("Haptics: On", &"SecondaryButton", _toggle_haptics, Vector2(0, P.TOUCH_TARGET * ui_scale))
	_haptics_button.add_theme_font_size_override("font_size", roundi(P.SIZE_BUTTON * ui_scale))
	_haptics_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_toggles.add_child(_haptics_button)
	_pause_overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_close_pause()
	)


func _close_pause() -> void:
	_pause_overlay.visible = false
	resume_requested.emit()


func _build_first_run_tutorial(root: Control) -> void:
	var ui_scale := _responsive_scale()
	_tutorial_overlay = Control.new()
	_tutorial_overlay.name = "ArrowHuntTutorial"
	_tutorial_overlay.anchor_right = 1.0
	_tutorial_overlay.anchor_bottom = 1.0
	_tutorial_overlay.visible = false
	_tutorial_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_tutorial_overlay)
	var backdrop := ColorRect.new()
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.color = P.OVERLAY
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_overlay.add_child(backdrop)
	_tutorial_spotlight = _TutorialSpotlight.new()
	_tutorial_spotlight.name = "TutorialSpotlight"
	_tutorial_spotlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorial_spotlight.visible = false
	_tutorial_spotlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_overlay.add_child(_tutorial_spotlight)
	_tutorial_skip_button = SOFT_TOY_UI.button("Skip", &"SecondaryButton", _skip_tutorial, Vector2(140 * ui_scale, 80 * ui_scale))
	_tutorial_skip_button.name = "SkipTutorialButton"
	_tutorial_skip_button.anchor_left = 1.0
	_tutorial_skip_button.anchor_right = 1.0
	_tutorial_skip_button.anchor_top = 0.02
	_tutorial_skip_button.anchor_bottom = 0.02
	_tutorial_skip_button.offset_left = -156.0 * ui_scale
	_tutorial_skip_button.offset_right = -12.0 * ui_scale
	_tutorial_skip_button.offset_top = 12.0 * ui_scale
	_tutorial_skip_button.offset_bottom = 92.0 * ui_scale
	_tutorial_overlay.add_child(_tutorial_skip_button)
	var panel := PanelContainer.new()
	panel.name = "TutorialPanel"
	_tutorial_panel = panel
	panel.anchor_left = 0.04
	panel.anchor_top = 0.62 if ui_scale < 0.8 else 0.655
	panel.anchor_right = 0.96
	panel.anchor_bottom = 0.985
	panel.add_theme_stylebox_override("panel", _scaled_card_style(P.BG, P.BORDER, P.RADIUS_CARD, false, ui_scale))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_overlay.add_child(panel)
	var content := VBoxContainer.new()
	_tutorial_content = content
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", roundi(12 * ui_scale))
	panel.add_child(content)
	_tutorial_title = Label.new()
	_tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_title.add_theme_color_override("font_color", P.INK)
	_tutorial_title.add_theme_font_size_override("font_size", roundi(P.SIZE_H2 * ui_scale))
	content.add_child(_tutorial_title)
	_tutorial_body = Label.new()
	_tutorial_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_body.add_theme_color_override("font_color", P.MUTED)
	_tutorial_body.add_theme_font_size_override("font_size", roundi(P.SIZE_BODY * ui_scale))
	content.add_child(_tutorial_body)
	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 12)
	content.add_child(progress_row)
	for index in 3:
		var dot := PanelContainer.new()
		dot.custom_minimum_size = Vector2(22, 22) * ui_scale
		dot.add_theme_stylebox_override("panel", SOFT_TOY_UI.block_style(P.SURFACE_SUNK, P.EDGE_SOFT, P.RADIUS_PILL, P.EDGE_CARD))
		progress_row.add_child(dot)
		_tutorial_dots.append(dot)
	_tutorial_step_count = SOFT_TOY_UI.meta("1 of 3")
	_tutorial_step_count.add_theme_font_size_override("font_size", roundi(P.SIZE_META * ui_scale))
	_tutorial_step_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_row.add_child(_tutorial_step_count)
	_tutorial_button = _button("NEXT", true)
	_tutorial_button.name = "ContinueTutorialButton"
	_tutorial_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_button.pressed.connect(_advance_tutorial)
	content.add_child(_tutorial_button)


func _build_type_intro(root: Control) -> void:
	_type_intro_overlay = Control.new()
	_type_intro_overlay.name = "ArrowTypeIntro"
	_type_intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_type_intro_overlay.visible = false
	_type_intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_type_intro_overlay)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = P.OVERLAY
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_type_intro_overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.08
	panel.anchor_top = 0.30
	panel.anchor_right = 0.92
	panel.anchor_bottom = 0.70
	panel.add_theme_stylebox_override("panel", _panel_style())
	_type_intro_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	_type_intro_title = Label.new()
	_type_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type_intro_title.add_theme_color_override("font_color", P.INK)
	_type_intro_title.add_theme_font_size_override("font_size", P.SIZE_H2)
	content.add_child(_type_intro_title)
	_type_intro_body = Label.new()
	_type_intro_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type_intro_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_type_intro_body.add_theme_color_override("font_color", P.MUTED)
	_type_intro_body.add_theme_font_size_override("font_size", P.SIZE_BODY)
	content.add_child(_type_intro_body)
	var close_button := _button("GOT IT", true)
	close_button.name = "Continue"
	close_button.pressed.connect(dismiss_type_intro)
	content.add_child(close_button)


func _build_result_overlay(root: Control, unused: bool) -> void:
	var ui_scale := _responsive_scale()
	_fail_overlay = Control.new()
	_fail_overlay.name = "FailOverlay"
	_fail_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fail_overlay.visible = false
	_fail_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_fail_overlay)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = P.OVERLAY
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fail_overlay.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	_fail_panel = panel
	panel.anchor_left = 0.04
	panel.anchor_top = 0.04 if ui_scale < 0.8 else 0.14
	panel.anchor_right = 0.96
	panel.anchor_bottom = 0.96 if ui_scale < 0.8 else 0.90
	panel.add_theme_stylebox_override("panel", _scaled_card_style(P.BG, P.BORDER, P.RADIUS_CARD, true, ui_scale))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_fail_overlay.add_child(panel)
	var content := VBoxContainer.new()
	_fail_content = content
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", roundi(6 * ui_scale))
	panel.add_child(content)
	var level_pill := SOFT_TOY_UI.panel(P.SURFACE, P.BORDER, P.RADIUS_PILL, false)
	level_pill.custom_minimum_size = Vector2(175, 72) * ui_scale
	_fail_level_label = SOFT_TOY_UI.heading("Level", roundi(P.SIZE_META * ui_scale), P.INK)
	_fail_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_pill.add_child(_fail_level_label)
	content.add_child(level_pill)
	var title := SOFT_TOY_UI.heading("Out of stars", roundi(P.SIZE_DISPLAY * ui_scale), P.CORAL)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	_fail_ring = _ProgressRing.new()
	_fail_ring.name = "ClearedProgressRing"
	var ring_side := 250.0 * ui_scale
	_fail_ring.custom_minimum_size = Vector2(ring_side, ring_side)
	_fail_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fail_counter = SOFT_TOY_UI.heading("0 / 0", P.SIZE_H1, P.INK)
	_fail_counter.add_theme_font_size_override("font_size", roundi(P.SIZE_H1 * ui_scale))
	_fail_counter.name = "ProgressCount"
	var ring_label := _fail_counter
	ring_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ring_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fail_ring.add_child(ring_label)
	_fail_overlay.set_meta("ring_label", ring_label)
	content.add_child(_fail_ring)
	var copy := SOFT_TOY_UI.meta("You cleared 0 of 0 arrows")
	copy.name = "Copy"
	copy.add_theme_font_size_override("font_size", roundi(P.SIZE_BODY * ui_scale))
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(copy)
	_fail_move_label = SOFT_TOY_UI.meta("0 / 3 mistake stars left")
	_fail_move_label.name = "MistakeStarsCount"
	_fail_move_label.add_theme_font_size_override("font_size", roundi(P.SIZE_META * ui_scale))
	_fail_move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_fail_move_label)
	var retry := _button("Try again", true)
	retry.name = "TryAgain"
	retry.pressed.connect(func() -> void: restart_requested.emit())
	content.add_child(retry)
	var retry_zen_gap := Control.new()
	retry_zen_gap.name = "RetryZenGap"
	retry_zen_gap.custom_minimum_size.y = 4.0 * ui_scale
	content.add_child(retry_zen_gap)
	var zen := SOFT_TOY_UI.button("Finish in Zen", &"ChipButton", func() -> void: finish_in_zen_requested.emit(), Vector2(0, 96 * ui_scale))
	zen.add_theme_font_size_override("font_size", roundi(P.SIZE_BUTTON * ui_scale))
	zen.name = "FinishZen"
	zen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(zen)
	var zen_copy := SOFT_TOY_UI.meta("No move limit · one completion star max")
	zen_copy.name = "FinishZenCaption"
	zen_copy.add_theme_font_size_override("font_size", roundi(P.SIZE_META * ui_scale))
	zen_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zen_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(zen_copy)
	var home := Button.new()
	home.text = "Home"
	home.name = "FailHomeButton"
	home.custom_minimum_size = Vector2(160 * ui_scale, 96 * ui_scale)
	home.add_theme_font_size_override("font_size", roundi(P.SIZE_BUTTON * ui_scale))
	home.flat = true
	home.accessibility_name = "Return home"
	home.pressed.connect(func() -> void: home_requested.emit())
	content.add_child(home)


func _build_style_overlay(root: Control) -> void:
	_style_overlay = Control.new()
	_style_overlay.name = "StyleOverlay"
	_style_overlay.anchor_right = 1.0
	_style_overlay.anchor_bottom = 1.0
	_style_overlay.visible = false
	_style_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_style_overlay)
	var backdrop := ColorRect.new()
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.color = P.OVERLAY
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_style_overlay.visible = false
			_style_button.grab_focus()
	)
	_style_overlay.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.12
	panel.anchor_top = 0.30
	panel.anchor_right = 0.88
	panel.anchor_bottom = 0.72
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "ARROW STYLES · %d★" % _total_stars
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	column.add_child(title)
	for label in ["Navy", "Mint", "Coral", "Gold"]:
		var button := _button(label, false)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_style_pressed.bind(_style_buttons.size()))
		column.add_child(button)
		_style_buttons.append(button)
	var close := _button("CLOSE", true)
	close.pressed.connect(func() -> void:
		_style_overlay.visible = false
		_style_button.grab_focus()
	)
	column.add_child(close)


func _show_style_overlay() -> void:
	_style_overlay.visible = true
	_refresh_styles()
	if not _style_buttons.is_empty():
		_style_buttons[0].grab_focus()


func _on_style_pressed(index: int) -> void:
	if not _style_buttons[index].disabled:
		style_selected.emit(index)
		_style_overlay.visible = false
		_style_button.grab_focus()


func _button(label: String, emphasized: bool) -> Button:
	var scale := _responsive_scale()
	var variation: StringName = &"PrimaryButton" if emphasized else &"SecondaryButton"
	var button_width := 150.0 if scale < 0.8 else 280.0
	var button := SOFT_TOY_UI.button(label, variation, Callable(), Vector2(button_width * scale, 96.0 * scale))
	button.add_theme_font_size_override("font_size", P.SIZE_BUTTON * scale + (3 if _large_text else 0))
	return button


func _viewport_scale() -> float:
	var size := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(720, 1280)
	return clampf(minf(size.x / 720.0, size.y / 1280.0), 0.5, 2.0)


func _responsive_scale() -> float:
	return maxf(0.65, _viewport_scale())


func _scaled_card_style(fill: Color, edge: Color, radius: int, shadow: bool, scale: float) -> StyleBoxFlat:
	var style := SOFT_TOY_UI.card_style(fill, edge, radius, shadow)
	style.content_margin_left = roundi(24 * scale)
	style.content_margin_right = roundi(24 * scale)
	style.content_margin_top = roundi(22 * scale)
	style.content_margin_bottom = roundi(18 * scale)
	style.shadow_size = roundi(16 * scale) if shadow else 0
	style.shadow_offset = Vector2(0, 10 * scale)
	return style


func _apply_responsive_layout() -> void:
	if _bottom_actions == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var is_portrait := viewport_size.y > viewport_size.x
	var safe_insets := TOUCH_METRICS.safe_area_insets(get_viewport())
	var scale := clampf(minf(viewport_size.x / 720.0, viewport_size.y / 1280.0), 0.5, 2.0)
	var target_dp := P.LARGE_TOUCH_TARGET if _large_targets else P.ICON_BUTTON_SIDE
	var target_side := TOUCH_METRICS.viewport_units_for_dp(get_viewport(), target_dp, float(target_dp) * scale)
	var narrow := viewport_size.x < 480.0
	var overlay_scale := _responsive_scale()
	if _pause_actions != null:
		_pause_actions.columns = 2 if narrow else 3
	if _pause_toggles != null:
		_pause_toggles.columns = 1 if narrow else 2
	if _tutorial_skip_button != null:
		_tutorial_skip_button.anchor_left = 1.0
		_tutorial_skip_button.anchor_right = 1.0
		_tutorial_skip_button.offset_left = -156.0 * overlay_scale
		_tutorial_skip_button.offset_right = -12.0 * overlay_scale
		_tutorial_skip_button.offset_top = 12.0 * overlay_scale
		_tutorial_skip_button.offset_bottom = 92.0 * overlay_scale
	var pause_button := get_node_or_null("SoftToyArrowHuntHUD/PauseButton") as Button
	if pause_button != null:
		pause_button.position = Vector2(safe_insets.x + 24.0 * scale, safe_insets.y + 18.0 * scale)
		pause_button.custom_minimum_size = Vector2(target_side, target_side)
		pause_button.add_theme_font_size_override("font_size", P.ICON_GLYPH_SIZE * scale)
	if _level_label != null:
		_level_label.anchor_left = 0.19 if not narrow else 0.19
		_level_label.anchor_right = 0.80 if not narrow else 0.70
		_level_label.anchor_top = 0.018
		_level_label.anchor_bottom = 0.082
		_level_label.offset_top = safe_insets.y + 8.0 * scale
		_level_label.offset_bottom = safe_insets.y + 8.0 * scale
		_level_label.add_theme_font_size_override("font_size", (28 if not narrow else 18) * scale + (3 if _large_text else 0))
	var move_pill := get_node_or_null("SoftToyArrowHuntHUD/MoveCounterPill") as Control
	if move_pill != null:
		var pill_width := 148.0 * scale if not narrow else 88.0 * scale
		move_pill.anchor_left = 1.0
		move_pill.anchor_right = 1.0
		move_pill.anchor_top = 0.022
		move_pill.anchor_bottom = 0.022
		move_pill.offset_left = -safe_insets.z - 20.0 * scale - pill_width
		move_pill.offset_right = -safe_insets.z - 20.0 * scale
		move_pill.offset_top = safe_insets.y + 12.0 * scale
		move_pill.offset_bottom = safe_insets.y + 86.0 * scale
	if _move_label != null:
		_move_label.add_theme_font_size_override("font_size", (22 if not narrow else 15) * scale + (3 if _large_text else 0))
	if _count_label != null:
		_count_label.add_theme_font_size_override("font_size", 22.0 * scale + (3 if _large_text else 0))
	if _progress_copy != null:
		_progress_copy.add_theme_font_size_override("font_size", P.SIZE_META * scale + (3 if _large_text else 0))
	var bottom_scale := target_side / 96.0
	_bottom_actions.anchor_left = 0.025 if narrow else 0.08
	_bottom_actions.anchor_right = 0.975 if narrow else 0.92
	_bottom_actions.anchor_top = 0.855 if is_portrait else 0.82
	_bottom_actions.anchor_bottom = 1.0
	_bottom_actions.offset_bottom = -safe_insets.w
	_bottom_actions.add_theme_constant_override("separation", 20 * int(roundf(scale)))
	for column in _bottom_actions.get_children():
		if column is VBoxContainer:
			var action_column := column as VBoxContainer
			action_column.custom_minimum_size.x = 112.0 * bottom_scale
			var action_button := action_column.get_node_or_null("ActionButton") as Button
			if action_button != null:
				action_button.custom_minimum_size = Vector2(target_side, target_side)
				action_button.add_theme_font_size_override("font_size", P.ICON_GLYPH_SIZE * scale)
			var caption := action_column.get_child(1) as Label if action_column.get_child_count() > 1 else null
			if caption != null:
				caption.add_theme_font_size_override("font_size", P.ICON_CAPTION_SIZE * scale)
	var instruction := get_node_or_null("SoftToyArrowHuntHUD/BoardInstruction") as Label
	if instruction != null:
		instruction.anchor_top = 0.80 if is_portrait else 0.76
		instruction.anchor_bottom = instruction.anchor_top + 0.04
		instruction.offset_bottom = -safe_insets.w * 0.25
		instruction.add_theme_font_size_override("font_size", 19.0 * scale)
	if _progress_bar != null:
		_progress_bar.anchor_top = 0.145
		_progress_bar.anchor_bottom = 0.145
		_progress_bar.offset_top = 0.0
		_progress_bar.offset_bottom = 16.0 * scale
	_layout_overlay_panels()
	_schedule_overlay_panel_layout()


func _schedule_overlay_panel_layout() -> void:
	var callback := Callable(self, "_layout_overlay_panels_after_frame")
	if not get_tree().process_frame.is_connected(callback):
		get_tree().process_frame.connect(callback, CONNECT_ONE_SHOT)


func _layout_overlay_panels_after_frame() -> void:
	var callback := Callable(self, "_layout_overlay_panels")
	if not get_tree().process_frame.is_connected(callback):
		get_tree().process_frame.connect(callback, CONNECT_ONE_SHOT)


func _layout_overlay_panels() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var safe_insets := TOUCH_METRICS.safe_area_insets(get_viewport())
	var scale := _responsive_scale()
	if _pause_panel != null and _pause_content != null:
		_fit_centered_content_panel(_pause_panel, _pause_content, 0.88 if viewport_size.x >= 480.0 else 0.92, 0.94, safe_insets, scale)
	if _complete_panel != null and _complete_content != null:
		_fit_centered_content_panel(_complete_panel, _complete_content, 0.88 if viewport_size.x >= 480.0 else 0.92, 0.94, safe_insets, scale)
	if _fail_panel != null and _fail_content != null:
		_fit_centered_content_panel(_fail_panel, _fail_content, 0.92, 0.96, safe_insets, scale)
	if _tutorial_panel != null and _tutorial_content != null:
		_fit_bottom_content_panel(_tutorial_panel, _tutorial_content, 0.92, 0.52, safe_insets, scale)


func _fit_centered_content_panel(
	panel: PanelContainer,
	content: VBoxContainer,
	width_fraction: float,
	max_height_fraction: float,
	safe_insets: Vector4,
	scale: float
) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var safe_width := maxf(1.0, viewport_size.x - safe_insets.x - safe_insets.z)
	var width := safe_width * width_fraction
	panel.custom_minimum_size = Vector2(width, 0.0)
	var content_width := maxf(1.0, width - 52.0 * scale)
	content.custom_minimum_size.x = content_width
	for child in content.get_children():
		if child is Label:
			var label := child as Label
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.custom_minimum_size.x = content_width
	var content_minimum := content.get_combined_minimum_size()
	var desired_height := maxf(panel.get_combined_minimum_size().y, content_minimum.y + 48.0 * scale)
	var height := minf(desired_height, maxf(1.0, (viewport_size.y - safe_insets.y - safe_insets.w) * max_height_fraction))
	var center := Vector2((safe_insets.x + viewport_size.x - safe_insets.z) * 0.5, (safe_insets.y + viewport_size.y - safe_insets.w) * 0.5)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = center.x - width * 0.5
	panel.offset_right = center.x + width * 0.5
	panel.offset_top = center.y - height * 0.5
	panel.offset_bottom = center.y + height * 0.5


func _fit_bottom_content_panel(
	panel: PanelContainer,
	content: VBoxContainer,
	width_fraction: float,
	max_height_fraction: float,
	safe_insets: Vector4,
	scale: float
) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var safe_width := maxf(1.0, viewport_size.x - safe_insets.x - safe_insets.z)
	var width := safe_width * width_fraction
	panel.custom_minimum_size = Vector2(width, 0.0)
	var content_width := maxf(1.0, width - 52.0 * scale)
	content.custom_minimum_size.x = content_width
	for child in content.get_children():
		if child is Label:
			var label := child as Label
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.custom_minimum_size.x = content_width
	var content_minimum := content.get_combined_minimum_size()
	var desired_height := maxf(panel.get_combined_minimum_size().y, content_minimum.y + 48.0 * scale)
	var height := minf(desired_height, maxf(1.0, (viewport_size.y - safe_insets.y - safe_insets.w) * max_height_fraction))
	var side_margin := (safe_width - width) * 0.5
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = safe_insets.x + side_margin
	panel.offset_right = -safe_insets.z - side_margin
	panel.offset_top = -height - safe_insets.w - 16.0 * scale
	panel.offset_bottom = -safe_insets.w - 16.0 * scale


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = P.BG
	style.set_corner_radius_all(P.RADIUS_CARD)
	style.border_width_bottom = P.EDGE_CARD
	style.border_color = P.BORDER
	style.expand_margin_bottom = P.EDGE_CARD
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


func _header_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = P.SURFACE
	style.set_corner_radius_all(P.RADIUS_MEDIUM)
	style.border_width_bottom = P.EDGE_CARD
	style.border_color = P.BORDER
	style.expand_margin_bottom = P.EDGE_CARD
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


func _apply_text_size(node: Node) -> void:
	if node is Control:
		var control := node as Control
		control.add_theme_font_size_override("font_size", control.get_theme_font_size("font_size") + (3 if _large_text else 0))
	for child in node.get_children():
		_apply_text_size(child)

func handle_back_action() -> bool:
	if _pause_overlay != null and _pause_overlay.visible:
		_close_pause()
		return true
	if _tutorial_overlay != null and _tutorial_overlay.visible:
		_advance_tutorial()
		return true
	if _style_overlay != null and _style_overlay.visible:
		_style_overlay.visible = false
		return true
	if _fail_overlay != null and _fail_overlay.visible:
		_fail_overlay.visible = false
		return true
	if _complete_overlay != null and _complete_overlay.visible:
		_complete_overlay.visible = false
		return true
	return false
