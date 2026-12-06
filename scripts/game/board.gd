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
const REMOVAL_EFFECT_POOL_SCRIPT: Script = preload("res://scripts/game/removal_effect_pool.gd")
const CELL_SIZE := 1.0
const CUBE_HALF_SIZE := 0.49
const EXIT_CLEARANCE := 0.35

var _grid: PuzzleGrid = null
var _views: Dictionary = {}
var _center := Vector3.ZERO
var _hybrid_indicators_enabled := false
var _indicator_camera: Camera3D = null
var _indicator_refresh_elapsed := 0.0
var _removal_effect_pool: Node = null
var reduced_motion_enabled := false
var high_contrast_palette_enabled := false


func _ready() -> void:
	_removal_effect_pool = REMOVAL_EFFECT_POOL_SCRIPT.new() as Node
	_removal_effect_pool.name = "RemovalEffectPool"
	add_child(_removal_effect_pool)


func build(level: LevelDefinition) -> void:
	_clear_views()
	_grid = PuzzleGrid.new(level)
	_center = _compute_center(_grid)
	_hybrid_indicators_enabled = false
	_indicator_refresh_elapsed = 0.0

	var cubes := _grid.cubes_in_play()
	var intro_step := minf(0.035, CubeView.MAX_INTRO_STAGGER / float(maxi(1, cubes.size() - 1)))
	var index := 0
	for cube in cubes:
		var view: CubeView = CUBE_SCENE.instantiate()
		view.setup(cube)
		view.set_high_contrast_palette_enabled(high_contrast_palette_enabled)
		var world_pos := cell_to_world(cube.cell)
		view.set_rest_position(world_pos)
		add_child(view)
		# Staggered drop-in: presentation only, colliders are live immediately.
		view.play_intro(float(index) * intro_step)
		_views[cube.cell] = view
		index += 1
	_refresh_face_exposure()


func _process(delta: float) -> void:
	if not _hybrid_indicators_enabled or _indicator_camera == null:
		return
	_indicator_refresh_elapsed += delta
	if _indicator_refresh_elapsed < 0.12:
		return
	_indicator_refresh_elapsed = 0.0
	refresh_hybrid_indicators_now()


func set_hybrid_indicator_mode(enabled: bool, camera: Camera3D) -> void:
	_hybrid_indicators_enabled = enabled
	_indicator_camera = camera
	for view in _views.values():
		(view as CubeView).configure_hybrid_indicators(
			enabled,
			_exposed_side_faces_for((view as CubeView).cell()),
			_has_higher_cube((view as CubeView).cell())
		)
	if enabled:
		refresh_hybrid_indicators_now()


func refresh_hybrid_indicators_now() -> void:
	if not _hybrid_indicators_enabled or _indicator_camera == null or _grid == null:
		return
	var space_state := get_world_3d().direct_space_state
	for view in _views.values():
		var cube_view := view as CubeView
		cube_view.refresh_hybrid_indicators(_indicator_camera, space_state)


func hybrid_indicator_metrics() -> Dictionary:
	var visible := 0
	var center_selectable := 0
	var visually_identifiable := 0
	var cue_readable := 0
	var fallback := 0
	for view in _views.values():
		var cube_view := view as CubeView
		if cube_view._visible_screen_samples > 0:
			visible += 1
		if cube_view._center_ray_selectable:
			center_selectable += 1
		if cube_view._visually_identifiable:
			visually_identifiable += 1
		if cube_view._direction_cue_readable:
			cue_readable += 1
		if cube_view._fallback_visible:
			fallback += 1
	return {
		"visible": visible,
		"selectable": center_selectable,
		"identifiable": visually_identifiable,
		"cue_readable": cue_readable,
		"fallback": fallback,
		"total": _views.size(),
	}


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


func get_free_cubes() -> Array[GridCube]:
	if _grid == null:
		return []
	return _grid.get_clear_cubes()


func show_hint() -> Vector3i:
	if _grid == null:
		return PuzzleGrid.NO_BLOCKER
	var clear_cube := _grid.find_first_clear_cube()
	if clear_cube == null:
		return PuzzleGrid.NO_BLOCKER
	var view := view_at(clear_cube.cell)
	if view != null:
		view.play_hint()
	return clear_cube.cell


func direction_name_for_cell(cell: Vector3i) -> String:
	if _grid == null:
		return ""
	var cube := _grid.get_cube(cell)
	return Directions.name_of(cube.exit_dir) if cube != null else ""


func arrow_face_name_for_cell(cell: Vector3i) -> String:
	if _grid == null:
		return ""
	var cube := _grid.get_cube(cell)
	return "the %s face" % Directions.face_name(cube.arrow_face) if cube != null else ""


func is_multi_face_mode() -> bool:
	return _grid != null and _grid._definition.rule_mode == LevelDefinition.RuleMode.MULTI_FACE


func blocker_for_cell(cell: Vector3i) -> Vector3i:
	return _grid.find_blocker(cell) if _grid != null else PuzzleGrid.NO_BLOCKER


func set_high_contrast_palette_enabled(enabled: bool) -> void:
	high_contrast_palette_enabled = enabled
	for view_value in _views.values():
		(view_value as CubeView).set_high_contrast_palette_enabled(enabled)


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
			if _removal_effect_pool != null:
				_removal_effect_pool.call("burst", view.global_position, CubeView.MOVE_ARROW_COLOR, reduced_motion_enabled)
			view.fly_out(cube.exit_vector(), exit_travel_distance(cell, cube.exit_vector()), reduced_motion_enabled)
		_refresh_face_exposure()
		if _hybrid_indicators_enabled:
			refresh_hybrid_indicators_now()
		cube_removed.emit(cell, _grid.remaining_count())
		if _grid.remaining_count() == 0:
			cleared.emit()
	elif view != null:
		var blocker_cell := _grid.find_blocker(cell)
		if blocker_cell != PuzzleGrid.NO_BLOCKER:
			var direction := Vector3(Directions.vector(cube.exit_dir))
			view.play_blocked(cell_to_world(blocker_cell), direction)

	return result


func exit_travel_distance(cell: Vector3i, direction: Vector3i) -> float:
	if _grid == null:
		return 0.0
	return exit_travel_distance_for_bounds(cell, direction, _grid.bounds_min(), _grid.bounds_max())


static func exit_travel_distance_for_bounds(
	cell: Vector3i,
	direction: Vector3i,
	bounds_min: Vector3i,
	bounds_max: Vector3i
) -> float:
	var distance_to_boundary := 0.0
	if direction.x > 0:
		distance_to_boundary = float(bounds_max.x - cell.x) + 0.5
	elif direction.x < 0:
		distance_to_boundary = float(cell.x - bounds_min.x) + 0.5
	elif direction.y > 0:
		distance_to_boundary = float(bounds_max.y - cell.y) + 0.5
	elif direction.y < 0:
		distance_to_boundary = float(cell.y - bounds_min.y) + 0.5
	elif direction.z > 0:
		distance_to_boundary = float(bounds_max.z - cell.z) + 0.5
	elif direction.z < 0:
		distance_to_boundary = float(cell.z - bounds_min.z) + 0.5
	else:
		return 0.0
	return distance_to_boundary + CUBE_HALF_SIZE + EXIT_CLEARANCE


func cell_to_world(cell: Vector3i) -> Vector3:
	return (Vector3(cell) + Vector3(0.5, 0.5, 0.5) - _center) * CELL_SIZE


## Board centre in cell units, so a level is always framed by the camera.
static func _compute_center(grid: PuzzleGrid) -> Vector3:
	var lo := Vector3(grid.bounds_min())
	var hi := Vector3(grid.bounds_max() + Vector3i.ONE)
	return (lo + hi) * 0.5


func _clear_views() -> void:
	# Only cube views are rebuilt per level. The removal effect pool is created
	# once in _ready() and must survive build(), or no removal ever bursts.
	for child in get_children():
		if child is CubeView and is_instance_valid(child):
			child.queue_free()
	_views.clear()


func _refresh_face_exposure() -> void:
	if _grid == null:
		return
	# Exposure data only feeds the debug hybrid indicators. Production removals
	# must not pay for a board-wide scan on every cube they clear.
	if not _hybrid_indicators_enabled:
		return
	for view in _views.values():
		var cube_view := view as CubeView
		if cube_view != null:
			cube_view.configure_hybrid_indicators(
				_hybrid_indicators_enabled,
				_exposed_side_faces_for(cube_view.cell()),
				_has_higher_cube(cube_view.cell())
			)


func _exposed_side_faces_for(cell: Vector3i) -> Array[Vector3i]:
	var exposed: Array[Vector3i] = []
	for direction in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]:
		if _grid.get_cube(cell + direction) == null:
			exposed.append(direction)
	return exposed


func _has_higher_cube(cell: Vector3i) -> bool:
	var bounds_max := _grid.bounds_max()
	for y in range(cell.y + 1, bounds_max.y + 1):
		if _grid.get_cube(Vector3i(cell.x, y, cell.z)) != null:
			return true
	return false
