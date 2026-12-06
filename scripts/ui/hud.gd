class_name HUD
extends CanvasLayer
## Production HUD: level title, counter, progress, reset camera, sound toggle,
## and complete overlay with level progression.

const UI_PALETTE := preload("res://scripts/ui/ui_palette.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")

signal restart_pressed
signal next_level_pressed
signal reset_camera_pressed
signal sound_toggle_pressed
signal haptics_toggle_pressed
signal reduced_motion_toggle_pressed
signal level_select_pressed
signal level_selected(level_index: int)
signal journal_pressed
signal daily_play_pressed
signal campaign_return_pressed
signal indicator_mode_toggled(enabled: bool)
signal hint_pressed
signal accessibility_pressed
signal accessible_clear_move_pressed
signal high_contrast_palette_toggled(enabled: bool)
signal large_text_toggled(enabled: bool)
signal tutorial_completed
signal tutorial_replay_pressed
signal daily_share_pressed
signal multi_face_mode_pressed
signal arrow_hunt_pressed
signal home_menu_pressed
signal multi_face_tutorial_completed
signal multi_face_demo_selected(demo_index: int)
signal multi_face_picker_closed
signal volume_pressed
signal leave_confirmed
signal leave_cancelled

const PANEL_COLOR := UI_PALETTE.SURFACE
const OVERLAY_PANEL_COLOR := UI_PALETTE.SURFACE_RAISED
const TEXT_COLOR := UI_PALETTE.TEXT_PRIMARY
# The floating action buttons sit on the light sky, not on a blue panel, so they
# need their own dark fill to stay readable.
const ACTION_BUTTON_FILL := Color(0.09, 0.13, 0.26, 0.66)
const MUTED_TEXT := UI_PALETTE.TEXT_SECONDARY
const ACCENT := UI_PALETTE.ACCENT
const WARNING := UI_PALETTE.WARNING
const OVERLAY_DIM := Color("#17265F")
const SOFT_BUTTON := Color(1.0, 1.0, 1.0, 0.14)

var _level_label: Label = null
var _level_index_label: Label = null
var _level_select_button: Button = null
var _hint_button: Button = null
var _active_level_index := 0
var _counter_label: Label = null
var _progress: ProgressBar = null
var _instruction_label: Label = null
var _complete_root: Control = null
var _complete_panel: PanelContainer = null
var _complete_title: Label = null
var _complete_body: Label = null
var _complete_mastery_label: Label = null
var _next_level_button: Button = null
var _replay_button: Button = null
var _sound_button: Button = null
var _haptics_button: Button = null
var _reduced_motion_button: Button = null
var _accessibility_button: Button = null
var _counter_tween: Tween = null
var _progress_tween: Tween = null
var _instruction_tween: Tween = null
var _level_select_root: Control = null
var _multi_face_picker_root: Control = null
var _multi_face_picker_panel: PanelContainer = null
var _multi_face_demo_buttons: Array[Button] = []
var _journal_root: Control = null
var _daily_title_label: Label = null
var _daily_detail_label: Label = null
var _journal_stats_label: Label = null
var _journal_achievements: VBoxContainer = null
var _daily_play_button: Button = null
var _complete_daily := false
var _chapter_header: Label = null
var _chapter_progress_label: Label = null
var _chapter_tabs: Array[Button] = []
var _level_grid: GridContainer = null
var _selected_chapter := 0
var _level_select_current := 0
var _level_select_highest := 0
var _gameplay_input_regions: Array[Control] = []
var _indicator_debug_root: Control = null
var _indicator_debug_button: Button = null
var _indicator_metrics_label: Label = null
var _hybrid_indicator_mode := false
var _landscape_top_row: HBoxContainer = null
var _portrait_top_column: VBoxContainer = null
var _top_margin: MarginContainer = null
var _status_panel: PanelContainer = null
var _status_header: GridContainer = null
var _actions_grid: GridContainer = null
var _action_spacer: Control = null
var _instruction_panel: PanelContainer = null
var _level_select_panel: PanelContainer = null
var _level_tabs: GridContainer = null
var _levels_scroll: ScrollContainer = null
var _journal_panel: PanelContainer = null
var _journal_button: Button = null
var _portrait_layout := false
var _accessibility_root: Control = null
var _palette_toggle_button: Button = null
var _large_text_toggle_button: Button = null
var _accessible_clear_move_button: Button = null
var _tutorial_root: Control = null
var _tutorial_step_label: Label = null
var _tutorial_body_label: Label = null
var _tutorial_next_button: Button = null
var _daily_share_button: Button = null
var _performance_metrics_label: Label = null
var _multi_face_mode_button: Button = null
var _arrow_hunt_mode_button: Button = null
var _tutorial_title_label: Label = null
var _volume_button: Button = null
var _volume_percent := 80
var _leave_confirm_root: Control = null
var _leave_confirm_panel: PanelContainer = null
var _high_contrast_palette_enabled := false
var _large_text_enabled := false
var _tutorial_step := 0
var _tutorial_steps: Array[Dictionary] = []
var _tutorial_is_multi_face := false
var _multi_face_mode_active := false
var _base_font_sizes: Dictionary = {}
const TUTORIAL_STEPS: Array[Dictionary] = [
	{"title": "Read the arrows", "body": "Each arrow shows a cube’s exit direction. Cubes only leave through the four horizontal sides."},
	{"title": "Find a clear path", "body": "Tap a cube when its arrow has an open path to the board edge. The whole line must be empty."},
	{"title": "Clear blockers first", "body": "A blocked cube flashes and returns to its cell. Remove the cube in its way, then try again."},
	{"title": "Move the view", "body": "Drag anywhere on the board to orbit in every direction. Pinch to zoom. Use Hint when you want a nudge."},
]
const MULTI_FACE_TUTORIAL_STEPS: Array[Dictionary] = [
	{"title": "Inspect every face", "body": "Drag to orbit freely around and beneath the pack. Tap a visible cube to select the nearest cube under your finger."},
	{"title": "Read the face arrow", "body": "Each cube has one arrow on an exposed outer face. Its tip shows the cube’s fixed world exit direction."},
	{"title": "The view never changes the rules", "body": "Arrows stay attached to their cubes while you orbit. A cube leaves only when the full ray in its arrow direction is clear."},
	{"title": "Vertical exits are real exits", "body": "Some arrows point up or down. A blocked cube flashes and returns; clear the first cube in its path, then try again."},
]


func _ready() -> void:
	_build_top_bar()
	_build_complete_panel()
	_build_level_select_overlay()
	_build_multi_face_picker()
	_build_journal_overlay()
	_build_accessibility_overlay()
	_build_tutorial_overlay()
	_build_leave_confirm()
	_build_indicator_debug_control()
	_apply_responsive_layout()
	get_viewport().size_changed.connect(_apply_responsive_layout)


func _apply_responsive_layout() -> void:
	_apply_responsive_layout_for_size(get_viewport().get_visible_rect().size)


func _apply_responsive_layout_for_size(viewport_size: Vector2) -> void:
	if _status_panel == null or _actions_grid == null:
		return
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var use_portrait := viewport_size.y > viewport_size.x
	_portrait_layout = use_portrait
	var safe_insets := TOUCH_METRICS.safe_area_insets(get_viewport())
	var target_button_height := TOUCH_METRICS.viewport_units_for_dp(get_viewport(), 48.0, 48.0)
	var overlay_margin := Vector2(safe_insets.x + safe_insets.z, safe_insets.y + safe_insets.w)
	var overlay_width := maxf(0.0, viewport_size.x - overlay_margin.x)
	var overlay_height := maxf(0.0, viewport_size.y - overlay_margin.y)
	# Modal overlays are full-rect; inset them so centered panels never sit under
	# a notch, camera cutout or system gesture bar.
	for overlay in [_complete_root, _level_select_root, _multi_face_picker_root, _journal_root, _accessibility_root, _tutorial_root, _leave_confirm_root]:
		if overlay == null:
			continue
		overlay.offset_left = safe_insets.x
		overlay.offset_top = safe_insets.y
		overlay.offset_right = -safe_insets.z
		overlay.offset_bottom = -safe_insets.w

	if use_portrait:
		if _status_panel.get_parent() == _landscape_top_row:
			_landscape_top_row.remove_child(_status_panel)
			_landscape_top_row.remove_child(_action_spacer)
			_landscape_top_row.remove_child(_actions_grid)
			_portrait_top_column.add_child(_status_panel)
			_portrait_top_column.add_child(_actions_grid)
		_landscape_top_row.visible = false
		_portrait_top_column.visible = true
		_top_margin.add_theme_constant_override("margin_left", int(maxf(16.0, safe_insets.x)))
		_top_margin.add_theme_constant_override("margin_top", int(maxf(24.0, safe_insets.y)))
		_top_margin.add_theme_constant_override("margin_right", int(maxf(16.0, safe_insets.z)))
		_top_margin.add_theme_constant_override("margin_bottom", int(maxf(16.0, safe_insets.w)))
		_status_panel.custom_minimum_size = Vector2(0.0, 196.0)
		_actions_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_actions_grid.columns = 2
		if _status_header != null:
			_status_header.columns = 3
		_level_select_button.custom_minimum_size = Vector2(74, target_button_height)
		_journal_button.custom_minimum_size = Vector2(74, target_button_height)
		_hint_button.custom_minimum_size = Vector2(62, target_button_height)
		if _multi_face_mode_button != null:
			_multi_face_mode_button.custom_minimum_size = Vector2(64, target_button_height)
		if _arrow_hunt_mode_button != null:
			_arrow_hunt_mode_button.custom_minimum_size = Vector2(64, target_button_height)
		_instruction_panel.offset_left = int(maxf(16.0, safe_insets.x))
		_instruction_panel.custom_minimum_size.x = maxf(0.0, viewport_size.x - 32.0)
		_instruction_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var action_width := clampf((viewport_size.x - 72.0) * 0.5, 108.0, 124.0)
		for button in [_actions_grid.get_node("RecenterButton"), _actions_grid.get_node("RestartButton"), _sound_button, _haptics_button, _reduced_motion_button, _accessibility_button]:
			(button as Button).custom_minimum_size.x = action_width
			(button as Button).custom_minimum_size.y = target_button_height
	else:
		if _status_panel.get_parent() == _portrait_top_column:
			_portrait_top_column.remove_child(_status_panel)
			_portrait_top_column.remove_child(_actions_grid)
			_landscape_top_row.add_child(_status_panel)
			_landscape_top_row.add_child(_action_spacer)
			_landscape_top_row.add_child(_actions_grid)
		_portrait_top_column.visible = false
		_landscape_top_row.visible = true
		_top_margin.add_theme_constant_override("margin_left", int(maxf(22.0, safe_insets.x)))
		_top_margin.add_theme_constant_override("margin_top", int(maxf(18.0, safe_insets.y)))
		_top_margin.add_theme_constant_override("margin_right", int(maxf(22.0, safe_insets.z)))
		_top_margin.add_theme_constant_override("margin_bottom", int(maxf(18.0, safe_insets.w)))
		_status_panel.custom_minimum_size = Vector2(
			_fit_overlay_dimension(430.0, overlay_width, 0.0),
			_fit_overlay_dimension(138.0, overlay_height, 0.0)
		)
		_actions_grid.size_flags_horizontal = Control.SIZE_SHRINK_END
		_actions_grid.columns = 2
		if _status_header != null:
			_status_header.columns = 4
		_level_select_button.custom_minimum_size = Vector2(82, 44)
		_journal_button.custom_minimum_size = Vector2(92, 44)
		_hint_button.custom_minimum_size = Vector2(76, 44)
		if _multi_face_mode_button != null:
			_multi_face_mode_button.custom_minimum_size = Vector2(68, 44)
		if _arrow_hunt_mode_button != null:
			_arrow_hunt_mode_button.custom_minimum_size = Vector2(74, 44)
		for button in [_level_select_button, _journal_button, _hint_button, _multi_face_mode_button, _arrow_hunt_mode_button]:
			if button != null:
				button.custom_minimum_size.y = target_button_height
		_instruction_panel.offset_left = int(maxf(22.0, safe_insets.x))
		_instruction_panel.custom_minimum_size.x = minf(640.0, maxf(0.0, viewport_size.x - 44.0))
		for button in [_actions_grid.get_node("RecenterButton"), _actions_grid.get_node("RestartButton"), _sound_button, _haptics_button, _reduced_motion_button, _accessibility_button]:
			(button as Button).custom_minimum_size.x = 124.0
			(button as Button).custom_minimum_size.y = target_button_height

	if _level_select_panel != null and _level_tabs != null and _levels_scroll != null:
		if use_portrait:
			_level_select_panel.custom_minimum_size = Vector2(_fit_overlay_dimension(880.0, overlay_width, 32.0), _fit_overlay_dimension(900.0, overlay_height, 40.0))
			_level_tabs.columns = 2
			var chapter_tab_width := minf(150.0, maxf(0.0, (_level_select_panel.custom_minimum_size.x - 56.0) * 0.5))
			for chapter_tab in _chapter_tabs:
				chapter_tab.custom_minimum_size.x = chapter_tab_width
			_levels_scroll.custom_minimum_size = Vector2(0.0, minf(320.0, maxf(80.0, _level_select_panel.custom_minimum_size.y - 330.0)))
			_level_grid.columns = 2 if viewport_size.x < 520.0 else 3
		else:
			_level_select_panel.custom_minimum_size = Vector2(_fit_overlay_dimension(880.0, overlay_width, 32.0), _fit_overlay_dimension(570.0, overlay_height, 32.0))
			_level_tabs.columns = LevelCatalog.get_chapter_count()
			for chapter_tab in _chapter_tabs:
				var tab_gap_total := 8.0 * float(maxi(0, _chapter_tabs.size() - 1))
				chapter_tab.custom_minimum_size.x = minf(150.0, maxf(0.0, (_level_select_panel.custom_minimum_size.x - 36.0 - tab_gap_total) / float(maxi(1, _chapter_tabs.size()))))
			_levels_scroll.custom_minimum_size = Vector2(0.0, minf(320.0, maxf(80.0, _level_select_panel.custom_minimum_size.y - 250.0)))
			_level_grid.columns = 5
	if _journal_panel != null:
		if use_portrait:
			_journal_panel.custom_minimum_size = Vector2(_fit_overlay_dimension(720.0, overlay_width, 32.0), _fit_overlay_dimension(540.0, overlay_height, 40.0))
		else:
			_journal_panel.custom_minimum_size = Vector2(_fit_overlay_dimension(720.0, overlay_width, 32.0), _fit_overlay_dimension(540.0, overlay_height, 32.0))
	if _complete_panel != null:
		_complete_panel.custom_minimum_size.x = _fit_overlay_dimension(560.0, overlay_width, 32.0)
	if _multi_face_picker_panel != null:
		_multi_face_picker_panel.custom_minimum_size = Vector2(
			_fit_overlay_dimension(520.0 if use_portrait else 420.0, overlay_width, 32.0),
			_fit_overlay_dimension(430.0 if use_portrait else 370.0, overlay_height, 32.0)
		)
	if _tutorial_root != null:
		var tutorial_panel := _tutorial_root.find_child("TutorialPanel", true, false) as Control
		if tutorial_panel != null:
			tutorial_panel.custom_minimum_size = Vector2(_fit_overlay_dimension(560.0, overlay_width, 40.0), _fit_overlay_dimension(330.0, overlay_height, 32.0))
	if _accessibility_root != null:
		var accessibility_panel := _accessibility_root.find_child("AccessibilityPanel", true, false) as Control
		if accessibility_panel != null:
			accessibility_panel.custom_minimum_size = Vector2(_fit_overlay_dimension(460.0, overlay_width, 40.0), _fit_overlay_dimension(400.0, overlay_height, 32.0))
	if _indicator_debug_root != null:
		var debug_panel := _indicator_debug_root.find_child("IndicatorPrototypePanel", true, false) as Control
		if debug_panel != null:
			# Never let the debug monitor start off the left edge of a narrow phone.
			debug_panel.offset_left = -minf(410.0, maxf(0.0, viewport_size.x - 44.0))
	if _leave_confirm_panel != null:
		_leave_confirm_panel.custom_minimum_size = Vector2(
			_fit_overlay_dimension(460.0, overlay_width, 40.0),
			_fit_overlay_dimension(280.0, overlay_height, 40.0)
		)


func _fit_overlay_dimension(preferred: float, available: float, margin: float) -> float:
	return maxf(0.0, minf(preferred, available - margin))


func _build_indicator_debug_control() -> void:
	if not OS.is_debug_build():
		return
	_indicator_debug_root = Control.new()
	_indicator_debug_root.name = "IndicatorPrototypeControls"
	_indicator_debug_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_indicator_debug_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_indicator_debug_root)

	var panel := PanelContainer.new()
	panel.name = "IndicatorPrototypePanel"
	panel.anchor_left = 1.0
	panel.anchor_top = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	# Sit above the bottom-left instruction panel instead of covering it.
	panel.offset_left = -410.0
	panel.offset_top = -150.0
	panel.offset_right = -22.0
	panel.offset_bottom = -82.0
	panel.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, 10))
	_indicator_debug_root.add_child(panel)
	_gameplay_input_regions.append(panel)
	var panel_content := VBoxContainer.new()
	panel_content.add_theme_constant_override("separation", 4)
	panel.add_child(panel_content)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel_content.add_child(row)

	_indicator_debug_button = Button.new()
	_indicator_debug_button.name = "IndicatorPrototypeToggle"
	_indicator_debug_button.text = "CUES: BASELINE"
	_indicator_debug_button.focus_mode = Control.FOCUS_ALL
	_indicator_debug_button.custom_minimum_size = Vector2(144, 42)
	_indicator_debug_button.add_theme_font_size_override("font_size", 11)
	_style_button(_indicator_debug_button, Color(0.83, 0.90, 0.84, 0.10), TEXT_COLOR)
	_indicator_debug_button.pressed.connect(_toggle_indicator_debug_mode)
	row.add_child(_indicator_debug_button)

	_indicator_metrics_label = Label.new()
	_indicator_metrics_label.name = "IndicatorPrototypeMetrics"
	_indicator_metrics_label.text = "V 0 · S 0 · I 0 · F 0"
	_indicator_metrics_label.add_theme_color_override("font_color", MUTED_TEXT)
	_indicator_metrics_label.add_theme_font_size_override("font_size", 11)
	row.add_child(_indicator_metrics_label)
	_performance_metrics_label = Label.new()
	_performance_metrics_label.name = "PerformanceMetrics"
	_performance_metrics_label.text = "FPS -- · CPU -- ms · nodes -- · draws -- · RAM -- MB"
	_performance_metrics_label.add_theme_color_override("font_color", MUTED_TEXT)
	_performance_metrics_label.add_theme_font_size_override("font_size", 10)
	panel_content.add_child(_performance_metrics_label)


func _toggle_indicator_debug_mode() -> void:
	_hybrid_indicator_mode = not _hybrid_indicator_mode
	_indicator_debug_button.text = "CUES: HYBRID" if _hybrid_indicator_mode else "CUES: BASELINE"
	indicator_mode_toggled.emit(_hybrid_indicator_mode)


func set_indicator_debug_metrics(metrics: Dictionary) -> void:
	if _indicator_metrics_label == null:
		return
	_indicator_metrics_label.text = "V %d · S %d · C %d · F %d" % [
		int(metrics.get("visible", 0)),
		int(metrics.get("selectable", 0)),
		int(metrics.get("cue_readable", 0)),
		int(metrics.get("fallback", 0)),
	]


func set_performance_debug_metrics(metrics: Dictionary) -> void:
	if _performance_metrics_label == null:
		return
	_performance_metrics_label.text = "FPS %d · CPU %0.1f ms · nodes %d · draws %d · RAM %d MB" % [
		int(metrics.get("fps", 0)),
		float(metrics.get("frame_ms", 0.0)),
		int(metrics.get("nodes", 0)),
		int(metrics.get("draws", 0)),
		int(metrics.get("memory_mb", 0)),
	]


func set_level_name(text: String) -> void:
	var parts := text.split(" - ", false, 1)
	var title := parts[1] if parts.size() > 1 else text
	if _level_label != null:
		_level_label.text = title
	if _level_index_label != null:
		var level_number := parts[0].trim_prefix("Level ") if parts.size() > 1 else ""
		_level_index_label.text = "LEVEL %s" % level_number if not level_number.is_empty() else "CAMPAIGN"
		if not level_number.is_empty():
			_active_level_index = maxi(0, level_number.to_int() - 1)


func set_daily_challenge_name(date_key: String, level_name: String, level_index: int) -> void:
	if _level_index_label != null:
		_level_index_label.text = "DAILY · " + date_key
	if _level_label != null:
		_level_label.text = level_name
	_active_level_index = clampi(level_index, 0, LevelCatalog.get_level_count() - 1)


func set_multi_face_mode_active(active: bool) -> void:
	_multi_face_mode_active = active
	if _multi_face_mode_button != null:
		_multi_face_mode_button.text = "CAMPAIGN" if active else "6-SIDE"
		_multi_face_mode_button.tooltip_text = "Return to campaign" if active else "Play the multi-face 3D demonstrations"
	if _instruction_label != null:
		_instruction_label.text = _default_instruction_message()


func set_multi_face_demo_title(index: int, title: String) -> void:
	if _level_index_label != null:
		_level_index_label.text = "MULTI-FACE · %d / %d" % [index + 1, MultiFaceDemoCatalog.get_demo_count()]
	if _level_label != null:
		_level_label.text = title


func _default_instruction_message() -> String:
	if _multi_face_mode_active:
		return "Read the arrow on an exposed face. Drag to inspect all sides; tap a clear exit."
	return "Follow an arrow to an open edge to clear a cube."


func set_counts(remaining: int, total: int) -> void:
	if _counter_label != null:
		_counter_label.text = "%d / %d" % [remaining, total]
		_counter_label.modulate = ACCENT.lightened(0.45)
		if _counter_tween != null and _counter_tween.is_valid():
			_counter_tween.kill()
		var pulse := _counter_label.create_tween()
		_counter_tween = pulse
		pulse.tween_property(_counter_label, "modulate", Color(1, 1, 1, 1), 0.3)
	if _progress != null and total > 0:
		var cleared := clampf(float(total - remaining) / float(total), 0.0, 1.0)
		if _progress_tween != null and _progress_tween.is_valid():
			_progress_tween.kill()
		var bar := _progress.create_tween()
		_progress_tween = bar
		bar.tween_property(_progress, "value", cleared * 100.0, 0.18) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func update_sound_label(enabled: bool) -> void:
	if _sound_button != null:
		_sound_button.text = "Sound  ON" if enabled else "Sound  OFF"
		_sound_button.accessibility_name = _sound_button.text


func update_haptics_label(enabled: bool) -> void:
	if _haptics_button != null:
		_haptics_button.text = "Vibrate ON" if enabled else "Vibrate OFF"
		_haptics_button.accessibility_name = _haptics_button.text


func update_reduced_motion_label(enabled: bool) -> void:
	if _reduced_motion_button != null:
		_reduced_motion_button.text = "Reduce motion ON" if enabled else "Reduce motion OFF"
		_reduced_motion_button.accessibility_name = _reduced_motion_button.text


func show_blocked_feedback(direction: String = "") -> void:
	if _instruction_label == null:
		return
	if _instruction_tween != null and _instruction_tween.is_valid():
		_instruction_tween.kill()
	_instruction_label.text = "Path blocked toward %s. Clear the cube ahead first." % direction if not direction.is_empty() else "Path blocked. Clear the cube ahead first."
	_instruction_label.add_theme_color_override("font_color", WARNING)
	_instruction_label.modulate.a = 1.0
	_instruction_tween = _instruction_label.create_tween()
	_instruction_tween.tween_interval(1.7)
	_instruction_tween.tween_property(_instruction_label, "modulate:a", 0.0, 0.25)
	_instruction_tween.tween_callback(func() -> void:
		_instruction_label.text = _default_instruction_message()
		_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
		_instruction_label.modulate.a = 1.0
	)


func show_missed_tap_feedback() -> void:
	if _instruction_label == null:
		return
	if _instruction_tween != null and _instruction_tween.is_valid():
		_instruction_tween.kill()
	_instruction_label.text = "Tap directly on a visible cube."
	_instruction_label.add_theme_color_override("font_color", WARNING)
	_instruction_label.modulate.a = 1.0
	_instruction_tween = _instruction_label.create_tween()
	_instruction_tween.tween_interval(1.2)
	_instruction_tween.tween_property(_instruction_label, "modulate:a", 0.25, 0.2)
	_instruction_tween.tween_callback(func() -> void:
		_instruction_label.text = _default_instruction_message()
		_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
		_instruction_label.modulate.a = 1.0
	)


func show_hint_feedback(direction: String = "", face_name: String = "") -> void:
	if _instruction_label == null:
		return
	if _instruction_tween != null and _instruction_tween.is_valid():
		_instruction_tween.kill()
	if not direction.is_empty() and not face_name.is_empty():
		_instruction_label.text = "Hint: the golden cube’s %s arrow exits %s through a clear path." % [face_name, direction]
	elif not direction.is_empty():
		_instruction_label.text = "Hint: the golden cube exits %s through a clear path." % direction
	else:
		_instruction_label.text = "Hint: the golden cube has a clear path to the edge."
	_instruction_label.add_theme_color_override("font_color", ACCENT)
	_instruction_label.modulate.a = 1.0
	_instruction_tween = _instruction_label.create_tween()
	_instruction_tween.tween_interval(2.5)
	_instruction_tween.tween_property(_instruction_label, "modulate:a", 0.0, 0.3)
	_instruction_tween.tween_callback(func() -> void:
		_instruction_label.text = _default_instruction_message()
		_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
		_instruction_label.modulate.a = 1.0
	)


func show_no_hint_feedback() -> void:
	if _instruction_label == null:
		return
	if _instruction_tween != null and _instruction_tween.is_valid():
		_instruction_tween.kill()
	_instruction_label.text = "No cubes can leave yet. Rotate to find an open path!"
	_instruction_label.add_theme_color_override("font_color", WARNING)
	_instruction_label.modulate.a = 1.0
	_instruction_tween = _instruction_label.create_tween()
	_instruction_tween.tween_interval(2.0)
	_instruction_tween.tween_property(_instruction_label, "modulate:a", 0.0, 0.3)
	_instruction_tween.tween_callback(func() -> void:
		_instruction_label.text = _default_instruction_message()
		_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
		_instruction_label.modulate.a = 1.0
	)


func is_complete_visible() -> bool:
	return _complete_root != null and _complete_root.visible


## Returns true when a native pointer press belongs to interactive HUD space.
## Modal roots own the whole viewport; outside modals, only the top-bar controls
## block board gestures, leaving the instruction area and open board available.
func blocks_gameplay_input_at(screen_position: Vector2) -> bool:
	for overlay in [_complete_root, _level_select_root, _multi_face_picker_root, _journal_root, _accessibility_root, _tutorial_root, _leave_confirm_root]:
		if overlay != null and overlay.visible:
			return true
	for region in _gameplay_input_regions:
		if region != null and region.is_visible_in_tree() and region.get_global_rect().has_point(screen_position):
			return true
	return false


func is_level_select_visible() -> bool:
	return _level_select_root != null and _level_select_root.visible


func close_level_select() -> void:
	_close_level_select()


func is_multi_face_picker_visible() -> bool:
	return _multi_face_picker_root != null and _multi_face_picker_root.visible


func show_multi_face_picker() -> void:
	if _multi_face_picker_root != null:
		_multi_face_picker_root.visible = true
		if not _multi_face_demo_buttons.is_empty():
			_multi_face_demo_buttons[0].grab_focus()


func close_multi_face_picker() -> void:
	if _multi_face_picker_root != null and _multi_face_picker_root.visible:
		_multi_face_picker_root.visible = false
		if _multi_face_mode_button != null:
			_multi_face_mode_button.grab_focus()
		multi_face_picker_closed.emit()


func is_journal_visible() -> bool:
	return _journal_root != null and _journal_root.visible


func hide_journal() -> void:
	if _journal_root != null:
		_journal_root.visible = false
	if _journal_button != null:
		_journal_button.grab_focus()


func is_accessibility_visible() -> bool:
	return _accessibility_root != null and _accessibility_root.visible


func hide_accessibility() -> void:
	if _accessibility_root != null:
		_accessibility_root.visible = false
	if _accessibility_button != null:
		_accessibility_button.grab_focus()


func is_tutorial_visible() -> bool:
	return _tutorial_root != null and _tutorial_root.visible


func show_complete(
	value: bool,
	has_next: bool = false,
	chapter_complete: bool = false,
	daily_challenge: bool = false,
	new_achievements: Array[String] = [],
	mastery_stars: int = -1,
	blocked_tap_count: int = 0,
	multi_face_demo: bool = false
) -> void:
	if _complete_root == null:
		return
	_complete_root.visible = value
	if _complete_mastery_label != null:
		_complete_mastery_label.visible = value and mastery_stars >= 1
	if not value:
		return
	if _complete_mastery_label != null and mastery_stars >= 1:
		var star_text := "★".repeat(clampi(mastery_stars, 1, 3))
		var tap_word := "tap" if blocked_tap_count == 1 else "taps"
		_complete_mastery_label.text = "%s  ·  %d blocked %s" % [star_text, maxi(0, blocked_tap_count), tap_word]

	_complete_daily = daily_challenge
	if multi_face_demo:
		_complete_title.text = "Demo Complete"
		_complete_body.text = "All cubes cleared. Continue to the next multi-face view."
		_next_level_button.text = "Next Demo"
		_next_level_button.visible = has_next
		_replay_button.text = "Replay Demo"
	elif daily_challenge:
		_complete_title.text = "Daily Puzzle Complete"
		_complete_body.text = "A calm little win for today."
		_next_level_button.text = "Back to Campaign"
		_next_level_button.visible = true
		_replay_button.text = "Replay Daily"
	elif chapter_complete and has_next:
		var finished_chapter := LevelCatalog.get_chapter_index(_active_level_index)
		if _complete_title != null:
			_complete_title.text = "Chapter %d complete" % (finished_chapter + 1)
		if _complete_body != null:
			_complete_body.text = "%s is complete. %s is now open." % [
				LevelCatalog.get_chapter_name(finished_chapter),
				LevelCatalog.get_chapter_name(finished_chapter + 1),
			]
		if _next_level_button != null:
			_next_level_button.text = "Next Level"
			_next_level_button.visible = true
		if _replay_button != null:
			_replay_button.text = "Replay Level"
	elif has_next:
		if _complete_title != null:
			_complete_title.text = "Level Complete!"
		if _complete_body != null:
			_complete_body.text = "All cubes cleared. Ready for the next challenge?"
		if _next_level_button != null:
			_next_level_button.text = "Next Level"
			_next_level_button.visible = true
		if _replay_button != null:
			_replay_button.text = "Replay Level"
	else:
		if _complete_title != null:
			_complete_title.text = "Campaign Complete!"
		if _complete_body != null:
			_complete_body.text = "You solved every puzzle in the campaign!"
		if _next_level_button != null:
			_next_level_button.visible = false
		if _replay_button != null:
			_replay_button.text = "Play Again"

	if _complete_body != null and not new_achievements.is_empty():
		var earned_titles: Array[String] = []
		for achievement in PlayerRecords.ACHIEVEMENTS:
			if new_achievements.has(str(achievement.id)):
				earned_titles.append(str(achievement.title))
		if not earned_titles.is_empty():
			_complete_body.text += "\nMilestone unlocked: " + ", ".join(earned_titles)
	if _next_level_button != null and _next_level_button.visible:
		_next_level_button.grab_focus()
	elif _replay_button != null:
		_replay_button.grab_focus()
	_complete_root.modulate = Color(1, 1, 1, 0)
	var fade := _complete_root.create_tween()
	fade.tween_property(_complete_root, "modulate", Color(1, 1, 1, 1), 0.22)
	if _complete_panel != null:
		_complete_panel.pivot_offset = _complete_panel.size * 0.5
		_complete_panel.scale = Vector2(0.94, 0.94)
		var pop := _complete_panel.create_tween()
		pop.tween_property(_complete_panel, "scale", Vector2.ONE, 0.24) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_top_bar() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	root.add_child(margin)
	_top_margin = margin

	var row := HBoxContainer.new()
	row.name = "TopRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	_landscape_top_row = row

	_portrait_top_column = VBoxContainer.new()
	_portrait_top_column.name = "PortraitTopColumn"
	_portrait_top_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_top_column.add_theme_constant_override("separation", 8)
	_portrait_top_column.visible = false
	margin.add_child(_portrait_top_column)

	var status := PanelContainer.new()
	status.name = "LevelStatus"
	status.custom_minimum_size = Vector2(430, 92)
	status.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	status.size_flags_horizontal = Control.SIZE_FILL
	status.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, 14))
	row.add_child(status)
	_status_panel = status
	_gameplay_input_regions.append(status)

	var status_column := VBoxContainer.new()
	status_column.add_theme_constant_override("separation", 5)
	status.add_child(status_column)

	var status_header := GridContainer.new()
	status_header.name = "StatusActions"
	status_header.columns = 4
	status_header.add_theme_constant_override("separation", 8)
	_status_header = status_header
	status_column.add_child(status_header)

	_level_index_label = Label.new()
	_level_index_label.name = "LevelIndexLabel"
	_level_index_label.text = "CAMPAIGN"
	_level_index_label.add_theme_color_override("font_color", ACCENT)
	_level_index_label.add_theme_font_size_override("font_size", 12)
	_level_index_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_index_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_header.add_child(_level_index_label)

	_level_select_button = Button.new()
	_level_select_button.name = "LevelSelectButton"
	_level_select_button.text = "LEVELS"
	_level_select_button.focus_mode = Control.FOCUS_ALL
	_level_select_button.custom_minimum_size = Vector2(88, 44)
	_style_button(_level_select_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_level_select_button.add_theme_font_size_override("font_size", 12)
	_level_select_button.custom_minimum_size = Vector2(82, 44)
	_level_select_button.pressed.connect(func() -> void: level_select_pressed.emit())
	status_header.add_child(_level_select_button)
	_multi_face_mode_button = Button.new()
	_multi_face_mode_button.name = "MultiFaceModeButton"
	_multi_face_mode_button.text = "6-SIDE"
	_multi_face_mode_button.tooltip_text = "Play the multi-face 3D demonstrations"
	_multi_face_mode_button.focus_mode = Control.FOCUS_ALL
	_multi_face_mode_button.custom_minimum_size = Vector2(68, 44)
	_style_button(_multi_face_mode_button, Color(0.83, 0.90, 0.84, 0.075), ACCENT)
	_multi_face_mode_button.add_theme_font_size_override("font_size", 11)
	_multi_face_mode_button.pressed.connect(func() -> void: multi_face_mode_pressed.emit())
	status_header.add_child(_multi_face_mode_button)
	var arrow_hunt_button := Button.new()
	_arrow_hunt_mode_button = arrow_hunt_button
	arrow_hunt_button.name = "ArrowHuntModeButton"
	arrow_hunt_button.text = "ARROWS"
	arrow_hunt_button.tooltip_text = "Play the new surface-arrow puzzle mode"
	arrow_hunt_button.focus_mode = Control.FOCUS_ALL
	arrow_hunt_button.custom_minimum_size = Vector2(74, 44)
	_style_button(arrow_hunt_button, Color("#3157D8"), Color.WHITE)
	arrow_hunt_button.add_theme_font_size_override("font_size", 11)
	arrow_hunt_button.pressed.connect(func() -> void: arrow_hunt_pressed.emit())
	status_header.add_child(arrow_hunt_button)

	var home_button := Button.new()
	home_button.name = "HomeMenuButton"
	home_button.text = "MENU"
	home_button.tooltip_text = "Return to Main Menu"
	home_button.focus_mode = Control.FOCUS_ALL
	home_button.custom_minimum_size = Vector2(68, 44)
	_style_button(home_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	home_button.add_theme_font_size_override("font_size", 11)
	home_button.pressed.connect(func() -> void: home_menu_pressed.emit())
	status_header.add_child(home_button)

	var journal_button := Button.new()
	journal_button.name = "JournalButton"
	journal_button.text = "JOURNAL"
	journal_button.focus_mode = Control.FOCUS_ALL
	journal_button.custom_minimum_size = Vector2(92, 44)
	_journal_button = journal_button
	_style_button(journal_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	journal_button.add_theme_font_size_override("font_size", 12)
	journal_button.pressed.connect(func() -> void: journal_pressed.emit())
	status_header.add_child(journal_button)

	_hint_button = Button.new()
	_hint_button.name = "HintButton"
	_hint_button.text = "HINT"
	_hint_button.focus_mode = Control.FOCUS_ALL
	_hint_button.custom_minimum_size = Vector2(76, 44)
	_style_button(_hint_button, Color(0.83, 0.90, 0.84, 0.075), ACCENT)
	_hint_button.add_theme_font_size_override("font_size", 12)
	_hint_button.pressed.connect(func() -> void: hint_pressed.emit())
	status_header.add_child(_hint_button)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	status_column.add_child(title_row)

	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.text = "First Light"
	_level_label.add_theme_color_override("font_color", TEXT_COLOR)
	_level_label.add_theme_font_size_override("font_size", 21)
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_level_label)

	_counter_label = Label.new()
	_counter_label.name = "CounterLabel"
	_counter_label.text = "0 / 0"
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter_label.add_theme_color_override("font_color", TEXT_COLOR)
	_counter_label.add_theme_font_size_override("font_size", 15)
	title_row.add_child(_counter_label)

	_progress = ProgressBar.new()
	_progress.name = "ProgressBar"
	_progress.show_percentage = false
	_progress.max_value = 100.0
	_progress.value = 0.0
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.custom_minimum_size = Vector2(220, 6)
	_progress.add_theme_stylebox_override("background", _bar_style(Color(0.83, 0.90, 0.84, 0.075)))
	_progress.add_theme_stylebox_override("fill", _bar_style(ACCENT))
	status_column.add_child(_progress)

	var spacer := Control.new()
	spacer.name = "ActionSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_action_spacer = spacer

	var actions := GridContainer.new()
	actions.name = "Actions"
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(actions)
	_actions_grid = actions
	_gameplay_input_regions.append(actions)

	var recenter := Button.new()
	recenter.name = "RecenterButton"
	recenter.text = "Recenter view"
	recenter.focus_mode = Control.FOCUS_ALL
	recenter.custom_minimum_size = Vector2(124, 52)
	_style_button(recenter, ACTION_BUTTON_FILL, TEXT_COLOR)
	recenter.pressed.connect(func() -> void: reset_camera_pressed.emit())
	actions.add_child(recenter)

	var restart := Button.new()
	restart.name = "RestartButton"
	restart.text = "Restart"
	restart.focus_mode = Control.FOCUS_ALL
	restart.custom_minimum_size = Vector2(124, 52)
	_style_button(restart, ACTION_BUTTON_FILL, TEXT_COLOR)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	actions.add_child(restart)

	_sound_button = Button.new()
	_sound_button.name = "SoundButton"
	_sound_button.text = "Sound  ON"
	_sound_button.focus_mode = Control.FOCUS_ALL
	_sound_button.custom_minimum_size = Vector2(124, 52)
	_style_button(_sound_button, ACTION_BUTTON_FILL, TEXT_COLOR)
	_sound_button.pressed.connect(func() -> void: sound_toggle_pressed.emit())
	actions.add_child(_sound_button)

	_haptics_button = Button.new()
	_haptics_button.name = "HapticsButton"
	_haptics_button.text = "Vibrate ON"
	_haptics_button.focus_mode = Control.FOCUS_ALL
	_haptics_button.custom_minimum_size = Vector2(124, 52)
	_haptics_button.tooltip_text = "Toggle vibration feedback"
	_style_button(_haptics_button, ACTION_BUTTON_FILL, TEXT_COLOR)
	_haptics_button.pressed.connect(func() -> void: haptics_toggle_pressed.emit())
	actions.add_child(_haptics_button)

	_reduced_motion_button = Button.new()
	_reduced_motion_button.name = "ReducedMotionButton"
	_reduced_motion_button.text = "Reduce motion OFF"
	_reduced_motion_button.focus_mode = Control.FOCUS_ALL
	_reduced_motion_button.custom_minimum_size = Vector2(124, 52)
	_reduced_motion_button.tooltip_text = "Reduce camera nudges and particle effects"
	_style_button(_reduced_motion_button, ACTION_BUTTON_FILL, TEXT_COLOR)
	_reduced_motion_button.pressed.connect(func() -> void: reduced_motion_toggle_pressed.emit())
	actions.add_child(_reduced_motion_button)

	_accessibility_button = Button.new()
	_accessibility_button.name = "AccessibilityButton"
	_accessibility_button.text = "Accessibility"
	_accessibility_button.focus_mode = Control.FOCUS_ALL
	_accessibility_button.custom_minimum_size = Vector2(124, 52)
	_accessibility_button.tooltip_text = "Accessibility options"
	_style_button(_accessibility_button, ACTION_BUTTON_FILL, TEXT_COLOR)
	_accessibility_button.pressed.connect(func() -> void: accessibility_pressed.emit())
	actions.add_child(_accessibility_button)

	var instruction_panel := PanelContainer.new()
	instruction_panel.name = "Instruction"
	instruction_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	instruction_panel.offset_left = 16
	instruction_panel.offset_right = 16
	instruction_panel.offset_top = -16
	instruction_panel.offset_bottom = -16
	instruction_panel.grow_horizontal = Control.GROW_DIRECTION_END
	instruction_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	instruction_panel.add_theme_stylebox_override("panel", _panel_style(Color("#3148C6"), 10))
	instruction_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(instruction_panel)
	_instruction_panel = instruction_panel

	var instruction_column := VBoxContainer.new()
	instruction_column.add_theme_constant_override("separation", 3)
	instruction_panel.add_child(instruction_column)
	var orbit_hint := Label.new()
	orbit_hint.name = "OrbitHint"
	orbit_hint.text = "Swipe horizontally or vertically to orbit · pinch to zoom"
	orbit_hint.add_theme_color_override("font_color", MUTED_TEXT)
	orbit_hint.add_theme_font_size_override("font_size", 11)
	orbit_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	orbit_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instruction_column.add_child(orbit_hint)

	_instruction_label = Label.new()
	_instruction_label.text = "Follow an arrow to an open edge to clear a cube."
	_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
	_instruction_label.add_theme_font_size_override("font_size", 12)
	_instruction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction_column.add_child(_instruction_label)


func _build_complete_panel() -> void:
	_complete_root = Control.new()
	_complete_root.name = "CompleteOverlay"
	_complete_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_complete_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete_root.visible = false
	add_child(_complete_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.035, 0.055, 0.06, 0.76)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_complete_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_complete_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "CompletePanel"
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 20))
	center.add_child(panel)
	_complete_panel = panel

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	_complete_title = Label.new()
	_complete_title.name = "CompleteTitle"
	_complete_title.text = "Level Complete!"
	_complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_title.add_theme_color_override("font_color", TEXT_COLOR)
	_complete_title.add_theme_font_size_override("font_size", 32)
	box.add_child(_complete_title)

	_complete_body = Label.new()
	_complete_body.name = "CompleteBody"
	_complete_body.text = "Every cube found its way out."
	_complete_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_body.add_theme_color_override("font_color", MUTED_TEXT)
	_complete_body.add_theme_font_size_override("font_size", 17)
	box.add_child(_complete_body)

	_complete_mastery_label = Label.new()
	_complete_mastery_label.name = "CompletionMastery"
	_complete_mastery_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_mastery_label.add_theme_color_override("font_color", ACCENT)
	_complete_mastery_label.add_theme_font_size_override("font_size", 20)
	_complete_mastery_label.visible = false
	box.add_child(_complete_mastery_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(btn_row)

	_next_level_button = Button.new()
	_next_level_button.name = "NextLevelButton"
	_next_level_button.text = "Next Level"
	_next_level_button.focus_mode = Control.FOCUS_ALL
	_next_level_button.custom_minimum_size = Vector2(130, 46)
	_style_button(_next_level_button, ACCENT, Color(0.03, 0.06, 0.07))
	_next_level_button.pressed.connect(func() -> void:
		if _complete_daily:
			campaign_return_pressed.emit()
		else:
			next_level_pressed.emit()
	)
	btn_row.add_child(_next_level_button)

	_replay_button = Button.new()
	_replay_button.name = "PlayAgainButton"
	_replay_button.text = "Replay"
	_replay_button.focus_mode = Control.FOCUS_ALL
	_replay_button.custom_minimum_size = Vector2(110, 46)
	_style_button(_replay_button, Color(1, 1, 1, 0.12), TEXT_COLOR)
	_replay_button.pressed.connect(func() -> void: restart_pressed.emit())
	btn_row.add_child(_replay_button)

	var menu_button := Button.new()
	menu_button.name = "CompleteMenuButton"
	menu_button.text = "Menu"
	menu_button.focus_mode = Control.FOCUS_ALL
	menu_button.custom_minimum_size = Vector2(90, 46)
	_style_button(menu_button, Color(1, 1, 1, 0.08), MUTED_TEXT)
	menu_button.pressed.connect(func() -> void: home_menu_pressed.emit())
	btn_row.add_child(menu_button)


func _build_journal_overlay() -> void:
	_journal_root = Control.new()
	_journal_root.name = "PlayerJournal"
	_journal_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_journal_root.visible = false
	add_child(_journal_root)

	var dim := ColorRect.new()
	dim.color = Color(OVERLAY_DIM, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journal_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journal_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "JournalPanel"
	panel.custom_minimum_size = Vector2(720, 540)
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 20))
	center.add_child(panel)
	_journal_panel = panel

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var title := Label.new()
	title.text = "PLAYER JOURNAL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.add_theme_font_size_override("font_size", 25)
	header.add_child(title)
	var close := Button.new()
	close.name = "CloseJournal"
	close.text = "Close"
	close.custom_minimum_size = Vector2(84, 44)
	close.focus_mode = Control.FOCUS_ALL
	_style_button(close, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
	close.pressed.connect(func() -> void: _journal_root.visible = false)
	header.add_child(close)

	var daily_panel := PanelContainer.new()
	daily_panel.add_theme_stylebox_override("panel", _panel_style(Color("#344CC8"), 14))
	content.add_child(daily_panel)
	var daily_box := VBoxContainer.new()
	daily_box.add_theme_constant_override("separation", 6)
	daily_panel.add_child(daily_box)
	var daily_kicker := Label.new()
	daily_kicker.text = "TODAY’S OPTIONAL PUZZLE"
	daily_kicker.add_theme_color_override("font_color", ACCENT)
	daily_kicker.add_theme_font_size_override("font_size", 12)
	daily_box.add_child(daily_kicker)
	_daily_title_label = Label.new()
	_daily_title_label.add_theme_color_override("font_color", TEXT_COLOR)
	_daily_title_label.add_theme_font_size_override("font_size", 20)
	daily_box.add_child(_daily_title_label)
	_daily_detail_label = Label.new()
	_daily_detail_label.add_theme_color_override("font_color", MUTED_TEXT)
	_daily_detail_label.add_theme_font_size_override("font_size", 14)
	daily_box.add_child(_daily_detail_label)
	_daily_play_button = Button.new()
	_daily_play_button.name = "DailyPlayButton"
	_daily_play_button.text = "Play Today’s Puzzle"
	_daily_play_button.custom_minimum_size = Vector2(210, 46)
	_daily_play_button.focus_mode = Control.FOCUS_ALL
	_style_button(_daily_play_button, ACCENT, UI_PALETTE.INK)
	_daily_play_button.pressed.connect(func() -> void:
		_journal_root.visible = false
		daily_play_pressed.emit()
	)
	daily_box.add_child(_daily_play_button)
	_daily_share_button = Button.new()
	_daily_share_button.name = "ShareDailyResultButton"
	_daily_share_button.text = "Copy Daily Result"
	_daily_share_button.custom_minimum_size = Vector2(210, 44)
	_daily_share_button.focus_mode = Control.FOCUS_ALL
	_daily_share_button.visible = false
	_style_button(_daily_share_button, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
	_daily_share_button.pressed.connect(func() -> void: daily_share_pressed.emit())
	daily_box.add_child(_daily_share_button)

	var stats_heading := Label.new()
	stats_heading.text = "YOUR RECORD"
	stats_heading.add_theme_color_override("font_color", ACCENT)
	stats_heading.add_theme_font_size_override("font_size", 13)
	content.add_child(stats_heading)
	_journal_stats_label = Label.new()
	_journal_stats_label.add_theme_color_override("font_color", TEXT_COLOR)
	_journal_stats_label.add_theme_font_size_override("font_size", 15)
	content.add_child(_journal_stats_label)

	var achievement_heading := Label.new()
	achievement_heading.text = "MILESTONES"
	achievement_heading.add_theme_color_override("font_color", ACCENT)
	achievement_heading.add_theme_font_size_override("font_size", 13)
	content.add_child(achievement_heading)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 106)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	_journal_achievements = VBoxContainer.new()
	_journal_achievements.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_achievements.add_theme_constant_override("separation", 5)
	scroll.add_child(_journal_achievements)


func _build_accessibility_overlay() -> void:
	_accessibility_root = Control.new()
	_accessibility_root.name = "AccessibilityOptions"
	_accessibility_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_accessibility_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_accessibility_root.visible = false
	add_child(_accessibility_root)
	var dim := ColorRect.new()
	dim.color = Color(OVERLAY_DIM, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accessibility_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accessibility_root.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "AccessibilityPanel"
	panel.custom_minimum_size = Vector2(460, 300)
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 18))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = "ACCESSIBILITY"
	heading.add_theme_color_override("font_color", ACCENT)
	heading.add_theme_font_size_override("font_size", 24)
	content.add_child(heading)
	_palette_toggle_button = Button.new()
	_palette_toggle_button.name = "HighContrastPaletteButton"
	_palette_toggle_button.custom_minimum_size.y = 48
	_palette_toggle_button.focus_mode = Control.FOCUS_ALL
	_style_button(_palette_toggle_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_palette_toggle_button.pressed.connect(func() -> void:
		_high_contrast_palette_enabled = not _high_contrast_palette_enabled
		_update_accessibility_labels()
		high_contrast_palette_toggled.emit(_high_contrast_palette_enabled)
	)
	content.add_child(_palette_toggle_button)
	_large_text_toggle_button = Button.new()
	_large_text_toggle_button.name = "LargeTextButton"
	_large_text_toggle_button.custom_minimum_size.y = 48
	_large_text_toggle_button.focus_mode = Control.FOCUS_ALL
	_style_button(_large_text_toggle_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_large_text_toggle_button.pressed.connect(func() -> void:
		_large_text_enabled = not _large_text_enabled
		set_large_text_enabled(_large_text_enabled)
		_update_accessibility_labels()
		large_text_toggled.emit(_large_text_enabled)
	)
	content.add_child(_large_text_toggle_button)
	_volume_button = Button.new()
	_volume_button.name = "VolumeButton"
	_volume_button.custom_minimum_size.y = 48
	_volume_button.focus_mode = Control.FOCUS_ALL
	_style_button(_volume_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_volume_button.pressed.connect(func() -> void: volume_pressed.emit())
	content.add_child(_volume_button)
	_accessible_clear_move_button = Button.new()
	_accessible_clear_move_button.name = "AccessibleClearMoveButton"
	_accessible_clear_move_button.text = "Remove a clear-path cube"
	_accessible_clear_move_button.accessibility_description = "Removes one available cube without requiring you to aim at the 3D board. You can repeat this action."
	_accessible_clear_move_button.custom_minimum_size.y = 48
	_style_button(_accessible_clear_move_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_accessible_clear_move_button.pressed.connect(func() -> void: accessible_clear_move_pressed.emit())
	content.add_child(_accessible_clear_move_button)
	var replay_tutorial := Button.new()
	replay_tutorial.name = "ReplayTutorialButton"
	replay_tutorial.text = "Replay the controls tutorial"
	replay_tutorial.custom_minimum_size.y = 46
	replay_tutorial.focus_mode = Control.FOCUS_ALL
	_style_button(replay_tutorial, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	replay_tutorial.pressed.connect(func() -> void:
		_accessibility_root.visible = false
		tutorial_replay_pressed.emit()
	)
	content.add_child(replay_tutorial)
	var close := Button.new()
	close.name = "CloseAccessibility"
	close.text = "Close"
	close.custom_minimum_size.y = 44
	close.focus_mode = Control.FOCUS_ALL
	_style_button(close, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
	close.pressed.connect(func() -> void: _accessibility_root.visible = false)
	content.add_child(close)
	_update_accessibility_labels()


## Percent is the saved master volume, not a temporary UI value.
func set_volume_percent(percent: int) -> void:
	_volume_percent = clampi(percent, 0, 100)
	update_volume_label(_volume_percent)


func update_volume_label(percent: int) -> void:
	_volume_percent = clampi(percent, 0, 100)
	if _volume_button != null:
		_volume_button.text = "Master volume: %d%%" % _volume_percent
		_volume_button.accessibility_name = _volume_button.text


func show_accessibility(high_contrast_enabled: bool, large_text_enabled: bool) -> void:
	_high_contrast_palette_enabled = high_contrast_enabled
	_large_text_enabled = large_text_enabled
	_update_accessibility_labels()
	_accessibility_root.visible = true
	_apply_large_text_overrides(_accessibility_root)
	if _accessible_clear_move_button != null:
		_accessible_clear_move_button.grab_focus()


func _update_accessibility_labels() -> void:
	if _palette_toggle_button != null:
		_palette_toggle_button.text = "Color-blind friendly palette: %s" % ("ON" if _high_contrast_palette_enabled else "OFF")
		_palette_toggle_button.accessibility_name = _palette_toggle_button.text
	if _large_text_toggle_button != null:
		_large_text_toggle_button.text = "Larger text: %s" % ("ON" if _large_text_enabled else "OFF")
		_large_text_toggle_button.accessibility_name = _large_text_toggle_button.text


func set_large_text_enabled(enabled: bool) -> void:
	_large_text_enabled = enabled
	_apply_large_text_overrides(self)


func _apply_large_text_overrides(node: Node) -> void:
	if node is Control:
		var control := node as Control
		var key := str(control.get_instance_id())
		if not _base_font_sizes.has(key):
			var inherited_size := control.get_theme_font_size("font_size")
			_base_font_sizes[key] = maxi(10, inherited_size)
		var base_size := int(_base_font_sizes[key])
		control.add_theme_font_size_override("font_size", base_size + (3 if _large_text_enabled else 0))
	for child in node.get_children():
		_apply_large_text_overrides(child)


func _build_leave_confirm() -> void:
	_leave_confirm_root = Control.new()
	_leave_confirm_root.name = "LeaveConfirm"
	_leave_confirm_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_leave_confirm_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_leave_confirm_root.visible = false
	add_child(_leave_confirm_root)
	var dim := ColorRect.new()
	dim.color = Color(OVERLAY_DIM, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leave_confirm_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leave_confirm_root.add_child(center)
	_leave_confirm_panel = PanelContainer.new()
	_leave_confirm_panel.name = "LeaveConfirmPanel"
	_leave_confirm_panel.custom_minimum_size = Vector2(460, 280)
	_leave_confirm_panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 18))
	center.add_child(_leave_confirm_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	_leave_confirm_panel.add_child(content)
	var title := Label.new()
	title.text = "LEAVE THIS LEVEL?"
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", 22)
	content.add_child(title)
	var body := Label.new()
	body.text = "This board is not saved. Your campaign position is kept, but any cubes you already cleared will come back."
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", MUTED_TEXT)
	body.add_theme_font_size_override("font_size", 15)
	content.add_child(body)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	content.add_child(buttons)
	var stay := Button.new()
	stay.name = "StayButton"
	stay.text = "Keep playing"
	stay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stay.custom_minimum_size.y = 48
	stay.focus_mode = Control.FOCUS_ALL
	_style_button(stay, Color(0.83, 0.90, 0.84, 0.10), TEXT_COLOR)
	stay.pressed.connect(func() -> void: leave_cancelled.emit())
	buttons.add_child(stay)
	var leave := Button.new()
	leave.name = "LeaveButton"
	leave.text = "Leave level"
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave.custom_minimum_size.y = 48
	leave.focus_mode = Control.FOCUS_ALL
	_style_button(leave, WARNING, Color.WHITE)
	leave.pressed.connect(func() -> void: leave_confirmed.emit())
	buttons.add_child(leave)


func show_leave_confirm() -> void:
	if _leave_confirm_root == null:
		return
	_leave_confirm_root.visible = true
	_apply_large_text_overrides(_leave_confirm_root)
	var stay := _leave_confirm_root.find_child("StayButton", true, false) as Button
	if stay != null:
		stay.grab_focus()


func hide_leave_confirm() -> void:
	if _leave_confirm_root != null:
		_leave_confirm_root.visible = false


func is_leave_confirm_visible() -> bool:
	return _leave_confirm_root != null and _leave_confirm_root.visible


func _build_tutorial_overlay() -> void:
	_tutorial_root = Control.new()
	_tutorial_root.name = "FirstRunTutorial"
	_tutorial_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tutorial_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_root.visible = false
	add_child(_tutorial_root)
	var dim := ColorRect.new()
	dim.color = Color(OVERLAY_DIM, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_root.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "TutorialPanel"
	panel.custom_minimum_size = Vector2(560, 330)
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 20))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	panel.add_child(content)
	var title := Label.new()
	title.text = "WELCOME TO CUBE AWAY"
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", 13)
	content.add_child(title)
	_tutorial_title_label = title
	_tutorial_step_label = Label.new()
	_tutorial_step_label.name = "TutorialStepTitle"
	_tutorial_step_label.add_theme_color_override("font_color", TEXT_COLOR)
	_tutorial_step_label.add_theme_font_size_override("font_size", 26)
	content.add_child(_tutorial_step_label)
	_tutorial_body_label = Label.new()
	_tutorial_body_label.name = "TutorialStepBody"
	_tutorial_body_label.custom_minimum_size.y = 90
	_tutorial_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_body_label.add_theme_color_override("font_color", MUTED_TEXT)
	_tutorial_body_label.add_theme_font_size_override("font_size", 17)
	content.add_child(_tutorial_body_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	content.add_child(buttons)
	var skip := Button.new()
	skip.name = "SkipTutorialButton"
	skip.text = "Skip"
	skip.custom_minimum_size = Vector2(100, 48)
	skip.focus_mode = Control.FOCUS_ALL
	_style_button(skip, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	skip.pressed.connect(complete_tutorial)
	buttons.add_child(skip)
	_tutorial_next_button = Button.new()
	_tutorial_next_button.name = "NextTutorialButton"
	_tutorial_next_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_next_button.custom_minimum_size.y = 48
	_tutorial_next_button.focus_mode = Control.FOCUS_ALL
	_style_button(_tutorial_next_button, ACCENT, UI_PALETTE.INK)
	_tutorial_next_button.pressed.connect(_advance_tutorial)
	buttons.add_child(_tutorial_next_button)


func show_tutorial(multi_face_mode: bool = false) -> void:
	_tutorial_is_multi_face = multi_face_mode
	_tutorial_steps = MULTI_FACE_TUTORIAL_STEPS if multi_face_mode else TUTORIAL_STEPS
	_tutorial_title_label.text = "MULTI-FACE MODE" if multi_face_mode else "WELCOME TO CUBE AWAY"
	_tutorial_step = 0
	_render_tutorial_step()
	_tutorial_root.visible = true
	_apply_large_text_overrides(_tutorial_root)
	_tutorial_next_button.grab_focus()


func _advance_tutorial() -> void:
	if _tutorial_step + 1 >= _tutorial_steps.size():
		complete_tutorial()
		return
	_tutorial_step += 1
	_render_tutorial_step()


func _render_tutorial_step() -> void:
	var step: Dictionary = _tutorial_steps[_tutorial_step]
	_tutorial_step_label.text = str(step.title)
	_tutorial_body_label.text = str(step.body)
	_tutorial_next_button.text = "Start playing" if _tutorial_step == _tutorial_steps.size() - 1 else "Next"


func complete_tutorial() -> void:
	if _tutorial_root == null or not _tutorial_root.visible:
		return
	_tutorial_root.visible = false
	if _tutorial_is_multi_face:
		multi_face_tutorial_completed.emit()
	else:
		tutorial_completed.emit()
	_tutorial_is_multi_face = false
	if _accessibility_button != null:
		_accessibility_button.grab_focus()


func show_share_feedback(copied: bool) -> void:
	if _daily_detail_label != null:
		_daily_detail_label.text += "\nResult copied. Paste it into any chat to share." if copied else "\nCould not copy the result on this device."


func show_journal(daily_level_index: int, stats: Dictionary, today_complete: bool) -> void:
	if _journal_root == null:
		return
	var definition := LevelCatalog.get_level(daily_level_index)
	var date_key := PlayerRecords.current_date_key()
	_daily_title_label.text = definition.level_name if definition != null else "Daily Puzzle"
	_daily_detail_label.text = "%s   ·   %d cubes   ·   %s%s" % [
		date_key,
		definition.cubes.size() if definition != null else 0,
		definition.difficulty_name if definition != null else "",
		"\nAlready completed today. Replay any time." if today_complete else "\nNo timer and no penalty. Daily streaks are tracked locally.",
	]
	_daily_play_button.text = "Replay Today’s Puzzle" if today_complete else "Play Today’s Puzzle"
	_daily_share_button.visible = today_complete
	_journal_stats_label.text = "%d / %d campaign levels   ·   %d daily puzzles   ·   %d-day streak\n%d cubes cleared   ·   %d total clears" % [
		int(stats.get("unique_campaign_clears", 0)),
		LevelCatalog.get_level_count(),
		int(stats.get("daily_clears", 0)),
		int(stats.get("daily_streak", 0)),
		int(stats.get("cubes_removed", 0)),
		int(stats.get("total_clears", 0)),
	]
	for child in _journal_achievements.get_children():
		_journal_achievements.remove_child(child)
		child.queue_free()
	var unlocked: Array[String] = stats.get("achievements", [])
	for achievement in PlayerRecords.ACHIEVEMENTS:
		var row := HBoxContainer.new()
		var name_label := Label.new()
		var achieved: bool = unlocked.has(str(achievement.id))
		name_label.text = ("✓  " if achieved else "○  ") + str(achievement.title)
		name_label.custom_minimum_size = Vector2(190, 24)
		name_label.add_theme_color_override("font_color", ACCENT if achieved else MUTED_TEXT)
		name_label.add_theme_font_size_override("font_size", 13)
		row.add_child(name_label)
		var description := Label.new()
		description.text = str(achievement.description)
		description.add_theme_color_override("font_color", MUTED_TEXT)
		description.add_theme_font_size_override("font_size", 12)
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		_journal_achievements.add_child(row)
	_journal_root.visible = true
	_apply_large_text_overrides(_journal_root)
	_daily_play_button.grab_focus()


func _build_level_select_overlay() -> void:
	_level_select_root = Control.new()
	_level_select_root.name = "LevelSelectOverlay"
	_level_select_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_select_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_level_select_root.visible = false
	add_child(_level_select_root)

	var dim := ColorRect.new()
	dim.color = Color(OVERLAY_DIM, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_select_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_select_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "LevelSelectPanel"
	panel.custom_minimum_size = Vector2(880, 570)
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 18))
	center.add_child(panel)
	_level_select_panel = panel

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)

	var title := Label.new()
	title.text = "CHOOSE A LEVEL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.add_theme_font_size_override("font_size", 26)
	header.add_child(title)

	var close := Button.new()
	close.name = "CloseLevelSelect"
	close.text = "Close"
	close.focus_mode = Control.FOCUS_ALL
	close.custom_minimum_size = Vector2(84, 44)
	_style_button(close, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
	close.pressed.connect(_close_level_select)
	header.add_child(close)

	_chapter_header = Label.new()
	_chapter_header.add_theme_color_override("font_color", ACCENT)
	_chapter_header.add_theme_font_size_override("font_size", 16)
	content.add_child(_chapter_header)

	var tabs := GridContainer.new()
	tabs.name = "ChapterTabs"
	tabs.columns = LevelCatalog.get_chapter_count()
	tabs.add_theme_constant_override("h_separation", 8)
	content.add_child(tabs)
	_level_tabs = tabs
	for chapter_index in LevelCatalog.get_chapter_count():
		var chapter_button := Button.new()
		chapter_button.text = "%02d  %s" % [chapter_index + 1, LevelCatalog.get_chapter_name(chapter_index)]
		chapter_button.focus_mode = Control.FOCUS_ALL
		chapter_button.custom_minimum_size = Vector2(150, 44)
		chapter_button.add_theme_font_size_override("font_size", 12)
		_style_button(chapter_button, Color(0.83, 0.90, 0.84, 0.065), MUTED_TEXT)
		chapter_button.pressed.connect(_select_chapter.bind(chapter_index))
		tabs.add_child(chapter_button)
		_chapter_tabs.append(chapter_button)

	var scroll := ScrollContainer.new()
	scroll.name = "LevelsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(820, 320)
	content.add_child(scroll)
	_levels_scroll = scroll

	_level_grid = GridContainer.new()
	_level_grid.name = "LevelGrid"
	_level_grid.columns = 5
	_level_grid.add_theme_constant_override("h_separation", 8)
	_level_grid.add_theme_constant_override("v_separation", 8)
	_level_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_level_grid)

	_chapter_progress_label = Label.new()
	_chapter_progress_label.add_theme_color_override("font_color", MUTED_TEXT)
	_chapter_progress_label.add_theme_font_size_override("font_size", 13)
	content.add_child(_chapter_progress_label)


func _build_multi_face_picker() -> void:
	_multi_face_picker_root = Control.new()
	_multi_face_picker_root.name = "MultiFacePickerOverlay"
	_multi_face_picker_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_multi_face_picker_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_multi_face_picker_root.visible = false
	add_child(_multi_face_picker_root)

	var dim := ColorRect.new()
	dim.color = Color(OVERLAY_DIM, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_multi_face_picker_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_multi_face_picker_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "MultiFacePickerPanel"
	panel.custom_minimum_size = Vector2(420.0, 370.0)
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 18))
	center.add_child(panel)
	_multi_face_picker_panel = panel

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var title := Label.new()
	title.text = "CHOOSE A 6-SIDE DEMO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.add_theme_font_size_override("font_size", 22)
	content.add_child(title)
	var description := Label.new()
	description.text = "Explore the pack from every side. Campaign progress stays separate."
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color", MUTED_TEXT)
	description.add_theme_font_size_override("font_size", 13)
	content.add_child(description)

	for demo_index in MultiFaceDemoCatalog.get_demo_count():
		var demo_button := Button.new()
		demo_button.name = "MultiFaceDemo%dButton" % (demo_index + 1)
		demo_button.text = "%02d  %s" % [demo_index + 1, MultiFaceDemoCatalog.DEMO_NAMES[demo_index]]
		demo_button.custom_minimum_size = Vector2(0.0, 48.0)
		demo_button.focus_mode = Control.FOCUS_ALL
		_style_button(demo_button, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
		demo_button.pressed.connect(_select_multi_face_demo.bind(demo_index))
		content.add_child(demo_button)
		_multi_face_demo_buttons.append(demo_button)

	var close := Button.new()
	close.name = "CloseMultiFacePicker"
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0.0, 42.0)
	close.focus_mode = Control.FOCUS_ALL
	_style_button(close, Color(0.83, 0.90, 0.84, 0.05), MUTED_TEXT)
	close.pressed.connect(close_multi_face_picker)
	content.add_child(close)


func _select_multi_face_demo(demo_index: int) -> void:
	if _multi_face_picker_root != null:
		_multi_face_picker_root.visible = false
	multi_face_demo_selected.emit(demo_index)


func show_level_select(highest_unlocked: int, current_level: int) -> void:
	if _level_select_root == null:
		return
	_level_select_highest = clampi(highest_unlocked, 0, LevelCatalog.get_level_count() - 1)
	_level_select_current = clampi(current_level, 0, _level_select_highest)
	_active_level_index = _level_select_current
	_selected_chapter = LevelCatalog.get_chapter_index(_level_select_current)
	_refresh_level_select()
	_level_select_root.visible = true
	var current_button := _level_grid.get_node_or_null("Level%03d" % (_level_select_current + 1)) as Button
	if current_button != null:
		current_button.grab_focus()


func _select_chapter(chapter_index: int) -> void:
	_selected_chapter = clampi(chapter_index, 0, LevelCatalog.get_chapter_count() - 1)
	_refresh_level_select()


func _refresh_level_select() -> void:
	var chapter_name := LevelCatalog.get_chapter_name(_selected_chapter)
	_chapter_header.text = "CHAPTER %02d  /  %s" % [_selected_chapter + 1, chapter_name.to_upper()]
	for chapter_index in _chapter_tabs.size():
		_chapter_tabs[chapter_index].modulate = ACCENT if chapter_index == _selected_chapter else Color.WHITE

	for child in _level_grid.get_children():
		_level_grid.remove_child(child)
		child.queue_free()

	var first_level := _selected_chapter * LevelCatalog.LEVELS_PER_CHAPTER
	var last_level := mini(first_level + LevelCatalog.LEVELS_PER_CHAPTER, LevelCatalog.get_level_count())
	for level_index in range(first_level, last_level):
		var definition := LevelCatalog.get_level(level_index)
		if definition == null:
			continue
		var level_button := Button.new()
		level_button.name = "Level%03d" % (level_index + 1)
		var columns := maxi(1, _level_grid.columns)
		var tile_width := maxf(44.0, (_level_select_panel.custom_minimum_size.x - 64.0 - float(columns - 1) * 8.0) / float(columns))
		level_button.custom_minimum_size = Vector2(tile_width, 62)
		level_button.focus_mode = Control.FOCUS_ALL
		level_button.add_theme_font_size_override("font_size", 13)
		var short_difficulty := _difficulty_abbreviation(definition.difficulty_name)
		var locked := level_index > _level_select_highest
		var completed := level_index < _level_select_highest
		var current := level_index == _level_select_current
		var state_text := "LOCKED" if locked else ("NOW" if current else ("DONE" if completed else "READY"))
		level_button.text = "%02d\n%s · %s" % [level_index + 1, state_text, short_difficulty]
		level_button.tooltip_text = "%s\n%s · %s\n%s" % [
			definition.level_name,
			definition.chapter_name,
			definition.difficulty_name,
			definition.design_note,
		]
		if current:
			_style_button(level_button, ACCENT, Color(0.03, 0.06, 0.07))
		elif completed:
			_style_button(level_button, Color("#3157D8"), TEXT_COLOR)
		else:
			_style_button(level_button, SOFT_BUTTON, MUTED_TEXT)
		if locked:
			level_button.disabled = true
			level_button.add_theme_stylebox_override("disabled", _panel_style(Color("#283A91"), 10))
			level_button.add_theme_color_override("font_disabled_color", MUTED_TEXT)
		else:
			level_button.pressed.connect(_choose_level.bind(level_index))
		_level_grid.add_child(level_button)

	_chapter_progress_label.text = "%d / %d levels unlocked" % [
		_level_select_highest + 1,
		LevelCatalog.get_level_count(),
	]


func _choose_level(level_index: int) -> void:
	if level_index < 0 or level_index > _level_select_highest:
		return
	_level_select_root.visible = false
	level_selected.emit(level_index)


func _close_level_select() -> void:
	_level_select_root.visible = false
	if _level_select_button != null:
		_level_select_button.grab_focus()


static func _difficulty_abbreviation(difficulty: String) -> String:
	match difficulty:
		"Very Easy": return "VE"
		"Easy": return "E"
		"Easy+": return "E+"
		"Medium": return "M"
		"Medium+": return "M+"
		"Hard": return "H"
		"Hard+": return "H+"
		"Very Hard": return "VH"
		"Expert": return "EX"
		_: return ""


static func _style_button(button: Button, fill: Color, text_color: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.14)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.18)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = fill.lightened(0.10)
	focus.set_border_width_all(3)
	focus.border_color = ACCENT
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_font_size_override("font_size", 16)
	button.accessibility_name = button.text


static func _panel_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = Color(0.72, 0.81, 0.75, 0.14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0, 6)
	return style


static func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	return style
