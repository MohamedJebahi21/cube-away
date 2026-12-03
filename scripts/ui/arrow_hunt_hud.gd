extends CanvasLayer
## Interface tactile dédiée au mode Arrow Hunt.

signal hint_requested
signal restart_requested
signal home_requested
signal next_requested
signal zen_mode_toggled(enabled: bool)
signal style_selected(skin_index: int)

var _level_label: Label
var _count_label: Label
var _move_label: Label
var _mode_button: Button
var _style_button: Button
var _star_label: Label
var _fail_overlay: Control
var _style_overlay: Control
var _style_buttons: Array[Button] = []
var _hint_button: Button
var _complete_overlay: Control
var _complete_panel: PanelContainer
var _next_button: Button
var _unlocked_level := 0
var _large_text := false
var _zen_mode := true
var _total_stars := 0
var _selected_skin := 0


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_large_text = bool(progress.get("large_text", false))
	_build()


func set_level(level_index: int, total: int, remaining: int, unlocked_level: int, zen_mode: bool = true, move_count: int = 0, move_limit: int = 0) -> void:
	_unlocked_level = unlocked_level
	_level_label.text = "ARROW HUNT  ·  %02d" % (level_index + 1)
	_count_label.text = "%d  /  %d arrows" % [remaining, total]
	_complete_panel.visible = remaining <= 0
	if _complete_overlay != null: _complete_overlay.visible = remaining <= 0
	_next_button.visible = level_index < SaveManager.ARROW_HUNT_LEVEL_COUNT - 1 and level_index + 1 <= unlocked_level
	set_mode_state(zen_mode, move_count, move_limit)
	_complete_overlay.visible = remaining <= 0
	_fail_overlay.visible = false


func set_remaining(remaining: int, total: int, move_count: int = 0, move_limit: int = 0) -> void:
	_count_label.text = "%d  /  %d arrows" % [remaining, total]
	_complete_panel.visible = remaining <= 0
	if _complete_overlay != null: _complete_overlay.visible = remaining <= 0
	set_mode_state(_zen_mode, move_count, move_limit)


func set_mode_state(zen_mode: bool, move_count: int, move_limit: int) -> void:
	_zen_mode = zen_mode
	if _mode_button != null:
		_mode_button.text = "ZEN: ON" if zen_mode else "CHALLENGE"
		_mode_button.tooltip_text = "No move limit" if zen_mode else "Moves %d / %d" % [move_count, move_limit]
	if _move_label != null:
		_move_label.text = "Relaxed mode · blocked taps are free" if zen_mode else "Moves %d / %d" % [move_count, move_limit]


func set_failed(move_count: int, move_limit: int) -> void:
	_fail_overlay.visible = true
	_complete_overlay.visible = false
	var label := _fail_overlay.get_node_or_null("Panel/Content/Copy") as Label
	if label != null:
		label.text = "Move limit reached (%d / %d). Try again or switch to Zen." % [move_count, move_limit]


func set_completion(stars: int, total_stars: int) -> void:
	_total_stars = total_stars
	_star_label.text = "★".repeat(clampi(stars, 0, 3)) + "☆".repeat(3 - clampi(stars, 0, 3))
	_star_label.tooltip_text = "%d total stars" % total_stars
	_refresh_styles()


func set_style_progress(total_stars: int, selected_skin: int) -> void:
	_total_stars = total_stars
	_selected_skin = selected_skin
	_refresh_styles()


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
	top.anchor_left = 0.04
	top.anchor_top = 0.035
	top.anchor_right = 0.96
	top.offset_bottom = 96.0
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top.add_child(row)
	var title_column := VBoxContainer.new()
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_column)
	_level_label = Label.new()
	_level_label.add_theme_color_override("font_color", Color("#F0EDE3"))
	_level_label.add_theme_font_size_override("font_size", 18)
	title_column.add_child(_level_label)
	_count_label = Label.new()
	_count_label.add_theme_color_override("font_color", Color("#BED1C7"))
	_count_label.add_theme_font_size_override("font_size", 14)
	title_column.add_child(_count_label)
	var back := _button("HOME", false)
	back.pressed.connect(func() -> void: home_requested.emit())
	row.add_child(back)
	_style_button = _button("STYLE", false)
	_style_button.pressed.connect(_show_style_overlay)
	row.add_child(_style_button)
	var bottom := HBoxContainer.new()
	bottom.anchor_left = 0.08
	bottom.anchor_right = 0.92
	bottom.anchor_top = 0.88
	bottom.anchor_bottom = 0.96
	bottom.add_theme_constant_override("separation", 10)
	root.add_child(bottom)
	var restart := _button("RESTART", false)
	restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart.pressed.connect(func() -> void: restart_requested.emit())
	bottom.add_child(restart)
	_hint_button = _button("HINT", true)
	_hint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_button.pressed.connect(func() -> void: hint_requested.emit())
	bottom.add_child(_hint_button)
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
	backdrop.color = Color(0.0, 0.0, 0.0, 0.45)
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
	var complete_title := Label.new()
	complete_title.text = "SURFACE CLEARED"
	complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	complete_title.add_theme_color_override("font_color", Color("#F0EDE3"))
	complete_title.add_theme_font_size_override("font_size", 25)
	complete_row.add_child(complete_title)
	var complete_copy := Label.new()
	complete_copy.text = "Every route is clear."
	complete_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	complete_copy.add_theme_color_override("font_color", Color("#BED1C7"))
	complete_row.add_child(complete_copy)
	_star_label = Label.new()
	_star_label.text = "☆☆☆"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_label.add_theme_color_override("font_color", Color("#D8AE6D"))
	_star_label.add_theme_font_size_override("font_size", 28)
	complete_row.add_child(_star_label)
	_next_button = _button("NEXT LEVEL", true)
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	complete_row.add_child(_next_button)
	var home := _button("MAIN MENU", false)
	home.pressed.connect(func() -> void: home_requested.emit())
	complete_row.add_child(home)
	_build_result_overlay(root, false)
	_build_style_overlay(root)
	_move_label = Label.new()
	_move_label.anchor_left = 0.1
	_move_label.anchor_right = 0.9
	_move_label.anchor_top = 0.84
	_move_label.anchor_bottom = 0.88
	_move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_move_label.add_theme_color_override("font_color", Color("#BED1C7"))
	root.add_child(_move_label)
	_apply_text_size(root)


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
	backdrop.color = Color(0.0, 0.0, 0.0, 0.52)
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
	title.add_theme_color_override("font_color", Color("#F0EDE3"))
	content.add_child(title)
	var copy := Label.new()
	copy.name = "Copy"
	copy.text = "Try again or switch to Zen."
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.add_theme_color_override("font_color", Color("#BED1C7"))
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
	backdrop.color = Color(0.0, 0.0, 0.0, 0.52)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_style_overlay.visible = false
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
	title.add_theme_color_override("font_color", Color("#F0EDE3"))
	column.add_child(title)
	for label in ["Navy", "Mint", "Coral", "Gold"]:
		var button := _button(label, false)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_style_pressed.bind(_style_buttons.size()))
		column.add_child(button)
		_style_buttons.append(button)
	var close := _button("CLOSE", true)
	close.pressed.connect(func() -> void: _style_overlay.visible = false)
	column.add_child(close)


func _show_style_overlay() -> void:
	_style_overlay.visible = true
	_refresh_styles()


func _on_style_pressed(index: int) -> void:
	if not _style_buttons[index].disabled:
		style_selected.emit(index)
		_style_overlay.visible = false


func _button(label: String, emphasized: bool) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(112.0, 48.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#D8AE6D") if emphasized else Color("#26413D")
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_color_override("font_color", Color("#182522") if emphasized else Color("#F0EDE3"))
	return button


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.13, 0.135, 0.95)
	style.set_corner_radius_all(18)
	style.set_border_width_all(1)
	style.border_color = Color(0.78, 0.85, 0.78, 0.14)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


func _apply_text_size(node: Node) -> void:
	if node is Control:
		var control := node as Control
		control.add_theme_font_size_override("font_size", control.get_theme_font_size("font_size") + (2 if _large_text else 0))
	for child in node.get_children():
		_apply_text_size(child)

func handle_back_action() -> bool:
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
