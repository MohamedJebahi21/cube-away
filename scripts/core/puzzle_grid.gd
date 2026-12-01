class_name PuzzleGrid
extends RefCounted
## Authoritative puzzle state. Integer cells in, results out, no scene tree.
##
## Rule (the whole game): a cube may leave when nothing occupies any cell of its
## exit ray before the ray leaves the level bounds. Empty cells never block, and
## the boundary plane is the goal, not an obstacle.
##
## The grid is the only thing that mutates state. Removal happens here, atomically,
## before any animation plays, so visuals can never contradict the rules.

enum RemovalResult { OK, NO_CUBE, BLOCKED }

## Returned by find_blocker() when the exit path is clear.
const NO_BLOCKER := Vector3i(-1000000, -1000000, -1000000)

var _definition: LevelDefinition
var _cells: Dictionary = {}


func _init(level: LevelDefinition) -> void:
	assert(level != null, "PuzzleGrid requires a level definition")
	_definition = level
	for cube in level.cubes:
		_cells[cube.cell] = cube


## Bounds belong to the level definition and never change during play, so they
## are read through it instead of being cached a second time here.
func bounds_min() -> Vector3i:
	return _definition.bounds_min


func bounds_max() -> Vector3i:
	return _definition.bounds_max


func is_in_bounds(cell: Vector3i) -> bool:
	return _definition.is_in_bounds(cell)


func is_occupied(cell: Vector3i) -> bool:
	return _cells.has(cell)


func get_cube(cell: Vector3i) -> GridCube:
	return _cells.get(cell, null) as GridCube


func remaining_count() -> int:
	return _cells.size()


func total_count() -> int:
	return _definition.cubes.size()


## The first cube standing in the exit ray of the cube at `cell`.
## Returns NO_BLOCKER when the cube is missing or its path is clear.
func find_blocker(cell: Vector3i) -> Vector3i:
	var cube := get_cube(cell)
	if cube == null:
		return NO_BLOCKER

	var step := Directions.vector(cube.exit_dir)
	var probe := cell + step
	while is_in_bounds(probe):
		if _cells.has(probe):
			return probe
		probe += step

	return NO_BLOCKER


## True when a cube exists at `cell` and its exit ray leaves the bounds unobstructed.
func is_exit_clear(cell: Vector3i) -> bool:
	if not _cells.has(cell):
		return false
	return find_blocker(cell) == NO_BLOCKER


## Returns all cubes whose exit rays are currently completely clear.
func get_clear_cubes() -> Array[GridCube]:
	var clear_cubes: Array[GridCube] = []
	for cube in cubes_in_play():
		if is_exit_clear(cube.cell):
			clear_cubes.append(cube)
	return clear_cubes


## Returns the first clear cube available to leave, or null if none are free.
func find_first_clear_cube() -> GridCube:
	for cube in cubes_in_play():
		if is_exit_clear(cube.cell):
			return cube
	return null


## Removes the cube at `cell` if the rules allow it. The only mutation in Phase 1.
func try_remove(cell: Vector3i) -> RemovalResult:
	if not _cells.has(cell):
		return RemovalResult.NO_CUBE
	if find_blocker(cell) != NO_BLOCKER:
		return RemovalResult.BLOCKED
	_cells.erase(cell)
	return RemovalResult.OK


## Cubes still in play, in the same stable order as remaining_cells_sorted().
func cubes_in_play() -> Array[GridCube]:
	var cubes: Array[GridCube] = []
	for cell in remaining_cells_sorted():
		cubes.append(_cells[cell])
	return cubes


## Remaining cells in a stable order (z, then y, then x) so tests and restarts
## reproduce identical results run to run.
func remaining_cells_sorted() -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for key in _cells.keys():
		cells.append(key)
	cells.sort_custom(_cell_less)
	return cells


static func _cell_less(a: Vector3i, b: Vector3i) -> bool:
	if a.z != b.z:
		return a.z < b.z
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
