class_name Level05
extends RefCounted
## Level 5 - Monolith. Handcrafted, deterministic, validated puzzle.

const BOUNDS_MIN := Vector3i(0, 0, 0)
const BOUNDS_MAX := Vector3i(2, 2, 2)


static func build() -> LevelDefinition:
	var level := LevelDefinition.new()
	level.level_name = "Level 5 - Monolith"
	level.bounds_min = BOUNDS_MIN
	level.bounds_max = BOUNDS_MAX

	var entries: Array = [
		[Vector3i(0, 0, 0), Directions.Dir.PY],
		[Vector3i(0, 0, 1), Directions.Dir.PX],
		[Vector3i(0, 0, 2), Directions.Dir.PY],
		[Vector3i(0, 1, 0), Directions.Dir.PY],
		[Vector3i(0, 1, 1), Directions.Dir.PZ],
		[Vector3i(0, 1, 2), Directions.Dir.PZ],
		[Vector3i(0, 2, 0), Directions.Dir.NX],
		[Vector3i(0, 2, 1), Directions.Dir.NZ],
		[Vector3i(0, 2, 2), Directions.Dir.NZ],
		[Vector3i(1, 0, 0), Directions.Dir.NX],
		[Vector3i(1, 0, 1), Directions.Dir.PX],
		[Vector3i(1, 0, 2), Directions.Dir.NZ],
		[Vector3i(1, 1, 0), Directions.Dir.NX],
		[Vector3i(1, 1, 2), Directions.Dir.NX],
		[Vector3i(1, 2, 0), Directions.Dir.NX],
		[Vector3i(1, 2, 1), Directions.Dir.NX],
		[Vector3i(1, 2, 2), Directions.Dir.PX],
		[Vector3i(2, 0, 0), Directions.Dir.NX],
		[Vector3i(2, 0, 1), Directions.Dir.NZ],
		[Vector3i(2, 0, 2), Directions.Dir.NX],
		[Vector3i(2, 1, 0), Directions.Dir.PX],
		[Vector3i(2, 1, 1), Directions.Dir.NY],
		[Vector3i(2, 1, 2), Directions.Dir.NX],
		[Vector3i(2, 2, 0), Directions.Dir.NY],
		[Vector3i(2, 2, 1), Directions.Dir.NX],
		[Vector3i(2, 2, 2), Directions.Dir.PX],
	]

	var next_id := 0
	for entry in entries:
		level.cubes.append(
			GridCube.new(next_id, entry[0], entry[1], next_id % 6)
		)
		next_id += 1

	return level


static func expected_cube_count() -> int:
	return 26

