class_name HomeMenu
extends Control
## Écran d'accueil principal permettant de choisir le mode de jeu :
## Campagne Classique (cubes 3D démontables) ou Arrow Hunt (formes pleines à flèches).

var _classic_progress_label: Label
var _arrow_hunt_progress_label: Label
var _sound_button: Button
var _haptics_button: Button


func _ready() -> void:
	_build_ui()
	_update_labels()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_BACK:
		get_tree().quit()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Fond dégradé doux et apaisant
	var background := ColorRect.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#101C24")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 36)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 24)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(layout)

	# En-tête / Titre du jeu
	var header := VBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 6)
	layout.add_child(header)

	var title := Label.new()
	title.text = "CUBE AWAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#F4EFE6"))
	title.add_theme_font_size_override("font_size", 38)
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "3D PUZZLE COLLECTION"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color("#8FA79B"))
	subtitle.add_theme_font_size_override("font_size", 14)
	header.add_child(subtitle)

	# Espaceur
	var spacer_top := Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 16)
	layout.add_child(spacer_top)

	# Bouton Carte 1 : Campagne Classique
	var classic_card := _build_mode_card(
		"CAMPAGNE CLASSIQUE",
		"100 niveaux 3D de démontage de cubes",
		Color("#2A4741"),
		Color("#D8AE6D"),
		Callable(self, "_on_classic_pressed")
	)
	layout.add_child(classic_card)
	_classic_progress_label = classic_card.find_child("ProgressLabel", true, false) as Label

	# Bouton Carte 2 : Arrow Hunt
	var arrow_card := _build_mode_card(
		"ARROW HUNT 3D",
		"Solides polyédriques mats & balayage de flèches",
		Color("#1C3545"),
		Color("#60A5FA"),
		Callable(self, "_on_arrow_hunt_pressed"),
		"NOUVEAU"
	)
	layout.add_child(arrow_card)
	_arrow_hunt_progress_label = arrow_card.find_child("ProgressLabel", true, false) as Label

	# Espaceur flexible
	var spacer_mid := Control.new()
	spacer_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer_mid)

	# Barre de réglages rapides au bas
	var settings_row := HBoxContainer.new()
	settings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_row.add_theme_constant_override("separation", 14)
	layout.add_child(settings_row)

	_sound_button = _build_small_button("SON", Callable(self, "_toggle_sound"))
	settings_row.add_child(_sound_button)

	_haptics_button = _build_small_button("VIBRATION", Callable(self, "_toggle_haptics"))
	settings_row.add_child(_haptics_button)


func _build_mode_card(
	title_text: String,
	desc_text: String,
	bg_color: Color,
	accent_color: Color,
	on_press: Callable,
	badge_text: String = ""
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 110)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.set_corner_radius_all(18)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = accent_color.darkened(0.25)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)

	var top_row := HBoxContainer.new()
	inner.add_child(top_row)

	var lbl_title := Label.new()
	lbl_title.text = title_text
	lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_title.add_theme_color_override("font_color", Color("#FFFFFF"))
	lbl_title.add_theme_font_size_override("font_size", 19)
	top_row.add_child(lbl_title)

	if not badge_text.is_empty():
		var badge := Label.new()
		badge.text = " " + badge_text + " "
		badge.add_theme_color_override("font_color", Color("#111827"))
		badge.add_theme_font_size_override("font_size", 11)
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = accent_color
		badge_style.set_corner_radius_all(6)
		badge.add_theme_stylebox_override("normal", badge_style)
		top_row.add_child(badge)

	var lbl_desc := Label.new()
	lbl_desc.text = desc_text
	lbl_desc.add_theme_color_override("font_color", Color("#B0C4BA"))
	lbl_desc.add_theme_font_size_override("font_size", 13)
	inner.add_child(lbl_desc)

	var lbl_progress := Label.new()
	lbl_progress.name = "ProgressLabel"
	lbl_progress.text = ""
	lbl_progress.add_theme_color_override("font_color", accent_color)
	lbl_progress.add_theme_font_size_override("font_size", 12)
	inner.add_child(lbl_progress)

	# Bouton transparent recouvrant la carte pour le clic
	var click_button := Button.new()
	click_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	click_button.focus_mode = Control.FOCUS_NONE
	click_button.flat = true
	click_button.pressed.connect(on_press)
	panel.add_child(click_button)

	return panel


func _build_small_button(label_text: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(110, 44)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1A2E35")
	style.set_corner_radius_all(10)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color("#3A5A60")
	btn.add_theme_stylebox_override("normal", style)

	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.1)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_color_override("font_color", Color("#E0E6E3"))

	btn.pressed.connect(on_press)
	return btn


func _update_labels() -> void:
	var progress := SaveManager.load_progress()
	var highest_unlocked := int(progress.get("highest_unlocked", 0))
	var arrow_unlocked := int(progress.get("arrow_hunt_unlocked_level", 0))
	var sound_enabled := bool(progress.get("sound_enabled", true))
	var haptics_enabled := bool(progress.get("haptics_enabled", true))

	if _classic_progress_label != null:
		_classic_progress_label.text = "Progression : Niveau %d / 100" % (highest_unlocked + 1)
	if _arrow_hunt_progress_label != null:
		_arrow_hunt_progress_label.text = "Progression : Niveau %d / %d" % [arrow_unlocked + 1, SaveManager.ARROW_HUNT_LEVEL_COUNT]

	if _sound_button != null:
		_sound_button.text = "SON : %s" % ("OUI" if sound_enabled else "NON")
	if _haptics_button != null:
		_haptics_button.text = "VIB : %s" % ("OUI" if haptics_enabled else "NON")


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


func _on_classic_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_arrow_hunt_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")
