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
	if scene_path == "res://scenes/main.tscn" and size == Vector2i(720, 1280):
		_check(instance.find_child("MultiFaceModeButton", true, false) == null, "6-SIDE demo entry point is absent from the player HUD")
	if scene_path == "res://scenes/main.tscn" and size in [Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1440, 3200)]:
		await _check_campaign_overlays(instance, size)
	if scene_path == "res://scenes/arrow_hunt.tscn" and size == Vector2i(720, 1280):
		_check_arrow_hunt_tutorial(instance)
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
	var expected_topics: Array[String] = ["Rotate the shape", "Tap a free arrow", "Clear the blocker", "Use a hint"]
	for topic in expected_topics:
		_check(str(hud.get("_tutorial_title").text) == topic, "tutorial teaches %s" % topic.to_lower())
		(hud.get("_tutorial_button") as Button).pressed.emit()
	_check(bool(SaveManager.load_progress().get("arrow_hunt_tutorial_completed", false)), "finishing the Arrow Hunt tutorial saves its own completion state")
	hud.call("show_arrow_type_intro", SurfaceArrow.ArrowType.WRAP)
	_check(bool(hud.call("is_type_intro_visible")), "wrap arrow introduction opens as a modal")
	_check(str(hud.get("_type_intro_body").text).contains("adjacent face"), "wrap arrow introduction explains its edge transfer")
	hud.call("dismiss_type_intro")
	_check(not bool(hud.call("is_type_intro_visible")), "arrow type introduction can be dismissed")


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
	_check(level != null and level.seed == PlayerRecords.daily_seed(PlayerRecords.current_date_key()), "daily runtime uses today's UTC date seed")
	_check(level_label != null and level_label.text.begins_with("DAILY ARROW HUNT"), "daily HUD identifies the UTC daily instead of a campaign level")
	if hud != null:
		_check(not bool(hud.get("_next_button").visible), "daily completion cannot advance campaign progression")
	viewport.queue_free()
	await process_frame


func _check_main_menu_order(scene_root: Node) -> void:
	var cards: Array = scene_root.get("_mode_cards")
	if cards.size() < 2:
		_fail("home menu exposes both primary and secondary mode cards")
		return
	var primary_title := (cards[0] as Control).find_child("CardTitle", true, false) as Label
	var secondary_title := (cards[1] as Control).find_child("CardTitle", true, false) as Label
	_check(primary_title != null and primary_title.text == "ARROW HUNT", "Arrow Hunt is the first main menu card")
	_check(secondary_title != null and secondary_title.text == "CLASSIC BLOCKS", "Classic Blocks is the secondary card")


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
		if rect.position.x < -EDGE_TOLERANCE or rect.position.y < -EDGE_TOLERANCE \
			or rect.end.x > screen.end.x + EDGE_TOLERANCE or rect.end.y > screen.end.y + EDGE_TOLERANCE:
			_fail("%s @%dx%d: '%s' is outside the viewport at %s"
				% [scene_path, size.x, size.y, label, str(rect)])
	if visible_buttons < 3:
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
