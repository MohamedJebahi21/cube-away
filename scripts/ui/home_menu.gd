class_name HomeMenu
extends Control
## Soft Toy home and progression pages. The existing game models remain authoritative.

static var open_settings_on_next_ready := false
## Set by a playtest run going Home, so testers land back on the Playtest page.
static var open_playtest_on_next_ready := false
## Session-only assist toggle. It deliberately stays outside the save schema.
static var _assist_remove_arrow_enabled := false

const UI := preload("res://scripts/ui/soft_toy_ui.gd")
const P := preload("res://ui/theme/palette.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const PLAYER_RECORDS := preload("res://scripts/core/player_records.gd")
const ARROW_GENERATOR := preload("res://scripts/core/arrow_hunt_generator.gd")
const ARROW_GLYPH_MESH := preload("res://scripts/visuals/arrow_glyph_mesh.gd")
const ARROW_GRID := preload("res://scripts/core/arrow_hunt_grid.gd")
const ARROW_RENDERER := preload("res://scripts/visuals/arrow_hunt_renderer.gd")
const ARROW_HUNT_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const LEVEL_PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")
const LEVELS_PER_WORLD := 20
const PLAYTEST_LOG := preload("res://scripts/core/playtest_log.gd")
const RATING_WORDS: Array[String] = ["", "Easy", "OK", "Tricky", "Hard", "Too hard"]

const SKIN_NAMES: Array[String] = ["Classic", "Mint", "Coral", "Gold"]
const SKIN_COLORS: Array[Color] = [Color("#4A3A33"), P.MINT, P.CORAL, P.BUTTER]
const CHAPTERS: Array[String] = ["1–25", "26–50", "51–75", "76–100"]
const WEEKDAYS: Array[String] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


static func is_assist_remove_arrow_enabled() -> bool:
	return _assist_remove_arrow_enabled


static func set_assist_remove_arrow_enabled(enabled: bool) -> void:
	_assist_remove_arrow_enabled = enabled

var _progress: Dictionary = {}
var _header: HBoxContainer
var _home_scroll: ScrollContainer
var _home_content: VBoxContainer
var _home_cards: GridContainer
var _page: Control
var _hero_rig: Node3D
var _reduced_motion := false
var _chapter_index := 0
# Level map world selector: a sticky row of world buttons above the map.
var _world_selector: Control = null
var _world_buttons: Array[Button] = []
var _world_headings: Array[Control] = []
var _world_active := -1
var _skin_selected := 0


func _ready() -> void:
	UI.configure(self)
	_progress = SaveManager.load_progress()
	_reduced_motion = bool(_progress.get("reduced_motion_enabled", false))
	_skin_selected = int(_progress.get("arrow_hunt_skin", 0))
	_build()
	get_viewport().size_changed.connect(_on_viewport_changed)
	_on_viewport_changed()
	if open_settings_on_next_ready:
		open_settings_on_next_ready = false
		call_deferred("_open_settings")
	elif open_playtest_on_next_ready:
		open_playtest_on_next_ready = false
		if _playtest_enabled():
			call_deferred("_open_playtest")


func _process(delta: float) -> void:
	if _hero_rig == null or not is_instance_valid(_hero_rig):
		return
	# A page (Settings, Level map, ...) covers Home: stop spinning and stop
	# re-rendering the hidden hero cube.
	var covered := _page != null
	var hero_viewport := _hero_rig.get_viewport() as SubViewport
	if hero_viewport != null:
		var mode := SubViewport.UPDATE_DISABLED if covered else SubViewport.UPDATE_ALWAYS
		if hero_viewport.render_target_update_mode != mode:
			hero_viewport.render_target_update_mode = mode
	if not covered and not _reduced_motion:
		_hero_rig.rotate_y(delta * 0.16)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		set_process(false)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		set_process(true)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_BACK:
		_on_back()
		get_viewport().set_input_as_handled()


## Android can report one Back press as both a go-back notification and a
## KEY_BACK event; act on it once. quit_on_go_back is off in project.godot so
## this handler, not the engine, decides when Back leaves the app.
var _last_back_msec := -1000

func _on_back() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_back_msec < 250:
		return
	_last_back_msec = now
	if _page != null:
		_close_page()
	else:
		get_tree().quit()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = P.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_build_header()
	_home_scroll = ScrollContainer.new()
	_home_scroll.anchor_left = 0.04
	_home_scroll.anchor_top = 0.0
	_home_scroll.anchor_right = 0.96
	_home_scroll.anchor_bottom = 0.995
	_home_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_home_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_home_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_home_scroll)
	_home_content = VBoxContainer.new()
	_home_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_content.add_theme_constant_override("separation", 14)
	_home_scroll.add_child(_home_content)
	_build_home()


func _build_header() -> void:
	_header = HBoxContainer.new()
	_header.anchor_left = 0.05
	_header.anchor_top = 0.015
	_header.anchor_right = 0.95
	_header.offset_bottom = 94
	_header.alignment = BoxContainer.ALIGNMENT_CENTER
	_header.add_theme_constant_override("separation", 12)
	add_child(_header)
	var star_pill := UI.button("", &"HudPill", Callable(), Vector2(170, P.TOUCH_TARGET))
	star_pill.name = "StarsPill"
	star_pill.accessibility_name = "Total stars: %d" % int(_progress.get("arrow_hunt_total_stars", 0))
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 8)
	star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var star := UI.heading("★", P.SIZE_H2, P.STAR)
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_row.add_child(star)
	var star_count := UI.heading(str(_progress.get("arrow_hunt_total_stars", 0)), P.SIZE_H2)
	star_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_row.add_child(star_count)
	star_pill.add_child(star_row)
	_header.add_child(star_pill)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(spacer)
	var settings := UI.button("☼", &"IconButton", Callable(self, "_open_settings"), Vector2(P.ICON_BUTTON_SIDE, P.ICON_BUTTON_SIDE))
	settings.name = "SettingsButton"
	settings.accessibility_name = "Open settings"
	settings.add_theme_font_size_override("font_size", P.ICON_GLYPH_SIZE)
	_header.add_child(settings)


func _build_home() -> void:
	_home_content.add_child(UI.heading("EXIT VECTOR", P.SIZE_DISPLAY, P.CORAL))
	var title := _home_content.get_child(0) as Label
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hero := _create_hero(_skin_selected, 380.0, true)
	# The hero takes whatever height the phone has left, so Home fills the
	# screen instead of leaving an empty lower half.
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_home_content.add_child(hero)
	var active_run := SaveManager.load_arrow_hunt_run()
	var level_index := int(active_run.get("level_index", _progress.get("arrow_hunt_unlocked_level", 0)))
	var action_text := "RESUME · LEVEL %d" % (level_index + 1) if not active_run.is_empty() else "PLAY · LEVEL %d" % (int(_progress.get("arrow_hunt_unlocked_level", 0)) + 1)
	var play := UI.button(action_text, &"PrimaryButton", Callable(self, "_open_arrow_hunt"), Vector2(0, 112))
	play.name = "PlayArrowHuntButton"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_content.add_child(play)
	var cards := GridContainer.new()
	_home_cards = cards
	cards.columns = 2 if get_viewport().get_visible_rect().size.x >= 560.0 else 1
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 16)
	cards.add_theme_constant_override("v_separation", 16)
	_home_content.add_child(cards)
	var daily_done := SaveManager.is_daily_complete_today()
	var streak := int(_progress.get("daily_streak", 0))
	var daily_copy := "Done today ✓" if daily_done else ("Start a daily streak" if streak <= 0 else "%d day streak · New at 00:00 UTC" % streak)
	cards.add_child(_info_button("Daily puzzle", daily_copy, P.BUTTER, P.BUTTER_EDGE, Callable(self, "_open_daily"), "DailyPuzzleButton"))
	var unlocked := int(_progress.get("arrow_hunt_unlocked_level", 0)) + 1
	cards.add_child(_info_button("Level map", "Level %d of %d" % [unlocked, SaveManager.ARROW_HUNT_LEVEL_COUNT], P.SKY, P.SKY_EDGE, Callable(self, "_open_level_map"), "ArrowHuntMapButton"))
	# Secondary destinations share one white tray, like a tab bar.
	var tray := PanelContainer.new()
	tray.name = "HomeNavTray"
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tray_style := UI.block_style(P.SURFACE_SUNK, P.EDGE_SOFT, P.RADIUS_CARD, P.EDGE_CARD)
	tray_style.content_margin_top = 14.0
	tray_style.content_margin_bottom = 14.0
	tray.add_theme_stylebox_override("panel", tray_style)
	_home_content.add_child(tray)
	var nav := HBoxContainer.new()
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_theme_constant_override("separation", 4 if get_viewport().get_visible_rect().size.x < 560.0 else 18)
	tray.add_child(nav)
	nav.add_child(_nav_button("▦", "Classic", Callable(self, "_open_classic")))
	nav.add_child(_nav_button("▤", "Journal", Callable(self, "_open_journal")))
	nav.add_child(_nav_button("◉", "Skins", Callable(self, "_open_skins")))


func _create_hero(skin_index: int = 0, height: float = 380.0, is_home: bool = false) -> Control:
	var container := SubViewportContainer.new()
	container.name = "HeroPreview"
	container.custom_minimum_size = Vector2(0, clampf(height * _ui_scale(), 220.0, 620.0))
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.size = Vector2i(520, 360)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = true
	# Own world: the Home hero cube and the Daily board must not render into each other.
	viewport.own_world_3d = true
	container.add_child(viewport)
	var world := Node3D.new()
	world.name = "World"
	viewport.add_child(world)
	var rig := Node3D.new()
	rig.name = "ToyCube"
	world.add_child(rig)
	# Only the Home hero spins and pauses while a page covers Home; the Skins
	# preview must keep rendering while its page is open.
	if is_home:
		_hero_rig = rig
	var cube := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.3, 2.3, 2.3)
	cube.mesh = box
	var skin_colors: Array[Color] = [P.CORAL, P.MINT, P.BUTTER]
	if skin_index == 1:
		skin_colors = [P.MINT.darkened(0.06), P.MINT, P.SKY]
	elif skin_index == 2:
		skin_colors = [P.CORAL_EDGE, P.CORAL, P.BUTTER]
	elif skin_index == 3:
		skin_colors = [P.BUTTER_EDGE, P.BUTTER, P.SKY]
	cube.material_override = _material(skin_colors[0])
	rig.add_child(cube)
	_add_hero_face(rig, Vector3(0, 1.16, 0), Vector2(2.25, 2.25), skin_colors[2], Vector3(-PI * 0.5, 0, 0), "→")
	_add_hero_face(rig, Vector3(0, 0, 1.16), Vector2(2.25, 2.25), skin_colors[1], Vector3.ZERO, "↑")
	_add_hero_face(rig, Vector3(1.16, 0, 0), Vector2(2.25, 2.25), skin_colors[0], Vector3(0, PI * 0.5, 0), "↗")
	var shadow := MeshInstance3D.new()
	shadow.name = "GroundShadow"
	var shadow_mesh := QuadMesh.new()
	shadow_mesh.size = Vector2(3.8, 3.8)
	shadow_mesh.orientation = PlaneMesh.FACE_Y
	shadow.mesh = shadow_mesh
	shadow.position = Vector3(0, -1.75, 0)
	var shadow_gradient := Gradient.new()
	shadow_gradient.set_color(0, Color(P.INK, 0.22))
	shadow_gradient.set_color(1, Color(P.INK, 0.0))
	var shadow_texture := GradientTexture2D.new()
	shadow_texture.gradient = shadow_gradient
	shadow_texture.fill = GradientTexture2D.FILL_RADIAL
	shadow_texture.fill_from = Vector2(0.5, 0.5)
	shadow_texture.fill_to = Vector2(0.5, 0.0)
	var shadow_material := StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.albedo_texture = shadow_texture
	shadow.material_override = shadow_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(shadow)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -30, 0)
	light.light_color = Color.WHITE
	light.light_energy = 1.0
	world.add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(3.2, 2.8, 4.6)
	# Fit by width: a taller hero adds breathing room, never a cropped cube.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 50.0
	camera.current = true
	world.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3.ZERO, Vector3.UP)
	return container


func _add_hero_face(parent: Node3D, position: Vector3, size: Vector2, color: Color, rotation: Vector3, arrow: String) -> void:
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	face.mesh = quad
	face.material_override = _material(color)
	face.position = position
	face.rotation = rotation
	parent.add_child(face)
	var glyph := MeshInstance3D.new()
	glyph.name = "ArrowGlyph"
	glyph.mesh = ARROW_GLYPH_MESH.build()
	glyph.material_override = _material(Color.WHITE)
	glyph.position = Vector3(0.0, 0.0, 0.05)
	glyph.scale = Vector3.ONE * 1.45
	match arrow:
		"↑": glyph.rotation.z = PI * 0.5
		"↗": glyph.rotation.z = PI * 0.25
	face.add_child(glyph)


func _create_board_preview(level: ArrowHuntLevel, height: float) -> Control:
	var container := SubViewportContainer.new()
	container.name = "DailyBoardPreview"
	container.custom_minimum_size = Vector2(0.0, height * _ui_scale())
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# `_fit_daily_preview()` sizes the viewport to this card's actual aspect.
	# Stretching prevents that resize and emits a Godot warning.
	container.stretch = false
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.clip_contents = true
	var viewport := SubViewport.new()
	viewport.size = Vector2i(520, 360)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = true
	# Own world: the Home hero cube and the Daily board must not render into each other.
	viewport.own_world_3d = true
	container.add_child(viewport)
	var world := Node3D.new()
	world.name = "DailyPreviewWorld"
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	var environment_data := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = P.BG
	sky_material.sky_horizon_color = P.BG
	sky_material.ground_bottom_color = P.EDGE_SOFT
	sky_material.ground_horizon_color = P.BG
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment_data.background_mode = 1
	environment_data.background_color = P.BG
	environment_data.sky = sky
	environment_data.ambient_light_source = 3
	environment_data.ambient_light_color = Color("#FFF1DF")
	environment_data.ambient_light_energy = 0.85
	environment.environment = environment_data
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	light.light_color = Color.WHITE
	light.light_energy = 0.9
	light.shadow_enabled = false
	world.add_child(light)
	var grid := ARROW_GRID.new(level) as ArrowHuntGrid
	var renderer := ARROW_RENDERER.new() as Node3D
	renderer.name = "DailyPreviewRenderer"
	renderer.call("setup", level, grid)
	renderer.call("set_skin", _skin_selected)
	world.add_child(renderer)
	var camera := Camera3D.new()
	camera.name = "DailyPreviewCamera"
	camera.position = Vector3(5.0, 9.0, 7.5)
	camera.fov = 38.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.current = true
	var preview_center := Vector3(0.0, 5.5, 0.0)
	camera.look_at_from_position(camera.position, preview_center, Vector3.UP)
	var fit_distance := ARROW_HUNT_FRAMING.preview_fit_distance(level, Vector2(viewport.size), camera.quaternion, camera.fov, camera.keep_aspect == Camera3D.KEEP_WIDTH)
	camera.position = preview_center + camera.basis.z * fit_distance
	world.add_child(camera)
	container.resized.connect(func() -> void:
		_fit_daily_preview(container, viewport, camera, level, preview_center)
	)
	return container


func _fit_daily_preview(container: SubViewportContainer, viewport: SubViewport, camera: Camera3D, level: ArrowHuntLevel, preview_center: Vector3) -> void:
	if container.size.x < 1.0 or container.size.y < 1.0:
		return
	var preview_size := Vector2i(maxi(1, roundi(container.size.x)), maxi(1, roundi(container.size.y)))
	viewport.size = preview_size
	var fit_distance := ARROW_HUNT_FRAMING.preview_fit_distance(
		level,
		Vector2(preview_size),
		camera.quaternion,
		camera.fov,
		camera.keep_aspect == Camera3D.KEEP_WIDTH,
		0.85
	)
	camera.position = preview_center + camera.basis.z * fit_distance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _info_button(title: String, copy: String, fill: Color, edge: Color, action: Callable, node_name: String) -> Button:
	var button := UI.button("", &"Tile", action, Vector2(0, maxf(P.TOUCH_TARGET, 164.0 * _ui_scale())))
	button.name = node_name
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_stylebox_override("normal", UI.block_style(fill, edge, P.RADIUS_CARD, P.EDGE_CARD))
	button.add_theme_stylebox_override("hover", UI.block_style(fill.lightened(0.035), edge, P.RADIUS_CARD, P.EDGE_CARD))
	button.add_theme_stylebox_override("pressed", UI.block_style(fill.darkened(0.025), edge, P.RADIUS_CARD, P.EDGE_PRESSED, 7))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 22.0 * _ui_scale()
	column.offset_right = -22.0 * _ui_scale()
	column.offset_top = 12.0 * _ui_scale()
	column.offset_bottom = -12.0 * _ui_scale()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	var label := UI.heading(title, P.SIZE_H2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	var detail := UI.meta(copy)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_theme_font_size_override("font_size", P.SIZE_META)
	column.add_child(detail)
	button.add_child(column)
	button.accessibility_name = "%s. %s" % [title, copy]
	return button


func _nav_button(icon: String, label: String, action: Callable) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	var button := UI.button(icon, &"IconButton", action, Vector2(P.ICON_BUTTON_SIDE, P.ICON_BUTTON_SIDE))
	button.name = "Nav%sButton" % label
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.accessibility_name = "Open %s" % label
	button.add_theme_font_size_override("font_size", P.ICON_GLYPH_SIZE)
	column.add_child(button)
	var title := UI.heading(label, P.ICON_CAPTION_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	return column


func _rebuild_home() -> void:
	for child in _home_content.get_children():
		child.queue_free()
	_build_home()


func _build_page(title: String) -> VBoxContainer:
	if _page != null:
		_page.queue_free()
	_world_selector = null
	_world_buttons.clear()
	_world_headings.clear()
	_world_active = -1
	_page = Control.new()
	_page.name = "Page_%s" % title.replace(" ", "")
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_page)
	_header.visible = false
	_home_scroll.visible = false
	var page_header := Control.new()
	page_header.name = "PageHeader"
	page_header.z_index = 10
	page_header.anchor_left = 0.05
	page_header.anchor_top = 0.015
	page_header.anchor_right = 0.95
	page_header.offset_bottom = 94
	_page.add_child(page_header)
	var back := UI.button("‹", &"IconButton", Callable(self, "_close_page"))
	back.accessibility_name = "Back to home"
	back.anchor_right = 0.0
	back.anchor_bottom = 0.0
	back.offset_right = P.ICON_BUTTON_SIDE
	back.offset_bottom = P.ICON_BUTTON_SIDE
	page_header.add_child(back)
	var page_title := UI.heading(title, P.SIZE_H1, P.CORAL)
	page_title.anchor_left = 0.16
	page_title.anchor_right = 0.84
	page_title.anchor_bottom = 0.0
	page_title.offset_top = 5.0
	page_title.offset_bottom = 68.0
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page_header.add_child(page_title)
	var star_width := minf(150.0, maxf(110.0, get_viewport().get_visible_rect().size.x * 0.34))
	var stars := UI.button("★ %d" % int(_progress.get("arrow_hunt_total_stars", 0)), &"HudPill", Callable(), Vector2(star_width, P.TOUCH_TARGET))
	stars.anchor_left = 1.0
	stars.anchor_right = 1.0
	stars.anchor_bottom = 0.0
	stars.offset_left = -star_width
	stars.offset_bottom = P.TOUCH_TARGET
	stars.accessibility_name = "Total stars: %d" % int(_progress.get("arrow_hunt_total_stars", 0))
	page_header.add_child(stars)
	var scroll := ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.anchor_left = 0.04
	scroll.anchor_top = 0.0
	scroll.anchor_right = 0.96
	scroll.anchor_bottom = 0.99
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_page.add_child(scroll)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	scroll.add_child(content)
	_on_viewport_changed()
	call_deferred("_apply_page_scale")
	return content


func _close_page() -> void:
	if _page != null:
		_page.queue_free()
		_page = null
	_header.visible = true
	_home_scroll.visible = true
	_progress = SaveManager.load_progress()
	_reduced_motion = bool(_progress.get("reduced_motion_enabled", false))
	_rebuild_home()


func _open_daily() -> void:
	var content := _build_page("Daily puzzle")
	var date_key := PLAYER_RECORDS.current_date_key()
	var daily_level := ARROW_GENERATOR.build_daily_level(date_key)
	var date := Time.get_datetime_dict_from_system(true)
	var date_string := "%s, %s %d" % [WEEKDAYS[int(date.weekday) % WEEKDAYS.size()], MONTHS[int(date.month) - 1], int(date.day)]
	content.add_child(UI.meta(date_string))
	var preview_card := UI.panel(P.BUTTER, P.BUTTER_EDGE, P.RADIUS_CARD, true)
	preview_card.name = "DailyPreviewCard"
	preview_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_card.add_child(_create_board_preview(daily_level, 420.0))
	content.add_child(preview_card)
	var shape_card := _colored_info_card("%d×%d cube" % [daily_level.shape.dimensions().x, daily_level.shape.dimensions().y], "%d arrows · Today’s fixed puzzle" % daily_level.arrows.size(), P.BUTTER, P.BUTTER_EDGE)
	shape_card.name = "DailyShapeCard"
	content.add_child(shape_card)
	var streak := int(_progress.get("daily_streak", 0))
	content.add_child(UI.heading("🔥 %d day streak" % streak, P.SIZE_H2))
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 12)
	for day_index in 7:
		var bead := PanelContainer.new()
		var bead_side := minf(54.0, maxf(28.0, (get_viewport().get_visible_rect().size.x * 0.92 - 48.0) / 7.0))
		bead.custom_minimum_size = Vector2(bead_side, bead_side)
		var color := P.CORAL if day_index >= maxi(0, 7 - mini(7, streak)) else P.SURFACE_SUNK
		bead.add_theme_stylebox_override("panel", UI.block_style(color, P.CORAL_EDGE if color == P.CORAL else P.EDGE_SOFT, P.RADIUS_PILL, P.EDGE_CARD))
		dots.add_child(bead)
	content.add_child(dots)
	var done := SaveManager.is_daily_complete_today()
	var play := UI.button("DONE TODAY ✓" if done else "PLAY TODAY", &"PrimaryButton", Callable(self, "_play_daily"), Vector2(0, 112))
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(play)
	content.add_child(UI.meta("Next puzzle in %s · Daily seeds use UTC" % _until_midnight_utc()))
	var stats := SaveManager.player_stats()
	content.add_child(_stat_card(str(stats.get("daily_clears", 0)), "Daily puzzles played", P.SKY, P.SKY_EDGE))


func _play_daily() -> void:
	SaveManager.pending_launch_mode = "daily_arrow_hunt"
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")


func _open_level_map() -> void:
	var content := _build_page("Level map")
	var unlocked := int(_progress.get("arrow_hunt_unlocked_level", 0))
	var stars: Array = _progress.get("arrow_hunt_stars", [])
	var banner := _colored_info_card("Arrow Hunt", "Level %d of %d unlocked" % [mini(unlocked + 1, SaveManager.ARROW_HUNT_LEVEL_COUNT), SaveManager.ARROW_HUNT_LEVEL_COUNT], P.SKY, P.SKY_EDGE)
	content.add_child(banner)
	var grid: GridContainer = null
	var current_tile: Control = null
	for index in SaveManager.ARROW_HUNT_LEVEL_COUNT:
		# The campaign is 5 worlds of 20; each world gets a heading and its own grid.
		if grid == null or index % LEVELS_PER_WORLD == 0:
			var world := index / LEVELS_PER_WORLD
			var world_row := HBoxContainer.new()
			world_row.name = "World%dRow" % (world + 1)
			var world_heading := UI.heading("World %d" % (world + 1), P.SIZE_H2, P.INK)
			world_heading.name = "World%dHeading" % (world + 1)
			world_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			world_row.add_child(world_heading)
			var world_stars := 0
			for star_index in range(world * LEVELS_PER_WORLD, mini((world + 1) * LEVELS_PER_WORLD, stars.size())):
				world_stars += int(stars[star_index])
			var world_total := UI.heading("★ %d / %d" % [world_stars, LEVELS_PER_WORLD * 3], P.SIZE_META, P.STAR_EMPTY if world_stars == 0 else P.STAR)
			world_total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			world_row.add_child(world_total)
			content.add_child(world_row)
			_world_headings.append(world_row)
			grid = GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 14)
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			content.add_child(grid)
		# Every campaign level is a cube; the size comes from the campaign pack
		# entry, so the map never builds a level.
		var cube_size := ARROW_GENERATOR.campaign_cube_size(index)
		var is_locked := index > unlocked
		var is_current := index == unlocked
		var kind: StringName = &"TileLocked" if is_locked else (&"TileCurrent" if is_current else &"Tile")
		var tile := UI.button("", kind, Callable(self, "_start_arrow_level").bind(index), Vector2(0, maxf(P.TOUCH_TARGET, 150.0 * _ui_scale())))
		tile.disabled = is_locked
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cell := VBoxContainer.new()
		cell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 0)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := UI.heading(str(index + 1), P.SIZE_H1, Color.WHITE if is_current else (P.MUTED if is_locked else P.INK))
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(number)
		var star_count := int(stars[index]) if index < stars.size() else 0
		if not is_locked:
			var rating := UI.heading("★".repeat(star_count) + "☆".repeat(3 - star_count), roundi(P.SIZE_META * 0.9), Color.WHITE if is_current else (P.STAR if star_count > 0 else P.STAR_EMPTY))
			rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rating.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(rating)
		# Cube size is a quiet hint of difficulty, not the tile's headline.
		var size_label := UI.heading("%d×%d" % [cube_size, cube_size], roundi(P.SIZE_META * 0.8), Color(Color.WHITE, 0.85) if is_current else P.MUTED)
		size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		size_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(size_label)
		tile.add_child(cell)
		if is_current:
			current_tile = tile
		tile.accessibility_name = ("Locked level %d" % (index + 1) if is_locked else "Level %d, %d by %d cube, %d stars" % [index + 1, cube_size, cube_size, star_count])
		grid.add_child(tile)
	_build_world_selector(unlocked)
	if current_tile != null:
		_scroll_page_to.call_deferred(current_tile)


## A compact, always-visible row of world buttons; tapping one jumps the map
## to that world's heading, and the highlight follows the scroll position.
func _build_world_selector(unlocked: int) -> void:
	var world_count := ceili(float(SaveManager.ARROW_HUNT_LEVEL_COUNT) / LEVELS_PER_WORLD)
	var track := PanelContainer.new()
	var track_style := UI.card_style(P.SURFACE_SUNK, P.EDGE_SOFT, P.RADIUS_PILL, false)
	track_style.content_margin_left = 20
	track_style.content_margin_right = 6
	track_style.content_margin_top = 6
	track_style.content_margin_bottom = 6
	track.add_theme_stylebox_override("panel", track_style)
	track.name = "WorldSelector"
	track.z_index = 5
	track.anchor_left = 0.04
	track.anchor_right = 0.96
	track.anchor_bottom = 0.0
	var row := HBoxContainer.new()
	row.name = "WorldButtons"
	row.add_theme_constant_override("separation", 8)
	track.add_child(row)
	var label := UI.heading("World", P.SIZE_META, P.MUTED)
	label.name = "WorldSelectorLabel"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	for world in world_count:
		var reached := world * LEVELS_PER_WORLD <= unlocked
		var button := UI.button(str(world + 1), &"Tile" if reached else &"TileLocked", Callable(self, "_jump_to_world").bind(world), Vector2(0, P.TOUCH_TARGET))
		button.name = "World%dButton" % (world + 1)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_meta("world_reached", reached)
		button.accessibility_name = "World %d, levels %d to %d%s" % [world + 1, world * LEVELS_PER_WORLD + 1, mini((world + 1) * LEVELS_PER_WORLD, SaveManager.ARROW_HUNT_LEVEL_COUNT), "" if reached else ", locked"]
		row.add_child(button)
		_world_buttons.append(button)
	_page.add_child(track)
	_world_selector = track
	var scroll := _page.find_child("PageScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.get_v_scroll_bar().value_changed.connect(func(_value: float) -> void: _update_world_selector())
	_on_viewport_changed()
	_set_world_active(mini(unlocked, SaveManager.ARROW_HUNT_LEVEL_COUNT - 1) / LEVELS_PER_WORLD)


func _jump_to_world(world: int) -> void:
	if _page == null or world < 0 or world >= _world_headings.size():
		return
	var scroll := _page.find_child("PageScroll", true, false) as ScrollContainer
	var heading := _world_headings[world]
	if scroll == null or not is_instance_valid(heading):
		return
	var target := maxi(0, roundi(heading.get_global_rect().position.y - scroll.get_global_rect().position.y + scroll.scroll_vertical - 6.0))
	_set_world_active(world)
	if _reduced_motion:
		scroll.scroll_vertical = target
	else:
		scroll.create_tween().tween_property(scroll, "scroll_vertical", target, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _update_world_selector() -> void:
	if _page == null or _world_headings.is_empty():
		return
	var scroll := _page.find_child("PageScroll", true, false) as ScrollContainer
	if scroll == null:
		return
	# Rows are direct children of the scroll content, so their local y is
	# independent of when the container re-lays out after a scroll change.
	var line := float(scroll.scroll_vertical) + scroll.size.y * 0.3
	var active := 0
	for world in _world_headings.size():
		if _world_headings[world].position.y <= line:
			active = world
	_set_world_active(active)


func _set_world_active(world: int) -> void:
	if world == _world_active:
		return
	_world_active = world
	for index in _world_buttons.size():
		var button := _world_buttons[index]
		if index == world:
			button.theme_type_variation = &"TileCurrent"
		else:
			button.theme_type_variation = &"Tile" if bool(button.get_meta("world_reached", false)) else &"TileLocked"


## Brings the current level into view; earlier levels stay a swipe away for replays.
func _scroll_page_to(target: Control) -> void:
	await get_tree().process_frame
	if _page == null or not is_instance_valid(target):
		return
	var scroll := _page.find_child("PageScroll", true, false) as ScrollContainer
	if scroll != null:
		var offset := target.get_global_rect().position.y - scroll.get_global_rect().position.y + scroll.scroll_vertical
		scroll.scroll_vertical = maxi(0, roundi(offset - scroll.size.y * 0.3))
		await get_tree().process_frame
		_update_world_selector()


func _start_arrow_level(index: int) -> void:
	SaveManager.pending_arrow_hunt_level = index
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")


func _open_classic() -> void:
	_chapter_index = clampi(int(_progress.get("current_level", 0)) / 25, 0, 3)
	_build_classic_page()


func _build_classic_page() -> void:
	var content := _build_page("Classic")
	var highest := int(_progress.get("highest_unlocked", 0))
	var current := int(_progress.get("current_level", 0))
	content.add_child(UI.meta("%d / %d levels open" % [highest + 1, LevelCatalog.get_level_count()]))
	var tabs := GridContainer.new()
	tabs.columns = 4
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	for index in 4:
		var kind: StringName = &"TileCurrent" if index == _chapter_index else &"SecondaryButton"
		var tab := UI.button(CHAPTERS[index], kind, Callable(self, "_select_chapter").bind(index), Vector2(0, P.TOUCH_TARGET))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
	var first_level := _chapter_index * 25
	for index in range(first_level, mini(first_level + 25, LevelCatalog.get_level_count())):
		var locked := index > highest
		var active := index == current
		var kind: StringName = &"TileLocked" if locked else (&"TileCurrent" if active else &"Tile")
		var level_button := UI.button(str(index + 1), kind, Callable(self, "_start_classic_level").bind(index), Vector2(0, maxf(P.TOUCH_TARGET, 104.0 * _ui_scale())))
		level_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		level_button.disabled = locked
		level_button.accessibility_name = "Locked level %d" % (index + 1) if locked else "Play level %d" % (index + 1)
		grid.add_child(level_button)


func _select_chapter(index: int) -> void:
	_chapter_index = index
	_build_classic_page()


func _start_classic_level(index: int) -> void:
	SaveManager.pending_campaign_level = index
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _open_journal() -> void:
	var content := _build_page("Journal")
	var stats := SaveManager.player_stats()
	var metrics := GridContainer.new()
	metrics.columns = 2
	metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics.add_theme_constant_override("h_separation", 16)
	metrics.add_theme_constant_override("v_separation", 16)
	content.add_child(metrics)
	metrics.add_child(_metric_tile(str(_progress.get("arrow_hunt_total_stars", 0)), "Arrow Hunt stars", P.CORAL, Color.WHITE))
	metrics.add_child(_metric_tile(str(stats.get("unique_campaign_clears", 0)), "Classic levels cleared", P.BUTTER, P.INK))
	metrics.add_child(_metric_tile(str(stats.get("daily_streak", 0)), "Daily streak", P.MINT, P.INK))
	metrics.add_child(_metric_tile(str(stats.get("daily_arrows_removed", 0)), "Daily arrows removed", P.SKY, P.INK))
	content.add_child(UI.heading("Modes", P.SIZE_H2))
	var arrow_unlocked := int(_progress.get("arrow_hunt_unlocked_level", 0)) + 1
	content.add_child(_progress_card("Arrow Hunt", arrow_unlocked, SaveManager.ARROW_HUNT_LEVEL_COUNT, P.CORAL))
	content.add_child(_progress_card("Classic", int(stats.get("unique_campaign_clears", 0)), LevelCatalog.get_level_count(), P.MINT))
	content.add_child(_progress_card("Daily", int(stats.get("daily_clears", 0)), 30, P.SKY))
	content.add_child(UI.heading("Milestones", P.SIZE_H2))
	var unlocked_ids: Array = stats.get("achievements", [])
	for achievement in PLAYER_RECORDS.ACHIEVEMENTS:
		var unlocked := unlocked_ids.has(str(achievement.id))
		var line := HBoxContainer.new()
		line.add_child(UI.heading("◆" if unlocked else "○", P.SIZE_H2, P.STAR if unlocked else P.MUTED))
		var label := VBoxContainer.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_child(UI.heading(str(achievement.title), P.SIZE_META))
		label.add_child(UI.meta(str(achievement.description) if unlocked else "Locked"))
		line.add_child(label)
		content.add_child(_wrap_card(line))
	if int(stats.get("total_clears", 0)) == 0 and int(stats.get("daily_clears", 0)) == 0:
		content.add_child(UI.meta("Your journal begins with your first clear. Progress stays on this device."))


func _metric_tile(value: String, caption: String, fill: Color, text_color: Color) -> PanelContainer:
	var tile := UI.panel(fill, _edge_for(fill), P.RADIUS_CARD, false)
	tile.custom_minimum_size = Vector2(0, 150)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(UI.heading(value, P.SIZE_H1, text_color))
	column.add_child(UI.meta(caption))
	tile.add_child(column)
	return tile


func _progress_card(title: String, value: int, total: int, fill: Color) -> PanelContainer:
	var card := UI.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_child(UI.heading(title, P.SIZE_H2))
	var count := UI.meta("%d / %d" % [mini(value, total), total])
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(count)
	column.add_child(row)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = maxi(1, total)
	bar.value = clampi(value, 0, total)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 28
	bar.add_theme_stylebox_override("background", UI.track_style(P.SURFACE_SUNK))
	bar.add_theme_stylebox_override("fill", UI.track_style(fill))
	column.add_child(bar)
	card.add_child(column)
	return card


func _open_skins() -> void:
	var content := _build_page("Skins")
	var preview_card := PanelContainer.new()
	preview_card.name = "SkinPreviewCard"
	preview_card.add_theme_stylebox_override("panel", UI.block_style(P.SURFACE, P.BORDER, P.RADIUS_CARD, P.EDGE_CARD))
	content.add_child(preview_card)
	var preview_stack := VBoxContainer.new()
	preview_stack.add_theme_constant_override("separation", 0)
	preview_card.add_child(preview_stack)
	preview_stack.add_child(_create_hero(_skin_selected, 420.0))
	var equipped := UI.heading("%s · equipped" % SKIN_NAMES[_skin_selected], P.SIZE_H2, P.INK)
	equipped.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_stack.add_child(equipped)
	var preview_gap := Control.new()
	preview_gap.custom_minimum_size = Vector2(0, 18)
	preview_stack.add_child(preview_gap)
	var grid := GridContainer.new()
	grid.name = "SkinGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
	var unlocks: Array[int] = SaveManager.ARROW_HUNT_SKIN_UNLOCKS
	for index in SKIN_NAMES.size():
		var locked := int(_progress.get("arrow_hunt_total_stars", 0)) < unlocks[index]
		var action := Callable(self, "_select_skin").bind(index)
		var card := UI.button("", &"Tile", action, Vector2(0, 176))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.disabled = locked
		var face_color := P.SURFACE_SUNK if locked else P.SURFACE
		var face := UI.block_style(face_color, P.BORDER if not locked else P.EDGE_SOFT, P.RADIUS_CARD, P.EDGE_CARD)
		card.add_theme_stylebox_override("normal", face)
		card.add_theme_stylebox_override("disabled", UI.block_style(P.SURFACE_SUNK, P.EDGE_SOFT, P.RADIUS_CARD, P.EDGE_CARD))
		var stack := VBoxContainer.new()
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.offset_left = 20.0 * _ui_scale()
		stack.offset_right = -20.0 * _ui_scale()
		stack.offset_top = 14.0 * _ui_scale()
		stack.offset_bottom = -18.0 * _ui_scale()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 6)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var swatches := HBoxContainer.new()
		swatches.alignment = BoxContainer.ALIGNMENT_CENTER
		swatches.add_theme_constant_override("separation", 6)
		var swatch_colors: Array[Color] = [P.BUTTER, P.MINT, P.CORAL]
		if index == 1:
			swatch_colors = [P.MINT, P.SKY, P.BUTTER]
		elif index == 2:
			swatch_colors = [P.CORAL_EDGE, P.CORAL, P.BUTTER]
		elif index == 3:
			swatch_colors = [P.BUTTER, P.BUTTER_EDGE, P.SKY]
		for swatch_color in swatch_colors:
			var swatch := PanelContainer.new()
			swatch.custom_minimum_size = Vector2(34, 30) * _ui_scale()
			swatch.add_theme_stylebox_override("panel", UI.block_style(swatch_color, _edge_for(swatch_color), P.RADIUS_SMALL, P.EDGE_CARD))
			swatches.add_child(swatch)
		stack.add_child(swatches)
		var name_label := UI.heading(SKIN_NAMES[index], P.SIZE_H2, P.MUTED if locked else P.INK)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(name_label)
		var note := "EQUIPPED" if index == _skin_selected else ("Needs ★ %d" % unlocks[index] if locked else "TAP TO EQUIP")
		var note_label := UI.meta(note)
		note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(note_label)
		card.add_child(stack)
		card.accessibility_name = "%s palette. %s" % [SKIN_NAMES[index], note]
		grid.add_child(card)
	# Tapping a card equips it, so there is no separate equip button.
	var hint := UI.meta("Earn stars in Arrow Hunt to unlock more skins.")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)


func _select_skin(index: int) -> void:
	if SaveManager.set_arrow_hunt_skin(index):
		_skin_selected = index
		_progress = SaveManager.load_progress()
		_open_skins()


func _open_settings() -> void:
	var content := _build_page("Settings")
	content.add_child(UI.heading("Sound", P.SIZE_H2))
	var volume_card := UI.panel()
	var volume_column := VBoxContainer.new()
	var volume_header := HBoxContainer.new()
	var volume_title := UI.heading("Master volume", P.SIZE_META)
	volume_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_header.add_child(volume_title)
	var volume_value := UI.meta("%d%%" % roundi(float(_progress.get("master_volume", SaveManager.DEFAULT_MASTER_VOLUME)) * 100.0))
	volume_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume_header.add_child(volume_value)
	volume_column.add_child(volume_header)
	var volume := HSlider.new()
	volume.min_value = 0
	volume.max_value = 100
	volume.step = 1
	volume.value = float(_progress.get("master_volume", SaveManager.DEFAULT_MASTER_VOLUME)) * 100.0
	volume.custom_minimum_size = Vector2(0, P.LARGE_TOUCH_TARGET)
	var slider_track := StyleBoxFlat.new()
	slider_track.bg_color = P.SURFACE_SUNK
	slider_track.set_corner_radius_all(12)
	slider_track.content_margin_top = 6
	slider_track.content_margin_bottom = 6
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = P.CORAL
	slider_fill.set_corner_radius_all(12)
	slider_fill.content_margin_top = 6
	slider_fill.content_margin_bottom = 6
	volume.add_theme_stylebox_override("slider", slider_track)
	volume.add_theme_stylebox_override("grabber_area", slider_fill)
	volume.add_theme_stylebox_override("grabber_area_highlight", UI.block_style(P.CORAL_EDGE, P.CORAL_EDGE, 12, 0))
	volume.add_theme_constant_override("grabber_offset", 4)
	volume.value_changed.connect(func(value: float) -> void:
		SaveManager.save_setting(SaveManager.KEY_MASTER_VOLUME, value / 100.0)
		volume_value.text = "%d%%" % roundi(value)
	)
	volume_column.add_child(volume)
	volume_card.add_child(volume_column)
	content.add_child(volume_card)
	content.add_child(UI.heading("Feel", P.SIZE_H2))
	_add_toggle_card(content, "Sound effects", "sound_enabled", true)
	_add_toggle_card(content, "Haptics", "haptics_enabled", true)
	content.add_child(UI.heading("Accessibility", P.SIZE_H2))
	_add_toggle_card(content, "High-contrast Classic palette", "high_contrast_palette_enabled", false)
	_add_toggle_card(content, "Larger text", "large_text_enabled", false)
	_add_toggle_card(content, "Reduce motion", "reduced_motion_enabled", false)
	_add_assist_toggle_card(content)
	if _playtest_enabled():
		content.add_child(UI.heading("Testing", P.SIZE_H2))
		var playtest := UI.button("Playtest · %d / %d played" % [PLAYTEST_LOG.played_count(), LEVEL_PACK.level_count()], &"SecondaryButton", Callable(self, "_open_playtest"), Vector2(0, P.LARGE_TOUCH_TARGET))
		playtest.name = "PlaytestButton"
		playtest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(playtest)
	content.add_child(UI.heading("About", P.SIZE_H2))
	var privacy_url := str(ProjectSettings.get_setting("application/config/privacy_policy_url", "")).strip_edges()
	if privacy_url.begins_with("https://"):
		var privacy := UI.button("Privacy policy", &"SecondaryButton", Callable(self, "_open_privacy_policy"), Vector2(0, P.LARGE_TOUCH_TARGET))
		privacy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(privacy)
	var version := _export_version()
	content.add_child(UI.meta("Version %s" % version))


func _add_toggle_card(parent: Control, label: String, key: String, default_value: bool) -> void:
	var card := UI.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	var label_control := UI.heading(label, P.SIZE_META)
	label_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label_control)
	var toggle := UI.button("", &"SecondaryButton", Callable(), Vector2(132, P.TOUCH_TARGET))
	toggle.accessibility_name = label
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	var state := bool(_progress.get(key, default_value))
	toggle.text = "On" if state else "Off"
	var fill := P.MINT if state else P.SURFACE_SUNK
	var edge := P.MINT_EDGE if state else P.EDGE_SOFT
	toggle.add_theme_stylebox_override("normal", UI.block_style(fill, edge, P.RADIUS_PILL, P.EDGE_BUTTON))
	toggle.add_theme_stylebox_override("hover", UI.block_style(fill.lightened(0.04), edge, P.RADIUS_PILL, P.EDGE_BUTTON))
	toggle.pressed.connect(func() -> void:
		SaveManager.save_setting(key, not state)
		_progress = SaveManager.load_progress()
		_open_settings()
	)
	row.add_child(toggle)
	card.add_child(row)
	parent.add_child(card)


func _add_assist_toggle_card(parent: Control) -> void:
	var card := UI.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	var label_control := UI.heading("Assist: remove an arrow", P.SIZE_META)
	label_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label_control)
	var toggle := UI.button("", &"SecondaryButton", Callable(), Vector2(132, P.TOUCH_TARGET))
	toggle.accessibility_name = "Assist: remove an arrow"
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	var enabled := HomeMenu.is_assist_remove_arrow_enabled()
	toggle.text = "On" if enabled else "Off"
	var fill := P.MINT if enabled else P.SURFACE_SUNK
	var edge := P.MINT_EDGE if enabled else P.EDGE_SOFT
	toggle.add_theme_stylebox_override("normal", UI.block_style(fill, edge, P.RADIUS_PILL, P.EDGE_BUTTON))
	toggle.add_theme_stylebox_override("hover", UI.block_style(fill.lightened(0.04), edge, P.RADIUS_PILL, P.EDGE_BUTTON))
	toggle.pressed.connect(func() -> void:
		HomeMenu.set_assist_remove_arrow_enabled(not HomeMenu.is_assist_remove_arrow_enabled())
		_open_settings()
	)
	row.add_child(toggle)
	card.add_child(row)
	parent.add_child(card)


## The Playtest page exists only in debug builds (the editor and the debug APK
## you hand to testers) while application/config/playtest_enabled is true.
## A release export never shows it: OS.is_debug_build() is false there, and
## scripts/release/export_release.py also strips the setting and the pack from
## the staged copy. scripts/release/preflight.py checks all three.
static func _playtest_enabled() -> bool:
	return OS.is_debug_build() \
		and bool(ProjectSettings.get_setting("application/config/playtest_enabled", false)) \
		and LEVEL_PACK.level_count() > 0


func _open_playtest() -> void:
	var content := _build_page("Playtest")
	var intro := UI.meta("Play levels 1 to 10 in order. After each one, tap how hard it felt. When you're done, tap Copy results and send the text to the developer. Nothing here changes your stars.")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(intro)
	for index in LEVEL_PACK.level_count():
		content.add_child(_playtest_card(index))
	var copy := UI.button("Copy results", &"PrimaryButton", Callable(self, "_copy_playtest_results"), Vector2(0, P.LARGE_TOUCH_TARGET))
	copy.name = "CopyPlaytestResults"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(copy)
	var reset := UI.button("Reset results", &"SecondaryButton", Callable(self, "_reset_playtest_results"), Vector2(0, P.TOUCH_TARGET))
	reset.name = "ResetPlaytestResults"
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(reset)


func _playtest_card(index: int) -> PanelContainer:
	var info := LEVEL_PACK.entry(index)
	var entry := PLAYTEST_LOG.summary(index)
	var played := int(entry.tries) > 0
	var card := UI.panel(P.MINT if int(entry.clears) > 0 else P.SURFACE, P.MINT_EDGE if int(entry.clears) > 0 else P.EDGE_SOFT, P.RADIUS_CARD, true)
	card.name = "PlaytestLevel%d" % (index + 1)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var title := UI.heading("Level %d · %d×%d · %d arrows" % [index + 1, int(info.get("cube_size", 0)), int(info.get("cube_size", 0)), int(info.get("arrow_count", 0))], P.SIZE_META, P.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(title)
	var play := UI.button("Play" if not played else "Replay", &"PrimaryButton" if not played else &"SecondaryButton", Callable(self, "_start_playtest_level").bind(index), Vector2(150, P.TOUCH_TARGET))
	play.accessibility_name = "Play playtest level %d" % (index + 1)
	top.add_child(play)
	column.add_child(top)
	var status := "Not played yet"
	if played:
		status = ("Cleared · %d★ best" % int(entry.best_stars)) if int(entry.clears) > 0 else "Not cleared yet"
		status += " · %d tries · %d hints" % [int(entry.tries), int(entry.hints)]
	column.add_child(UI.meta(status))
	if played:
		var rating_row := HBoxContainer.new()
		rating_row.add_theme_constant_override("separation", 8)
		rating_row.add_child(UI.meta("Felt"))
		for value in range(1, 6):
			var chosen := int(entry.rating) == value
			var chip := UI.button(str(value), &"SecondaryButton", Callable(self, "_rate_playtest_level").bind(index, value), Vector2(P.TOUCH_TARGET, P.TOUCH_TARGET))
			chip.accessibility_name = "Level %d felt %s" % [index + 1, RATING_WORDS[value]]
			if chosen:
				chip.add_theme_stylebox_override("normal", UI.block_style(P.BUTTER, P.BUTTER_EDGE, P.RADIUS_PILL, P.EDGE_BUTTON))
			rating_row.add_child(chip)
		var word := UI.meta(RATING_WORDS[int(entry.rating)] if int(entry.rating) > 0 else "1 easy · 5 too hard")
		rating_row.add_child(word)
		column.add_child(rating_row)
	card.add_child(column)
	return card


func _start_playtest_level(index: int) -> void:
	SaveManager.pending_launch_mode = "playtest"
	SaveManager.pending_arrow_hunt_level = index
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")


func _rate_playtest_level(index: int, value: int) -> void:
	PLAYTEST_LOG.set_rating(index, value)
	_open_playtest()


func _copy_playtest_results() -> void:
	DisplayServer.clipboard_set(PLAYTEST_LOG.results_text(_export_version()))
	var copy := find_child("CopyPlaytestResults", true, false) as Button
	if copy != null:
		copy.text = "Copied ✓"


func _reset_playtest_results() -> void:
	PLAYTEST_LOG.reset()
	_open_playtest()


func _open_privacy_policy() -> void:
	var url := str(ProjectSettings.get_setting("application/config/privacy_policy_url", "")).strip_edges()
	if url.begins_with("https://"):
		OS.shell_open(url)


func _export_version() -> String:
	var config := ConfigFile.new()
	if config.load("res://export_presets.cfg") == OK:
		for section in config.get_sections():
			if section.begins_with("preset.") and not section.ends_with(".options") and str(config.get_value(section, "platform", "")) == "Android":
				var version: Variant = config.get_value(section + ".options", "version/name", "")
				if not str(version).is_empty():
					return str(version)
	return "Development"


func _colored_info_card(title: String, detail: String, fill: Color, edge: Color) -> PanelContainer:
	var card := UI.panel(fill, edge, P.RADIUS_CARD, true)
	var column := VBoxContainer.new()
	column.add_child(UI.heading(title, P.SIZE_H2, P.INK))
	column.add_child(UI.meta(detail))
	card.add_child(column)
	return card


func _stat_card(value: String, caption: String, fill: Color, edge: Color) -> PanelContainer:
	var card := UI.panel(fill, edge, P.RADIUS_CARD, true)
	card.name = "DailyPuzzlesPlayedStat"
	card.custom_minimum_size.y = 136.0 * _ui_scale()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var value_label := UI.heading(value, P.SIZE_H1, P.INK)
	value_label.name = "StatValue"
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var caption_label := UI.meta(caption)
	caption_label.name = "StatCaption"
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(value_label)
	column.add_child(caption_label)
	card.add_child(column)
	return card


func _wrap_card(child: Control) -> PanelContainer:
	var card := UI.panel()
	card.add_child(child)
	return card


func _edge_for(color: Color) -> Color:
	if color == P.CORAL: return P.CORAL_EDGE
	if color == P.MINT: return P.MINT_EDGE
	if color == P.BUTTER: return P.BUTTER_EDGE
	if color == P.SKY: return P.SKY_EDGE
	return P.BORDER


func _until_midnight_utc() -> String:
	var now := int(Time.get_unix_time_from_system())
	var seconds_left := posmod(86400 - posmod(now, 86400), 86400)
	return "%dh %02dm" % [int(seconds_left / 3600), int((seconds_left % 3600) / 60)]


func _open_arrow_hunt() -> void:
	SaveManager.pending_arrow_hunt_level = -1
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")


func _on_viewport_changed() -> void:
	if _header == null or _home_scroll == null:
		return
	var size := get_viewport().get_visible_rect().size
	UI.apply_scale(self, _ui_scale())
	if _home_cards != null:
		_home_cards.columns = 2 if size.x >= 560.0 else 1
	var safe := TOUCH_METRICS.safe_area_insets(get_viewport())
	_header.offset_top = safe.y
	_header.offset_right = -safe.z
	_home_scroll.offset_left = maxf(0, safe.x)
	_home_scroll.offset_right = -maxf(0, safe.z)
	_home_scroll.offset_top = maxf(size.y * 0.105, safe.y + P.TOUCH_TARGET + 8)
	_home_scroll.offset_bottom = -maxf(0, safe.w)
	_home_content.add_theme_constant_override("separation", 10 if size.y < 760 else 14)
	_home_content.custom_minimum_size.y = maxf(0.0, size.y - _home_scroll.offset_top - maxf(0, safe.w) - 28.0)
	if _page != null:
		var page_scroll := _page.find_child("PageScroll", true, false) as ScrollContainer
		if page_scroll != null:
			page_scroll.anchor_top = 0.0
			page_scroll.offset_left = maxf(0, safe.x)
			page_scroll.offset_right = -maxf(0, safe.z)
			page_scroll.offset_top = maxf(size.y * 0.105, safe.y + P.TOUCH_TARGET + 8)
			page_scroll.offset_bottom = -maxf(0, safe.w)
			if _world_selector != null:
				var bar_height := maxf(P.TOUCH_TARGET, 72.0 * _ui_scale()) + 12.0 + float(P.EDGE_CARD)
				for button in _world_buttons:
					button.custom_minimum_size.y = bar_height - 12.0 - float(P.EDGE_CARD)
				_world_selector.offset_left = maxf(0, safe.x)
				_world_selector.offset_right = -maxf(0, safe.z)
				_world_selector.offset_top = page_scroll.offset_top
				_world_selector.offset_bottom = page_scroll.offset_top + bar_height
				page_scroll.offset_top += bar_height + 14.0
			UI.apply_scale(_page, _ui_scale())


func _ui_scale() -> float:
	return clampf(get_viewport().get_visible_rect().size.x / 720.0, 0.5, 2.0)


func _apply_page_scale() -> void:
	if _page != null:
		UI.apply_scale(_page, _ui_scale())
