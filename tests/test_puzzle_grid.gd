class_name TestPuzzleGrid
extends RefCounted
## Rule tests for PuzzleGrid. Pure logic, no scene tree, no rendering.

const D := Directions.Dir


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[puzzle_grid]")
	_test_lone_cube_escapes(failures)
	_test_nearest_blocker(failures)
	_test_off_axis_cube_does_not_block(failures)
	_test_empty_cells_are_traversable(failures)
	_test_removal_opens_a_path(failures)
	_test_blocked_removal_is_rejected(failures)
	_test_double_removal_is_rejected(failures)
	_test_bounds_are_fixed(failures)
	_test_negative_coordinates(failures)
	_test_level_validation(failures)
	_test_badge_direction_matches_projected_exit(failures)
	_test_fixed_horizontal_badge_axes(failures)
	return failures


# --- individual checks -------------------------------------------------------

## Also covers "a cube must not block itself": if the scan started at the cube's
## own cell instead of cell + dir, this lone cube would report itself as blocked.
static func _test_lone_cube_escapes(failures: Array[String]) -> void:
	for dir in Directions.ALL:
		var level := _level(Vector3i(0, 0, 0), Vector3i(0, 0, 0), [[Vector3i(0, 0, 0), dir]])
		var grid := PuzzleGrid.new(level)
		_check(
			failures,
			grid.is_exit_clear(Vector3i(0, 0, 0)),
			"lone cube escapes %s" % Directions.name_of(dir)
		)


static func _test_nearest_blocker(failures: Array[String]) -> void:
	var level := _level(
		Vector3i(0, 0, 0),
		Vector3i(3, 0, 0),
		[
			[Vector3i(0, 0, 0), D.PX],
			[Vector3i(2, 0, 0), D.NX],
			[Vector3i(3, 0, 0), D.NX],
		]
	)
	var grid := PuzzleGrid.new(level)
	_check(
		failures,
		grid.find_blocker(Vector3i(0, 0, 0)) == Vector3i(2, 0, 0),
		"blocker reported is the nearest cube on the ray"
	)
	_check(
		failures,
		not grid.is_exit_clear(Vector3i(0, 0, 0)),
		"cube with a cube ahead of it is blocked"
	)


static func _test_off_axis_cube_does_not_block(failures: Array[String]) -> void:
	var level := _level(
		Vector3i(0, 0, 0),
		Vector3i(3, 3, 3),
		[
			[Vector3i(1, 1, 1), D.PX],
			[Vector3i(2, 2, 1), D.NX],
		]
	)
	var grid := PuzzleGrid.new(level)
	_check(
		failures,
		grid.is_exit_clear(Vector3i(1, 1, 1)),
		"a cube that is not on the ray does not block it"
	)


static func _test_empty_cells_are_traversable(failures: Array[String]) -> void:
	var level := _level(Vector3i(0, 0, 0), Vector3i(4, 0, 0), [[Vector3i(0, 0, 0), D.PX]])
	var grid := PuzzleGrid.new(level)
	_check(
		failures,
		grid.is_exit_clear(Vector3i(0, 0, 0)),
		"empty cells between cube and boundary do not block"
	)


static func _test_removal_opens_a_path(failures: Array[String]) -> void:
	var level := _level(
		Vector3i(0, 0, 0),
		Vector3i(2, 0, 0),
		[
			[Vector3i(0, 0, 0), D.PX],
			[Vector3i(1, 0, 0), D.PX],
		]
	)
	var grid := PuzzleGrid.new(level)
	_check(failures, not grid.is_exit_clear(Vector3i(0, 0, 0)), "rear cube starts blocked")
	_check(failures, grid.is_exit_clear(Vector3i(1, 0, 0)), "front cube starts clear")
	_check(
		failures,
		grid.try_remove(Vector3i(1, 0, 0)) == PuzzleGrid.RemovalResult.OK,
		"clear front cube is removed"
	)
	_check(
		failures,
		grid.is_exit_clear(Vector3i(0, 0, 0)),
		"removing the blocker frees the rear cube"
	)


static func _test_blocked_removal_is_rejected(failures: Array[String]) -> void:
	var level := _level(
		Vector3i(0, 0, 0),
		Vector3i(2, 0, 0),
		[
			[Vector3i(0, 0, 0), D.PX],
			[Vector3i(1, 0, 0), D.PX],
		]
	)
	var grid := PuzzleGrid.new(level)
	var result := grid.try_remove(Vector3i(0, 0, 0))
	_check(failures, result == PuzzleGrid.RemovalResult.BLOCKED, "blocked removal returns BLOCKED")
	_check(failures, grid.remaining_count() == 2, "blocked removal leaves state unchanged")
	_check(failures, grid.is_occupied(Vector3i(0, 0, 0)), "blocked cube is still occupied")


static func _test_double_removal_is_rejected(failures: Array[String]) -> void:
	var level := _level(Vector3i(0, 0, 0), Vector3i(1, 0, 0), [[Vector3i(0, 0, 0), D.NX]])
	var grid := PuzzleGrid.new(level)
	_check(failures, grid.try_remove(Vector3i(0, 0, 0)) == PuzzleGrid.RemovalResult.OK, "first removal succeeds")
	_check(failures, grid.remaining_count() == 0, "counter drops to zero after one removal")
	_check(
		failures,
		grid.try_remove(Vector3i(0, 0, 0)) == PuzzleGrid.RemovalResult.NO_CUBE,
		"second removal of the same cube is rejected (double-tap guard)"
	)
	_check(failures, grid.remaining_count() == 0, "counter cannot go negative")


static func _test_bounds_are_fixed(failures: Array[String]) -> void:
	var level := _level(
		Vector3i(0, 0, 0),
		Vector3i(3, 0, 0),
		[
			[Vector3i(0, 0, 0), D.PX],
			# Exits away from the inner cube, so it really is removable.
			[Vector3i(3, 0, 0), D.PX],
		]
	)
	var grid := PuzzleGrid.new(level)
	_check(failures, grid.is_in_bounds(Vector3i(3, 0, 0)), "declared boundary cell is in bounds")
	# Remove the outer cube, then confirm the boundary did not shrink with occupancy.
	grid.try_remove(Vector3i(3, 0, 0))
	_check(
		failures,
		grid.bounds_max() == Vector3i(3, 0, 0),
		"bounds stay fixed after removing the outermost cube"
	)
	_check(failures, grid.is_in_bounds(Vector3i(3, 0, 0)), "boundary cell still in bounds")
	_check(failures, grid.is_exit_clear(Vector3i(0, 0, 0)), "inner cube can leave once the path is clear")


static func _test_negative_coordinates(failures: Array[String]) -> void:
	var level := _level(
		Vector3i(-2, -2, -2),
		Vector3i(0, 0, 0),
		[
			[Vector3i(-2, 0, 0), D.NX],
			[Vector3i(0, 0, 0), D.NX],
		]
	)
	var grid := PuzzleGrid.new(level)
	_check(failures, grid.is_exit_clear(Vector3i(-2, 0, 0)), "cube on the negative boundary escapes -X")
	_check(
		failures,
		grid.find_blocker(Vector3i(0, 0, 0)) == Vector3i(-2, 0, 0),
		"negative-coordinate ray finds its blocker"
	)


static func _test_level_validation(failures: Array[String]) -> void:
	var good := Level01.build()
	_check(failures, good.validate().is_empty(), "a well-formed level validates with no problems")

	var duplicate_cell := _level(
		Vector3i(0, 0, 0),
		Vector3i(2, 0, 0),
		[[Vector3i(1, 0, 0), D.PX], [Vector3i(1, 0, 0), D.NX]]
	)
	_check(failures, not duplicate_cell.validate().is_empty(), "duplicate cell is reported")

	var duplicate_id := LevelDefinition.new()
	duplicate_id.bounds_min = Vector3i.ZERO
	duplicate_id.bounds_max = Vector3i(2, 0, 0)
	duplicate_id.cubes.append(GridCube.new(4, Vector3i(0, 0, 0), D.PX))
	duplicate_id.cubes.append(GridCube.new(4, Vector3i(1, 0, 0), D.PX))
	_check(failures, not duplicate_id.validate().is_empty(), "duplicate cube id is reported")

	var outside := _level(Vector3i(0, 0, 0), Vector3i(1, 0, 0), [[Vector3i(5, 0, 0), D.PX]])
	_check(failures, not outside.validate().is_empty(), "cube outside bounds is reported")

	var empty := LevelDefinition.new()
	empty.bounds_min = Vector3i.ZERO
	empty.bounds_max = Vector3i.ZERO
	_check(failures, not empty.validate().is_empty(), "empty level is reported")

	var invalid_direction := LevelDefinition.new()
	invalid_direction.bounds_min = Vector3i.ZERO
	invalid_direction.bounds_max = Vector3i.ZERO
	var invalid_cube := GridCube.new(1, Vector3i.ZERO, D.PX)
	invalid_cube.set("exit_dir", 6)
	invalid_direction.cubes.append(invalid_cube)
	_check(
		failures,
		not invalid_direction.validate().is_empty(),
		"an invalid exit direction is reported before gameplay"
	)


static func _test_badge_direction_matches_projected_exit(failures: Array[String]) -> void:
	for camera_yaw_deg in [-120.0, -32.0, 0.0, 90.0, 175.0]:
		var camera_basis := Basis(Vector3.UP, deg_to_rad(camera_yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(-46.0))
		for dir in Directions.ALL:
			var badge_yaw := Directions.badge_yaw_for_camera(dir, camera_basis)
			var badge_forward := Vector3(sin(badge_yaw), 0.0, cos(badge_yaw))
			var exit_vector := Vector3(Directions.vector(dir))
			var badge_screen := Vector2(badge_forward.dot(camera_basis.x), badge_forward.dot(camera_basis.y))
			var exit_screen := Vector2(exit_vector.dot(camera_basis.x), exit_vector.dot(camera_basis.y))
			var aligned := badge_screen.dot(exit_screen) > 0.0 and absf(
				badge_screen.x * exit_screen.y - badge_screen.y * exit_screen.x
			) < 0.0001
			_check(
				failures,
				aligned,
				"top badge points with %s exit at camera yaw %s" % [Directions.name_of(dir), str(camera_yaw_deg)]
			)

	# Perspective projection changes the apparent X/Z axes from cube to cube.
	# The yaw solver must preserve the target screen direction for any non-singular
	# projected basis, including off-center cubes near the edge of the board.
	var projected_x := Vector2(0.73, 0.21)
	var projected_z := Vector2(-0.28, 0.64)
	for expected_yaw in [-2.4, -1.1, -0.2, 0.8, 2.2]:
		var projected_exit := projected_x * sin(expected_yaw) + projected_z * cos(expected_yaw)
		var solved_yaw := Directions.badge_yaw_from_projected_vectors(
			projected_exit, projected_x, projected_z
		)
		var projected_badge := projected_x * sin(solved_yaw) + projected_z * cos(solved_yaw)
		var aligned := projected_badge.dot(projected_exit) > 0.0 and absf(
			projected_badge.x * projected_exit.y - projected_badge.y * projected_exit.x
		) < 0.0001
		_check(failures, aligned, "perspective badge yaw follows projected exit at yaw %s" % str(expected_yaw))


static func _test_fixed_horizontal_badge_axes(failures: Array[String]) -> void:
	for dir in [D.PX, D.NX, D.PZ, D.NZ]:
		var yaw := Directions.badge_yaw(dir)
		var arrow_world := Vector3(sin(yaw), 0.0, cos(yaw))
		var expected := Vector3(Directions.vector(dir))
		_check(
			failures,
			arrow_world.distance_to(expected) < 0.0001,
			"fixed badge arrow matches %s world exit" % Directions.name_of(dir)
		)


# --- helpers -----------------------------------------------------------------

static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)


static func _level(min_cell: Vector3i, max_cell: Vector3i, entries: Array) -> LevelDefinition:
	var level := LevelDefinition.new()
	level.level_name = "test"
	level.bounds_min = min_cell
	level.bounds_max = max_cell
	var next_id := 0
	for entry in entries:
		level.cubes.append(GridCube.new(next_id, entry[0], entry[1], 0))
		next_id += 1
	return level
