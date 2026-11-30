class_name Board
extends Node3D
## Owns the PuzzleGrid instance and its visual cubes.
##
## Responsibilities: build the board from a level, own the cell <-> world
## conversion, run the removal animation, report rule outcomes upward.
## It never decides the rules itself - PuzzleGrid does.

signal cube_removed(cell: Vector3i, remaining: int)
signal cleared()

const CUBE_SCENE: PackedScene = preload("res://scenes/cube.tscn")
const CELL_SIZE := 1.0

var _grid: PuzzleGrid = null
var _views: Dictionary = {}
var _center := Vector3.ZERO


func build(level: LevelDefinition) -> void:
	_clear_views()
	_grid = PuzzleGrid.new(level)
	_center = _compute_center(_grid)

	var index := 0
	for cube in _grid.cubes_in_play():
		var view: CubeView = CUBE_SCENE.instantiate()
		view.setup(cube)
		var world_pos := cell_to_world(cube.cell)
		view.set_rest_position(world_pos)
		add_child(view)
		# Staggered drop-in: presentation only, colliders are live immediately.
		view.play_intro(float(index) * 0.035)
		_views[cube.cell] = view
		index += 1


func has_grid() -> bool:
	return _grid != null


func remaining_count() -> int:
	return _grid.remaining_count() if _grid != null else 0


func total_count() -> int:
	return _grid.total_count() if _grid != null else 0


## Cells still in play, in a stable order. Read-only view for tests.
func cells_in_play() -> Array[Vector3i]:
	if _grid == null:
		return []
	return _grid.remaining_cells_sorted()


func view_at(cell: Vector3i) -> CubeView:
	return _views.get(cell, null) as CubeView


## Asks the grid to remove a cube, then reflects the outcome in the scene.
## Returns the rule result so callers (and tests) can assert on it.
func request_remove(cell: Vector3i) -> PuzzleGrid.RemovalResult:
	if _grid == null:
		return PuzzleGrid.RemovalResult.NO_CUBE

	var cube := _grid.get_cube(cell)
	if cube == null:
		return PuzzleGrid.RemovalResult.NO_CUBE

	var result := _grid.try_remove(cell)
	var view := view_at(cell)

	if result == PuzzleGrid.RemovalResult.OK:
		_views.erase(cell)
		if view != null:
			view.fly_out(cube.exit_vector())
		cube_removed.emit(cell, _grid.remaining_count())
		if _grid.remaining_count() == 0:
			cleared.emit()
	elif view != null:
		view.play_blocked()

	return result


func cell_to_world(cell: Vector3i) -> Vector3:
	return (Vector3(cell) + Vector3(0.5, 0.5, 0.5) - _center) * CELL_SIZE


## Board centre in cell units, so a level is always framed by the camera.
static func _compute_center(grid: PuzzleGrid) -> Vector3:
	var lo := Vector3(grid.bounds_min())
	var hi := Vector3(grid.bounds_max() + Vector3i.ONE)
	return (lo + hi) * 0.5


func _clear_views() -> void:
	for child in get_children():
		if is_instance_valid(child):
			child.queue_free()
	_views.clear()
