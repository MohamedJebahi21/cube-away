extends CanvasLayer
## Touch-first interface for Arrow Hunt.

const UI_PALETTE := preload("res://scripts/ui/ui_palette.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const HUNT_BLUE := Color("#4357E8")
const HUNT_BLUE_LIGHT := Color("#92A7FF")
const HUNT_BLUE_DEEP := Color("#2638B5")
const HUNT_SKY_TEXT := Color("#365276")
const HUNT_OVERLAY_DIM := Color("#16275F")

signal hint_requested
signal accessible_clear_move_requested
signal restart_requested
signal home_requested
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
var _style_overlay: Control
var _style_buttons: Array[Button] = []
var _hint_button: Button
var _bottom_actions: GridContainer
var _top_panel: PanelContainer
var _top_buttons: Array[Button] = []
var _complete_overlay: Control
var _complete_panel: PanelContainer
var _complete_title: Label
var _tutorial_overlay: Control
var _tutorial_title: Label
var _tutorial_body: Label
var _tutorial_button: Button
var _type_intro_overlay: Control
var _type_intro_title: Label
var _type_intro_body: Label
var _tutorial_step := 0
var _next_button: Button
var _daily_share_button: Button
var _unlocked_level := 0
var _large_text := false
var _zen_mode := true
var _total_stars := 0
var _selected_skin := 0


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_large_text = bool(progress.get("large_text_enabled", false))
	_build()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func set_level(level_index: int, total: int, remaining: int, unlocked_level: int, zen_mode: bool = true, move_count: int = 0, move_limit: int = 0, daily: bool = false, date_key: String = "") -> void:
	_unlocked_level = unlocked_level
	_level_label.text = "DAILY ARROW HUNT  ·  %s" % date_key if daily else "ARROW HUNT  ·  %02d" % (level_index + 1)
	_count_label.text = "%d  /  %d arrows" % [remaining, total]
	_complete_panel.visible = remaining <= 0
	if _complete_overlay != null: _complete_overlay.visible = remaining <= 0
	_next_button.visible = not daily and level_index + 1 <= unlocked_level
	_daily_share_button.visible = daily and remaining <= 0
	_mode_button.visible = not daily
	set_mode_state(zen_mode, move_count, move_limit)
	_complete_overlay.visible = remaining <= 0
	_fail_overlay.visible = false
	if _tutorial_overlay != null and _tutorial_overlay.visible:
		_complete_overlay.visible = false


func set_remaining(remaining: int, total: int, move_count: int = 0, move_limit: int = 0) -> void:
	_count_label.text = "%d  /  %d arrows" % [remaining, total]
	set_mode_state(_zen_mode, move_count, move_limit)


func set_mode_state(zen_mode: bool, move_count: int, move_limit: int) -> void:
	_zen_mode = zen_mode
	if _mode_button != null:
		_mode_button.text = "ZEN: ON" if zen_mode else "CHALLENGE"
		_mode_button.accessibility_name = _mode_button.text
		_mode_button.tooltip_text = "No move limit" if zen_mode else "Moves %d / %d" % [move_count, move_limit]
	if _move_label != null:
		_move_label.text = "Relaxed mode · blocked taps are free" if zen_mode else "Moves %d / %d" % [move_count, move_limit]


func set_failed(move_count: int, move_limit: int) -> void:
	_fail_overlay.visible = true
	_complete_overlay.visible = false
	var label := _fail_overlay.get_node_or_null("Panel/Content/Copy") as Label
	if label != null:
		label.text = "Move limit reached (%d / %d). Try again or switch to Zen." % [move_count, move_limit]


func set_completion(stars: int, total_stars: int, was_zen: bool = false, daily: bool = false, daily_streak: int = 0) -> void:
	_total_stars = total_stars
	_star_label.text = "★".repeat(clampi(stars, 0, 3)) + "☆".repeat(3 - clampi(stars, 0, 3))
	_star_label.tooltip_text = "%d total stars" % total_stars
	if _completion_copy != null:
		_completion_copy.text = ("A new daily arrives at 00:00 UTC · %d-day streak" % daily_streak) if daily else ("Play Challenge to earn up to 3 ★" if was_zen else "Every route is clear.")
	if _complete_title != null:
		_complete_title.text = "DAILY ARROWS CLEARED" if daily else "SURFACE CLEARED"
	_daily_share_button.visible = daily
	_refresh_styles()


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
	if _tutorial_step < 3:
		_tutorial_step += 1
		_update_tutorial_step()
		return
	_tutorial_overlay.visible = false
	tutorial_completed.emit()


func _update_tutorial_step() -> void:
	var steps: Array[Dictionary] = [
		{"title": "Rotate the shape", "body": "Drag anywhere to inspect all six sides. Arrows stay attached to their faces."},
		{"title": "Tap a free arrow", "body": "An arrow can leave when its path reaches the edge without hitting another arrow."},
		{"title": "Clear the blocker", "body": "Blocked arrows bounce back. Remove the arrow in their way, then try again."},
		{"title": "Use a hint", "body": "Tap HINT to reveal an arrow with a clear path whenever you want a nudge."},
	]
	_tutorial_title.text = str(steps[_tutorial_step].title)
	_tutorial_body.text = str(steps[_tutorial_step].body)
	_tutorial_button.text = "GOT IT" if _tutorial_step == steps.size() - 1 else "NEXT"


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
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var top := PanelContainer.new()
	_top_panel = top
	top.anchor_left = 0.04
	top.anchor_top = 0.035
	top.anchor_right = 0.96
	top.offset_bottom = 96.0
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_theme_stylebox_override("panel", _header_panel_style())
	root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top.add_child(row)
	var title_column := VBoxContainer.new()
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_column)
	_level_label = Label.new()
	_level_label.clip_text = true
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_label.add_theme_color_override("font_color", Color.WHITE)
	_level_label.add_theme_font_size_override("font_size", 18)
	title_column.add_child(_level_label)
	_count_label = Label.new()
	_count_label.clip_text = true
	_count_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_count_label.add_theme_color_override("font_color", Color("#DCE5FF"))
	_count_label.add_theme_font_size_override("font_size", 14)
	title_column.add_child(_count_label)
	var back := _button("HOME", false)
	_top_buttons.append(back)
	back.pressed.connect(func() -> void: home_requested.emit())
	row.add_child(back)
	_style_button = _button("STYLE", false)
	_top_buttons.append(_style_button)
	_style_button.pressed.connect(_show_style_overlay)
	row.add_child(_style_button)
	var bottom := GridContainer.new()
	bottom.name = "BottomActions"
	bottom.anchor_left = 0.08
	bottom.anchor_right = 0.92
	bottom.anchor_top = 0.82
	bottom.anchor_bottom = 0.98
	bottom.add_theme_constant_override("separation", 10)
	root.add_child(bottom)
	_bottom_actions = bottom
	var restart := _button("RESTART", false)
	restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart.pressed.connect(func() -> void: restart_requested.emit())
	bottom.add_child(restart)
	_hint_button = _button("HINT", true)
	_hint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_button.pressed.connect(func() -> void: hint_requested.emit())
	bottom.add_child(_hint_button)
	var clear_move := _button("CLEAR MOVE", false)
	clear_move.accessibility_description = "Removes one arrow with an open path. Repeat to play without aiming at the 3D board."
	clear_move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_move.pressed.connect(func() -> void: accessible_clear_move_requested.emit())
	bottom.add_child(clear_move)
	_mode_button = _button("ZEN: ON", false)
	_mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_button.pressed.connect(func() -> void: zen_mode_toggled.emit(not _zen_mode))
	bottom.add_child(_mode_button)
	_complete_overlay = Control.new()
	_complete_overlay.name = "CompleteOverlay"
	_complete_overlay.anchor_right = 1.0
	_complete_overlay.anchor_bottom = 1.0
	_complete_overlay.visible = false
	_complete_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_complete_overlay)

	var backdrop := ColorRect.new()
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.color = Color(HUNT_OVERLAY_DIM, 0.48)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_complete_overlay.add_child(backdrop)

	_complete_panel = PanelContainer.new()
	_complete_panel.anchor_left = 0.14
	_complete_panel.anchor_top = 0.40
	_complete_panel.anchor_right = 0.86
	_complete_panel.anchor_bottom = 0.65
	_complete_panel.visible = false
	_complete_panel.add_theme_stylebox_override("panel", _panel_style())
	_complete_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete_overlay.add_child(_complete_panel)
	var complete_row := VBoxContainer.new()
	complete_row.alignment = BoxContainer.ALIGNMENT_CENTER
	complete_row.add_theme_constant_override("separation", 12)
	_complete_panel.add_child(complete_row)
	_complete_title = Label.new()
	_complete_title.text = "SURFACE CLEARED"
	_complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	_complete_title.add_theme_font_size_override("font_size", 25)
	complete_row.add_child(_complete_title)
	_completion_copy = Label.new()
	_completion_copy.text = "Every route is clear."
	_completion_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_completion_copy.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	complete_row.add_child(_completion_copy)
	_star_label = Label.new()
	_star_label.text = "☆☆☆"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_label.add_theme_color_override("font_color", UI_PALETTE.ACCENT)
	_star_label.add_theme_font_size_override("font_size", 28)
	complete_row.add_child(_star_label)
	_daily_share_button = _button("COPY DAILY RESULT", false)
	_daily_share_button.visible = false
	_daily_share_button.pressed.connect(func() -> void: daily_share_requested.emit())
	complete_row.add_child(_daily_share_button)
	_next_button = _button("NEXT LEVEL", true)
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	complete_row.add_child(_next_button)
	var home := _button("MAIN MENU", false)
	home.pressed.connect(func() -> void: home_requested.emit())
	complete_row.add_child(home)
	_build_result_overlay(root, false)
	_build_first_run_tutorial(root)
	_build_style_overlay(root)
	_build_type_intro(root)
	_move_label = Label.new()
	_move_label.anchor_left = 0.1
	_move_label.anchor_right = 0.9
	_move_label.anchor_top = 0.77
	_move_label.anchor_bottom = 0.81
	_move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_move_label.add_theme_color_override("font_color", HUNT_SKY_TEXT)
	root.add_child(_move_label)
	_apply_text_size(root)


func _build_first_run_tutorial(root: Control) -> void:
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
	backdrop.color = Color(HUNT_OVERLAY_DIM, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_overlay.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.name = "TutorialPanel"
	panel.anchor_left = 0.08
	panel.anchor_top = 0.34
	panel.anchor_right = 0.92
	panel.anchor_bottom = 0.68
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 16)
	panel.add_child(content)
	_tutorial_title = Label.new()
	_tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	_tutorial_title.add_theme_font_size_override("font_size", 24)
	content.add_child(_tutorial_title)
	_tutorial_body = Label.new()
	_tutorial_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_body.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	_tutorial_body.add_theme_font_size_override("font_size", 17)
	content.add_child(_tutorial_body)
	_tutorial_button = _button("NEXT", true)
	_tutorial_button.pressed.connect(_advance_tutorial)


func _build_type_intro(root: Control) -> void:
	_type_intro_overlay = Control.new()
	_type_intro_overlay.name = "ArrowTypeIntro"
	_type_intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_type_intro_overlay.visible = false
	_type_intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_type_intro_overlay)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(HUNT_OVERLAY_DIM, 0.64)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_type_intro_overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.12
	panel.anchor_top = 0.34
	panel.anchor_right = 0.88
	panel.anchor_bottom = 0.66
	panel.add_theme_stylebox_override("panel", _panel_style())
	_type_intro_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	_type_intro_title = Label.new()
	_type_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type_intro_title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	_type_intro_title.add_theme_font_size_override("font_size", 22)
	content.add_child(_type_intro_title)
	_type_intro_body = Label.new()
	_type_intro_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type_intro_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_type_intro_body.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	content.add_child(_type_intro_body)
	var close_button := _button("GOT IT", true)
	close_button.name = "Continue"
	close_button.pressed.connect(dismiss_type_intro)
	content.add_child(close_button)
	content.add_child(_tutorial_button)


func _build_result_overlay(root: Control, unused: bool) -> void:
	_fail_overlay = Control.new()
	_fail_overlay.name = "FailOverlay"
	_fail_overlay.anchor_right = 1.0
	_fail_overlay.anchor_bottom = 1.0
	_fail_overlay.visible = false
	_fail_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_fail_overlay)
	var backdrop := ColorRect.new()
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.color = Color(HUNT_OVERLAY_DIM, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fail_overlay.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.12
	panel.anchor_top = 0.38
	panel.anchor_right = 0.88
	panel.anchor_bottom = 0.67
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_fail_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var title := Label.new()
	title.text = "MOVE LIMIT REACHED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	content.add_child(title)
	var copy := Label.new()
	copy.name = "Copy"
	copy.text = "Try again or switch to Zen."
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	content.add_child(copy)
	var retry := _button("RETRY", true)
	retry.pressed.connect(func() -> void: restart_requested.emit())
	content.add_child(retry)
	var zen := _button("SWITCH TO ZEN", false)
	zen.pressed.connect(func() -> void: zen_mode_toggled.emit(true))
	content.add_child(zen)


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
	backdrop.color = Color(HUNT_OVERLAY_DIM, 0.78)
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
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(112.0, 48.0)
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = label
	button.add_theme_font_size_override("font_size", 13)
	var style := StyleBoxFlat.new()
	style.bg_color = UI_PALETTE.ACCENT if emphasized else HUNT_BLUE
	style.set_corner_radius_all(14)
	style.set_border_width_all(1)
	style.border_color = HUNT_BLUE_LIGHT if not emphasized else Color("#FFE38C")
	style.shadow_size = 2
	style.shadow_color = Color(HUNT_BLUE_DEEP, 0.45)
	style.shadow_offset = Vector2(0.0, 2.0)
	style.content_margin_left = 14
	style.content_margin_right = 14
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	button.add_theme_stylebox_override("hover", hover)
	var focus := style.duplicate() as StyleBoxFlat
	focus.set_border_width_all(3)
	focus.border_color = Color("#B8F1FF")
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", UI_PALETTE.INK if emphasized else Color.WHITE)
	button.add_theme_color_override("font_hover_color", UI_PALETTE.INK if emphasized else Color.WHITE)
	button.add_theme_color_override("font_pressed_color", UI_PALETTE.INK if emphasized else Color.WHITE)
	return button


func _apply_responsive_layout() -> void:
	if _bottom_actions == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var is_portrait := viewport_size.y > viewport_size.x
	var safe_insets := TOUCH_METRICS.safe_area_insets(get_viewport())
	_bottom_actions.columns = 2 if viewport_size.x < 480.0 else 4
	_bottom_actions.anchor_left = 0.05
	_bottom_actions.anchor_right = 0.95
	_bottom_actions.anchor_top = 0.82 if is_portrait and viewport_size.x < 440.0 else 0.86
	_bottom_actions.anchor_bottom = 0.98
	_bottom_actions.offset_bottom = -safe_insets.w
	if _move_label != null:
		# Keep the mode line above the action grid at every supported width.
		_move_label.anchor_top = _bottom_actions.anchor_top - 0.05
		_move_label.anchor_bottom = _bottom_actions.anchor_top - 0.01
	var button_width := maxf(44.0, minf(112.0, (viewport_size.x * 0.90 - 30.0) / float(_bottom_actions.columns)))
	var target_height := TOUCH_METRICS.viewport_units_for_dp(get_viewport(), 48.0, 48.0)
	for child in _bottom_actions.get_children():
		if child is Button:
			(child as Button).custom_minimum_size.x = button_width
			(child as Button).custom_minimum_size.y = target_height
	# Reserve room for the level title so the top row cannot push a button off
	# the screen on narrow phones.
	var narrow := viewport_size.x < 420.0
	var title_reserve := 124.0 if narrow else 150.0
	var top_inner_width := viewport_size.x * 0.92 - 32.0
	var top_button_width := clampf((top_inner_width - title_reserve - 24.0) * 0.5, 44.0, 112.0)
	for button in _top_buttons:
		button.custom_minimum_size.x = top_button_width
		button.custom_minimum_size.y = target_height
	if _level_label != null:
		_level_label.add_theme_font_size_override("font_size", (14 if narrow else 18) + (3 if _large_text else 0))
	if _count_label != null:
		_count_label.add_theme_font_size_override("font_size", (12 if narrow else 14) + (3 if _large_text else 0))
	if _top_panel != null:
		_top_panel.offset_top = safe_insets.y
		_top_panel.offset_bottom = safe_insets.y + 96.0


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#3148C6")
	style.set_corner_radius_all(18)
	style.set_border_width_all(1)
	style.border_color = Color("#A8B7FF")
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


func _header_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = HUNT_BLUE
	style.set_corner_radius_all(16)
	style.set_border_width_all(2)
	style.border_color = HUNT_BLUE_LIGHT
	style.shadow_size = 3
	style.shadow_color = Color(HUNT_BLUE_DEEP, 0.38)
	style.shadow_offset = Vector2(0.0, 3.0)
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
