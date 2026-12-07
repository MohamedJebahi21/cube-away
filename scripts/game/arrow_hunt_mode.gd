extends Node3D
## Coordinates Arrow Hunt input, model updates, and visual effects.

const GRID_SCRIPT := preload("res://scripts/core/arrow_hunt_grid.gd")
const GENERATOR_SCRIPT := preload("res://scripts/core/arrow_hunt_generator.gd")
const TRACKBALL_SCRIPT := preload("res://scripts/camera/arrow_hunt_trackball.gd")
const COMBO_SCRIPT := preload("res://scripts/game/removal_combo_tracker.gd")
const EFFECT_POOL_SCRIPT := preload("res://scripts/game/removal_effect_pool.gd")
const AUDIO_SCRIPT := preload("res://scripts/game/audio_manager.gd")
const SCORING_SCRIPT := preload("res://scripts/core/arrow_hunt_scoring.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const PLAYER_RECORDS := preload("res://scripts/core/player_records.gd")
const HOME_MENU_SCRIPT := preload("res://scripts/ui/home_menu.gd")
const ARROW_HUNT_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const P := preload("res://ui/theme/palette.gd")
const CAMERA_CENTER_Y := 5.5
const CAMERA_SPEED := 0.34
const TOUCH_TAP_FALLBACK_PX := 12.0
const ARROW_PICK_COLLISION_LAYER := 2
const MAX_TAP_DURATION_MSEC := 450
const INITIAL_FLYING_VIEWS := 5
const MOVING_ARROW_COLOR := P.CORAL

@onready var _renderer: ArrowHuntRenderer = $ArrowHuntRenderer
@onready var _camera_rig: Node3D = $CameraRig
@onready var _camera: Camera3D = $CameraRig/Camera3D
@onready var _hud: CanvasLayer = $HUD

var _level_index := 0
var _is_daily_run := false
var _daily_date_key := ""
var _unlocked_level := 0
var _move_count := 0
var _move_limit := 0
var _zen_mode := true
var _total_stars := 0
var _selected_skin := 0
var _level: ArrowHuntLevel
var _grid: ArrowHuntGrid
var _orientation := Quaternion.IDENTITY
var _orientation_target := Quaternion.IDENTITY
var _camera_distance := 12.0
var _camera_distance_target := 12.0
var _starting_camera_distance := 12.0
var _starting_camera_center := Vector3(0.0, CAMERA_CENTER_Y, 0.0)
var _combo: RemovalComboTracker
var _audio: AudioManager
var _effect_pool: Node
var _flying_views: Array[MeshInstance3D] = []
var _view_tweens: Dictionary = {}
var _hint_tween: Tween
var _touch_positions: Dictionary = {}
var _animating_arrow_ids: Dictionary = {}
var _trail_views_by_arrow: Dictionary = {}
var _mouse_down := false
var _press_position := Vector2.ZERO
var _last_position := Vector2.ZERO
var _gesture_distance := 0.0
var _touch_press_msec := 0
var _mouse_press_msec := 0
var _reduced_motion := false
var _out_of_moves_pending := false
var _out_of_moves_shown := false
var _assist_used := false
var _assist_removal_in_progress := false
var _hint_view: MeshInstance3D
# Godot can emulate mouse events from touch. Native touch is authoritative, so
# ignore the duplicates the same way the campaign input path does.
var _ignore_mouse_until_msec := 0
var _resume_run: Dictionary = {}


func _touch_tap_threshold() -> float:
	return TOUCH_METRICS.drag_threshold(get_viewport(), TOUCH_TAP_FALLBACK_PX)


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_is_daily_run = SaveManager.pending_launch_mode == "daily_arrow_hunt"
	if _is_daily_run:
		_daily_date_key = PLAYER_RECORDS.current_date_key()
		SaveManager.pending_launch_mode = ""
	_unlocked_level = int(progress.get("arrow_hunt_unlocked_level", 0))
	_zen_mode = false if _is_daily_run else bool(progress.get("arrow_hunt_zen_mode", true))
	_total_stars = int(progress.get("arrow_hunt_total_stars", 0))
	_selected_skin = int(progress.get("arrow_hunt_skin", 0))
	_level_index = _unlocked_level
	var saved_run := SaveManager.load_arrow_hunt_run()
	if not _is_daily_run and SaveManager.pending_arrow_hunt_level >= 0:
		_level_index = clampi(SaveManager.pending_arrow_hunt_level, 0, _unlocked_level)
		SaveManager.pending_arrow_hunt_level = -1
		SaveManager.clear_arrow_hunt_run()
	elif _is_daily_run:
		if bool(saved_run.get("is_daily", false)) and str(saved_run.get("daily_date", "")) == _daily_date_key:
			_resume_run = saved_run
		else:
			SaveManager.clear_arrow_hunt_run()
	elif not saved_run.is_empty() and not bool(saved_run.get("is_daily", false)) and int(saved_run.get("level_index", -1)) <= _unlocked_level:
		_resume_run = saved_run
		_level_index = int(saved_run.level_index)
		_zen_mode = bool(saved_run.zen_mode)
	else:
		SaveManager.clear_arrow_hunt_run()
	_reduced_motion = bool(progress.get("reduced_motion_enabled", false))
	_combo = COMBO_SCRIPT.new() as RemovalComboTracker
	_audio = AUDIO_SCRIPT.new() as AudioManager
	_audio.name = "ArrowHuntAudio"
	_audio.sound_enabled = bool(progress.get("sound_enabled", true))
	_audio.haptics_enabled = bool(progress.get("haptics_enabled", true))
	add_child(_audio)
	_effect_pool = EFFECT_POOL_SCRIPT.new() as Node
	_effect_pool.name = "ArrowHuntRemovalEffects"
	add_child(_effect_pool)
	_hud.hint_requested.connect(_on_hint_requested)
	_hud.accessible_clear_move_requested.connect(_on_accessible_clear_move_requested)
	_hud.pause_requested.connect(Callable(_hud, "show_pause"))
	_hud.reset_view_requested.connect(_reset_view)
	_hud.settings_requested.connect(_settings_from_pause)
	_hud.sound_toggled.connect(_set_sound_enabled)
	_hud.haptics_toggled.connect(_set_haptics_enabled)
	_hud.finish_in_zen_requested.connect(_continue_in_zen)
	_hud.tutorial_step_changed.connect(_on_tutorial_step_changed)
	_hud.star_landed.connect(_on_star_landed)
	_hud.restart_requested.connect(_restart_level)
	_hud.home_requested.connect(_return_home)
	_hud.next_requested.connect(_next_level)
	_hud.zen_mode_toggled.connect(_set_zen_mode)
	_hud.style_selected.connect(_set_skin)
	_hud.tutorial_completed.connect(_on_tutorial_completed)
	_hud.daily_share_requested.connect(_on_daily_share_requested)
	_hud.set_style_progress(_total_stars, _selected_skin)
	_load_level(_resume_run)
	_resume_run = {}
	_build_flying_view_pool()
	if not bool(progress.get("arrow_hunt_tutorial_completed", false)):
		_hud.show_first_run_tutorial()


func _on_tutorial_completed() -> void:
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, true)


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-10.0 * delta)
	_orientation = _orientation.slerp(_orientation_target, weight).normalized()
	_camera_distance = lerpf(_camera_distance, _camera_distance_target, weight)
	_camera_rig.quaternion = _orientation
	_camera.position = Vector3(0.0, 0.0, _camera_distance)
	if _orientation.is_equal_approx(_orientation_target) and absf(_camera_distance - _camera_distance_target) <= 0.001:
		_orientation = _orientation_target
		_camera_distance = _camera_distance_target
		set_process(false)



func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back_request()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			_touch_positions.clear()
			_mouse_down = false
			_gesture_distance = 0.0
			_ignore_mouse_until_msec = 0
			_persist_current_run()


func _handle_back_request() -> void:
	if _hud != null and _hud.has_method("handle_back_action") and _hud.handle_back_action():
		return
	_return_home()

func _unhandled_input(event: InputEvent) -> void:
	if _hud != null and _hud.has_method("is_type_intro_visible") and _hud.is_type_intro_visible():
		if event is InputEventKey and event.pressed and event.keycode == KEY_BACK:
			_hud.dismiss_type_intro()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_BACK:
		_handle_back_request()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and _mouse_down:
		if Time.get_ticks_msec() < _ignore_mouse_until_msec:
			return
		var motion := event as InputEventMouseMotion
		_update_drag(motion.position)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	_ignore_mouse_until_msec = Time.get_ticks_msec() + 1000
	get_viewport().set_input_as_handled()
	var touch_id := event.index
	if event.pressed:
		_touch_positions[touch_id] = event.position
		if _touch_positions.size() == 1:
			_press_position = event.position
			_last_position = event.position
			_gesture_distance = 0.0
			_touch_press_msec = Time.get_ticks_msec()
		else:
			_gesture_distance = 1000000.0
		return
	if not _touch_positions.has(touch_id):
		return
	_touch_positions.erase(touch_id)
	if _touch_positions.is_empty():
		var threshold := _touch_tap_threshold()
		var press_duration := Time.get_ticks_msec() - _touch_press_msec
		if press_duration <= MAX_TAP_DURATION_MSEC and _gesture_distance < threshold and event.position.distance_to(_press_position) < threshold:
			_select_arrow(event.position)
		_gesture_distance = 0.0


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	_ignore_mouse_until_msec = Time.get_ticks_msec() + 1000
	get_viewport().set_input_as_handled()
	var touch_id := event.index
	if not _touch_positions.has(touch_id):
		return
	var previous_positions := _touch_positions.duplicate()
	var previous: Vector2 = _touch_positions[touch_id]
	_touch_positions[touch_id] = event.position
	if _touch_positions.size() == 1:
		var delta := event.position - previous
		_gesture_distance += delta.length()
		_orbit(delta)
	elif _touch_positions.size() == 2:
		var keys := _touch_positions.keys()
		var old_distance := Vector2(previous_positions[keys[0]]).distance_to(Vector2(previous_positions[keys[1]]))
		var new_distance := Vector2(_touch_positions[keys[0]]).distance_to(Vector2(_touch_positions[keys[1]]))
		if old_distance > 1.0 and new_distance > 1.0:
			_camera_distance_target = clampf(_camera_distance_target * old_distance / new_distance, 6.0, 28.0)
			set_process(true)
		_gesture_distance = 1000000.0


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if Time.get_ticks_msec() < _ignore_mouse_until_msec:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = event.pressed
		if event.pressed:
			_press_position = event.position
			_last_position = event.position
			_gesture_distance = 0.0
			_mouse_press_msec = Time.get_ticks_msec()
		elif _gesture_distance < _touch_tap_threshold() and Time.get_ticks_msec() - _mouse_press_msec <= MAX_TAP_DURATION_MSEC:
			_select_arrow(event.position)
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_camera_distance_target = maxf(6.0, _camera_distance_target * 0.9)
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_camera_distance_target = minf(28.0, _camera_distance_target * 1.1)
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		set_process(true)


func _update_drag(position: Vector2) -> void:
	var delta := position - _last_position
	_last_position = position
	_gesture_distance += delta.length()
	_orbit(delta)


func _orbit(delta: Vector2) -> void:
	_orientation_target = TRACKBALL_SCRIPT.rotate_pixels(_orientation_target, delta, CAMERA_SPEED)
	set_process(true)


func _load_level(resume_state: Dictionary = {}) -> void:
	_clear_transient_views()
	_combo.reset()
	_out_of_moves_pending = false
	_out_of_moves_shown = false
	_assist_used = false
	_assist_removal_in_progress = false
	_level = GENERATOR_SCRIPT.build_daily_level(_daily_date_key) if _is_daily_run else GENERATOR_SCRIPT.build_level(_level_index)
	_move_count = int(resume_state.get("move_count", 0))
	_move_limit = SCORING_SCRIPT.move_limit(_level.arrows.size(), _level_index)
	var validation := _level.validate()
	if not validation.is_empty():
		for issue in validation: push_error("Arrow Hunt content: %s" % issue)
		return
	_grid = GRID_SCRIPT.new(_level) as ArrowHuntGrid
	if not resume_state.is_empty() and not _grid.restore_removed_ids(resume_state.get("removed_ids", [])):
		push_warning("Ignored an Arrow Hunt run snapshot that does not match its generated level.")
		SaveManager.clear_arrow_hunt_run()
		_move_count = 0
	if not _zen_mode and _move_count > _move_limit:
		_move_count = 0
		_grid = GRID_SCRIPT.new(_level) as ArrowHuntGrid
		SaveManager.clear_arrow_hunt_run()
	_renderer.setup(_level, _grid)
	_renderer.set_skin(_selected_skin)
	_fit_camera_to_play_area()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	set_process(false)
	_hud.set_level(_level_index, _level.arrows.size(), _grid.remaining_count(), _unlocked_level, _zen_mode, _move_count, _move_limit, _is_daily_run, _daily_date_key, _level.shape.display_name)
	_hud.set_assist_clear_enabled(HOME_MENU_SCRIPT.is_assist_remove_arrow_enabled())
	_hud.set_style_progress(_total_stars, _selected_skin)
	_maybe_show_arrow_type_intro()
	if _grid.remaining_count() == 0 and not resume_state.is_empty():
		call_deferred("_complete_level")
	elif SCORING_SCRIPT.is_out_of_moves(_move_count, _move_limit, _grid.remaining_count(), _zen_mode):
		call_deferred("_show_out_of_moves")


func _maybe_show_arrow_type_intro() -> void:
	if _is_daily_run:
		return
	var has_wrap := false
	var has_double := false
	for arrow in _level.arrows:
		has_wrap = has_wrap or arrow.arrow_type == SurfaceArrow.ArrowType.WRAP
		has_double = has_double or arrow.arrow_type == SurfaceArrow.ArrowType.DOUBLE_ENDED
	var progress := SaveManager.load_progress()
	if has_wrap and not bool(progress.get("wrap_arrow_intro_seen", false)):
		_hud.show_arrow_type_intro(SurfaceArrow.ArrowType.WRAP)
		SaveManager.save_setting(SaveManager.KEY_WRAP_ARROW_INTRO_SEEN, true)
	elif has_double and not bool(progress.get("double_arrow_intro_seen", false)):
		_hud.show_arrow_type_intro(SurfaceArrow.ArrowType.DOUBLE_ENDED)
		SaveManager.save_setting(SaveManager.KEY_DOUBLE_ARROW_INTRO_SEEN, true)


func _select_arrow(screen_position: Vector2) -> void:
	if _grid == null or _grid.remaining_count() == 0:
		return
	var from := _camera.project_ray_origin(screen_position)
	var to := from + _camera.project_ray_normal(screen_position) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, ARROW_PICK_COLLISION_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var area := hit.get("collider") as Area3D
	if area == null:
		return
	var arrow_id := int(area.get_meta("arrow_id", -1))
	if arrow_id >= 0 and not _animating_arrow_ids.has(arrow_id):
		_try_remove(arrow_id)


func _try_remove(arrow_id: int) -> void:
	if _grid == null or _out_of_moves_pending or _out_of_moves_shown or not _grid.is_active(arrow_id) or _animating_arrow_ids.has(arrow_id):
		return
	var free_now := _grid.is_free(arrow_id)
	var assisted_removal := _assist_removal_in_progress
	_assist_removal_in_progress = false
	if not _zen_mode:
		if _move_count >= _move_limit and not assisted_removal:
			_show_out_of_moves()
			return
		if not assisted_removal:
			_move_count += 1
	elif free_now and not assisted_removal:
		_move_count += 1
	var outcome := _grid.try_remove(arrow_id)
	var arrow := outcome.arrow as SurfaceArrow
	if int(outcome.result) == ArrowHuntGrid.RemovalResult.BLOCKED:
		_animating_arrow_ids[arrow_id] = true
		_play_blocked_bounce(arrow, outcome.sweep)
		_audio.play_blocked()
		if not _zen_mode:
			_persist_current_run()
		if SCORING_SCRIPT.is_out_of_moves(_move_count, _move_limit, _grid.remaining_count(), _zen_mode):
			_show_out_of_moves()
		else:
			_hud.set_remaining(_grid.remaining_count(), _level.arrows.size(), _move_count, _move_limit)
		return
	if int(outcome.result) != ArrowHuntGrid.RemovalResult.REMOVED:
		return
	if assisted_removal:
		_assist_used = true
		_hud.set_assist_clear_enabled(false)
	_persist_current_run()
	_out_of_moves_pending = SCORING_SCRIPT.is_out_of_moves(_move_count, _move_limit, _grid.remaining_count(), _zen_mode)
	var flight := _acquire_flying_view(arrow, MOVING_ARROW_COLOR)
	_renderer.show_removed_trace(arrow)
	_renderer.refresh_arrows()
	var region := _renderer.region(arrow.region_id)
	var u_vec := region.local_u_3d if region.is_faceted else Vector3(region.local_u)
	var v_vec := region.local_v_3d if region.is_faceted else Vector3(region.local_v)
	var exit_direction_2d: Vector2i = outcome.sweep.get("direction_2d", arrow.direction_2d)
	var direction := u_vec * float(exit_direction_2d.x) + v_vec * float(exit_direction_2d.y)
	var spacing := region.cell_spacing if region.is_faceted else 1.0
	var path_steps := int(outcome.sweep.steps)
	var tween := create_tween()
	var final_position := flight.position + direction * (float(path_steps) * spacing + spacing * 0.55)
	var trail_path: Array[Vector3] = [flight.position]
	var exit_overshoot := direction * spacing * (0.24 if not _reduced_motion else 0.0)
	if bool(outcome.sweep.get("wrapped", false)):
		var last_cell: Vector2i = arrow.cell_2d + arrow.direction_2d * maxi(0, path_steps - 1)
		var edge_position := region.local_cell_center(last_cell) + (region.normal_3d if region.is_faceted else Vector3(region.normal)) * 0.018 + (
			u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)
		) * spacing * 0.5
		var wrap_region := _renderer.region(int(outcome.sweep.wrap_region_id))
		var wrap_normal := wrap_region.normal_3d if wrap_region.is_faceted else Vector3(wrap_region.normal)
		var wrap_position := wrap_region.local_cell_center(outcome.sweep.wrap_cell) + wrap_normal * 0.018
		trail_path.append(edge_position)
		trail_path.append(wrap_position)
		var leave_direction: Vector3 = outcome.sweep.get("exit_direction_3d", wrap_normal)
		final_position = wrap_position + leave_direction * spacing * 1.2
		exit_overshoot = leave_direction * spacing * (0.24 if not _reduced_motion else 0.0)
		tween.tween_property(flight, "position", edge_position, 0.18 if not _reduced_motion else 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(flight, "position", wrap_position, 0.18 if not _reduced_motion else 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(flight, "position", wrap_position + leave_direction * spacing * 1.2, 0.24 if not _reduced_motion else 0.16).set_trans(Tween.TRANS_LINEAR)
	else:
		tween.tween_property(flight, "position", final_position, 0.42 if not _reduced_motion else 0.28).set_trans(Tween.TRANS_LINEAR)
	trail_path.append(final_position)
	if not _reduced_motion:
		_trail_views_by_arrow[arrow_id] = _create_dashed_trail(trail_path, spacing)
	if _reduced_motion:
		tween.tween_property(flight, "transparency", 1.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		tween.tween_property(flight, "position", final_position + exit_overshoot, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.set_parallel(true)
		tween.tween_property(flight, "scale", Vector3.ONE * 0.12, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(flight, "transparency", 1.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.set_parallel(false)
	_view_tweens[flight.get_instance_id()] = tween
	tween.tween_callback(_finish_free_arrow_animation.bind(flight, arrow_id, bool(outcome.completed)))
	_audio.play_remove(_combo.register_removal(Time.get_ticks_msec()))
	var remaining := _grid.remaining_count()
	_hud.set_remaining(remaining, _level.arrows.size(), _move_count, _move_limit)


func _finish_free_arrow_animation(flight: MeshInstance3D, arrow_id: int, completed: bool) -> void:
	_clear_dashed_trail(arrow_id)
	if is_instance_valid(flight):
		var arrow := _grid.arrow_for_id(arrow_id)
		if arrow != null:
			_effect_pool.call("burst", flight.global_position, Color("#D8AE6D"), _reduced_motion, _arrow_world_direction(arrow))
		_finish_flying_view(flight)
	if completed:
		_complete_level()
	elif _out_of_moves_pending:
		_show_out_of_moves()


func _complete_level() -> void:
	SaveManager.clear_arrow_hunt_run()
	# Zen has no move limit, so it certifies completion only. Awarding three
	# stars there would unlock every skin without ever playing Challenge mode.
	var blocked_taps := maxi(0, _move_count - _grid.removed_ids_sorted().size())
	var awarded_stars := SCORING_SCRIPT.stars_for_completion(_level.arrows.size(), _move_count, _zen_mode, blocked_taps, _move_limit, _assist_used)
	var daily_streak := 0
	var new_best := false
	var gained_stars := 0
	if _is_daily_run:
		daily_streak = SaveManager.record_arrow_hunt_daily_completion(_daily_date_key, _level.arrows.size())
	else:
		var previous_level_stars := SaveManager.arrow_hunt_level_stars(_level_index)
		var previous_total_stars := _total_stars
		_total_stars = SaveManager.record_arrow_hunt_result(_level_index, awarded_stars, _zen_mode)
		new_best = awarded_stars > previous_level_stars
		gained_stars = maxi(0, _total_stars - previous_total_stars)
		_unlocked_level = maxi(_unlocked_level, _level_index + 1)
		SaveManager.save_arrow_hunt_progress(_unlocked_level)
	_hud.set_level(_level_index, _level.arrows.size(), _grid.remaining_count(), _unlocked_level, _zen_mode, _move_count, _move_limit, _is_daily_run, _daily_date_key, _level.shape.display_name)
	_hud.set_completion(awarded_stars, _total_stars, _zen_mode, _is_daily_run, daily_streak, _move_count, gained_stars, new_best)
	_hud.set_style_progress(_total_stars, _selected_skin)
	_audio.play_complete()
	if not _reduced_motion:
		_camera_rig.position += Vector3(0.035, 0.02, 0.0)
		var nudge := create_tween()
		nudge.tween_property(_camera_rig, "position", _starting_camera_center, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _persist_current_run() -> void:
	if _assist_used:
		SaveManager.clear_arrow_hunt_run()
		return
	if _grid == null or _grid.remaining_count() <= 0:
		return
	SaveManager.save_arrow_hunt_run(_level_index, _grid.removed_ids_sorted(), _move_count, _zen_mode, _is_daily_run, _daily_date_key)


func _play_blocked_bounce(arrow: SurfaceArrow, sweep: Dictionary) -> void:
	var region := _renderer.region(arrow.region_id)
	_renderer.set_arrow_hidden_for_animation(arrow.arrow_id, true)
	var view := _acquire_flying_view(arrow, _renderer.arrow_color(arrow.arrow_id))
	var start := view.position
	var u_vec := region.local_u_3d if region.is_faceted else Vector3(region.local_u)
	var v_vec := region.local_v_3d if region.is_faceted else Vector3(region.local_v)
	var direction_2d: Vector2i = sweep.get("direction_2d", arrow.direction_2d)
	var direction := u_vec * float(direction_2d.x) + v_vec * float(direction_2d.y)
	var spacing := region.cell_spacing if region.is_faceted else 1.0
	var tween := create_tween()
	var contact: Vector3
	if bool(sweep.get("wrapped", false)):
		var wrap_region := _renderer.region(int(sweep.wrap_region_id))
		var wrap_normal := wrap_region.normal_3d if wrap_region.is_faceted else Vector3(wrap_region.normal)
		contact = wrap_region.local_cell_center(sweep.wrap_cell) + wrap_normal * 0.018
		var edge_region := _renderer.region(arrow.region_id)
		var step_count := maxi(0, int(sweep.steps) - 1)
		var last_cell := arrow.cell_2d + arrow.direction_2d * step_count
		var edge_direction := u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)
		var old_normal := edge_region.normal_3d if edge_region.is_faceted else Vector3(edge_region.normal)
		var edge_contact := edge_region.local_cell_center(last_cell) + old_normal * 0.018 + edge_direction * spacing * 0.5
		tween.tween_property(view, "position", edge_contact, 0.02).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(view, "position", contact, 0.02).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		contact = start + direction * maxf(0.12, (float(sweep.steps) - 0.55) * spacing)
		tween.tween_property(view, "position", contact, 0.03).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_mark_arrow_blocked.bind(arrow.arrow_id, view))
	tween.set_parallel(true)
	tween.tween_property(view, "scale", Vector3(0.78, 1.14, 1.0), 0.03 if not bool(sweep.get("wrapped", false)) else 0.03).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "rotation:z", 0.07, 0.03).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	tween.tween_property(view, "position", start, 0.06 if not bool(sweep.get("wrapped", false)) else 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.set_parallel(true)
	tween.tween_property(view, "scale", Vector3.ONE, 0.06 if not bool(sweep.get("wrapped", false)) else 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "rotation:z", 0.0, 0.06 if not bool(sweep.get("wrapped", false)) else 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	_view_tweens[view.get_instance_id()] = tween
	tween.tween_callback(_finish_blocked_bounce.bind(arrow.arrow_id, view))


func _mark_arrow_blocked(arrow_id: int, view: MeshInstance3D) -> void:
	_renderer.set_arrow_blocked(arrow_id)
	view.material_override = _renderer.material_for_tint(P.CORAL_EDGE)


func _finish_blocked_bounce(arrow_id: int, view: MeshInstance3D) -> void:
	_animating_arrow_ids.erase(arrow_id)
	_renderer.set_arrow_blocked(arrow_id, false)
	_renderer.set_arrow_hidden_for_animation(arrow_id, false)
	_finish_flying_view(view)


func _on_hint_requested() -> void:
	if _grid == null:
		return
	var free_ids := _grid.free_arrows_sorted()
	if free_ids.is_empty():
		return
	var arrow := _grid.arrow_for_id(free_ids[0])
	var region := _renderer.region(arrow.region_id)
	var face_normal := region.normal_3d if region.is_faceted else Vector3(region.normal)
	var up := Vector3.UP if absf(face_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	_orientation_target = Basis.looking_at(-face_normal, up).get_rotation_quaternion()
	set_process(true)
	_audio.play_hint()
	if _hint_view != null:
		_hint_view.visible = false
	_hint_view = _acquire_flying_view(arrow, Color("#E6C47E"))
	_hint_view.scale = Vector3.ONE * 1.35
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint_view, "scale", Vector3.ONE * 1.55, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hint_tween.tween_property(_hint_view, "scale", Vector3.ONE * 1.2, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_property(_hint_view, "scale", Vector3.ONE * 1.55, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hint_tween.tween_property(_hint_view, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_callback(func() -> void:
		if is_instance_valid(_hint_view): _hint_view.visible = false
	)


func _on_accessible_clear_move_requested() -> void:
	if not HOME_MENU_SCRIPT.is_assist_remove_arrow_enabled() or _assist_used or _grid == null or _out_of_moves_pending or _out_of_moves_shown:
		return
	var free_arrows := _grid.free_arrows_sorted()
	if free_arrows.is_empty():
		return
	_assist_removal_in_progress = true
	_try_remove(free_arrows[0])


func _set_zen_mode(enabled: bool) -> void:
	if _is_daily_run or _zen_mode == enabled:
		return
	_zen_mode = enabled
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, enabled)
	_load_level()


func _set_skin(skin_index: int) -> void:
	if not SaveManager.set_arrow_hunt_skin(skin_index):
		return
	_selected_skin = skin_index
	_renderer.set_skin(_selected_skin)
	_hud.set_style_progress(_total_stars, _selected_skin)


func _reset_view() -> void:
	_fit_camera_to_play_area()
	set_process(true)


func _fit_camera_to_play_area() -> void:
	_orientation_target = ARROW_HUNT_FRAMING.default_orientation()
	var viewport_size := get_viewport().get_visible_rect().size
	_camera_distance_target = ARROW_HUNT_FRAMING.fit_distance(
		_level,
		viewport_size,
		_orientation_target,
		_camera.fov,
		_camera.keep_aspect == Camera3D.KEEP_WIDTH,
		ARROW_HUNT_FRAMING.FIT_FRACTION
	)
	_starting_camera_distance = _camera_distance_target
	var aspect := maxf(0.01, viewport_size.x / maxf(1.0, viewport_size.y))
	var tangent := tan(deg_to_rad(_camera.fov * 0.5))
	var tangent_vertical := tangent / aspect if _camera.keep_aspect == Camera3D.KEEP_WIDTH else tangent
	var center_offset_y := (ARROW_HUNT_FRAMING.play_area_center_fraction() - 0.5) * 2.0 * _camera_distance_target * tangent_vertical
	_starting_camera_center = Vector3(0.0, CAMERA_CENTER_Y, 0.0) + Basis(_orientation_target) * Vector3(0.0, center_offset_y, 0.0)
	_camera_rig.position = _starting_camera_center
	_camera_rig.quaternion = _orientation_target
	_orientation = _orientation_target
	_camera_distance = _camera_distance_target
	_camera.position = Vector3(0.0, 0.0, _camera_distance)


func _on_viewport_size_changed() -> void:
	_fit_camera_to_play_area()
	_orientation = _orientation_target
	_camera_distance = _camera_distance_target
	_camera_rig.quaternion = _orientation
	_camera.position = Vector3(0.0, 0.0, _camera_distance)


func _set_sound_enabled(enabled: bool) -> void:
	_audio.sound_enabled = enabled
	SaveManager.save_setting(SaveManager.KEY_SOUND, enabled)


func _set_haptics_enabled(enabled: bool) -> void:
	_audio.haptics_enabled = enabled
	SaveManager.save_setting(SaveManager.KEY_HAPTICS, enabled)


func _on_star_landed() -> void:
	_audio.play_remove(2)


func _on_tutorial_step_changed(step: int) -> void:
	if step != 1 or _grid == null:
		_hud.clear_tutorial_target()
		return
	var free_arrows := _grid.free_arrows_sorted()
	if free_arrows.is_empty():
		_hud.clear_tutorial_target()
		return
	var arrow := _grid.arrow_for_id(free_arrows[0])
	if arrow != null:
		_hud.set_tutorial_target(_camera.unproject_position(_renderer.arrow_world_position(arrow)))


func _restart_level() -> void:
	SaveManager.clear_arrow_hunt_run()
	_load_level()


func _continue_in_zen() -> void:
	if _is_daily_run:
		return
	_out_of_moves_pending = false
	_out_of_moves_shown = false
	_zen_mode = true
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, true)
	_persist_current_run()
	_hud.continue_in_zen(_move_count)


func _show_out_of_moves() -> void:
	if _out_of_moves_shown or _grid == null:
		return
	_out_of_moves_pending = false
	_out_of_moves_shown = true
	_persist_current_run()
	_hud.set_failed(_move_count, _move_limit, _grid.remaining_count())


func _settings_from_pause() -> void:
	_persist_current_run()
	HOME_MENU_SCRIPT.open_settings_on_next_ready = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _arrow_world_direction(arrow: SurfaceArrow) -> Vector3:
	var face_region := _renderer.region(arrow.region_id)
	var u_vec := face_region.local_u_3d if face_region.is_faceted else Vector3(face_region.local_u)
	var v_vec := face_region.local_v_3d if face_region.is_faceted else Vector3(face_region.local_v)
	return (u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)).normalized()


func _next_level() -> void:
	if _is_daily_run or _level_index + 1 > _unlocked_level:
		return
	_level_index += 1
	_combo.reset()
	_load_level()


func _return_home() -> void:
	get_tree().change_scene_to_file("res://scenes/home_menu.tscn")


func _on_daily_share_requested() -> void:
	if not _is_daily_run or not SaveManager.is_daily_complete_today():
		return
	var streak := int(SaveManager.load_progress().get("daily_streak", 0))
	DisplayServer.clipboard_set(PLAYER_RECORDS.daily_share_text(_daily_date_key, 1, streak))
	_hud.show_daily_share_feedback()


func _build_flying_view_pool() -> void:
	if _level == null or _level.arrows.is_empty():
		return
	for index in INITIAL_FLYING_VIEWS:
		var view := _renderer.make_arrow_instance(_renderer, _level.arrows[0], MOVING_ARROW_COLOR)
		view.name = "FlyingArrowView%d" % index
		view.visible = false
		_flying_views.append(view)


func _acquire_flying_view(arrow: SurfaceArrow, tint: Color) -> MeshInstance3D:
	var view: MeshInstance3D
	for candidate in _flying_views:
		if not candidate.visible:
			view = candidate
			break
	if view == null:
		view = MeshInstance3D.new()
		view.name = "FlyingArrowView%d" % _flying_views.size()
		_renderer.add_child(view)
		_flying_views.append(view)
	_renderer.configure_arrow_instance(view, arrow, tint)
	view.scale = Vector3.ONE
	view.transparency = 0.0
	view.visible = true
	return view


func _finish_flying_view(view: MeshInstance3D) -> void:
	if not is_instance_valid(view):
		return
	view.visible = false
	view.scale = Vector3.ONE
	view.transparency = 0.0
	_view_tweens.erase(view.get_instance_id())


func _clear_transient_views() -> void:
	for tween_value in _view_tweens.values():
		var tween := tween_value as Tween
		if tween.is_valid(): tween.kill()
	_view_tweens.clear()
	_animating_arrow_ids.clear()
	for arrow_id in _trail_views_by_arrow.keys():
		_clear_dashed_trail(int(arrow_id))
	for view in _flying_views:
		if is_instance_valid(view):
			view.visible = false
			view.scale = Vector3.ONE
			view.transparency = 0.0
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_view = null


func _create_dashed_trail(path_points: Array[Vector3], spacing: float) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if path_points.size() < 2:
		return result
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.055 * spacing
	dot_mesh.height = 0.11 * spacing
	dot_mesh.radial_segments = 8
	dot_mesh.rings = 4
	for segment in range(path_points.size() - 1):
		var start := path_points[segment]
		var finish := path_points[segment + 1]
		var count := clampi(roundi(start.distance_to(finish) / maxf(0.2, spacing * 0.34)), 1, 12)
		for index in count:
			var dash := MeshInstance3D.new()
			dash.name = "MotionDash"
			dash.mesh = dot_mesh
			dash.material_override = _renderer.material_for_tint(P.SKY)
			dash.position = start.lerp(finish, (float(index) + 0.5) / float(count))
			_renderer.add_child(dash)
			result.append(dash)
	return result


func _clear_dashed_trail(arrow_id: int) -> void:
	var dashes: Array = _trail_views_by_arrow.get(arrow_id, [])
	for dash_value in dashes:
		var dash := dash_value as MeshInstance3D
		if is_instance_valid(dash):
			dash.queue_free()
	_trail_views_by_arrow.erase(arrow_id)


func _default_orientation() -> Quaternion:
	return ARROW_HUNT_FRAMING.default_orientation()
