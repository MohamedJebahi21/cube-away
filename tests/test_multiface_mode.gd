class_name TestMultiFaceMode
extends RefCounted

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[multi-face rules]")
	_test_clear_exit_all_axes(failures)
	_test_blocked_exit_all_axes(failures)
	_test_face_validation(failures)
	_test_legacy_vertical_rejection(failures)
	_test_vertical_animation_distance(failures)
	_test_demo_levels(failures)
	_test_face_arrow_basis(failures)
	_test_legacy_campaign_fingerprint(failures)
	return failures


static func _test_clear_exit_all_axes(failures: Array[String]) -> void:
	for direction in Directions.ALL:
		var cell := Vector3i(1, 1, 1)
		var vector := Directions.vector(direction)
		if vector.x > 0: cell.x = 2
		elif vector.x < 0: cell.x = 0
		elif vector.y > 0: cell.y = 2
		elif vector.y < 0: cell.y = 0
		elif vector.z > 0: cell.z = 2
		else: cell.z = 0
		var level := _new_multiface_level()
		level.cubes.append(GridCube.new(1, cell, direction, 0, _perpendicular_face(direction)))
		_check(failures, level.validate().is_empty(), "%s single-cube multi-face level validates" % Directions.name_of(direction))
		var grid := PuzzleGrid.new(level)
		_check(failures, grid.is_exit_clear(cell), "%s path clears to the boundary" % Directions.name_of(direction))
		_check(failures, grid.try_remove(cell) == PuzzleGrid.RemovalResult.OK, "%s cube commits removal" % Directions.name_of(direction))


static func _test_blocked_exit_all_axes(failures: Array[String]) -> void:
	for direction in Directions.ALL:
		var cell := Vector3i.ONE
		var blocker_cell := cell + Directions.vector(direction)
		var level := _new_multiface_level()
		level.cubes.append(GridCube.new(1, cell, direction, 0, _perpendicular_face(direction)))
		var opposite := _opposite(direction)
		level.cubes.append(GridCube.new(2, blocker_cell, opposite, 1, _perpendicular_face(opposite)))
		var grid := PuzzleGrid.new(level)
		_check(failures, grid.find_blocker(cell) == blocker_cell, "%s reports its first blocker" % Directions.name_of(direction))
		_check(failures, grid.try_remove(cell) == PuzzleGrid.RemovalResult.BLOCKED, "%s blocked path preserves the cube" % Directions.name_of(direction))


static func _test_face_validation(failures: Array[String]) -> void:
	var valid := _new_multiface_level()
	valid.cubes.append(GridCube.new(1, Vector3i.ZERO, Directions.Dir.PY, 0, Directions.Dir.NX))
	_check(failures, valid.validate().is_empty(), "an exposed perpendicular arrow face validates")

	var buried := _new_multiface_level()
	buried.cubes.append(GridCube.new(1, Vector3i.ZERO, Directions.Dir.PY, 0, Directions.Dir.PX))
	buried.cubes.append(GridCube.new(2, Vector3i.RIGHT, Directions.Dir.PY, 1, Directions.Dir.NX))
	_check(failures, _has_problem(buried.validate(), "buried"), "an arrow face facing an occupied neighbor is rejected")

	var non_tangent := _new_multiface_level()
	non_tangent.cubes.append(GridCube.new(1, Vector3i.ZERO, Directions.Dir.PX, 0, Directions.Dir.PX))
	_check(failures, _has_problem(non_tangent.validate(), "plane"), "an arrow normal to its face is rejected")


static func _test_legacy_vertical_rejection(failures: Array[String]) -> void:
	var level := LevelDefinition.new()
	level.bounds_min = Vector3i.ZERO
	level.bounds_max = Vector3i.ZERO
	level.cubes.append(GridCube.new(1, Vector3i.ZERO, Directions.Dir.PY))
	_check(failures, not level.validate().is_empty(), "legacy levels still reject vertical exits")


static func _test_vertical_animation_distance(failures: Array[String]) -> void:
	var up := Board.exit_travel_distance_for_bounds(Vector3i(1, 1, 1), Vector3i.UP, Vector3i.ZERO, Vector3i(2, 2, 2))
	var down := Board.exit_travel_distance_for_bounds(Vector3i(1, 1, 1), Vector3i.DOWN, Vector3i.ZERO, Vector3i(2, 2, 2))
	_check(failures, is_equal_approx(up, down) and up > 2.0, "vertical exits animate beyond both board faces")


static func _test_demo_levels(failures: Array[String]) -> void:
	var all_faces := {}
	var all_exits := {}
	_check(failures, MultiFaceDemoCatalog.get_demo_count() == 3, "three separate multi-face demo levels are available")
	for demo_index in MultiFaceDemoCatalog.get_demo_count():
		var level := MultiFaceDemoCatalog.get_level(demo_index)
		_check(failures, level.rule_mode == LevelDefinition.RuleMode.MULTI_FACE, "demo %d opts into multi-face rules" % (demo_index + 1))
		_check(failures, level.validate().is_empty(), "demo %d has only exposed, in-plane arrows" % (demo_index + 1))
		var faces := {}
		for cube in level.cubes:
			faces[cube.arrow_face] = true
			all_faces[cube.arrow_face] = true
			all_exits[cube.exit_dir] = true
		_check(failures, faces.size() >= 3, "demo %d requires inspecting several arrow faces" % (demo_index + 1))
		_check(failures, _greedy_clear(PuzzleGrid.new(level)) == level.cubes.size(), "demo %d is solver-clearable" % (demo_index + 1))
	_check(failures, all_faces.size() == 6, "the demos use all six arrow-face normals")
	_check(failures, all_exits.size() == 6, "the demos exercise all six world exit directions")


static func _test_face_arrow_basis(failures: Array[String]) -> void:
	var pair_count := 0
	for face in Directions.ALL:
		for exit_dir in Directions.ALL:
			var normal := Vector3(Directions.vector(face))
			var forward := Vector3(Directions.vector(exit_dir))
			if not is_zero_approx(normal.dot(forward)):
				continue
			var arrow_basis := Directions.arrow_face_basis(face, exit_dir)
			_check(failures, arrow_basis.y.is_equal_approx(normal), "face %s badge normal matches the authored face" % Directions.name_of(face))
			_check(failures, arrow_basis.z.is_equal_approx(forward), "face %s arrow points along %s" % [Directions.name_of(face), Directions.name_of(exit_dir)])
			_check(failures, is_equal_approx(arrow_basis.determinant(), 1.0), "face %s arrow basis is not mirrored" % Directions.name_of(face))
			pair_count += 1
	_check(failures, pair_count == 24, "all 24 perpendicular face-direction combinations are supported")


static func _test_legacy_campaign_fingerprint(failures: Array[String]) -> void:
	var file := FileAccess.open("res://tests/fixtures/legacy_campaign_signatures.csv", FileAccess.READ)
	if file == null:
		_check(failures, false, "legacy campaign fingerprint fixture is available")
		return
	var index := 0
	while not file.eof_reached() and index < LevelCatalog.get_level_count():
		var columns := file.get_line().split(",")
		if columns.size() != 2:
			continue
		var level := LevelCatalog.get_level(index)
		var parts: Array[String] = [str(level.bounds_min), str(level.bounds_max)]
		for cube in level.cubes:
			parts.append("%d:%s:%d:%d" % [cube.id, str(cube.cell), cube.exit_dir, cube.palette_index])
		var context := HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		context.update(";".join(parts).to_utf8_buffer())
		_check(failures, int(columns[0]) == index and context.finish().hex_encode() == columns[1], "legacy campaign level %d is byte-for-byte structurally unchanged" % (index + 1))
		index += 1
	file.close()
	_check(failures, index == LevelCatalog.get_level_count(), "legacy fixture covers all 100 campaign levels")


static func _greedy_clear(grid: PuzzleGrid) -> int:
	var removed := 0
	var progressed := true
	while progressed and grid.remaining_count() > 0:
		progressed = false
		for cell in grid.remaining_cells_sorted():
			if grid.is_exit_clear(cell) and grid.try_remove(cell) == PuzzleGrid.RemovalResult.OK:
				removed += 1
				progressed = true
	return removed


static func _new_multiface_level() -> LevelDefinition:
	var level := LevelDefinition.new()
	level.rule_mode = LevelDefinition.RuleMode.MULTI_FACE
	level.bounds_min = Vector3i.ZERO
	level.bounds_max = Vector3i(2, 2, 2)
	return level


static func _perpendicular_face(direction: Directions.Dir) -> Directions.Dir:
	return Directions.Dir.PY if direction in [Directions.Dir.PX, Directions.Dir.NX, Directions.Dir.PZ, Directions.Dir.NZ] else Directions.Dir.PX


static func _opposite(direction: Directions.Dir) -> Directions.Dir:
	return [Directions.Dir.NX, Directions.Dir.PX, Directions.Dir.NY, Directions.Dir.PY, Directions.Dir.NZ, Directions.Dir.PZ][direction]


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
