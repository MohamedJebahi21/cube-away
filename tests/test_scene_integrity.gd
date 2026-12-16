extends SceneTree
## Structural guardrail for the whole project.
##
##   godot --headless --path . --script res://tests/test_scene_integrity.gd
##
## 1. Every .gd and .tscn under scripts/, scenes(), and tests() must load.
## 2. The three entry scenes must lay out inside the viewport at phone, tablet
##    and landscape sizes, with every visible button on screen and tappable.
##
## This catches the class of failure the unit suite cannot see: a parse error in
## an untouched-at-runtime helper, or a HUD control pushed off a narrow screen.

const SCENES: Array[String] = [
	"res://scenes/home_menu.tscn",
	"res://scenes/main.tscn",
	"res://scenes/arrow_hunt.tscn",
]
const VIEWPORTS: Array[Vector2i] = [
	Vector2i(360, 640),
	Vector2i(720, 1280),
	Vector2i(1080, 2400),
	Vector2i(1440, 3200),
	Vector2i(1280, 720),
]
const CONTENT_DIRECTORIES: Array[String] = [
	"res://scripts", "res://scenes", "res://tests",
]
const ARROW_HUNT_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const P := preload("res://ui/theme/palette.gd")
const MIN_BUTTON_SIDE := 32.0
const EDGE_TOLERANCE := 1.0
const SaveFixture = preload("res://tests/test_support.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	if SaveFixture.configure("scene-integrity").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	_check_loadable_files()
	for scene_path in SCENES:
		for size in VIEWPORTS:
			await _check_layout(scene_path, size)
	await _check_daily_arrow_hunt_route()
	SaveFixture.cleanup()
	print("")
	if _failures.is_empty():
		print("RESULT: scene integrity and layout checks passed")
		quit(0)
		return
	print("RESULT: %d scene integrity failure(s)" % _failures.size())
	for failure in _failures:
		print("  - ", failure)
	quit(1)


func _check_loadable_files() -> void:
	var paths: Array[String] = []
	for directory in CONTENT_DIRECTORIES:
		_collect(directory, ".gd", paths)
		_collect(directory, ".tscn", paths)
	paths.sort()
	# Generated capture helpers may reference artifact paths that only exist on a
	# workstation; they are diagnostics, not project content.
	var loaded := 0
	for path in paths:
		if path.ends_with("tests/capture_layouts.gd"):
			continue
		if ResourceLoader.load(path) == null:
			_fail("could not load %s" % path)
		else:
			loaded += 1
	print("  loaded %d scripts/scenes" % loaded)


func _collect(directory: String, suffix: String, out: Array[String]) -> void:
	var dir := DirAccess.open(directory)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full := directory.path_join(entry)
			if dir.current_is_dir():
				_collect(full, suffix, out)
			elif entry.ends_with(suffix):
				out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


func _check_layout(scene_path: String, size: Vector2i) -> void:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		_fail("%s did not load as a PackedScene" % scene_path)
		return
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var instance: Node = packed.instantiate()
	viewport.add_child(instance)
	for frame in 6:
		await process_frame
	_check_buttons(scene_path, size, instance)
	if scene_path == "res://scenes/home_menu.tscn" and size == Vector2i(720, 1280):
		_check_main_menu_order(instance)
	if scene_path == "res://scenes/home_menu.tscn" and size in [Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1440, 3200)]:
		await _check_home_pages(instance, size)
	if scene_path == "res://scenes/main.tscn" and size == Vector2i(720, 1280):
		_check(instance.find_child("MultiFaceModeButton", true, false) == null, "6-SIDE demo entry point is absent from the player HUD")
	if scene_path == "res://scenes/main.tscn" and size in [Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1440, 3200)]:
		await _check_campaign_overlays(instance, size)
	if scene_path == "res://scenes/arrow_hunt.tscn" and size == Vector2i(720, 1280):
		_check_arrow_hunt_tutorial(instance)
	if scene_path == "res://scenes/arrow_hunt.tscn" and size in [Vector2i(360, 640), Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1440, 3200)]:
		await _check_arrow_hunt_overlays(instance, size)
	viewport.queue_free()
	await process_frame


func _check_campaign_overlays(scene_root: Node, size: Vector2i) -> void:
	var hud := scene_root.get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		_fail("campaign HUD is available for overlay layout checks")
		return
	hud.call("show_level_select", 12, 5)
	await process_frame
	_check_overlay_panel_inside_viewport("level selector", size, hud.get("_level_select_panel") as Control)
	_check_buttons("level selector", size, scene_root)
	hud.call("close_level_select")
	hud.call("show_journal", 0, SaveManager.player_stats(), false)
	await process_frame
	_check_overlay_panel_inside_viewport("player journal", size, hud.get("_journal_panel") as Control)
	_check_buttons("player journal", size, scene_root)
	hud.call("hide_journal")


func _check_overlay_panel_inside_viewport(label: String, size: Vector2i, panel: Control) -> void:
	if panel == null:
		_fail("%s @%dx%d: panel exists" % [label, size.x, size.y])
		return
	var rect := panel.get_global_rect()
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	_check(screen.encloses(rect), "%s panel stays in viewport at %dx%d" % [label, size.x, size.y])


func _check_arrow_hunt_tutorial(scene_root: Node) -> void:
	var hud := scene_root.get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		_fail("Arrow Hunt scene has no ArrowHuntHUD")
		return
	hud.call("show_first_run_tutorial")
	_check(bool(hud.get("_tutorial_overlay").visible), "first-run Arrow Hunt tutorial is modal")
	var expected_topics: Array[String] = ["Rotate the shape", "Tap an arrow with a clear path", "Clear the blocker"]
	for topic in expected_topics:
		_check(str(hud.get("_tutorial_title").text) == topic, "tutorial teaches %s" % topic.to_lower())
		(hud.get("_tutorial_button") as Button).pressed.emit()
	_check(bool(SaveManager.load_progress().get("arrow_hunt_tutorial_completed", false)), "finishing the Arrow Hunt tutorial saves its own completion state")
	hud.call("show_arrow_type_intro", SurfaceArrow.ArrowType.WRAP)
	_check(bool(hud.call("is_type_intro_visible")), "wrap arrow introduction opens as a modal")
	_check(str(hud.get("_type_intro_body").text).contains("adjacent face"), "wrap arrow introduction explains its edge transfer")
	hud.call("dismiss_type_intro")
	_check(not bool(hud.call("is_type_intro_visible")), "arrow type introduction can be dismissed")


func _check_arrow_hunt_overlays(scene_root: Node, size: Vector2i) -> void:
	var hud := scene_root.get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return
	var assist_clear := hud.get("_assist_clear_action") as Control
	var bottom_actions := hud.get("_bottom_actions") as HBoxContainer
	var hud_root := hud.get_node_or_null("SoftToyArrowHuntHUD") as Control
	hud.call("set_assist_clear_enabled", false)
	_check(assist_clear != null and not assist_clear.visible and assist_clear.get_parent() == hud_root and bottom_actions != null and bottom_actions.get_child_count() == 2, "disabled Arrow Hunt assist is retained outside the action row without an empty slot")
	hud.call("set_assist_clear_enabled", true)
	_check(assist_clear != null and assist_clear.visible and assist_clear.get_parent() == bottom_actions and bottom_actions.get_child_count() == 3, "Arrow Hunt free-arrow assist joins the action row when enabled")
	hud.call("set_assist_clear_enabled", false)
	_check(assist_clear != null and assist_clear.get_parent() == hud_root and bottom_actions != null and bottom_actions.get_child_count() == 2, "disabling Arrow Hunt assist restores the empty-slot-free action row")
	if size == Vector2i(720, 1280):
		var pause_button := hud.get_node_or_null("SoftToyArrowHuntHUD/PauseButton") as Button
		var hint_column := bottom_actions.get_node_or_null("HINTAction") as VBoxContainer if bottom_actions != null else null
		var reset_column := bottom_actions.get_node_or_null("ResetAction") as VBoxContainer if bottom_actions != null else null
		var hint_button := hint_column.get_node_or_null("ActionButton") as Button if hint_column != null else null
		var hint_caption := hint_column.get_child(1) as Label if hint_column != null and hint_column.get_child_count() > 1 else null
		var reset_caption := reset_column.get_child(1) as Label if reset_column != null and reset_column.get_child_count() > 1 else null
		_check(pause_button != null and pause_button.size.is_equal_approx(Vector2(104, 104)), "Arrow Hunt pause button is 104 px square")
		var hint_size := str(hint_button.size) if hint_button != null else "missing"
		var hint_font_size := hint_button.get_theme_font_size("font_size") if hint_button != null else -1
		_check(hint_button != null and hint_button.size.is_equal_approx(Vector2(104, 104)) and hint_font_size == 34, "Arrow Hunt round action buttons use 104 px buttons and 34 px icons (%s, %d)" % [hint_size, hint_font_size])
		_check(hint_caption != null and hint_caption.get_theme_font_size("font_size") == 22, "Arrow Hunt round action captions use 22 px labels")
		await process_frame
		var hint_center_x := hint_column.get_global_rect().get_center().x if hint_column != null else -1.0
		var reset_center_x := reset_column.get_global_rect().get_center().x if reset_column != null else -1.0
		var actions_center_x := bottom_actions.get_global_rect().get_center().x if bottom_actions != null else -1.0
		_check(reset_caption != null and reset_caption.text == "RESET" and reset_caption.get_line_count() == 1, "Reset view caption fits on one line")
		_check(absf((hint_center_x + reset_center_x) * 0.5 - actions_center_x) <= 1.0, "Hint and Reset view are centered as a pair when assist is hidden")
	var tutorial := hud.get("_tutorial_overlay") as Control
	if tutorial != null and tutorial.visible:
		hud.call("_skip_tutorial")
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var pause_overlay := hud.get("_pause_overlay") as Control
	hud.call("show_pause")
	for _frame in 4:
		await process_frame
	var pause_panel := pause_overlay.get_node_or_null("PausePanel") as Control
	_check(pause_panel != null and screen.encloses(pause_panel.get_global_rect()), "Arrow Hunt pause card fits viewport at %dx%d" % [size.x, size.y])
	_check_overlay_card_sizes("pause", size, pause_panel, false)
	_check_buttons("Arrow Hunt pause", size, scene_root)
	hud.call("handle_back_action")
	hud.call("set_mode_state", 3)
	hud.call("set_failed", 3, 20)
	for _frame in 4:
		await process_frame
	var fail_panel := hud.get_node_or_null("SoftToyArrowHuntHUD/FailOverlay/Panel") as Control
	_check(fail_panel != null and screen.encloses(fail_panel.get_global_rect()), "Arrow Hunt failure card fits viewport at %dx%d" % [size.x, size.y])
	_check_overlay_card_sizes("failure", size, fail_panel, false)
	var retry_button := fail_panel.find_child("TryAgain", true, false) as Button if fail_panel != null else null
	var fail_home_button := fail_panel.find_child("FailHomeButton", true, false) as Button if fail_panel != null else null
	_check(retry_button != null and fail_home_button != null, "out-of-stars card offers Try again and Home at %dx%d" % [size.x, size.y])
	_check(fail_panel != null and fail_panel.find_child("FinishZen", true, false) == null, "out-of-stars card has no second-mode button")
	if retry_button != null and fail_home_button != null:
		_check(fail_home_button.global_position.y >= retry_button.global_position.y + retry_button.size.y, "Home sits below Try again at %dx%d" % [size.x, size.y])
	_check_buttons("Arrow Hunt failure", size, scene_root)
	hud.call("handle_back_action")
	hud.call("set_completion", 2, 12, false, 0, 15, 2, true)
	hud.call("set_level", 26, 52, 0, 27, 53, false, "", "Pyramid", 1)
	for _frame in 4:
		await process_frame
	var complete_panel := hud.get("_complete_panel") as Control
	_check(complete_panel != null and screen.encloses(complete_panel.get_global_rect()), "Arrow Hunt completion card fits viewport at %dx%d" % [size.x, size.y])
	_check_overlay_card_sizes("completion", size, complete_panel, false)
	_check_buttons("Arrow Hunt completion", size, scene_root)
	hud.call("handle_back_action")
	hud.call("show_first_run_tutorial")
	for _frame in 4:
		await process_frame
	var tutorial_panel := hud.get("_tutorial_panel") as Control
	_check(tutorial_panel != null and screen.encloses(tutorial_panel.get_global_rect()), "Arrow Hunt tutorial card fits viewport at %dx%d" % [size.x, size.y])
	_check_overlay_card_sizes("tutorial", size, tutorial_panel, true)
	hud.call("_skip_tutorial")


func _check_overlay_card_sizes(label: String, size: Vector2i, panel: Control, bottom_anchored: bool) -> void:
	if panel == null or panel.get_child_count() == 0:
		return
	var content := panel.get_child(0) as Control
	var scale := clampf(minf(float(size.x) / 720.0, float(size.y) / 1280.0), 0.65, 2.0)
	var vertical_surplus := panel.size.y - content.get_combined_minimum_size().y
	_check(vertical_surplus >= 36.0 * scale and vertical_surplus <= 64.0 * scale, "Arrow Hunt %s card wraps its content without excess space at %dx%d (surplus %.1f, expected %.1f–%.1f)" % [label, size.x, size.y, vertical_surplus, 36.0 * scale, 64.0 * scale])
	var rect := panel.get_global_rect()
	if bottom_anchored:
		_check(absf(float(size.y) - rect.end.y) <= 36.0 * scale, "Arrow Hunt tutorial stays bottom-anchored at %dx%d" % [size.x, size.y])
	else:
		_check(absf(rect.get_center().y - float(size.y) * 0.5) <= 3.0, "Arrow Hunt %s card is vertically centered at %dx%d" % [label, size.x, size.y])


func _check_daily_arrow_hunt_route() -> void:
	SaveManager.pending_launch_mode = "daily_arrow_hunt"
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var scene := (load("res://scenes/arrow_hunt.tscn") as PackedScene).instantiate()
	viewport.add_child(scene)
	for frame in 6:
		await process_frame
	var level: ArrowHuntLevel = scene.get("_level")
	var hud := scene.get_node_or_null("HUD") as CanvasLayer
	var level_label := hud.get("_level_label") as Label if hud != null else null
	_check(bool(scene.get("_is_daily_run")), "daily menu launch selects the Arrow Hunt daily runtime path")
	_check(level != null and ArrowHuntGenerator._layout_signature(level) == ArrowHuntGenerator._layout_signature(ArrowHuntGenerator.build_daily_level(PlayerRecords.current_date_key())), "daily runtime plays today's UTC daily puzzle")
	_check(level_label != null and level_label.text.begins_with("Daily · "), "daily HUD identifies the UTC daily instead of a campaign level")
	if hud != null:
		_check(not bool(hud.get("_next_button").visible), "daily completion cannot advance campaign progression")
	viewport.queue_free()
	await process_frame


func _check_main_menu_order(scene_root: Node) -> void:
	var play_button := scene_root.find_child("PlayArrowHuntButton", true, false) as Button
	var daily_button := scene_root.find_child("DailyPuzzleButton", true, false) as Button
	var map_button := scene_root.find_child("ArrowHuntMapButton", true, false) as Button
	var classic_button := scene_root.find_child("NavClassicButton", true, false) as Button
	_check(play_button != null and play_button.text.begins_with("PLAY"), "one-tap Arrow Hunt play is the home screen's primary action")
	_check(daily_button != null and daily_button.accessibility_name.begins_with("Daily puzzle"), "daily puzzle is directly reachable from home")
	_check(map_button != null, "Arrow Hunt level map is reachable from home")
	_check(classic_button != null, "Classic campaign is reachable from home")
	for icon_name in ["SettingsButton", "NavClassicButton", "NavJournalButton", "NavSkinsButton"]:
		var icon_button := scene_root.find_child(icon_name, true, false) as Button
		_check(icon_button != null and icon_button.size.is_equal_approx(Vector2(P.ICON_BUTTON_SIDE, P.ICON_BUTTON_SIDE)), "home %s uses the 104 px round icon-button size" % icon_name)
		if icon_name.begins_with("Nav") and icon_button != null:
			var caption := icon_button.get_parent().get_child(1) as Label
			_check(icon_button.get_theme_font_size("font_size") == P.ICON_GLYPH_SIZE, "home %s uses the HUD-sized icon" % icon_name)
			_check(caption != null and caption.get_theme_font_size("font_size") == P.ICON_CAPTION_SIZE, "home %s uses the HUD-sized caption" % icon_name)


func _check_home_pages(scene_root: Node, size: Vector2i) -> void:
	var menu := scene_root as HomeMenu
	var pages: Array[String] = ["_open_daily", "_open_level_map", "_open_classic", "_open_journal", "_open_skins", "_open_settings"]
	for method_name in pages:
		menu.call(method_name)
		for frame in 2:
			await process_frame
		var page := menu.get("_page") as Control
		_check(page != null and page.is_visible_in_tree(), "%s page opens at %dx%d" % [method_name.trim_prefix("_open_"), size.x, size.y])
		if page != null:
			var scroll := page.get_node_or_null("PageScroll") as ScrollContainer
			_check(scroll != null and Rect2(Vector2.ZERO, Vector2(size)).encloses(scroll.get_global_rect()), "%s page body fits viewport at %dx%d (%s)" % [method_name.trim_prefix("_open_"), size.x, size.y, str(scroll.get_global_rect()) if scroll != null else "missing"])
			_check_buttons("home %s" % method_name.trim_prefix("_open_"), size, scene_root)
			if size == Vector2i(720, 1280) and method_name == "_open_daily":
				var preview := page.find_child("DailyBoardPreview", true, false) as SubViewportContainer
				var preview_card := page.find_child("DailyPreviewCard", true, false) as PanelContainer
				var shape_card := page.find_child("DailyShapeCard", true, false) as PanelContainer
				var preview_viewport := preview.get_child(0) as SubViewport if preview != null and preview.get_child_count() > 0 else null
				var preview_world := preview_viewport.get_node_or_null("DailyPreviewWorld") as Node3D if preview_viewport != null else null
				var preview_camera := preview_world.get_node_or_null("DailyPreviewCamera") as Camera3D if preview_world != null else null
				var preview_renderer := preview_world.get_node_or_null("DailyPreviewRenderer") if preview_world != null else null
				var preview_level: ArrowHuntLevel = preview_renderer.get("level") if preview_renderer != null else null
				var preview_center := Vector3(0.0, 5.5, 0.0)
				var expected_distance := ARROW_HUNT_FRAMING.preview_fit_distance(preview_level, Vector2(preview_viewport.size), preview_camera.quaternion, preview_camera.fov, true, 0.85) if preview_level != null and preview_camera != null and preview_viewport != null else -1.0
				_check(preview != null and preview.size.y >= 400.0, "daily 3D preview fills its rounded card area")
				_check(preview_card != null and preview_card.get_child(0) == preview, "daily 3D preview sits inside a rounded card")
				_check(preview_card != null and shape_card != null and absf(preview_card.size.x - shape_card.size.x) <= 1.0, "daily preview and elbow summary card share a width")
				var actual_distance := preview_camera.position.distance_to(preview_center) if preview_camera != null else -1.0
				_check(preview_camera != null and preview_viewport != null and Vector2(preview_viewport.size).distance_to(preview.size) <= 1.5, "daily preview rendering matches the card's actual aspect ratio")
				_check(preview_camera != null and expected_distance > 0.0 and absf(actual_distance - expected_distance) <= 0.1, "daily 3D preview camera frames its board to 85%% of the card (%.2f vs %.2f)" % [actual_distance, expected_distance])
				var stat_card := page.find_child("DailyPuzzlesPlayedStat", true, false) as PanelContainer
				var stat_value := stat_card.find_child("StatValue", true, false) as Label if stat_card != null else null
				var stat_caption := stat_card.find_child("StatCaption", true, false) as Label if stat_card != null else null
				_check(stat_card != null, "daily puzzles played is presented as a stat card, not a button")
				_check(stat_value != null and stat_caption != null and stat_value.get_theme_font_size("font_size") > stat_caption.get_theme_font_size("font_size"), "daily played count uses a large value and small label")
			if size == Vector2i(720, 1280) and method_name == "_open_level_map":
				var expected_shape := "%d×%d" % [ArrowHuntGenerator.campaign_cube_size(0), ArrowHuntGenerator.campaign_cube_size(0)]
				var shape_name_label: Label
				for node in _all_nodes(page):
					var label := node as Label
					if label != null and label.text == expected_shape:
						shape_name_label = label
				_check(shape_name_label != null, "level-map tiles show the cube size as a quiet label")
				var current_tile_visible := false
				var scroll_rect := page.get_node("PageScroll").get_global_rect() as Rect2
				for node in _all_nodes(page.get_node("PageScroll")):
					var tile := node as Button
					if tile != null and tile.theme_type_variation == &"TileCurrent":
						current_tile_visible = scroll_rect.encloses(tile.get_global_rect())
				_check(current_tile_visible, "level map opens scrolled to the current level")
				var selector := page.get_node_or_null("WorldSelector") as Control
				var world_buttons: Array[Button] = []
				if selector != null:
					for node in _all_nodes(selector):
						if node is Button:
							world_buttons.append(node as Button)
				_check(world_buttons.size() == 5, "level map shows a selector for all five worlds")
				_check(selector != null and selector.get_global_rect().end.y <= scroll_rect.position.y, "world selector stays above the scrolling map")
				var touch_ok := not world_buttons.is_empty()
				for world_button in world_buttons:
					touch_ok = touch_ok and world_button.size.y >= P.TOUCH_TARGET and world_button.size.x >= P.TOUCH_TARGET
				_check(touch_ok, "world selector buttons meet the minimum touch target")
				if world_buttons.size() == 5:
					menu.set("_reduced_motion", true)
					world_buttons[3].pressed.emit()
					for frame in 3:
						await process_frame
					var world_four := page.find_child("World4Row", true, false) as Control
					_check(world_four != null and scroll_rect.encloses(world_four.get_global_rect()) and absf(world_four.get_global_rect().position.y - scroll_rect.position.y) < 40.0, "tapping World 4 jumps the map to World 4")
					_check(world_buttons[3].theme_type_variation == &"TileCurrent", "the selected world is highlighted after the jump")
			if method_name == "_open_settings" and size == Vector2i(720, 1280):
				var assist_label_found := false
				var assist_toggle: Button
				for node in _all_nodes(page):
					var label := node as Label
					if label != null and label.text == "Assist: remove an arrow":
						assist_label_found = true
					var button := node as Button
					if button != null and button.accessibility_name == "Assist: remove an arrow":
						assist_toggle = button
				_check(assist_label_found and assist_toggle != null, "Accessibility settings expose the optional arrow-removal assist")
				if assist_toggle != null:
					var was_enabled := HomeMenu.is_assist_remove_arrow_enabled()
					assist_toggle.pressed.emit()
					_check(HomeMenu.is_assist_remove_arrow_enabled() != was_enabled, "arrow-removal assist setting toggles without save data")
					HomeMenu.set_assist_remove_arrow_enabled(false)
		menu.call("_close_page")
		await process_frame


func _check_buttons(scene_path: String, size: Vector2i, scene_root: Node) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var visible_buttons := 0
	for node in _all_nodes(scene_root):
		var button := node as Button
		if button == null or not button.is_visible_in_tree():
			continue
		visible_buttons += 1
		var rect := button.get_global_rect()
		var label: String = str(button.name) if button.text.is_empty() else button.text
		if rect.size.x < MIN_BUTTON_SIDE or rect.size.y < MIN_BUTTON_SIDE:
			_fail("%s @%dx%d: '%s' is %.0fx%.0f, below the %d px touch target"
				% [scene_path, size.x, size.y, label, rect.size.x, rect.size.y, int(MIN_BUTTON_SIDE)])
		var scroll_parent: ScrollContainer = null
		var ancestor := button.get_parent()
		while ancestor != null:
			if ancestor is ScrollContainer:
				scroll_parent = ancestor as ScrollContainer
				break
			ancestor = ancestor.get_parent()
		var bounds := screen
		if scroll_parent != null:
			bounds = scroll_parent.get_global_rect()
			if rect.end.y < bounds.position.y or rect.position.y > bounds.end.y:
				continue
		if rect.position.x < bounds.position.x - EDGE_TOLERANCE or rect.end.x > bounds.end.x + EDGE_TOLERANCE:
			_fail("%s @%dx%d: '%s' is outside the viewport at %s"
				% [scene_path, size.x, size.y, label, str(rect)])
	var minimum_buttons := 2 if scene_path == "home journal" else 3
	if visible_buttons < minimum_buttons:
		_fail("%s @%dx%d: only %d visible buttons" % [scene_path, size.x, size.y, visible_buttons])
	else:
		print("  layout %s @%dx%d: %d visible buttons" % [scene_path, size.x, size.y, visible_buttons])


func _all_nodes(node: Node) -> Array[Node]:
	var nodes: Array[Node] = [node]
	for child in node.get_children():
		nodes.append_array(_all_nodes(child))
	return nodes


func _fail(message: String) -> void:
	print("  FAIL ", message)
	_failures.append(message)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok   ", message)
	else:
		_fail(message)
