class_name HUD
extends CanvasLayer
## Prototype HUD: level name, remaining-cube counter, restart, level complete.
##
## Built in code rather than as a deep .tscn tree: the layout is small, the
## anchors stay visible in one file, and there are no invisible placeholder nodes.
## Both buttons are wired to real behaviour (restart the level).

signal restart_pressed

const PANEL_COLOR := Color(0.10, 0.11, 0.16, 0.82)
const OVERLAY_PANEL_COLOR := Color(0.11, 0.12, 0.18, 0.97)
const TEXT_COLOR := Color(0.94, 0.95, 1.0, 1.0)
const MUTED_TEXT := Color(0.75, 0.78, 0.88, 1.0)
const ACCENT := Color(0.18, 0.77, 0.71, 1.0)

var _level_label: Label = null
var _counter_label: Label = null
var _complete_root: Control = null
var _complete_body: Label = null


func _ready() -> void:
	_build_top_bar()
	_build_complete_panel()


func set_level_name(text: String) -> void:
	if _level_label != null:
		_level_label.text = text


func set_counts(remaining: int, total: int) -> void:
	if _counter_label != null:
		_counter_label.text = "%d / %d" % [remaining, total]


func is_complete_visible() -> bool:
	return _complete_root != null and _complete_root.visible


func show_complete(value: bool) -> void:
	if _complete_root == null:
		return
	_complete_root.visible = value
	if value and _complete_body != null:
		_complete_body.text = "Every cube found its way out."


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
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	root.add_child(margin)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var bar := PanelContainer.new()
	bar.name = "InfoBar"
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, 14))
	column.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	bar.add_child(row)

	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.text = "Level"
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_label.add_theme_color_override("font_color", TEXT_COLOR)
	_level_label.add_theme_font_size_override("font_size", 20)
	row.add_child(_level_label)

	_counter_label = Label.new()
	_counter_label.name = "CounterLabel"
	_counter_label.text = "0 / 0"
	_counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_counter_label.add_theme_color_override("font_color", ACCENT)
	_counter_label.add_theme_font_size_override("font_size", 30)
	row.add_child(_counter_label)

	var restart := Button.new()
	restart.name = "RestartButton"
	restart.text = "Restart"
	restart.focus_mode = Control.FOCUS_NONE
	restart.custom_minimum_size = Vector2(104, 40)
	restart.pressed.connect(_on_restart_pressed)
	row.add_child(restart)


func _build_complete_panel() -> void:
	_complete_root = Control.new()
	_complete_root.name = "CompleteOverlay"
	_complete_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# STOP so the finished board cannot be clicked through by accident.
	_complete_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete_root.visible = false
	add_child(_complete_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.03, 0.04, 0.07, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_complete_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_complete_root.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(OVERLAY_PANEL_COLOR, 20))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Level Complete"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)

	_complete_body = Label.new()
	_complete_body.text = ""
	_complete_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_body.add_theme_color_override("font_color", MUTED_TEXT)
	_complete_body.add_theme_font_size_override("font_size", 18)
	box.add_child(_complete_body)

	var again := Button.new()
	again.name = "PlayAgainButton"
	again.text = "Play Again"
	again.focus_mode = Control.FOCUS_NONE
	again.custom_minimum_size = Vector2(0, 46)
	again.pressed.connect(_on_restart_pressed)
	box.add_child(again)


func _on_restart_pressed() -> void:
	restart_pressed.emit()


static func _panel_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style
