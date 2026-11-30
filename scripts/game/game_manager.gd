extends Node3D
## Session coordinator: loads the level, turns taps into cube requests, updates HUD.
##
## Deliberately thin. Rules are in PuzzleGrid, visuals in Board/CubeView,
## gestures in TapOrbitInput, camera in OrbitCamera. This script only connects them.

const CUBE_COLLISION_LAYER := 1
const RAY_LENGTH := 500.0

@onready var _board: Board = $Board
@onready var _camera_rig: OrbitCamera = $CameraRig
@onready var _pointer: TapOrbitInput = $InputController
@onready var _hud: HUD = $HUD

var _hovered_cell := Vector3i.ZERO
var _has_hover := false


func _ready() -> void:
	_pointer.setup(_camera_rig)
	_pointer.tap_requested.connect(_on_tap_requested)
	_pointer.hover_requested.connect(_on_hover_requested)
	_board.cube_removed.connect(_on_cube_removed)
	_board.remove_blocked.connect(_on_remove_blocked)
	_board.cleared.connect(_on_board_cleared)
	_hud.restart_pressed.connect(_restart_level)
	_start_level()


func _start_level() -> void:
	var level := Level01.build()
	var problems := level.validate()
	if not problems.is_empty():
		for problem in problems:
			push_error("%s: %s" % [level.level_name, problem])

	_board.build(level)
	_hud.set_level_name(level.level_name)
	_hud.set_counts(_board.remaining_count(), _board.total_count())
	_hud.show_complete(false)
	_pointer.reset_gesture()
	_clear_hover()


func _restart_level() -> void:
	_start_level()
	_camera_rig.reset_view()


func _on_tap_requested(screen_position: Vector2) -> void:
	var cell: Variant = _cell_at_screen(screen_position)
	if cell == null:
		return
	_clear_hover()
	_board.request_remove(cell)


func _on_hover_requested(screen_position: Vector2) -> void:
	var cell: Variant = _cell_at_screen(screen_position)

	if cell == null:
		_clear_hover()
		return
	if _has_hover and _hovered_cell == cell:
		return

	_clear_hover()
	_hovered_cell = cell
	_has_hover = true
	var view := _board.view_at(cell)
	if view != null:
		view.set_hovered(true)


func _on_cube_removed(cell: Vector3i, remaining: int) -> void:
	_hud.set_counts(remaining, _board.total_count())
	if _has_hover and _hovered_cell == cell:
		_clear_hover()


func _on_remove_blocked(_cell: Vector3i, _blocker: Vector3i) -> void:
	# The cube itself shakes; nothing else to do yet.
	pass


func _on_board_cleared() -> void:
	_hud.show_complete(true)


func _clear_hover() -> void:
	if _has_hover:
		var view := _board.view_at(_hovered_cell)
		if view != null:
			view.set_hovered(false)
	_has_hover = false


## Grid cell under a screen position, or null. Raycast is against cube colliders
## only; the rule decision is still made by PuzzleGrid afterwards.
func _cell_at_screen(screen_position: Vector2) -> Variant:
	var camera := _camera_rig.get_camera()
	if camera == null:
		return null

	var origin := camera.project_ray_origin(screen_position)
	var target := origin + camera.project_ray_normal(screen_position) * RAY_LENGTH
	var query := PhysicsRayQueryParameters3D.create(origin, target, CUBE_COLLISION_LAYER)
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null

	var collider := hit.get("collider") as Node
	if collider == null:
		return null
	var owner_view := collider.get_parent()
	if not (owner_view is CubeView):
		return null
	return (owner_view as CubeView).cell()
