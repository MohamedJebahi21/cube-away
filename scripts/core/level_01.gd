class_name Level01
extends RefCounted
## Level 1 - "First Light". The only Phase 1 puzzle, fully hand-defined.
##
## Layout is a 3x3 slab in the z = 0 layer plus one cube stacked above its centre.
## Dependency chains (blocker first):
##   0 -> 1 -> 2 -> 5 -> 6 -> 9    (the long spine, crosses all three axes)
##   0 -> 3 -> 4                   (a short side chain)
## Cubes 7 and 8 are free from the start. Starting free set: {0, 7, 8}.
## Because removal can only ever *clear* cells, any order that follows the chain
## solves the level; nothing here can dead-lock.

const BOUNDS_MIN := Vector3i(0, 0, 0)
const BOUNDS_MAX := Vector3i(2, 2, 1)


static func build() -> LevelDefinition:
	var level := LevelDefinition.new()
	level.level_name = "Level 1 - First Light"
	level.bounds_min = BOUNDS_MIN
	level.bounds_max = BOUNDS_MAX

	var entries: Array = [
		[Vector3i(2, 2, 0), Directions.Dir.PX],
		[Vector3i(1, 2, 0), Directions.Dir.PX],
		[Vector3i(0, 2, 0), Directions.Dir.PX],
		[Vector3i(2, 1, 0), Directions.Dir.PX],
		[Vector3i(2, 0, 0), Directions.Dir.PX],
		[Vector3i(0, 1, 0), Directions.Dir.PX],
		[Vector3i(1, 1, 0), Directions.Dir.NX],
		[Vector3i(1, 0, 0), Directions.Dir.NX],
		[Vector3i(0, 0, 0), Directions.Dir.NX],
		[Vector3i(1, 1, 1), Directions.Dir.NZ],
	]

	var next_id := 0
	for entry in entries:
		level.cubes.append(
			GridCube.new(next_id, entry[0], entry[1], next_id % 6)
		)
		next_id += 1
	CampaignLevelBuilder.apply_horizontal_exits(level, 0)

	return level


static func expected_cube_count() -> int:
	return 10
