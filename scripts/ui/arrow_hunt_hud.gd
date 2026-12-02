extends CanvasLayer
## Interface tactile dédiée au mode Arrow Hunt.

signal hint_requested
signal restart_requested
signal home_requested
signal next_requested

var _level_label: Label
var _count_label: Label
var _hint_button: Button
var _complete_overlay: Control
var _complete_panel: PanelContainer
var _next_button: Button
var _unlocked_level := 0
var _large_text := false


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_large_text = bool(progress.get("large_text", false))
	_build()


func set_level(level_index: int, total: int, remaining: int, unlocked_level: int) -> void:
	_unlocked_level = unlocked_level
	_level_label.text = "ARROW HUNT  ·  %02d" % (level_index + 1)
	_count_label.text = "%d  /  %d arrows" % [remaining, total]
	_complete_panel.visible = remaining <= 0
	if _complete_overlay != null: _complete_overlay.visible = remaining <= 0
	_next_button.visible = level_index < 19 and level_index + 1 <= unlocked_level


func set_remaining(remaining: int, total: int) -> void:
	_count_label.text = "%d  /  %d arrows" % [remaining, total]
	_complete_panel.visible = remaining <= 0
	if _complete_overlay != null: _complete_overlay.visible = remaining <= 0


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
	_next_button = _button("NEXT LEVEL", true)
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	complete_row.add_child(_next_button)
	var home := _button("BACK TO CAMPAIGN", false)
	home.pressed.connect(func() -> void: home_requested.emit())
	complete_row.add_child(home)
	_apply_text_size(root)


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
