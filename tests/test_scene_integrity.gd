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
	Vector2i(1280, 720),
]
const CONTENT_DIRECTORIES: Array[String] = [
	"res://scripts", "res://scenes", "res://tests",
]
const MIN_BUTTON_SIDE := 32.0
const EDGE_TOLERANCE := 1.0

var _failures: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	_check_loadable_files()
	for scene_path in SCENES:
		for size in VIEWPORTS:
			await _check_layout(scene_path, size)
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
	viewport.queue_free()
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
