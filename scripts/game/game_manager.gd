extends Node3D
## Session coordinator: loads the level, turns taps into cube requests, updates HUD.
##
## Deliberately thin. Rules are in PuzzleGrid, visuals in Board/CubeView,
## gestures in TapOrbitInput, camera in OrbitCamera. This script connects them
## and coordinates campaign progression, audio, and persistence.

const CUBE_COLLISION_LAYER := 1
const RAY_LENGTH := 500.0

@onready var _board: Board = $Board
@onready var _camera_rig: OrbitCamera = $CameraRig
@onready var _pointer: TapOrbitInput = $InputController
@onready var _hud: HUD = $HUD

var _audio: AudioManager = null
var _ad_manager: AdManager = null

var _current_level_index := 0
var _highest_unlocked := 0
var _hovered_cell := Vector3i.ZERO
var _has_hover := false


func _ready() -> void:
	_setup_subsystems()

	_pointer.setup(_camera_rig)
	_pointer.tap_requested.connect(_on_tap_requested)
	_pointer.hover_requested.connect(_on_hover_requested)
	_board.cube_removed.connect(_on_cube_removed)
	_board.cleared.connect(_on_board_cleared)

	_hud.restart_pressed.connect(_restart_level)
	_hud.next_level_pressed.connect(_on_next_level)
	_hud.reset_camera_pressed.connect(_on_reset_camera)
	_hud.sound_toggle_pressed.connect(_on_sound_toggled)

	_load_saved_progression()
	_start_level()
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back_request()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			SaveManager.save_progress(_current_level_index, _highest_unlocked)


func _handle_back_request() -> void:
	if _hud != null and _hud.is_complete_visible():
		if LevelCatalog.has_next_level(_current_level_index):
			_on_next_level()
		else:
			_restart_level()
	elif _camera_rig != null:
		_camera_rig.reset_view()



func _setup_subsystems() -> void:
	_audio = AudioManager.new()
	_audio.name = "AudioManager"
	add_child(_audio)

	_ad_manager = AdManager.new()
	_ad_manager.name = "AdManager"
	add_child(_ad_manager)


func _load_saved_progression() -> void:
	var progress := SaveManager.load_progress()
	_current_level_index = progress.get("current_level", 0)
	_highest_unlocked = progress.get("highest_unlocked", 0)
	var sound_on: bool = progress.get("sound_enabled", true)
	if _audio != null:
		_audio.sound_enabled = sound_on
	_hud.update_sound_label(sound_on)


func _start_level() -> void:
	var level := LevelCatalog.get_level(_current_level_index)
	if level == null:
		level = Level01.build()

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
	# If restarting after beating the final campaign level, loop back to Level 1
	if _hud.is_complete_visible() and not LevelCatalog.has_next_level(_current_level_index):
		_current_level_index = 0
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
	_start_level()
	_camera_rig.reset_view()


func _on_next_level() -> void:
	if LevelCatalog.has_next_level(_current_level_index):
		_current_level_index += 1
		_highest_unlocked = maxi(_highest_unlocked, _current_level_index)
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
		_start_level()
		_camera_rig.reset_view()
	else:
		_current_level_index = 0
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
		_start_level()
		_camera_rig.reset_view()


func _on_reset_camera() -> void:
	_camera_rig.reset_view()


func _on_sound_toggled() -> void:
	if _audio != null:
		_audio.sound_enabled = not _audio.sound_enabled
		SaveManager.save_setting(SaveManager.KEY_SOUND, _audio.sound_enabled)
		_hud.update_sound_label(_audio.sound_enabled)


func _on_tap_requested(screen_position: Vector2) -> void:
	var cell: Variant = _cell_at_screen(screen_position)
	if cell == null:
		return
	_clear_hover()
	var result := _board.request_remove(cell)
	if result == PuzzleGrid.RemovalResult.BLOCKED:
		if _audio != null:
			_audio.play_blocked()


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
	if _audio != null:
		_audio.play_remove()
	_hud.set_counts(remaining, _board.total_count())
	if _has_hover and _hovered_cell == cell:
		_clear_hover()


func _on_board_cleared() -> void:
	var has_next := LevelCatalog.has_next_level(_current_level_index)
	if has_next:
		_highest_unlocked = maxi(_highest_unlocked, _current_level_index + 1)
	SaveManager.save_progress(_current_level_index, _highest_unlocked)

	if _audio != null:
		_audio.play_complete()

	_hud.show_complete(true, has_next)

	if _ad_manager != null:
		_ad_manager.on_level_completed()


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
