class_name TestArrowHuntData
extends RefCounted

const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const LINE_ARROW_MESH_BUILDER := preload("res://scripts/visuals/line_arrow_mesh.gd")
const ARROW_HUNT_RENDERER := preload("res://scripts/visuals/arrow_hunt_renderer.gd")
const ARROW_HUNT_SCENE := preload("res://scenes/arrow_hunt.tscn")
const ARROW_HUNT_GRID := preload("res://scripts/core/arrow_hunt_grid.gd")
const ARROW_HUNT_PICKING := preload("res://scripts/core/arrow_hunt_picking.gd")
const ARROW_HUNT_HUD := preload("res://scripts/ui/arrow_hunt_hud.gd")

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Arrow Hunt data and surfaces]")
	_test_shape_validation(failures)
	_test_face_bases(failures)
	_test_single_voxel_surfaces(failures)
	_test_coplanar_merging_and_holes(failures)
	_test_local_coordinates(failures)
	_test_level_validation(failures)
	_test_line_arrow_model(failures)
	_test_line_arrowhead_geometry(failures)
	_test_line_edge_inset(failures)
	_test_neutral_cube_lighting(failures)
	_test_rule_code_is_scene_independent(failures)
	_test_arrow_hunt_grid_and_solver(failures)
	_test_line_arrow_rules_and_snake_path(failures)
	_test_shape_immutability_on_removal(failures)
	_test_sweep_edge_cases(failures)
	_test_special_arrow_types(failures)
	_test_special_type_generation(failures)
	_test_screen_space_picking(failures)
	_test_trackball_pole_crossing(failures)
	return failures


static func _test_shape_validation(failures: Array[String]) -> void:
	var valid := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "bar")
	_check(failures, valid.validate().is_empty(), "a connected voxel shape is valid")
	_check(failures, valid.dimensions() == Vector3i(2, 1, 1), "dimensions use inclusive voxel bounds")
	var disconnected := ArrowHuntShape.new([Vector3i.ZERO, Vector3i(2, 0, 0)], "split")
	_check(failures, not disconnected.validate().is_empty(), "disconnected voxels are rejected")
	var duplicated := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.ZERO], "duplicate")
	_check(failures, _has_problem(duplicated.validate(), "duplicate"), "duplicate voxel cells are rejected")
	var oversized_cells: Array[Vector3i] = []
	for x in 11:
		oversized_cells.append(Vector3i(x, 0, 0))
	var oversized := ArrowHuntShape.new(oversized_cells, "oversized")
	_check(failures, _has_problem(oversized.validate(), "maximum"), "dimensions above the 10-cell cap are rejected")


static func _test_face_bases(failures: Array[String]) -> void:
	for normal in ArrowHuntSurfaceBuilder.FACE_NORMALS:
		var axes := ArrowHuntSurfaceBuilder.tangent_axes(normal)
		_check(failures, not axes.is_empty(), "normal %s has local tangent axes" % str(normal))
		if axes.is_empty():
			continue
		var region := ArrowFaceRegion.new(0, normal, 0, axes.u, axes.v, [Vector2i.ZERO])
		_check(failures, region.tangent_basis_is_valid(), "normal %s has a direct orthogonal basis" % str(normal))


static func _test_single_voxel_surfaces(failures: Array[String]) -> void:
	var regions := ArrowHuntSurfaceBuilder.extract_regions(ArrowHuntShape.new([Vector3i.ZERO], "unit cube"))
	_check(failures, regions.size() == 6, "one voxel exposes six single-cell face regions")
	var normals: Dictionary = {}
	for region in regions:
		normals[region.normal] = true
		_check(failures, region.cells_2d.size() == 1, "unit face region contains one surface cell")
		_check(
			failures,
			ArrowHuntSurfaceBuilder.is_exposed_face_cell(ArrowHuntShape.new([Vector3i.ZERO]), region.normal, region.plane_coordinate, region.cells_2d[0]),
			"local face cell of face %s corresponds to exposed voxel" % str(region.normal)
		)
	_check(failures, normals.size() == 6, "extraction represents all six cardinal normals")


static func _test_coplanar_merging_and_holes(failures: Array[String]) -> void:
	var bar := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "bar")
	var bar_regions := ArrowHuntSurfaceBuilder.extract_regions(bar)
	var merged_front := _find_region(bar_regions, Vector3i(0, 0, 1), 1)
	_check(failures, merged_front != null and merged_front.cells_2d.size() == 2, "coplanar neighboring voxel faces merge into one region")

	var l_shape := ArrowHuntShape.new([
		Vector3i.ZERO, Vector3i.RIGHT, Vector3i(2, 0, 0),
		Vector3i(0, 1, 0), Vector3i(2, 1, 0),
	], "surface outline with a hole")
	var l_front := _find_region(ArrowHuntSurfaceBuilder.extract_regions(l_shape), Vector3i(0, 0, 1), 1)
	_check(failures, l_front != null and l_front.cells_2d.size() == 5, "connected planar outline preserves region around hole")
	_check(failures, l_front != null and not l_front.contains_cell(Vector2i(1, 1)), "coplanar merging does not fill hole")

	var split_shape := ArrowHuntShape.new([
		Vector3i.ZERO,
		Vector3i(0, 0, -1), Vector3i(1, 0, -1), Vector3i(2, 0, -1),
		Vector3i(2, 0, 0),
	], "rear connected split face")
	var split_front_regions: Array[ArrowFaceRegion] = []
	for region in ArrowHuntSurfaceBuilder.extract_regions(split_shape):
		if region.normal == Vector3i(0, 0, 1) and region.plane_coordinate == 1:
			split_front_regions.append(region)
	_check(failures, split_shape.is_voxel_connected(), "rear bridge keeps shape connected")
	_check(failures, split_front_regions.size() == 2, "separated coplanar areas remain distinct regions")


static func _test_local_coordinates(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "bar")
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var selected := _find_region(regions, Vector3i(0, 0, 1), 1)
	var round_trip := false
	if selected != null:
		for cell in selected.cells_2d:
			var world_center := selected.local_cell_center(cell)
			round_trip = round_trip or selected.world_point_to_cell(world_center) == cell
	_check(failures, round_trip, "local face centers remap from world coordinates")

	var repeated := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var signature_a := _region_signature(regions)
	var signature_b := _region_signature(repeated)
	_check(failures, signature_a == signature_b, "face extraction order is deterministic")


static func _test_level_validation(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "cube")
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = regions
	var region: ArrowFaceRegion = regions[0]
	level.arrows.append(SurfaceArrow.new(1, region.region_id, region.cells_2d[0], Vector2i.RIGHT))
	_check(failures, level.validate().is_empty(), "minimal Arrow Hunt level is valid")
	var bar_shape := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "barre")
	var hidden_level := ArrowHuntLevel.new()
	hidden_level.shape = bar_shape
	var hidden_region := ArrowFaceRegion.new(
		0, Vector3i.RIGHT, 1, Vector3i(0, 0, -1), Vector3i.UP, [Vector2i(-1, 0)]
	)
	hidden_level.face_regions = [hidden_region]
	hidden_level.arrows = [SurfaceArrow.new(1, 0, Vector2i(-1, 0), Vector2i.RIGHT)]
	_check(failures, _has_problem(hidden_level.validate(), "not an exposed face"), "region buried inside shape is rejected")
	level.arrows.append(SurfaceArrow.new(2, region.region_id, region.cells_2d[0], Vector2i.UP))
	_check(failures, _has_problem(level.validate(), "multiple arrows"), "two arrows cannot occupy the same face cell")
	level.arrows[1].cell_2d = Vector2i(5, 5)
	_check(failures, _has_problem(level.validate(), "outside its face region"), "arrow outside its region is rejected")
	level.arrows[1].cell_2d = region.cells_2d[0]
	level.arrows[1].direction_2d = Vector2i.ONE
	_check(failures, _has_problem(level.validate(), "cardinal"), "diagonal local directions are rejected")


static func _test_line_arrow_model(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([
		Vector3i.ZERO, Vector3i.RIGHT, Vector3i.UP, Vector3i(1, 1, 0),
		Vector3i.FORWARD, Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i.ONE,
	], "line_arrow_cube")
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = regions
	var chosen_region: ArrowFaceRegion
	var path: Array[Vector2i] = []
	var steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
	for region in regions:
		for cell in region.cells_2d:
			for first_step in steps:
				var middle := cell + first_step
				if not region.contains_cell(middle):
					continue
				for second_step in steps:
					var head := middle + second_step
					if second_step != -first_step and region.contains_cell(head):
						chosen_region = region
						path = [cell, middle, head]
						break
				if chosen_region != null:
					break
			if chosen_region != null:
				break
		if chosen_region != null:
			break
	if chosen_region == null:
		_check(failures, false, "cube face provides an orthogonal three-cell path")
		return
	var arrow: Variant = LINE_ARROW_SCRIPT.new(31, chosen_region.region_id, path)
	level.line_arrows = [arrow]
	_check(failures, level.validate().is_empty(), "a valid tail-to-head line arrow validates")
	_check(failures, arrow.tail_cell() == path[0] and arrow.head_cell() == path[2], "line arrow exposes its tail and head cells")
	_check(failures, arrow.exit_direction() == path[2] - path[1], "exit direction is the final path step")
	_check(failures, arrow.cell_2d == arrow.head_cell() and arrow.direction_2d == arrow.exit_direction(), "legacy presentation views point to the line head")
	var short_arrow: Variant = LINE_ARROW_SCRIPT.new(32, chosen_region.region_id, [path[0]])
	_check(failures, _has_problem(short_arrow.validation_problems(chosen_region), "length"), "line arrows shorter than two cells are rejected")
	var overlong_path: Array[Vector2i] = []
	for index in 10:
		overlong_path.append(Vector2i(index, 0))
	var overlong_arrow: Variant = LINE_ARROW_SCRIPT.new(36, chosen_region.region_id, overlong_path)
	_check(failures, _has_problem(overlong_arrow.validation_problems(chosen_region), "length"), "line arrows longer than nine cells are rejected")
	var repeated: Variant = LINE_ARROW_SCRIPT.new(33, chosen_region.region_id, [path[0], path[1], path[0]])
	_check(failures, _has_problem(repeated.validation_problems(chosen_region), "repeats"), "self-crossing paths are rejected")
	var diagonal: Variant = LINE_ARROW_SCRIPT.new(34, chosen_region.region_id, [path[0], path[0] + Vector2i.ONE])
	_check(failures, _has_problem(diagonal.validation_problems(chosen_region), "orthogonal"), "diagonal path steps are rejected")
	var outside: Variant = LINE_ARROW_SCRIPT.new(35, chosen_region.region_id, [Vector2i(50, 50), Vector2i(51, 50)])
	_check(failures, _has_problem(outside.validation_problems(chosen_region), "outside"), "line cells outside their face are rejected")


static func _test_line_arrowhead_geometry(failures: Array[String]) -> void:
	_check(failures, is_equal_approx(LINE_ARROW_MESH_BUILDER.STROKE_WIDTH, 0.30), "line stroke remains 0.30 cell wide")
	_check(failures, is_equal_approx(LINE_ARROW_MESH_BUILDER.CORNER_RADIUS, 0.12), "line turns use a tight 0.12-cell corner radius")
	_check(failures, is_equal_approx(LINE_ARROW_MESH_BUILDER.HEAD_WIDTH, 0.90), "line head is 0.90 cell wide")
	_check(failures, is_equal_approx(LINE_ARROW_MESH_BUILDER.HEAD_LENGTH, 0.55), "line head is 0.55 cell long")
	_check(failures, is_equal_approx(LINE_ARROW_MESH_BUILDER.HEAD_TIP_INSET, 0.10), "line head tip sits 0.10 cell inside the head-cell edge")
	_check(
		failures,
		LINE_ARROW_MESH_BUILDER.HEAD_WIDTH >= LINE_ARROW_MESH_BUILDER.STROKE_WIDTH * 3.0,
		"line head is at least three times the stroke width"
	)
	var mesh := LINE_ARROW_MESH_BUILDER.build([Vector2i.ZERO, Vector2i.RIGHT])
	_check(failures, is_equal_approx(mesh.get_aabb().end.x, 1.9), "right-facing head tip ends 0.10 cell before its cell edge")


static func _test_line_edge_inset(failures: Array[String]) -> void:
	var face_cells: Array[Vector2i] = []
	for y in 4:
		for x in 4:
			face_cells.append(Vector2i(x, y))
	var edge_paths: Array[Array] = [
		[Vector2i(2, 0), Vector2i(3, 0)],
		[Vector2i(1, 3), Vector2i(0, 3)],
		[Vector2i(3, 1), Vector2i(3, 0)],
		[Vector2i(0, 2), Vector2i(0, 3)],
	]
	var combined_bounds := AABB()
	var has_bounds := false
	for path_value in edge_paths:
		var path: Array[Vector2i] = []
		for cell in path_value:
			path.append(cell)
		var mesh := LINE_ARROW_MESH_BUILDER.build_inset(path, face_cells)
		var bounds: AABB = mesh.get_aabb()
		if not has_bounds:
			combined_bounds = bounds
			has_bounds = true
		else:
			combined_bounds = combined_bounds.merge(bounds)
	var safe_edge := LINE_ARROW_MESH_BUILDER.FACE_EDGE_INSET
	var safe_end := 4.0 - safe_edge
	_check(failures, has_bounds and is_equal_approx(combined_bounds.position.x, safe_edge) and is_equal_approx(combined_bounds.position.y, safe_edge), "static line meshes inset from left and bottom face seams")
	_check(failures, has_bounds and is_equal_approx(combined_bounds.end.x, safe_end) and is_equal_approx(combined_bounds.end.y, safe_end), "static line meshes inset from right and top face seams")


static func _test_neutral_cube_lighting(failures: Array[String]) -> void:
	var scene := ARROW_HUNT_SCENE.instantiate() as Node3D
	var world_environment := scene.get_node("WorldEnvironment") as WorldEnvironment
	var key_light := scene.get_node("KeyLight") as DirectionalLight3D
	var fill_light := scene.get_node("FillLight") as DirectionalLight3D
	_check(failures, world_environment.environment.ambient_light_color.is_equal_approx(Color.WHITE), "Arrow Hunt ambient light is neutral white")
	_check(failures, key_light.light_color.is_equal_approx(Color.WHITE) and fill_light.light_color.is_equal_approx(Color.WHITE), "Arrow Hunt key and fill lights are neutral white")
	scene.free()


static func _test_rule_code_is_scene_independent(failures: Array[String]) -> void:
	var paths := [
		"res://scripts/core/arrow_hunt_shape.gd",
		"res://scripts/core/arrow_face_region.gd",
		"res://scripts/core/surface_arrow.gd",
		"res://scripts/core/line_arrow.gd",
		"res://scripts/core/arrow_hunt_level.gd",
		"res://scripts/core/arrow_hunt_surface_builder.gd",
	]
	var scene_independent := true
	for path in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			scene_independent = false
			continue
		var source := _strip_comments(file.get_as_text())
		file.close()
		if source.contains("Camera3D") or source.contains("camera") or source.contains("get_world_3d"):
			scene_independent = false
	_check(failures, scene_independent, "Arrow Hunt data and surfaces do not read camera or scene")


static func _test_arrow_hunt_grid_and_solver(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "fixture")
	var region := ArrowFaceRegion.new(
		0, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1),
		[Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)]
	)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = [region]
	level.arrows = [
		SurfaceArrow.new(10, 0, Vector2i.ZERO, Vector2i.RIGHT),
		SurfaceArrow.new(20, 0, Vector2i.RIGHT, Vector2i.RIGHT),
	]
	var grid := ArrowHuntGrid.new(level)
	_check(failures, int(grid.sweep(10).blocker_id) == 20, "sweep finds first active obstacle in region")
	var snapshot_grid := ArrowHuntGrid.new(level)
	snapshot_grid.try_remove(20)
	var removed_snapshot := snapshot_grid.removed_ids_sorted()
	var restored_grid := ArrowHuntGrid.new(level)
	_check(failures, removed_snapshot == [20], "grid exposes a stable removed-ID snapshot")
	_check(failures, restored_grid.restore_removed_ids(removed_snapshot) and not restored_grid.is_active(20) and restored_grid.is_active(10), "grid restores a valid mid-level removal snapshot")
	var rejected_grid := ArrowHuntGrid.new(level)
	_check(failures, not rejected_grid.restore_removed_ids([999]) and rejected_grid.remaining_count() == 2, "grid rejects IDs outside the generated level without mutating state")
	var blocked := grid.try_remove(10)
	_check(failures, int(blocked.result) == ArrowHuntGrid.RemovalResult.BLOCKED and grid.is_active(10), "blocked attempt does not mutate state")
	var second := grid.try_remove(20)
	_check(failures, int(second.result) == ArrowHuntGrid.RemovalResult.REMOVED and not bool(second.completed), "free removal validates state before view")
	_check(failures, grid.is_free(10), "removing blocker immediately clears corridor")
	var first := grid.try_remove(10)
	_check(failures, int(first.result) == ArrowHuntGrid.RemovalResult.REMOVED and bool(first.completed), "final removal signals victory exactly once")
	var duplicate := grid.try_remove(10)
	_check(failures, int(duplicate.result) == ArrowHuntGrid.RemovalResult.MISSING and not bool(duplicate.get("completed", false)), "removed id does not signal second victory")
	var solution := ArrowHuntSolver.solve(level)
	_check(failures, bool(solution.solvable) and solution.wave_count == 2, "solver clears level in deterministic waves")
	_check(failures, solution.waves[0] == [20] and solution.waves[1] == [10], "waves preserve legal dependency order")
	_check(failures, int(solution.chain_depth) == 1, "dependency depth is measured separately from waves")

	var hole_region := ArrowFaceRegion.new(1, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1), [Vector2i.ZERO, Vector2i(2, 0)])
	var hole_level := ArrowHuntLevel.new()
	hole_level.shape = shape
	hole_level.face_regions = [hole_region]
	hole_level.arrows = [SurfaceArrow.new(1, 1, Vector2i.ZERO, Vector2i.RIGHT), SurfaceArrow.new(2, 1, Vector2i(2, 0), Vector2i.LEFT)]
	var hole_grid := ArrowHuntGrid.new(hole_level)
	_check(failures, hole_grid.is_free(1) and hole_grid.is_free(2), "hole stops sweep and is not crossed")
	var independent_region := ArrowFaceRegion.new(2, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1), [Vector2i.RIGHT])
	var split_level := ArrowHuntLevel.new()
	split_level.shape = shape
	split_level.face_regions = [region, independent_region]
	split_level.arrows = [SurfaceArrow.new(1, 0, Vector2i.ZERO, Vector2i.RIGHT), SurfaceArrow.new(2, 2, Vector2i.RIGHT, Vector2i.LEFT)]
	_check(failures, ArrowHuntGrid.new(split_level).is_free(1), "arrow in distinct region does not block")


static func _test_line_arrow_rules_and_snake_path(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "line_rules")
	var cells: Array[Vector2i] = []
	for y in 4:
		for x in 4:
			cells.append(Vector2i(x, y))
	var region := ArrowFaceRegion.new(0, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1), cells)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = [region]
	var rear: Variant = LINE_ARROW_SCRIPT.new(10, 0, [Vector2i.ZERO, Vector2i.RIGHT])
	var blocker: Variant = LINE_ARROW_SCRIPT.new(20, 0, [Vector2i(2, 1), Vector2i(2, 0)])
	level.line_arrows = [rear, blocker]
	var grid := ArrowHuntGrid.new(level)
	var blocked_sweep := grid.sweep(10)
	_check(failures, int(blocked_sweep.blocker_id) == 20 and int(blocked_sweep.steps) == 1, "line sweep checks every ray cell from the head")
	_check(failures, int(grid.try_remove(10).result) == ArrowHuntGrid.RemovalResult.BLOCKED and grid.is_active(10), "blocked line tap leaves its state unchanged")
	_check(failures, grid.is_free(20), "line whose head ray reaches the edge is free")
	var removed_blocker := grid.try_remove(20)
	_check(failures, int(removed_blocker.result) == ArrowHuntGrid.RemovalResult.REMOVED and grid.is_free(10), "removing a line blocker opens the ray")
	var solution := ArrowHuntSolver.solve(level)
	_check(failures, bool(solution.solvable) and solution.waves == [[20], [10]], "line-arrow solver returns the dependency order")
	var bent: Variant = LINE_ARROW_SCRIPT.new(30, 0, [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(1, 1)])
	var initial_positions: Array[Vector2] = bent.snake_positions_at(0.0)
	var mid_positions: Array[Vector2] = bent.snake_positions_at(0.5)
	var moved_positions: Array[Vector2] = bent.snake_positions_at(1.0)
	_check(failures, initial_positions.size() == bent.cells.size() and initial_positions[0] == Vector2.ZERO and initial_positions[2] == Vector2(1.0, 1.0), "snake path starts in tail-to-head order")
	_check(failures, mid_positions.size() == bent.cells.size() and mid_positions == [Vector2(0.5, 0), Vector2(1, 0.5), Vector2(1, 1.5)], "snake body follows its bent path during fractional movement")
	_check(failures, moved_positions.size() == bent.cells.size() and moved_positions == [Vector2(1, 0), Vector2(1, 1), Vector2(1, 2)], "snake movement preserves line length and path order")
	var moving_mesh := LINE_ARROW_MESH_BUILDER.build_from_centers([Vector2(0.5, 0.5), Vector2(1.5, 0.5), Vector2(1.5, 1.5)], Vector2.DOWN)
	var advanced_mesh := LINE_ARROW_MESH_BUILDER.build_from_centers([Vector2(1.0, 0.5), Vector2(1.5, 1.0), Vector2(1.5, 2.0)], Vector2.DOWN)
	_check(failures, moving_mesh.get_surface_count() == 1 and advanced_mesh.get_aabb().end.y > moving_mesh.get_aabb().end.y, "line-flight mesh rebuild follows the advancing snake path")
	var pick_level := ArrowHuntLevel.new()
	pick_level.shape = shape
	pick_level.face_regions = [region]
	pick_level.line_arrows = [bent]
	var renderer := ARROW_HUNT_RENDERER.new() as ArrowHuntRenderer
	renderer.setup(pick_level, ARROW_HUNT_GRID.new(pick_level))
	var cube_view := renderer.get_node_or_null("SolidArrowHuntCube") as MeshInstance3D
	var cube_material: StandardMaterial3D = cube_view.material_override as StandardMaterial3D if cube_view != null else null
	_check(failures, cube_material != null and cube_material.albedo_color.is_equal_approx(Color.WHITE), "Arrow Hunt cube material is opaque white")
	_check(failures, cube_material != null and is_equal_approx(cube_material.roughness, 0.90) and cube_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and is_zero_approx(cube_view.transparency), "Arrow Hunt cube material uses roughness 0.90 with no transparency")
	_check(failures, cube_material != null and cube_material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and cube_material.vertex_color_use_as_albedo, "Arrow Hunt cube uses stable face colors instead of ambient tint")
	var cube_arrays: Array = cube_view.mesh.surface_get_arrays(0) if cube_view != null else []
	var cube_normals: PackedVector3Array = cube_arrays[Mesh.ARRAY_NORMAL] if not cube_arrays.is_empty() else PackedVector3Array()
	var cube_colors: PackedColorArray = cube_arrays[Mesh.ARRAY_COLOR] if not cube_arrays.is_empty() else PackedColorArray()
	var has_white_top := false
	var has_gray_sides := false
	for vertex_index in mini(cube_normals.size(), cube_colors.size()):
		var normal := cube_normals[vertex_index]
		var color := cube_colors[vertex_index]
		has_white_top = has_white_top or (normal.y > 0.99 and color.is_equal_approx(Color.WHITE))
		has_gray_sides = has_gray_sides or ((absf(normal.x) > 0.99 or absf(normal.z) > 0.99) and color.is_equal_approx(Color("#E9EDF2")))
	_check(failures, has_white_top and has_gray_sides, "Arrow Hunt cube encodes white top and soft-gray side faces")
	var pick_area := renderer.get_node_or_null("LineArrowPickArea_30") as Area3D
	var pick_cells := 0
	var body_cells_match := true
	if pick_area != null:
		for cell_index in bent.cells.size():
			var child := pick_area.get_node_or_null("PickCell_%d" % cell_index) as CollisionShape3D
			if child is CollisionShape3D and child.shape is BoxShape3D:
				pick_cells += 1
				var expected_position := Vector3(float(bent.cells[cell_index].x) + 0.5, float(bent.cells[cell_index].y) + 0.5, 0.05)
				body_cells_match = body_cells_match and child.position.is_equal_approx(expected_position)
				body_cells_match = body_cells_match and (child.shape as BoxShape3D).size.is_equal_approx(Vector3(0.90, 0.90, 0.10))
	_check(failures, pick_area != null and pick_cells == bent.cells.size() and body_cells_match, "picking hits every line body cell with a matching touch box")
	var hint_view := renderer.make_line_arrow_hint_instance(bent)
	_check(failures, hint_view != null and hint_view.mesh == renderer.get_node("LineArrow_30").mesh, "hint overlay follows the full bent line mesh")
	var static_bounds: AABB = (renderer.get_node("LineArrow_30") as MeshInstance3D).mesh.get_aabb()
	var edge_inset := LINE_ARROW_MESH_BUILDER.FACE_EDGE_INSET
	_check(failures, static_bounds.position.x >= edge_inset - 0.001 and static_bounds.position.y >= edge_inset - 0.001, "renderer applies the face seam inset to static lines")
	renderer.free()


static func _test_screen_space_picking(failures: Array[String]) -> void:
	_check(failures, ARROW_HUNT_HUD.move_counter_text(false, 4, 20) == "★★★" and ARROW_HUNT_HUD.move_counter_text(false, 4, 20, 2) == "★☆☆", "Challenge counter shows three mistake stars and removes one per blocked tap")
	_check(failures, ARROW_HUNT_HUD.move_counter_accessibility_description(false, 4, 20, 2) == "Challenge mistake stars remaining: 1 of 3. Each blocked arrow tap removes one star.", "Challenge counter explains the blocked-tap star rule")
	_check(failures, ARROW_HUNT_HUD.move_counter_text(true, 4, 20) == "4 moves" and ARROW_HUNT_HUD.move_counter_accessibility_description(true, 4, 20) == "Moves used: 4", "Zen counter shows moves used")
	var nearest_ray := ARROW_HUNT_PICKING.nearest_ray_candidate([
		{"arrow_id": 8, "distance": 3.0},
		{"arrow_id": 3, "distance": 1.0},
	])
	var tied_ray := ARROW_HUNT_PICKING.nearest_ray_candidate([
		{"arrow_id": 8, "distance": 1.0},
		{"arrow_id": 3, "distance": 1.0},
	])
	var invalid_ray := ARROW_HUNT_PICKING.nearest_ray_candidate([{"arrow_id": 4}])
	_check(failures, nearest_ray == 3 and tied_ray == 3 and invalid_ray == -1, "line ray picking prefers the nearest hit and uses a stable tie break")
	var candidates: Array[Dictionary] = [
		{"arrow_id": 8, "region_id": 4, "cell": Vector2i.ZERO, "screen_point": Vector2(0.0, 0.0)},
		{"arrow_id": 3, "region_id": 4, "cell": Vector2i.RIGHT, "screen_point": Vector2(3.0, 0.0)},
		{"arrow_id": 1, "region_id": 9, "cell": Vector2i.ZERO, "screen_point": Vector2(2.9, 0.0)},
	]
	var screen_pick := ArrowHuntPicking.nearest_screen_candidate(candidates, 4, Vector2(2.8, 0.0), 10.0)
	var uv_pick := ArrowHuntPicking.nearest_face_uv_candidate(candidates, 4, Vector2i.ZERO, 2.0)
	_check(failures, screen_pick == 3 and uv_pick == 8, "screen picking follows foreshortened proximity and ignores other face")
	_check(failures, ArrowHuntPicking.nearest_screen_candidate(candidates, 99, Vector2.ZERO, 10.0) == -1, "screen picking rejects untouched face")
	var bridge_level := ArrowHuntGenerator.build_level(15)
	var reg0 := bridge_level.face_regions[0]
	var reg1 := bridge_level.face_regions[1]
	var hit0 := ArrowHuntPicking.find_hit_region(bridge_level.face_regions, reg0.normal, reg0.plane_coordinate, reg0.local_cell_center(reg0.cells_2d[0]))
	var hit1 := ArrowHuntPicking.find_hit_region(bridge_level.face_regions, reg1.normal, reg1.plane_coordinate, reg1.local_cell_center(reg1.cells_2d[0]))
	_check(failures, hit0 != null and hit0.region_id == reg0.region_id, "find_hit_region resolves first coplanar region")
	_check(failures, hit1 != null and hit1.region_id == reg1.region_id, "find_hit_region resolves second disjoint coplanar region")


static func _test_trackball_pole_crossing(failures: Array[String]) -> void:
	var orientation := Basis.from_euler(Vector3(deg_to_rad(-34.0), deg_to_rad(-32.0), 0.0)).get_rotation_quaternion()
	for delta in [Vector2(0.0, -1200.0), Vector2(0.0, 2400.0), Vector2(680.0, -1700.0), Vector2(-1360.0, 3400.0)]:
		orientation = ArrowHuntTrackball.rotate_pixels(orientation, delta)
		var axes := ArrowHuntTrackball.projection_axes(orientation)
		_check(failures, ArrowHuntTrackball.is_finite_orientation(orientation), "orbit remains normalized across poles")
		_check(failures, (axes.right as Vector3).is_finite() and (axes.up as Vector3).is_finite(), "projected axes remain finite after roll")
	var arrow_direction := Vector3(ArrowHuntSurfaceBuilder.tangent_axes(Vector3i.RIGHT).u)
	_check(failures, arrow_direction.is_equal_approx(Vector3(0.0, 0.0, -1.0)), "camera rotation does not alter arrow world vector")


## Removes GDScript comments so prose in a comment is not mistaken for a code
## dependency. The scan is about what the rules execute, not what they document.
static func _strip_comments(source: String) -> String:
	var kept: Array[String] = []
	for line in source.split("\n"):
		var in_string := false
		var quote := ""
		var cut := line.length()
		for index in line.length():
			var character := line[index]
			if in_string:
				if character == "\\":
					continue
				if character == quote:
					in_string = false
			elif character == "\"" or character == "'":
				in_string = true
				quote = character
			elif character == "#":
				cut = index
				break
		kept.append(line.substr(0, cut))
	return "\n".join(kept)


static func _find_region(regions: Array[ArrowFaceRegion], normal: Vector3i, plane: int) -> ArrowFaceRegion:
	for region in regions:
		if region.normal == normal and region.plane_coordinate == plane:
			return region
	return null


static func _region_signature(regions: Array[ArrowFaceRegion]) -> String:
	var parts: Array[String] = []
	for region in regions:
		parts.append("%d:%s:%d:%s" % [region.region_id, str(region.normal), region.plane_coordinate, str(region.cells_2d)])
	return ";".join(parts)


static func _has_problem(problems: Array[String], fragment: String) -> bool:
	for problem in problems:
		if problem.contains(fragment):
			return true
	return false


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)


static func _test_shape_immutability_on_removal(failures: Array[String]) -> void:
	# Removing arrows must not change the underlying shape.
	var shape := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT, Vector3i.UP], "shape_immutability")
	var initial_cells := shape.cells.duplicate()
	var initial_dims := shape.dimensions()
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = regions
	var reg: ArrowFaceRegion = regions[0]
	level.arrows = [
		SurfaceArrow.new(1, reg.region_id, reg.cells_2d[0], Vector2i.RIGHT),
	]
	var grid := ArrowHuntGrid.new(level)
	var res := grid.try_remove(1)
	_check(failures, int(res.result) == ArrowHuntGrid.RemovalResult.REMOVED, "arrow removal succeeds")
	_check(failures, shape.cells == initial_cells, "shape cells remain strictly unchanged after removal")
	_check(failures, shape.dimensions() == initial_dims, "shape dimensions remain strictly unchanged after removal")
	_check(failures, shape.display_name == "shape_immutability", "shape name remains unchanged")


static func _test_sweep_edge_cases(failures: Array[String]) -> void:
	# Sweep edge cases: outward-facing border, edge-following arrow, and diagonals.
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "cube_edge_cases")
	var region := ArrowFaceRegion.new(
		0, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = [region]
	# Arrow at (1, 1) points RIGHT (outside the region after one step).
	# Arrow at (0, 0) points RIGHT (sweeps through (1, 0)).
	# Arrow at (0, 1) is diagonal to (1, 0).
	level.arrows = [
		SurfaceArrow.new(100, 0, Vector2i(1, 1), Vector2i.RIGHT), # immediately exits at the edge
		SurfaceArrow.new(101, 0, Vector2i(0, 0), Vector2i.RIGHT), # follows Y=0 toward (1, 0)
		SurfaceArrow.new(102, 0, Vector2i(1, 0), Vector2i.DOWN),  # blocks (0, 0) at (1, 0)
		SurfaceArrow.new(103, 0, Vector2i(0, 1), Vector2i.LEFT),  # diagonal from 102, free to the left
	]
	var grid := ArrowHuntGrid.new(level)
	# Arrow 100 is at the edge and points outward, so it is immediately free.
	_check(failures, grid.is_free(100), "outward-pointing border arrow is free immediately")
	# Arrow 101 points to (1, 0), where arrow 102 blocks it.
	_check(failures, not grid.is_free(101), "arrow along line is blocked by obstacle ahead")
	_check(failures, int(grid.sweep(101).blocker_id) == 102, "identified obstacle is exactly 102")
	# Arrow 103 is diagonal to 102 and clear along its own line.
	_check(failures, grid.is_free(103), "arrows in diagonal contact do not block each other")


static func _test_special_arrow_types(failures: Array[String]) -> void:
	var cube_shape := ArrowHuntShape.new([Vector3i.ZERO], "wrap test cube")
	var regions := ArrowHuntSurfaceBuilder.extract_regions(cube_shape)
	var right_face := _find_region(regions, Vector3i.RIGHT, 1)
	var top_face := _find_region(regions, Vector3i.UP, 1)
	var wrap_direction := _direction_for_world(right_face, Vector3i.UP)
	var wrap_level := ArrowHuntLevel.new()
	wrap_level.shape = cube_shape
	wrap_level.face_regions = regions
	wrap_level.arrows = [
		SurfaceArrow.new(0, right_face.region_id, right_face.cells_2d[0], wrap_direction, SurfaceArrow.ArrowType.WRAP),
		SurfaceArrow.new(1, top_face.region_id, top_face.cells_2d[0], Vector2i.RIGHT),
	]
	var wrap_grid := ArrowHuntGrid.new(wrap_level)
	var wrapped_path := wrap_grid.sweep(0)
	_check(failures, bool(wrapped_path.get("wrapped", false)), "wrap arrow crosses from a cube side onto the adjacent top face")
	_check(failures, int(wrapped_path.blocker_id) == 1 and not wrap_grid.is_free(0), "an arrow on the adjacent face blocks a wrap arrow")
	_check(failures, bool(ArrowHuntSolver.solve(wrap_level).solvable), "solver removes the adjacent-face blocker before the wrap arrow")
	wrap_grid.try_remove(1)
	_check(failures, wrap_grid.is_free(0), "wrap arrow exits after its adjacent-face blocker is removed")

	var strip_region := ArrowFaceRegion.new(0, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1), [Vector2i.ZERO, Vector2i.RIGHT])
	var strip_level := ArrowHuntLevel.new()
	strip_level.shape = ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "double arrow strip")
	strip_level.face_regions = [strip_region]
	strip_level.arrows = [
		SurfaceArrow.new(0, 0, Vector2i.ZERO, Vector2i.RIGHT, SurfaceArrow.ArrowType.DOUBLE_ENDED),
		SurfaceArrow.new(1, 0, Vector2i.RIGHT, Vector2i.RIGHT),
	]
	var double_grid := ArrowHuntGrid.new(strip_level)
	var chosen_path := double_grid.sweep(0)
	_check(failures, int(chosen_path.blocker_id) < 0 and chosen_path.direction_2d == Vector2i.LEFT, "double arrow uses its clear secondary direction when primary is blocked")
	strip_level.arrows = [SurfaceArrow.new(0, 0, Vector2i.ZERO, Vector2i.RIGHT, SurfaceArrow.ArrowType.DOUBLE_ENDED)]
	var both_clear_grid := ArrowHuntGrid.new(strip_level)
	_check(failures, both_clear_grid.sweep(0).direction_2d == Vector2i.RIGHT, "double arrow prefers primary when both directions are clear")
	_check(failures, bool(ArrowHuntSolver.solve(strip_level).solvable), "solver understands a double-ended arrow")


static func _test_special_type_generation(failures: Array[String]) -> void:
	var wrap_level := ArrowHuntGenerator.build_level(39)
	var double_level := ArrowHuntGenerator.build_level(79)
	_check(failures, not wrap_level.line_arrows.is_empty() and not double_level.line_arrows.is_empty(), "generated levels use line arrows after the former special-type thresholds")
	var generated_special_type := false
	for arrow in wrap_level.arrows + double_level.arrows:
		generated_special_type = generated_special_type or arrow.arrow_type != SurfaceArrow.ArrowType.STANDARD
	_check(failures, not generated_special_type, "generated line arrows do not use legacy wrap or double types")
	_check(failures, bool(ArrowHuntSolver.solve(wrap_level).solvable), "level 40 line arrows are solver-complete")
	_check(failures, bool(ArrowHuntSolver.solve(double_level).solvable), "level 80 line arrows are solver-complete")


static func _direction_for_world(region: ArrowFaceRegion, world_direction: Vector3i) -> Vector2i:
	for direction in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var world: Vector3i = region.local_u * direction.x + region.local_v * direction.y
		if world == world_direction:
			return direction
	return Vector2i.ZERO
