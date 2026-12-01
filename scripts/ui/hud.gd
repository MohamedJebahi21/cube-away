class_name HUD
extends CanvasLayer
## Production HUD: level title, counter, progress, reset camera, sound toggle,
## and complete overlay with level progression.

signal restart_pressed
signal next_level_pressed
signal reset_camera_pressed
signal sound_toggle_pressed
signal haptics_toggle_pressed
signal level_select_pressed
signal level_selected(level_index: int)
signal journal_pressed
signal daily_play_pressed
signal campaign_return_pressed
signal indicator_mode_toggled(enabled: bool)
signal hint_pressed

const PANEL_COLOR := Color("#152328")
const OVERLAY_PANEL_COLOR := Color("#18272B")
const TEXT_COLOR := Color("#F3F0E7")
const MUTED_TEXT := Color("#B5C2B8")
const ACCENT := Color("#D9AE67")
const WARNING := Color("#E87965")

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
var _next_level_button: Button = null
var _replay_button: Button = null
var _sound_button: Button = null
var _haptics_button: Button = null
var _counter_tween: Tween = null
var _progress_tween: Tween = null
var _instruction_tween: Tween = null
var _level_select_root: Control = null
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


func _ready() -> void:
	_build_vignette()
	_build_top_bar()
	_build_complete_panel()
	_build_level_select_overlay()
	_build_journal_overlay()
	_build_indicator_debug_control()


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
	panel.offset_left = -410.0
	panel.offset_top = -68.0
	panel.offset_right = -22.0
	panel.offset_bottom = -18.0
	panel.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, 10))
	_indicator_debug_root.add_child(panel)
	_gameplay_input_regions.append(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	_indicator_debug_button = Button.new()
	_indicator_debug_button.name = "IndicatorPrototypeToggle"
	_indicator_debug_button.text = "CUES: BASELINE"
	_indicator_debug_button.focus_mode = Control.FOCUS_NONE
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


func _toggle_indicator_debug_mode() -> void:
	_hybrid_indicator_mode = not _hybrid_indicator_mode
	_indicator_debug_button.text = "CUES: HYBRID" if _hybrid_indicator_mode else "CUES: BASELINE"
	indicator_mode_toggled.emit(_hybrid_indicator_mode)


func set_indicator_debug_metrics(metrics: Dictionary) -> void:
	if _indicator_metrics_label == null:
		return
	_indicator_metrics_label.text = "V %d · S %d · I %d · F %d" % [
		int(metrics.get("visible", 0)),
		int(metrics.get("selectable", 0)),
		int(metrics.get("identifiable", 0)),
		int(metrics.get("fallback", 0)),
	]


func _build_vignette() -> void:
	var vignette := ColorRect.new()
	vignette.name = "Vignette"
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/vignette.gdshader")
	vignette.material = material
	add_child(vignette)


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


func update_haptics_label(enabled: bool) -> void:
	if _haptics_button != null:
		_haptics_button.text = "Vibrate ON" if enabled else "Vibrate OFF"


func show_blocked_feedback() -> void:
	if _instruction_label == null:
		return
	if _instruction_tween != null and _instruction_tween.is_valid():
		_instruction_tween.kill()
	_instruction_label.text = "Path blocked. Clear the cube ahead first."
	_instruction_label.add_theme_color_override("font_color", WARNING)
	_instruction_label.modulate.a = 1.0
	_instruction_tween = _instruction_label.create_tween()
	_instruction_tween.tween_interval(1.7)
	_instruction_tween.tween_property(_instruction_label, "modulate:a", 0.0, 0.25)
	_instruction_tween.tween_callback(func() -> void:
		_instruction_label.text = "Follow an arrow to an open edge to clear a cube."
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
		_instruction_label.text = "Follow an arrow to an open edge to clear a cube."
		_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
		_instruction_label.modulate.a = 1.0
	)


func show_hint_feedback() -> void:
	if _instruction_label == null:
		return
	if _instruction_tween != null and _instruction_tween.is_valid():
		_instruction_tween.kill()
	_instruction_label.text = "Hint: The golden cube is free to leave!"
	_instruction_label.add_theme_color_override("font_color", ACCENT)
	_instruction_label.modulate.a = 1.0
	_instruction_tween = _instruction_label.create_tween()
	_instruction_tween.tween_interval(2.5)
	_instruction_tween.tween_property(_instruction_label, "modulate:a", 0.0, 0.3)
	_instruction_tween.tween_callback(func() -> void:
		_instruction_label.text = "Follow an arrow to an open edge to clear a cube."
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
		_instruction_label.text = "Follow an arrow to an open edge to clear a cube."
		_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
		_instruction_label.modulate.a = 1.0
	)


func is_complete_visible() -> bool:
	return _complete_root != null and _complete_root.visible


## Returns true when a native pointer press belongs to interactive HUD space.
## Modal roots own the whole viewport; outside modals, only the top-bar controls
## block board gestures, leaving the instruction area and open board available.
func blocks_gameplay_input_at(screen_position: Vector2) -> bool:
	for overlay in [_complete_root, _level_select_root, _journal_root]:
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


func is_journal_visible() -> bool:
	return _journal_root != null and _journal_root.visible


func hide_journal() -> void:
	if _journal_root != null:
		_journal_root.visible = false


func show_complete(
	value: bool,
	has_next: bool = false,
	chapter_complete: bool = false,
	daily_challenge: bool = false,
	new_achievements: Array[String] = []
) -> void:
	if _complete_root == null:
		return
	_complete_root.visible = value
	if not value:
		return

	_complete_daily = daily_challenge
	if daily_challenge:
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

	var row := HBoxContainer.new()
	row.name = "TopRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)

	var status := PanelContainer.new()
	status.name = "LevelStatus"
	status.custom_minimum_size = Vector2(430, 92)
	status.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	status.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, 14))
	row.add_child(status)
	_gameplay_input_regions.append(status)

	var status_column := VBoxContainer.new()
	status_column.add_theme_constant_override("separation", 5)
	status.add_child(status_column)

	var status_header := HBoxContainer.new()
	status_header.add_theme_constant_override("separation", 8)
	status_column.add_child(status_header)

	_level_index_label = Label.new()
	_level_index_label.name = "LevelIndexLabel"
	_level_index_label.text = "CAMPAIGN"
	_level_index_label.add_theme_color_override("font_color", ACCENT)
	_level_index_label.add_theme_font_size_override("font_size", 12)
	_level_index_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_header.add_child(_level_index_label)

	_level_select_button = Button.new()
	_level_select_button.name = "LevelSelectButton"
	_level_select_button.text = "LEVELS"
	_level_select_button.focus_mode = Control.FOCUS_NONE
	_level_select_button.custom_minimum_size = Vector2(88, 44)
	_style_button(_level_select_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_level_select_button.add_theme_font_size_override("font_size", 12)
	_level_select_button.custom_minimum_size = Vector2(82, 44)
	_level_select_button.pressed.connect(func() -> void: level_select_pressed.emit())
	status_header.add_child(_level_select_button)

	var journal_button := Button.new()
	journal_button.name = "JournalButton"
	journal_button.text = "JOURNAL"
	journal_button.focus_mode = Control.FOCUS_NONE
	journal_button.custom_minimum_size = Vector2(92, 44)
	_style_button(journal_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	journal_button.add_theme_font_size_override("font_size", 12)
	journal_button.pressed.connect(func() -> void: journal_pressed.emit())
	status_header.add_child(journal_button)

	_hint_button = Button.new()
	_hint_button.name = "HintButton"
	_hint_button.text = "HINT"
	_hint_button.focus_mode = Control.FOCUS_NONE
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
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var actions := GridContainer.new()
	actions.name = "Actions"
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(actions)
	_gameplay_input_regions.append(actions)

	var recenter := Button.new()
	recenter.name = "RecenterButton"
	recenter.text = "Recenter view"
	recenter.focus_mode = Control.FOCUS_NONE
	recenter.custom_minimum_size = Vector2(124, 52)
	_style_button(recenter, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	recenter.pressed.connect(func() -> void: reset_camera_pressed.emit())
	actions.add_child(recenter)

	var restart := Button.new()
	restart.name = "RestartButton"
	restart.text = "Restart"
	restart.focus_mode = Control.FOCUS_NONE
	restart.custom_minimum_size = Vector2(124, 52)
	_style_button(restart, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	actions.add_child(restart)

	_sound_button = Button.new()
	_sound_button.name = "SoundButton"
	_sound_button.text = "Sound  ON"
	_sound_button.focus_mode = Control.FOCUS_NONE
	_sound_button.custom_minimum_size = Vector2(124, 52)
	_style_button(_sound_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_sound_button.pressed.connect(func() -> void: sound_toggle_pressed.emit())
	actions.add_child(_sound_button)

	_haptics_button = Button.new()
	_haptics_button.name = "HapticsButton"
	_haptics_button.text = "Vibrate ON"
	_haptics_button.focus_mode = Control.FOCUS_NONE
	_haptics_button.custom_minimum_size = Vector2(124, 52)
	_haptics_button.tooltip_text = "Toggle vibration feedback"
	_style_button(_haptics_button, Color(0.83, 0.90, 0.84, 0.075), TEXT_COLOR)
	_haptics_button.pressed.connect(func() -> void: haptics_toggle_pressed.emit())
	actions.add_child(_haptics_button)

	var instruction_panel := PanelContainer.new()
	instruction_panel.name = "Instruction"
	instruction_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	instruction_panel.position = Vector2(22, -54)
	instruction_panel.add_theme_stylebox_override("panel", _panel_style(Color("#17262A"), 10))
	instruction_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(instruction_panel)

	_instruction_label = Label.new()
	_instruction_label.text = "Follow an arrow to an open edge to clear a cube."
	_instruction_label.add_theme_color_override("font_color", MUTED_TEXT)
	_instruction_label.add_theme_font_size_override("font_size", 14)
	instruction_panel.add_child(_instruction_label)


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

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(btn_row)

	_next_level_button = Button.new()
	_next_level_button.name = "NextLevelButton"
	_next_level_button.text = "Next Level"
	_next_level_button.focus_mode = Control.FOCUS_NONE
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
	_replay_button.focus_mode = Control.FOCUS_NONE
	_replay_button.custom_minimum_size = Vector2(110, 46)
	_style_button(_replay_button, Color(1, 1, 1, 0.12), TEXT_COLOR)
	_replay_button.pressed.connect(func() -> void: restart_pressed.emit())
	btn_row.add_child(_replay_button)


func _build_journal_overlay() -> void:
	_journal_root = Control.new()
	_journal_root.name = "PlayerJournal"
	_journal_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_journal_root.visible = false
	add_child(_journal_root)

	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.045, 0.05, 0.92)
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
	close.focus_mode = Control.FOCUS_NONE
	_style_button(close, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
	close.pressed.connect(func() -> void: _journal_root.visible = false)
	header.add_child(close)

	var daily_panel := PanelContainer.new()
	daily_panel.add_theme_stylebox_override("panel", _panel_style(Color("#203339"), 14))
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
	_daily_play_button.focus_mode = Control.FOCUS_NONE
	_style_button(_daily_play_button, ACCENT, Color("#172322"))
	_daily_play_button.pressed.connect(func() -> void:
		_journal_root.visible = false
		daily_play_pressed.emit()
	)
	daily_box.add_child(_daily_play_button)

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
		"\nAlready completed today. Replay any time." if today_complete else "\nNo timer, streak, or penalty. Play whenever you like.",
	]
	_daily_play_button.text = "Replay Today’s Puzzle" if today_complete else "Play Today’s Puzzle"
	_journal_stats_label.text = "%d / %d campaign levels   ·   %d daily puzzles\n%d cubes cleared   ·   %d total clears" % [
		int(stats.get("unique_campaign_clears", 0)),
		LevelCatalog.get_level_count(),
		int(stats.get("daily_clears", 0)),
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


func _build_level_select_overlay() -> void:
	_level_select_root = Control.new()
	_level_select_root.name = "LevelSelectOverlay"
	_level_select_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_select_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_level_select_root.visible = false
	add_child(_level_select_root)

	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.045, 0.05, 0.92)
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
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(84, 44)
	_style_button(close, Color(0.83, 0.90, 0.84, 0.09), TEXT_COLOR)
	close.pressed.connect(_close_level_select)
	header.add_child(close)

	_chapter_header = Label.new()
	_chapter_header.add_theme_color_override("font_color", ACCENT)
	_chapter_header.add_theme_font_size_override("font_size", 16)
	content.add_child(_chapter_header)

	var tabs := GridContainer.new()
	tabs.columns = LevelCatalog.get_chapter_count()
	tabs.add_theme_constant_override("h_separation", 8)
	content.add_child(tabs)
	for chapter_index in LevelCatalog.get_chapter_count():
		var chapter_button := Button.new()
		chapter_button.text = "%02d  %s" % [chapter_index + 1, LevelCatalog.get_chapter_name(chapter_index)]
		chapter_button.focus_mode = Control.FOCUS_NONE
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


func show_level_select(highest_unlocked: int, current_level: int) -> void:
	if _level_select_root == null:
		return
	_level_select_highest = clampi(highest_unlocked, 0, LevelCatalog.get_level_count() - 1)
	_level_select_current = clampi(current_level, 0, _level_select_highest)
	_active_level_index = _level_select_current
	_selected_chapter = LevelCatalog.get_chapter_index(_level_select_current)
	_refresh_level_select()
	_level_select_root.visible = true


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
		level_button.custom_minimum_size = Vector2(148, 62)
		level_button.focus_mode = Control.FOCUS_NONE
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
			_style_button(level_button, Color("#3B6155"), TEXT_COLOR)
		else:
			_style_button(level_button, Color(0.83, 0.90, 0.84, 0.075), MUTED_TEXT)
		if locked:
			level_button.disabled = true
			level_button.add_theme_stylebox_override("disabled", _panel_style(Color(0.09, 0.10, 0.14, 0.95), 10))
			level_button.add_theme_color_override("font_disabled_color", Color(0.50, 0.52, 0.59))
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
	normal.content_margin_left = 16
	normal.content_margin_right = 16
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
	focus.set_border_width_all(1)
	focus.border_color = ACCENT
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_font_size_override("font_size", 16)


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
