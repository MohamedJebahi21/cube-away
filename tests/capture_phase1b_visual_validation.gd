extends Node
## Saves matched baseline/hybrid Level 100 frames and desktop timing samples.

const SaveFixture = preload("res://tests/test_support.gd")
const OUTPUT_DIR := "res://artifacts/phase-1b-visual-validation/current-candidate-20261202"
const CAPTURE_SIZE := Vector2i(1920, 1080)
const POSES: Array[Dictionary] = [
	{"name": "default", "yaw": -32.0, "pitch": -46.0},
	{"name": "low-angle", "yaw": 18.0, "pitch": -5.0},
	{"name": "top-down", "yaw": 0.0, "pitch": -82.0},
	{"name": "intermediate", "yaw": 137.5, "pitch": -37.0},
		{"name": "worst-overlap", "yaw": 245.5, "pitch": -8.0},
]
const INDICATOR_RECT_SIZE := CubeView.DIRECTION_LABEL_RECT_SIZE

var _main: Node3D
var _board: Board
var _rig: OrbitCamera
var _camera: Camera3D
var _capture_rows: Array[String] = [
	"pose,mode,yaw_deg,pitch_deg,viewport_w,viewport_h,visible_cubes,center_selectable_cubes,visually_identifiable_cubes,direction_cue_readable_cubes,fallback_cues,estimated_overlap_pairs,max_smaller_label_overlap_percent,worst_overlap_pair,misassociated_cue_centers,image"
]


func _ready() -> void:
	if SaveFixture.configure("phase1b-visual-capture").is_empty():
		push_error("Could not configure isolated save profile")
		get_tree().quit(2)
		return
	var absolute_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(absolute_dir)
	if mkdir_error != OK:
		push_error("Could not create visual validation output directory")
		SaveFixture.cleanup()
		get_tree().quit(2)
		return

	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	add_child(_main)
	await get_tree().process_frame
	await get_tree().physics_frame
	_main.set("_current_level_index", 99)
	_main.set("_highest_unlocked", 99)
	_main.call("_start_level")
	_board = _main.get_node("Board") as Board
	_rig = _main.get_node("CameraRig") as OrbitCamera
	_camera = _rig.get_camera()
	_camera.make_current()
	get_viewport().size = CAPTURE_SIZE
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().create_timer(1.2).timeout

	for pose in POSES:
		_rig.set_view_orientation(
			Basis.from_euler(Vector3(deg_to_rad(float(pose.pitch)), deg_to_rad(float(pose.yaw)), 0.0)).get_rotation_quaternion(),
			true
		)
		await _settle_render()
		for enabled in [false, true]:
			_set_indicator_mode(enabled)
			await _settle_render()
			var mode := "hybrid" if enabled else "baseline"
			var file_name := "level100-%s-%s.png" % [str(pose.name), mode]
			var image_error := await _save_viewport_image(OUTPUT_DIR.path_join(file_name))
			if image_error != OK:
				push_error("Screenshot capture failed: %s (%s)" % [file_name, error_string(image_error)])
			var metrics := _scene_metrics()
			var overlap := _overlap_analysis() if enabled else {
				"pairs": 0,
				"severity": 0.0,
				"pair": "none",
				"misassociated": 0,
			}
			_capture_rows.append(",".join([
				str(pose.name),
				mode,
				"%0.1f" % float(pose.yaw),
				"%0.1f" % float(pose.pitch),
				str(CAPTURE_SIZE.x),
				str(CAPTURE_SIZE.y),
				str(metrics.visible),
				str(metrics.selectable),
				str(metrics.identifiable),
				str(metrics.cue_readable),
				str(metrics.fallback),
				str(overlap.pairs),
				"%0.1f" % (float(overlap.severity) * 100.0),
				'"%s"' % str(overlap.pair).replace('"', '""'),
				str(overlap.misassociated),
				file_name,
			]))
			print("CAPTURE mode=%s pose=%s file=%s errors=%d" % [mode, str(pose.name), file_name, int(overlap.misassociated)])

	_write_text_file(OUTPUT_DIR.path_join("matched-captures.csv"), "\n".join(_capture_rows) + "\n")
	await _capture_performance_comparison()
	SaveFixture.cleanup()
	print("VISUAL_VALIDATION_CAPTURE_COMPLETE path=%s" % absolute_dir)
	get_tree().quit(0)


func _settle_render() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	_board.refresh_hybrid_indicators_now()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _save_viewport_image(relative_path: String) -> Error:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return ERR_CANT_CREATE
	return image.save_png(ProjectSettings.globalize_path(relative_path))


func _overlap_analysis() -> Dictionary:
	var cues: Array[Dictionary] = []
	var misassociated := 0
	for view in _board._views.values():
		var cube_view := view as CubeView
		var cue: Label3D = cube_view._fallback_indicator if cube_view._fallback_visible else null
		if cue == null:
			for side_value in cube_view._side_indicators.values():
				var side := side_value as Label3D
				if side != null and side.visible:
					cue = side
					break
		if cue == null:
			continue
		var center := _camera.unproject_position(cue.global_position)
		var ray_cell: Variant = _main.call("_cell_at_screen", center)
		if ray_cell != cube_view.cell():
			misassociated += 1
		cues.append({
			"cell": cube_view.cell(),
			"direction": cue.text,
			"rect": Rect2(center - INDICATOR_RECT_SIZE * 0.5, INDICATOR_RECT_SIZE),
			"ray_cell": ray_cell,
		})
	var pairs := 0
	var worst_severity := 0.0
	var worst_pair := "none"
	for index_a in cues.size():
		var cue_a: Dictionary = cues[index_a]
		var rect_a: Rect2 = cue_a.rect
		for index_b in range(index_a + 1, cues.size()):
			var cue_b: Dictionary = cues[index_b]
			var rect_b: Rect2 = cue_b.rect
			var intersection := rect_a.intersection(rect_b)
			if not intersection.has_area():
				continue
			pairs += 1
			var overlap_area := intersection.size.x * intersection.size.y
			var smaller_area := minf(rect_a.get_area(), rect_b.get_area())
			var severity := overlap_area / maxf(smaller_area, 1.0)
			if severity > worst_severity:
				worst_severity = severity
				worst_pair = "%s %s (ray %s) / %s %s (ray %s)" % [
					str(cue_a.cell), cue_a.direction, str(cue_a.ray_cell),
					str(cue_b.cell), cue_b.direction, str(cue_b.ray_cell),
				]
	return {
		"pairs": pairs,
		"severity": worst_severity,
		"pair": worst_pair,
		"misassociated": misassociated,
	}


func _scene_metrics() -> Dictionary:
	var visible := 0
	var selectable := 0
	var identifiable := 0
	var cue_readable := 0
	var fallback := 0
	var space_state := _board.get_world_3d().direct_space_state
	for view in _board._views.values():
		var cube_view := view as CubeView
		var rect := cube_view._projected_cube_rect(_camera)
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var samples := cube_view._sample_visible_cube_points(_camera, space_state, rect)
		var sample_count := int(samples.count)
		if sample_count > 0:
			visible += 1
		var center_selectable := bool(samples.center_selectable)
		if center_selectable:
			selectable += 1
		var can_identify_cube := (
			rect.size.x >= CubeView.MIN_TOP_ARROW_PIXELS
			and rect.size.y >= CubeView.MIN_TOP_ARROW_PIXELS
			and sample_count >= CubeView.MIN_VISIBLE_SAMPLE_COUNT
		)
		if can_identify_cube:
			identifiable += 1
		var top_cue_readable := cube_view._is_top_cue_readable(
			_camera,
			space_state
		)
		var side_cue_visible := false
		for side_value in cube_view._side_indicators.values():
			var side := side_value as Label3D
			if side != null and side.visible:
				side_cue_visible = true
				break
		if top_cue_readable or side_cue_visible or cube_view._fallback_visible:
			cue_readable += 1
		if cube_view._fallback_visible:
			fallback += 1
	return {
		"visible": visible,
		"selectable": selectable,
		"identifiable": identifiable,
		"cue_readable": cue_readable,
		"fallback": fallback,
	}


func _capture_performance_comparison() -> void:
	var rows: Array[String] = ["mode,samples,mean_full_board_refresh_ms,median_full_board_refresh_ms,p95_full_board_refresh_ms,max_full_board_refresh_ms,mean_3d_draw_calls,p95_3d_draw_calls,mean_extra_visible_labels"]
	_board.set_process(false)
	for enabled in [false, true]:
		_set_indicator_mode(enabled)
		for _warmup in 15:
			_board.refresh_hybrid_indicators_now()
			await get_tree().process_frame
		var refresh_times_ms: Array[float] = []
		var draw_calls: Array[float] = []
		var visible_labels: Array[float] = []
		for _sample in 60:
			var start_usec := Time.get_ticks_usec()
			_board.refresh_hybrid_indicators_now()
			refresh_times_ms.append(float(Time.get_ticks_usec() - start_usec) / 1000.0)
			await get_tree().process_frame
			draw_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			visible_labels.append(float(_visible_extra_label_count()))
		var sorted := refresh_times_ms.duplicate()
		sorted.sort()
		var total := 0.0
		var maximum := 0.0
		for sample_ms in refresh_times_ms:
			total += sample_ms
			maximum = maxf(maximum, sample_ms)
		var mean_ms := total / maxf(float(refresh_times_ms.size()), 1.0)
		var median_ms: float = sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0
		var p95_ms: float = sorted[mini(sorted.size() - 1, floori(float(sorted.size() - 1) * 0.95))] if not sorted.is_empty() else 0.0
		rows.append("%s,%d,%0.4f,%0.4f,%0.4f,%0.4f,%0.2f,%0.2f,%0.2f" % [
			"hybrid" if enabled else "baseline",
			refresh_times_ms.size(),
			mean_ms,
			median_ms,
			p95_ms,
			maximum,
			_average(draw_calls),
			_percentile(draw_calls, 0.95),
			_average(visible_labels),
		])
	_write_text_file(OUTPUT_DIR.path_join("performance.csv"), "\n".join(rows) + "\n")
	_board.set_process(true)


func _visible_extra_label_count() -> int:
	var count := 0
	for view in _board._views.values():
		var cube_view := view as CubeView
		if cube_view._fallback_visible:
			count += 1
		else:
			for side_value in cube_view._side_indicators.values():
				var side := side_value as Label3D
				if side != null and side.visible:
					count += 1
					break
	return count


func _average(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / float(values.size())


func _percentile(values: Array[float], fraction: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var index := clampi(floori(float(sorted.size() - 1) * fraction), 0, sorted.size() - 1)
	return sorted[index]


func _set_indicator_mode(enabled: bool) -> void:
	if bool(_main.get("_hybrid_indicators_enabled")) == enabled:
		return
	var hud := _main.get_node("HUD") as HUD
	hud.call("_toggle_indicator_debug_mode")


func _write_text_file(relative_path: String, contents: String) -> void:
	var file := FileAccess.open(relative_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write validation output: %s" % relative_path)
		return
	file.store_string(contents)
	file.close()
