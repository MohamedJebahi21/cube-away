extends SceneTree
## Local visual capture harness for every supplied Soft Toy screen.
##
##   godot --path . --script res://tests/capture_layouts.gd
##
## Optional for quick design iteration: CAPTURE_SCREENS=home,skins renders only
## those screens, and CAPTURE_QUICK=1 renders only 1080x2400 and skips the
## board crops and projection reports.
##
## Renders all 13 screens at the three reference sizes into
## docs/design/implemented/. Run it windowed (not --headless): the headless
## renderer cannot read back the image. Saves use isolated test storage.

const SCREENS: Array[String] = [
	"splash", "home", "game", "pause", "complete", "fail", "tutorial",
	"level-map", "daily", "classic", "journal", "skins", "settings",
]
const SIZES: Array[Vector2i] = [Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1440, 3200)]
const LINE_BOARD_CROP_LEVELS: Array[int] = [1, 12, 27, 36]
const LINE_BOARD_CROP_SIZE := 720
const LINE_BOARD_CROP_TOP := 280
const OUTPUT_DIRECTORY := "res://docs/design/implemented"
const SAVE_FIXTURE := preload("res://tests/test_support.gd")
const ARROW_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const LINE_ARROW_MESH_BUILDER := preload("res://scripts/visuals/line_arrow_mesh.gd")

var _capture_failures: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	if SAVE_FIXTURE.configure("soft-toy-captures").is_empty():
		push_error("Could not create isolated capture save storage")
		quit(2)
		return
	SaveManager.save_arrow_hunt_progress(26)
	SaveManager.save_progress(57, 57)
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIRECTORY))
	var only := OS.get_environment("CAPTURE_SCREENS").strip_edges()
	var quick := OS.get_environment("CAPTURE_QUICK") == "1"
	var screens: Array[String] = SCREENS
	if not only.is_empty():
		screens = []
		for name in only.split(",", false):
			if SCREENS.has(name.strip_edges()):
				screens.append(name.strip_edges())
	var sizes: Array[Vector2i] = SIZES.duplicate()
	if quick:
		sizes = [Vector2i(1080, 2400)]
	for screen in screens:
		for size in sizes:
			await _capture(screen, size)
	if not quick:
		for level_number in LINE_BOARD_CROP_LEVELS:
			await _capture_line_board_crop(level_number)
		_check_projected_arrowheads()
		_report_projected_silhouette()
		_report_projected_tile_sizes()
	SAVE_FIXTURE.cleanup()
	if _capture_failures.is_empty():
		quit(0)
	else:
		for failure in _capture_failures:
			push_error(failure)
		quit(1)


func _check_projected_arrowheads() -> void:
	var viewport := Vector2(720.0, 1280.0)
	for level_number in LINE_BOARD_CROP_LEVELS:
		var level := ArrowHuntGenerator.build_level(level_number - 1)
		var projected_cell_px := ARROW_FRAMING.projected_tile_size_px(
			level,
			viewport,
			ARROW_FRAMING.default_orientation(),
			ARROW_FRAMING.FOV_DEGREES,
			true,
			ARROW_FRAMING.FIT_FRACTION
		)
		var projected_head_px := projected_cell_px * LINE_ARROW_MESH_BUILDER.HEAD_WIDTH
		var projected_stroke_px := projected_cell_px * LINE_ARROW_MESH_BUILDER.STROKE_WIDTH
		var minimum_ratio := INF
		var all_heads_pass := projected_stroke_px > 0.0
		for line_value in level.line_arrows:
			var line_arrow := line_value as LineArrow
			if line_arrow == null:
				all_heads_pass = false
				continue
			var ratio := projected_head_px / maxf(0.001, projected_stroke_px)
			minimum_ratio = minf(minimum_ratio, ratio)
			all_heads_pass = all_heads_pass and ratio >= 3.0
		print("HEAD CAPTURE CHECK level=%02d heads=%d projected_px=%.1f/%.1f ratio=%.3f" % [level_number, level.line_arrows.size(), projected_head_px, projected_stroke_px, minimum_ratio])
		if not all_heads_pass:
			_capture_failures.append("Level %d contains a projected arrowhead under 3x its stroke width at 720x1280" % level_number)


func _report_projected_tile_sizes() -> void:
	print("PROJECTED GRID-CELL SIZE (canonical default camera; diagnostic after line-arrow grid migration)")
	for level_index in SaveManager.ARROW_HUNT_LEVEL_COUNT + 264:
		var level := ArrowHuntGenerator.build_level(level_index)
		var size_720 := ARROW_FRAMING.projected_tile_size_px(level, Vector2(720, 1280), ARROW_FRAMING.default_orientation(), ARROW_FRAMING.FOV_DEGREES, true, ARROW_FRAMING.FIT_FRACTION)
		var size_1080 := ARROW_FRAMING.projected_tile_size_px(level, Vector2(1080, 2400), ARROW_FRAMING.default_orientation(), ARROW_FRAMING.FOV_DEGREES, true, ARROW_FRAMING.FIT_FRACTION)
		var size_1440 := ARROW_FRAMING.projected_tile_size_px(level, Vector2(1440, 3200), ARROW_FRAMING.default_orientation(), ARROW_FRAMING.FOV_DEGREES, true, ARROW_FRAMING.FIT_FRACTION)
		print("  level=%03d arrows=%03d tile_px=%.1f/%.1f/%.1f" % [level_index + 1, level.arrows.size(), size_720, size_1080, size_1440])


func _report_projected_silhouette() -> void:
	print("PROJECTED CUBE SILHOUETTE (eight bounds corners; width as percent of safe play-area width)")
	for level_number in LINE_BOARD_CROP_LEVELS:
		var level := ArrowHuntGenerator.build_level(level_number - 1)
		for size in SIZES:
			var metrics := ARROW_FRAMING.projected_silhouette_metrics(
				level,
				Vector2(size),
				ARROW_FRAMING.default_orientation(),
				ARROW_FRAMING.FOV_DEGREES,
				true,
				ARROW_FRAMING.FIT_FRACTION
			)
			var width_fraction := float(metrics.get("width_fraction_of_play_area", 0.0))
			var center_y_fraction := float(metrics.get("center_y_fraction", 0.0))
			print("  level=%02d viewport=%dx%d width=%.1f%% center_y=%.3f" % [level_number, size.x, size.y, width_fraction * 100.0, center_y_fraction])
			if absf(width_fraction - ARROW_FRAMING.FIT_FRACTION) > 0.005:
				_capture_failures.append("Level %d silhouette width is not 88%% of the play area at %dx%d" % [level_number, size.x, size.y])
			if absf(center_y_fraction - ARROW_FRAMING.play_area_center_fraction()) > 0.005:
				_capture_failures.append("Level %d silhouette is not vertically centered at %dx%d" % [level_number, size.x, size.y])


func _capture(screen: String, size: Vector2i) -> void:
	var scene_path := "res://scenes/splash.tscn" if screen == "splash" else ("res://scenes/arrow_hunt.tscn" if screen in ["game", "pause", "complete", "fail", "tutorial"] else "res://scenes/home_menu.tscn")
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("Could not load %s" % scene_path)
		return
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var instance := packed.instantiate()
	if screen == "splash":
		instance.set("preview_only", true)
	viewport.add_child(instance)
	for frame in 6:
		await process_frame
	if screen in ["daily", "level-map", "classic", "journal", "skins", "settings"]:
		var method_by_screen := {
			"daily": "_open_daily", "level-map": "_open_level_map",
			"classic": "_open_classic", "journal": "_open_journal",
			"skins": "_open_skins", "settings": "_open_settings",
		}
		instance.call(str(method_by_screen[screen]))
	elif screen in ["pause", "complete", "fail", "tutorial"]:
		var hud := instance.get_node_or_null("HUD") as CanvasLayer
		var level: ArrowHuntLevel = instance.get("_level")
		var grid: ArrowHuntGrid = instance.get("_grid")
		var level_index := int(instance.get("_level_index"))
		var total := level.arrows.size() if level != null else 1
		var remaining := grid.remaining_count() if grid != null else total
		var blocked_preview := 1
		if hud != null:
			hud.call("set_level", level_index, total, remaining, int(instance.get("_unlocked_level")), 0, false, "", level.shape.display_name if level != null else "Shape")
			match screen:
				"pause":
					hud.call("show_pause")
				"complete":
					hud.call("set_remaining", 0, total, total + blocked_preview, blocked_preview)
					hud.call("set_level", level_index, total, 0, maxi(level_index + 1, int(instance.get("_unlocked_level"))), total + blocked_preview, false, "", level.shape.display_name if level != null else "Shape", blocked_preview)
					hud.call("set_completion", 2, int(SaveManager.load_progress().get("arrow_hunt_total_stars", 0)), false, 0, total + blocked_preview, 2, true)
				"fail":
					var preview_remaining := maxi(1, roundi(float(total) * 0.22))
					hud.call("set_mode_state", 3)
					hud.call("set_failed", 3, preview_remaining)
				"tutorial":
					hud.call("show_first_run_tutorial")
					hud.call("_advance_tutorial")
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var path := "%s/%s-%dx%d.png" % [OUTPUT_DIRECTORY, screen, size.x, size.y]
	var error := image.save_png(path)
	if error == OK:
		print("SAVED %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	else:
		push_error("Failed to save %s: %s" % [path, error_string(error)])
	viewport.queue_free()
	await process_frame


func _capture_line_board_crop(level_number: int) -> void:
	SaveManager.save_arrow_hunt_progress(level_number - 1)
	SaveManager.pending_arrow_hunt_level = level_number - 1
	var packed := load("res://scenes/arrow_hunt.tscn") as PackedScene
	if packed == null:
		push_error("Could not load Arrow Hunt for level %d board crop" % level_number)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(packed.instantiate())
	for frame in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var crop_rect := Rect2i(0, LINE_BOARD_CROP_TOP, LINE_BOARD_CROP_SIZE, LINE_BOARD_CROP_SIZE)
	if image.get_width() < crop_rect.end.x or image.get_height() < crop_rect.end.y:
		push_error("Viewport is too small for level %d square crop" % level_number)
	else:
		var crop := image.get_region(crop_rect)
		var path := "%s/line-arrow-level-%02d-720-square.png" % [OUTPUT_DIRECTORY, level_number]
		var error := crop.save_png(path)
		if error == OK:
			print("SAVED %s (%dx%d board crop)" % [path, crop.get_width(), crop.get_height()])
		else:
			push_error("Failed to save %s: %s" % [path, error_string(error)])
	viewport.queue_free()
	await process_frame
