extends "res://scripts/ui/hud_style.gd"
## Classic level picker and 6-SIDE demo picker overlays of the HUD.
## hud.gd extends this and builds the overlays in _ready().

signal level_selected(level_index: int)
signal multi_face_demo_selected(demo_index: int)
signal multi_face_picker_closed

var _level_select_button: Button = null
var _active_level_index := 0
var _level_select_root: Control = null
var _multi_face_picker_root: Control = null
var _multi_face_picker_panel: PanelContainer = null
var _multi_face_demo_buttons: Array[Button] = []
var _chapter_header: Label = null
var _chapter_progress_label: Label = null
var _chapter_tabs: Array[Button] = []
var _level_grid: GridContainer = null
var _selected_chapter := 0
var _level_select_current := 0
var _level_select_highest := 0
var _level_select_panel: PanelContainer = null
var _level_tabs: GridContainer = null
var _levels_scroll: ScrollContainer = null


## Overridden by hud.gd; picking a level closes the pause card first.
func hide_pause() -> void:
	pass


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
		multi_face_picker_closed.emit()


func _build_level_select_overlay() -> void:
	_level_select_root = Control.new()
	_level_select_root.name = "LevelSelectOverlay"
	_level_select_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_select_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_level_select_root.visible = false
	add_child(_level_select_root)

	var dim := ColorRect.new()
	dim.color = P.OVERLAY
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
	_style_button(close, SOFT_BUTTON, TEXT_COLOR)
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
		_style_button(chapter_button, SOFT_BUTTON, MUTED_TEXT)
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
	dim.color = P.OVERLAY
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
		_style_button(demo_button, SOFT_BUTTON, TEXT_COLOR)
		demo_button.pressed.connect(_select_multi_face_demo.bind(demo_index))
		content.add_child(demo_button)
		_multi_face_demo_buttons.append(demo_button)

	var close := Button.new()
	close.name = "CloseMultiFacePicker"
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0.0, 42.0)
	close.focus_mode = Control.FOCUS_ALL
	_style_button(close, SOFT_BUTTON, MUTED_TEXT)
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
			_style_button(level_button, ACCENT, Color.WHITE)
		elif completed:
			_style_button(level_button, P.SURFACE, TEXT_COLOR)
		else:
			_style_button(level_button, SOFT_BUTTON, MUTED_TEXT)
		if locked:
			level_button.disabled = true
			level_button.add_theme_stylebox_override("disabled", _panel_style(P.SURFACE_SUNK, P.RADIUS_MEDIUM))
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
	hide_pause()
	level_selected.emit(level_index)


func _close_level_select() -> void:
	_level_select_root.visible = false
	if _level_select_button != null:
		_level_select_button.grab_focus()
