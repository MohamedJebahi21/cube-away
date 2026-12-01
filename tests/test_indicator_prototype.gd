extends SceneTree
## Scene-level validation for the temporary hybrid indicator prototype.

const SaveFixture = preload("res://tests/test_support.gd")
const LEVEL_INDICES: Array[int] = [0, 82, 99]
const VIEWPORT_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(720, 1280),
	Vector2i(1920, 1080),
]

var _failures: Array[String] = []
var _main: Node3D = null
var _board: Board = null
var _rig: OrbitCamera = null
var _camera: Camera3D = null


func _initialize() -> void:
	_run()


func _run() -> void:
	if SaveFixture.configure("indicator-prototype").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	var packed := load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate() as Node3D
	root.add_child(_main)
	await process_frame
	await physics_frame
	_board = _main.get_node("Board") as Board
	_rig = _main.get_node("CameraRig") as OrbitCamera
	_camera = _rig.get_camera()
	_check(_camera != null, "main scene camera is available")
	_test_debug_toggle()

	for level_index in LEVEL_INDICES:
		_main.set("_current_level_index", level_index)
		_main.call("_start_level")
		await process_frame
		await physics_frame
		_board.set_hybrid_indicator_mode(true, _camera)
		await process_frame
		_test_input_rays_unchanged("Level %d" % (level_index + 1))
		var sweep_metrics := await _sweep_intermediate_camera_angles(level_index)
		_report_level_metrics(level_index, sweep_metrics)
		_test_fallback_anchor_ownership()
		if level_index == 99:
			_test_fully_occluded_stack_cube()

	_board.set_hybrid_indicator_mode(false, _camera)
	SaveFixture.cleanup()
	print("")
	if _failures.is_empty():
		print("RESULT: hybrid indicator prototype checks passed")
		quit(0)
		return
	print("RESULT: %d failure(s)" % _failures.size())
	for failure in _failures:
		print("  - ", failure)
	quit(1)


func _test_debug_toggle() -> void:
	var hud := _main.get_node("HUD") as HUD
	var toggle := hud.find_child("IndicatorPrototypeToggle", true, false) as Button
	_check(toggle != null, "debug build exposes the baseline/hybrid toggle")
	if toggle == null:
		return
	hud.call("_toggle_indicator_debug_mode")
	_check(bool(_main.get("_hybrid_indicators_enabled")), "debug toggle enables hybrid indicators")
	hud.call("_toggle_indicator_debug_mode")
	_check(not bool(_main.get("_hybrid_indicators_enabled")), "debug toggle returns to the baseline")


func _test_input_rays_unchanged(level_label: String) -> void:
	var cells := _board.cells_in_play()
	var checked := 0
	for cell in cells:
		var screen := _camera.unproject_position(_board.cell_to_world(cell))
		var before: Variant = _main.call("_cell_at_screen", screen)
		_board.set_hybrid_indicator_mode(false, _camera)
		var baseline: Variant = _main.call("_cell_at_screen", screen)
		_board.set_hybrid_indicator_mode(true, _camera)
		var hybrid: Variant = _main.call("_cell_at_screen", screen)
		_check(before == baseline and baseline == hybrid, "%s indicator mode leaves cube raycast unchanged at %s" % [level_label, str(cell)])
		checked += 1
		if checked >= 3:
			break


func _sweep_intermediate_camera_angles(level_index: int) -> Dictionary:
	# Paired one-degree sweeps sample intermediate angles rather than only a list
	# of fixed camera presets. A second offset path catches different yaw/pitch pairs.
	# Repeating across landscape, portrait, and larger landscape viewports checks
	# that projections, cue ownership, and selection stay aligned at other aspects.
	var maximum_fallback := 0
	var maximum_visible := 0
	var maximum_identifiable := 0
	var maximum_indicator_overlap_pairs := 0
	var maximum_overlap_severity := 0.0
	var worst_overlap_pose := "none"
	var worst_overlap_pair := "none"
	var viewport := _camera.get_viewport()
	var original_size: Vector2i = viewport.size
	for viewport_size in VIEWPORT_SIZES:
		viewport.size = viewport_size
		await process_frame
		for path_index in 2:
			for step in 361:
				var fraction := float(step) / 360.0
				var yaw_degrees := float(step) if path_index == 0 else fposmod(float(step) * 137.507764 + 19.0, 360.0)
				var pitch_degrees := -89.0 + 178.0 * fraction
				if path_index == 1:
					pitch_degrees = 89.0 - 178.0 * fraction
				_rig._yaw = deg_to_rad(yaw_degrees)
				_rig._yaw_target = _rig._yaw
				_rig._pitch = deg_to_rad(pitch_degrees)
				_rig._pitch_target = _rig._pitch
				_rig._apply()
				_board.refresh_hybrid_indicators_now()
				var metrics := _board.hybrid_indicator_metrics()
				maximum_fallback = maxi(maximum_fallback, int(metrics.fallback))
				maximum_visible = maxi(maximum_visible, int(metrics.visible))
				maximum_identifiable = maxi(maximum_identifiable, int(metrics.identifiable))
				var overlap := _indicator_overlap_analysis()
				maximum_indicator_overlap_pairs = maxi(maximum_indicator_overlap_pairs, int(overlap.pairs))
				if float(overlap.severity) > maximum_overlap_severity:
					maximum_overlap_severity = float(overlap.severity)
					worst_overlap_pose = "yaw=%0.1f pitch=%0.1f viewport=%dx%d" % [
						yaw_degrees,
						pitch_degrees,
						viewport_size.x,
						viewport_size.y,
					]
					worst_overlap_pair = str(overlap.pair)
				_test_no_hidden_fallback()
		print("[indicator sweep] Level %d viewport=%dx%d fallback peak=%d overlap peak=%d" % [
			level_index + 1,
			viewport_size.x,
			viewport_size.y,
			maximum_fallback,
			maximum_indicator_overlap_pairs,
		])
	viewport.size = original_size
	await process_frame
	return {
		"fallback_peak": maximum_fallback,
		"visible_peak": maximum_visible,
		"identifiable_peak": maximum_identifiable,
		"indicator_overlap_peak": maximum_indicator_overlap_pairs,
		"indicator_overlap_severity": maximum_overlap_severity,
		"worst_overlap_pose": worst_overlap_pose,
		"worst_overlap_pair": worst_overlap_pair,
	}


func _indicator_overlap_analysis() -> Dictionary:
	# Label3D uses a 24 px font with an outline. This conservative rectangle
	# estimates the rendered cue footprint so dense boards can reveal crowding.
	const LABEL_RECT_SIZE := Vector2(56.0, 40.0)
	var cues: Array[Dictionary] = []
	var overlap_pairs := 0
	var maximum_severity := 0.0
	var worst_pair := "none"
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
		var rect := Rect2(center - LABEL_RECT_SIZE * 0.5, LABEL_RECT_SIZE)
		var ray_cell: Variant = _main.call("_cell_at_screen", center)
		cues.append({
			"cell": cube_view.cell(),
			"direction": cue.text,
			"rect": rect,
			"ray_cell": ray_cell,
		})
	for index_a in cues.size():
		var cue_a: Dictionary = cues[index_a]
		for index_b in range(index_a + 1, cues.size()):
			var cue_b: Dictionary = cues[index_b]
			var rect_a: Rect2 = cue_a.rect
			var rect_b: Rect2 = cue_b.rect
			var intersection := rect_a.intersection(rect_b)
			if not intersection.has_area():
				continue
			overlap_pairs += 1
			var overlap_area := intersection.size.x * intersection.size.y
			var smaller_area := minf(rect_a.size.x * rect_a.size.y, rect_b.size.x * rect_b.size.y)
			var severity := overlap_area / maxf(smaller_area, 1.0)
			if severity > maximum_severity:
				maximum_severity = severity
				worst_pair = "%s %s (ray %s) / %s %s (ray %s) overlap=%0.1f%%" % [
					str(cue_a.cell), cue_a.direction, str(cue_a.ray_cell),
					str(cue_b.cell), cue_b.direction, str(cue_b.ray_cell),
					severity * 100.0,
				]
	return {"pairs": overlap_pairs, "severity": maximum_severity, "pair": worst_pair}


func _test_no_hidden_fallback() -> void:
	for view in _board._views.values():
		var cube_view := view as CubeView
		if not cube_view._fallback_visible:
			continue
		var label := cube_view.get_node_or_null("FallbackDirection") as Label3D
		_check(label != null and not label.no_depth_test, "fallback uses depth testing")
		_check(label != null and label.get_parent() == cube_view, "fallback stays attached to its owning cube")
		_check(cube_view._visible_screen_samples >= CubeView.MIN_VISIBLE_SAMPLE_COUNT, "fallback requires visible cube samples")
		_check(cube_view._center_ray_selectable, "fallback requires its cube center to remain tap-selectable")
		if label != null:
			var screen := _camera.unproject_position(label.global_position)
			var first_hit: Variant = _main.call("_cell_at_screen", screen)
			_check(typeof(first_hit) == TYPE_VECTOR3I and first_hit == cube_view.cell(), "fallback anchor ray reaches its own cube first")
	for view in _board._views.values():
		var cube_view := view as CubeView
		for side_value in cube_view._side_indicators.values():
			var side := side_value as Label3D
			if side == null or not side.visible:
				continue
			var screen := _camera.unproject_position(side.global_position)
			var first_hit: Variant = _main.call("_cell_at_screen", screen)
			_check(typeof(first_hit) == TYPE_VECTOR3I and first_hit == cube_view.cell(), "visible side cue ray reaches its own cube first")


func _test_fallback_anchor_ownership() -> void:
	_test_no_hidden_fallback()


func _test_fully_occluded_stack_cube() -> void:
	_rig._yaw = 0.0
	_rig._yaw_target = 0.0
	_rig._pitch = deg_to_rad(-89.0)
	_rig._pitch_target = _rig._pitch
	_rig._apply()
	_board.refresh_hybrid_indicators_now()
	var hidden := _board.view_at(Vector3i(2, 2, 2))
	_check(hidden != null, "Level 100 central stack cube exists")
	_check(hidden != null and not hidden._fallback_visible, "fully covered Level 100 cube receives no through-cube fallback")
	_check(hidden != null and hidden._visible_screen_samples == 0, "fully covered cube has no visible samples")


func _report_level_metrics(level_index: int, sweep_metrics: Dictionary) -> void:
	var metrics := _board.hybrid_indicator_metrics()
	_check(int(sweep_metrics.fallback_peak) > 0, "Level %d camera sweep exercises the fallback cue" % (level_index + 1))
	print("[indicator metrics] Level %d final-visible=%d final-center-selectable=%d final-identifiable=%d final-fallback=%d peak-visible=%d peak-identifiable=%d peak-fallback=%d peak-cue-overlap=%d total=%d" % [
		level_index + 1,
		int(metrics.visible),
		int(metrics.selectable),
		int(metrics.identifiable),
		int(metrics.fallback),
		int(sweep_metrics.visible_peak),
		int(sweep_metrics.identifiable_peak),
		int(sweep_metrics.fallback_peak),
		int(sweep_metrics.indicator_overlap_peak),
		int(metrics.total),
	])
	print("[indicator overlap] Level %d max estimated smaller-label occlusion=%0.1f%% at %s; worst pair: %s" % [
		level_index + 1,
		float(sweep_metrics.indicator_overlap_severity) * 100.0,
		str(sweep_metrics.worst_overlap_pose),
		str(sweep_metrics.worst_overlap_pair),
	])


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	print("  FAIL ", label)
	_failures.append(label)
