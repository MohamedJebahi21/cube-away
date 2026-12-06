class_name HomeMenu
extends Control
## Main launch screen for Cube Away:
## Choose between Classic Campaign, Arrow Hunt 3D, and the Daily Challenge.

const UI_PALETTE := preload("res://scripts/ui/ui_palette.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const MENU_TEXT := Color("#243A75")
const MENU_OVERLAY := Color("#16275F")

var _classic_progress_label: Label
var _classic_progress_bar: ProgressBar
var _arrow_progress_label: Label
var _arrow_progress_bar: ProgressBar
var _daily_status_label: Label
var _stats_summary_label: Label
var _sound_button: Button
var _haptics_button: Button
var _privacy_button: Button
var _rules_overlay: Control = null
var _rules_trigger_button: Button
var _rules_close_button: Button

var _scroll_container: ScrollContainer
var _content_vbox: VBoxContainer
var _menu_margin: MarginContainer
var _mode_cards: Array[PanelContainer] = []
var _daily_card: PanelContainer = null
var _bottom_controls: GridContainer
var _base_font_sizes: Dictionary = {}
var _large_text_enabled := false


func _ready() -> void:
	_large_text_enabled = bool(SaveManager.load_progress().get("large_text_enabled", false))
	_build_ui()
	_apply_large_text(self)
	_update_labels()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_on_viewport_size_changed()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if _rules_overlay != null and _rules_overlay.visible:
				_close_rules()
				return
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_BACK:
		if _rules_overlay != null and _rules_overlay.visible:
			_close_rules()
			get_viewport().set_input_as_handled()
			return
		get_tree().quit()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Open sky backdrop matching the 3D board scenes.
	var background := ColorRect.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.color = UI_PALETTE.BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_menu_margin = margin

	_scroll_container = ScrollContainer.new()
	_scroll_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_container.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(_scroll_container)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 18)
	_content_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll_container.add_child(_content_vbox)

	# --- HEADER ---
	var header := VBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 4)
	_content_vbox.add_child(header)

	var title := Label.new()
	title.text = "CUBE AWAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", MENU_TEXT)
	title.add_theme_font_size_override("font_size", 36)
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "3D PUZZLE COLLECTION"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color("#3156CF"))
	subtitle.add_theme_font_size_override("font_size", 13)
	header.add_child(subtitle)

	# Overall Stats Pill
	var stats_panel := PanelContainer.new()
	stats_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var stats_style := StyleBoxFlat.new()
	stats_style.bg_color = Color("#273B89")
	stats_style.set_corner_radius_all(14)
	stats_style.content_margin_left = 16
	stats_style.content_margin_right = 16
	stats_style.content_margin_top = 6
	stats_style.content_margin_bottom = 6
	stats_panel.add_theme_stylebox_override("panel", stats_style)
	header.add_child(stats_panel)

	_stats_summary_label = Label.new()
	_stats_summary_label.text = "Loading..."
	_stats_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_summary_label.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	_stats_summary_label.add_theme_font_size_override("font_size", 12)
	stats_panel.add_child(_stats_summary_label)

	# --- PRIMARY CARD: ARROW HUNT ---
	var arrow_card := _build_mode_card(
		"ARROW HUNT",
		"Faceted geometric polyhedrons with directional arrow sweeps & star challenges.",
		"NEW · 36 SHAPES",
		UI_PALETTE.SURFACE_RAISED,
		UI_PALETTE.ACCENT,
		UI_PALETTE.TEXT_PRIMARY,
		Callable(self, "_on_arrow_hunt_pressed"),
		true
	)
	_content_vbox.add_child(arrow_card)
	_mode_cards.append(arrow_card)
	_arrow_progress_label = arrow_card.find_child("ProgressLabel", true, false) as Label
	_arrow_progress_bar = arrow_card.find_child("ProgressBar", true, false) as ProgressBar

	# --- SECONDARY CARD: CLASSIC BLOCKS ---
	var classic_card := _build_mode_card(
		"CLASSIC BLOCKS",
		"A 100-level campaign of directional cube-removal puzzles.",
		"100 LEVELS",
		UI_PALETTE.SURFACE,
		UI_PALETTE.SUCCESS,
		UI_PALETTE.ACCENT,
		Callable(self, "_on_classic_pressed"),
		false
	)
	_content_vbox.add_child(classic_card)
	_mode_cards.append(classic_card)
	_classic_progress_label = classic_card.find_child("ProgressLabel", true, false) as Label
	_classic_progress_bar = classic_card.find_child("ProgressBar", true, false) as ProgressBar

	# --- CARD 3: DAILY CHALLENGE BANNER ---
	var daily_card := _build_daily_card()
	_daily_card = daily_card
	_content_vbox.add_child(daily_card)

	# --- BOTTOM CONTROLS ---
	var bottom_row := GridContainer.new()
	bottom_row.columns = 2
	bottom_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_row.add_theme_constant_override("separation", 12)
	_content_vbox.add_child(bottom_row)
	_bottom_controls = bottom_row

	_sound_button = _build_small_button("SOUND: ON", Callable(self, "_toggle_sound"))
	bottom_row.add_child(_sound_button)

	_haptics_button = _build_small_button("HAPTICS: ON", Callable(self, "_toggle_haptics"))
	bottom_row.add_child(_haptics_button)

	var rules_btn := _build_small_button("HOW TO PLAY", Callable(self, "_toggle_rules"))
	_rules_trigger_button = rules_btn
	bottom_row.add_child(rules_btn)

	_privacy_button = _build_small_button("PRIVACY POLICY", Callable(self, "_open_privacy_policy"))
	_privacy_button.accessibility_description = "Opens Cube Away's privacy policy in your browser."
	var privacy_url := str(ProjectSettings.get_setting("application/config/privacy_policy_url", "")).strip_edges()
	_privacy_button.disabled = not privacy_url.begins_with("https://")
	_privacy_button.tooltip_text = "Configure a public HTTPS privacy policy URL before release." if _privacy_button.disabled else "Read the Cube Away privacy policy"
	bottom_row.add_child(_privacy_button)

	_build_rules_overlay()


func _build_mode_card(
	title_text: String,
	desc_text: String,
	badge_text: String,
	bg_color: Color,
	accent_color: Color,
	badge_color: Color,
	on_press: Callable,
	is_primary: bool
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 130)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.set_corner_radius_all(18)
	style.set_border_width_all(2)
	style.border_color = accent_color.darkened(0.35)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	panel.add_child(inner)

	# Top row: Title + Badge
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	inner.add_child(top_row)

	var lbl_title := Label.new()
	lbl_title.name = "CardTitle"
	lbl_title.text = title_text
	lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	lbl_title.add_theme_font_size_override("font_size", 18)
	top_row.add_child(lbl_title)

	if not badge_text.is_empty():
		var badge := Label.new()
		badge.text = " " + badge_text + " "
		badge.add_theme_color_override("font_color", UI_PALETTE.INK)
		badge.add_theme_font_size_override("font_size", 11)
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = badge_color
		badge_style.set_corner_radius_all(6)
		badge_style.content_margin_left = 6
		badge_style.content_margin_right = 6
		badge_style.content_margin_top = 2
		badge_style.content_margin_bottom = 2
		badge.add_theme_stylebox_override("normal", badge_style)
		top_row.add_child(badge)

	# Description
	var lbl_desc := Label.new()
	lbl_desc.text = desc_text
	lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_desc.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	lbl_desc.add_theme_font_size_override("font_size", 13)
	inner.add_child(lbl_desc)

	# Progress Row with Bar & Text
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	prog_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(prog_row)

	var pbar := ProgressBar.new()
	pbar.name = "ProgressBar"
	pbar.show_percentage = false
	pbar.custom_minimum_size = Vector2(0, 8)
	pbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bg_bar := StyleBoxFlat.new()
	bg_bar.bg_color = Color(UI_PALETTE.BACKGROUND, 0.55)
	bg_bar.set_corner_radius_all(4)
	pbar.add_theme_stylebox_override("background", bg_bar)

	var fill_bar := StyleBoxFlat.new()
	fill_bar.bg_color = accent_color
	fill_bar.set_corner_radius_all(4)
	pbar.add_theme_stylebox_override("fill", fill_bar)
	prog_row.add_child(pbar)

	var lbl_progress := Label.new()
	lbl_progress.name = "ProgressLabel"
	lbl_progress.text = ""
	# Accent colours stay on the bars and badges; 12 px text needs the readable
	# body colour to clear contrast on the blue card.
	lbl_progress.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	lbl_progress.add_theme_font_size_override("font_size", 12)
	prog_row.add_child(lbl_progress)

	# Play CTA row
	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	inner.add_child(action_row)

	var cta := Label.new()
	cta.text = "PLAY  ➔"
	cta.add_theme_color_override("font_color", accent_color.lightened(0.2))
	cta.add_theme_font_size_override("font_size", 12)
	action_row.add_child(cta)

	# Full-card click button
	var click_button := Button.new()
	click_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	click_button.focus_mode = Control.FOCUS_ALL
	click_button.accessibility_name = title_text
	click_button.accessibility_description = desc_text
	var card_focus := StyleBoxFlat.new()
	card_focus.bg_color = Color(0, 0, 0, 0)
	card_focus.set_border_width_all(3)
	card_focus.border_color = UI_PALETTE.ACCENT
	card_focus.set_corner_radius_all(14)
	click_button.add_theme_stylebox_override("focus", card_focus)
	click_button.flat = true
	click_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	click_button.pressed.connect(on_press)
	panel.add_child(click_button)

	return panel


func _build_daily_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 72)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var style := StyleBoxFlat.new()
	style.bg_color = UI_PALETTE.SURFACE_RAISED
	style.set_corner_radius_all(14)
	style.set_border_width_all(1)
	style.border_color = UI_PALETTE.TEXT_SECONDARY.darkened(0.58)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var title := Label.new()
	title.text = "TODAY'S DAILY PUZZLE"
	title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	title.add_theme_font_size_override("font_size", 14)
	text_col.add_child(title)

	_daily_status_label = Label.new()
	_daily_status_label.text = "A calm daily challenge"
	_daily_status_label.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	_daily_status_label.add_theme_font_size_override("font_size", 12)
	text_col.add_child(_daily_status_label)

	var play_label := Label.new()
	play_label.text = "PLAY  ➔"
	play_label.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	play_label.add_theme_font_size_override("font_size", 12)
	row.add_child(play_label)

	var click := Button.new()
	click.set_anchors_preset(Control.PRESET_FULL_RECT)
	click.focus_mode = Control.FOCUS_ALL
	click.accessibility_name = "Today's daily puzzle"
	click.accessibility_description = "Opens today's daily puzzle."
	var daily_focus := StyleBoxFlat.new()
	daily_focus.bg_color = Color(0, 0, 0, 0)
	daily_focus.set_border_width_all(3)
	daily_focus.border_color = UI_PALETTE.ACCENT
	daily_focus.set_corner_radius_all(14)
	click.add_theme_stylebox_override("focus", daily_focus)
	click.flat = true
	click.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	click.pressed.connect(Callable(self, "_on_daily_pressed"))
	panel.add_child(click)

	return panel


func _build_small_button(label_text: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(104, TOUCH_METRICS.viewport_units_for_dp(get_viewport(), 48.0, 48.0))
	btn.focus_mode = Control.FOCUS_ALL
	btn.accessibility_name = label_text
	btn.add_theme_font_size_override("font_size", 12)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var style := StyleBoxFlat.new()
	style.bg_color = UI_PALETTE.SURFACE_RAISED
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = UI_PALETTE.ACCENT.darkened(0.5)
	style.content_margin_left = 10
	style.content_margin_right = 10
	btn.add_theme_stylebox_override("normal", style)

	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = UI_PALETTE.SURFACE.lightened(0.12)
	hover.border_color = UI_PALETTE.ACCENT
	btn.add_theme_stylebox_override("hover", hover)
	var focus := style.duplicate() as StyleBoxFlat
	focus.set_border_width_all(3)
	focus.border_color = UI_PALETTE.ACCENT
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", Color("#46557F"))
	var disabled := style.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.86, 0.89, 0.96, 0.55)
	disabled.border_color = Color(0.55, 0.60, 0.72, 0.55)
	btn.add_theme_stylebox_override("disabled", disabled)

	btn.pressed.connect(on_press)
	return btn


func _build_rules_overlay() -> void:
	_rules_overlay = Control.new()
	_rules_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rules_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_rules_overlay.visible = false
	add_child(_rules_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(MENU_OVERLAY, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rules_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rules_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(340, 420)
	var style := StyleBoxFlat.new()
	style.bg_color = UI_PALETTE.SURFACE
	style.set_corner_radius_all(18)
	style.set_border_width_all(2)
	style.border_color = UI_PALETTE.ACCENT.darkened(0.42)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UI_PALETTE.TEXT_PRIMARY)
	title.add_theme_font_size_override("font_size", 20)
	col.add_child(title)

	var rules_text := Label.new()
	rules_text.text = "• ROTATE: Drag with one finger to inspect the 3D board from any angle.\n\n• TAP: Tap a cube or arrow to slide it in its exit direction.\n\n• BLOCKED: If another piece blocks the path, the piece will bounce back safely.\n\n• FREE: If the path is clear to the boundary, the piece escapes and is removed.\n\n• WIN: Clear all pieces to solve the level!"
	rules_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_text.add_theme_color_override("font_color", UI_PALETTE.TEXT_SECONDARY)
	rules_text.add_theme_font_size_override("font_size", 13)
	col.add_child(rules_text)

	var close_btn := Button.new()
	_rules_close_button = close_btn
	close_btn.text = "GOT IT"
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.focus_mode = Control.FOCUS_ALL
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = UI_PALETTE.ACCENT
	btn_style.set_corner_radius_all(10)
	close_btn.add_theme_stylebox_override("normal", btn_style)
	var close_focus := btn_style.duplicate() as StyleBoxFlat
	close_focus.set_border_width_all(3)
	close_focus.border_color = UI_PALETTE.INK
	close_btn.add_theme_stylebox_override("focus", close_focus)
	close_btn.add_theme_color_override("font_color", UI_PALETTE.INK)
	close_btn.pressed.connect(_close_rules)
	col.add_child(close_btn)


func _toggle_rules() -> void:
	if _rules_overlay != null:
		_rules_overlay.visible = not _rules_overlay.visible
		if _rules_overlay.visible and _rules_close_button != null:
			_rules_close_button.grab_focus()
		elif _rules_trigger_button != null:
			_rules_trigger_button.grab_focus()


func _close_rules() -> void:
	if _rules_overlay != null:
		_rules_overlay.visible = false
	if _rules_trigger_button != null:
		_rules_trigger_button.grab_focus()


func _update_labels() -> void:
	var progress := SaveManager.load_progress()
	var highest_unlocked := int(progress.get("highest_unlocked", 0))
	var arrow_unlocked := int(progress.get("arrow_hunt_unlocked_level", 0))
	var arrow_stars := int(progress.get("arrow_hunt_total_stars", 0))
	var sound_enabled := bool(progress.get("sound_enabled", true))
	var haptics_enabled := bool(progress.get("haptics_enabled", true))
	var daily_done := SaveManager.is_daily_complete_today()

	if _stats_summary_label != null:
		_stats_summary_label.text = "Classic: %d/100  ·  Arrow Hunt: %d/36  ·  ★ %d Stars" % [
			highest_unlocked + 1,
			arrow_unlocked + 1,
			arrow_stars
		]

	if _classic_progress_label != null:
		if highest_unlocked >= 99:
			_classic_progress_label.text = "All 100 Levels Completed!"
		else:
			_classic_progress_label.text = "Level %d of 100" % (highest_unlocked + 1)
	if _classic_progress_bar != null:
		_classic_progress_bar.max_value = 100.0
		_classic_progress_bar.value = float(highest_unlocked + 1)

	if _arrow_progress_label != null:
		if bool(progress.get("arrow_hunt_last_clear_was_zen", false)):
			_arrow_progress_label.text = "Play Challenge to earn up to 3 ★"
		elif arrow_unlocked >= SaveManager.ARROW_HUNT_LEVEL_COUNT - 1:
			_arrow_progress_label.text = "All 36 Shapes Unlocked · ★ %d" % arrow_stars
		else:
			_arrow_progress_label.text = "Shape %d of %d · ★ %d" % [
				arrow_unlocked + 1,
				SaveManager.ARROW_HUNT_LEVEL_COUNT,
				arrow_stars
			]
	if _arrow_progress_bar != null:
		_arrow_progress_bar.max_value = float(SaveManager.ARROW_HUNT_LEVEL_COUNT)
		_arrow_progress_bar.value = float(arrow_unlocked + 1)

	if _daily_status_label != null:
		if daily_done:
			_daily_status_label.text = "Completed Today ✓"
			_daily_status_label.add_theme_color_override("font_color", UI_PALETTE.SUCCESS)
		else:
			_daily_status_label.text = "Ready to play · Tap to start"
			_daily_status_label.add_theme_color_override("font_color", UI_PALETTE.ACCENT)

	if _sound_button != null:
		_sound_button.text = "SOUND: %s" % ("ON" if sound_enabled else "OFF")
		_sound_button.accessibility_name = _sound_button.text
	if _haptics_button != null:
		_haptics_button.text = "HAPTICS: %s" % ("ON" if haptics_enabled else "OFF")
		_haptics_button.accessibility_name = _haptics_button.text


func _toggle_sound() -> void:
	var progress := SaveManager.load_progress()
	var new_val := not bool(progress.get("sound_enabled", true))
	SaveManager.save_setting(SaveManager.KEY_SOUND, new_val)
	_update_labels()


func _toggle_haptics() -> void:
	var progress := SaveManager.load_progress()
	var new_val := not bool(progress.get("haptics_enabled", true))
	SaveManager.save_setting(SaveManager.KEY_HAPTICS, new_val)
	_update_labels()


func _open_privacy_policy() -> void:
	var policy_url := str(ProjectSettings.get_setting("application/config/privacy_policy_url", "")).strip_edges()
	if policy_url.begins_with("https://"):
		OS.shell_open(policy_url)


func _on_classic_pressed() -> void:
	SaveManager.pending_launch_mode = ""
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_arrow_hunt_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")


func _on_daily_pressed() -> void:
	SaveManager.pending_launch_mode = "daily"
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_viewport_size_changed() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 0 or vp_size.y <= 0:
		return
	if _scroll_container != null:
		var is_landscape := vp_size.x > vp_size.y
		var safe_insets := TOUCH_METRICS.safe_area_insets(get_viewport())
		var compact := vp_size.y < 720.0
		var side_margin := maxf(minf(20.0 if not compact else 16.0, vp_size.x * 0.05), maxf(safe_insets.x, safe_insets.z))
		var vertical_margin := maxf(minf(32.0 if not compact else 14.0, vp_size.y * 0.05), maxf(safe_insets.y, safe_insets.w))
		if _menu_margin != null:
			_menu_margin.add_theme_constant_override("margin_left", int(side_margin))
			_menu_margin.add_theme_constant_override("margin_right", int(side_margin))
			_menu_margin.add_theme_constant_override("margin_top", int(vertical_margin))
			_menu_margin.add_theme_constant_override("margin_bottom", int(vertical_margin))
		# Short phones need the menu cards and gaps to give way so the bottom
		# controls are not pushed below the first screen.
		if _content_vbox != null:
			_content_vbox.add_theme_constant_override("separation", 8 if compact else 18)
		for card in _mode_cards:
			card.custom_minimum_size.y = 96.0 if compact else 130.0
		if _daily_card != null:
			_daily_card.custom_minimum_size.y = 64.0 if compact else 72.0
		if _bottom_controls != null:
			_bottom_controls.add_theme_constant_override("separation", 8 if compact else 12)
			_bottom_controls.columns = 4 if is_landscape and vp_size.x >= 640.0 else 2
			var column_count := _bottom_controls.columns
			var button_width := maxf(44.0, minf(104.0, (vp_size.x - side_margin * 2.0 - 12.0 * float(column_count - 1)) / float(column_count)))
			for child in _bottom_controls.get_children():
				if child is Button:
					(child as Button).custom_minimum_size.x = button_width
		if is_landscape:
			_scroll_container.custom_minimum_size = Vector2(maxf(0.0, minf(vp_size.x - side_margin * 2.0, 760.0)), 0)
		else:
			_scroll_container.custom_minimum_size = Vector2(0, 0)


func _apply_large_text(node: Node) -> void:
	if node is Control:
		var control := node as Control
		var key := str(control.get_instance_id())
		if not _base_font_sizes.has(key):
			_base_font_sizes[key] = control.get_theme_font_size("font_size")
		var base_size := int(_base_font_sizes[key])
		control.add_theme_font_size_override("font_size", base_size + (3 if _large_text_enabled else 0))
	for child in node.get_children():
		_apply_large_text(child)
