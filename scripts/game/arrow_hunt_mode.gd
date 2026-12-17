extends Node3D
## Coordinates Arrow Hunt input, model updates, and visual effects.

const GRID_SCRIPT := preload("res://scripts/core/arrow_hunt_grid.gd")
const GENERATOR_SCRIPT := preload("res://scripts/core/arrow_hunt_generator.gd")
const PICKING_SCRIPT := preload("res://scripts/core/arrow_hunt_picking.gd")
const TRACKBALL_SCRIPT := preload("res://scripts/camera/arrow_hunt_trackball.gd")
const COMBO_SCRIPT := preload("res://scripts/game/removal_combo_tracker.gd")
const EFFECT_POOL_SCRIPT := preload("res://scripts/game/removal_effect_pool.gd")
const AUDIO_SCRIPT := preload("res://scripts/game/audio_manager.gd")
const SCORING_SCRIPT := preload("res://scripts/core/arrow_hunt_scoring.gd")
const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const PLAYER_RECORDS := preload("res://scripts/core/player_records.gd")
const HOME_MENU_SCRIPT := preload("res://scripts/ui/home_menu.gd")
const ARROW_HUNT_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const LEVEL_PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")
const PLAYTEST_LOG := preload("res://scripts/core/playtest_log.gd")
const CAMERA_CENTER_Y := 5.5
const CAMERA_SPEED := 0.34
const TOUCH_TAP_FALLBACK_PX := 12.0
const ARROW_PICK_COLLISION_LAYER := 2
const SURFACE_PICK_COLLISION_LAYER := 1
const MAX_TAP_DURATION_MSEC := 450
const LINE_ARROW_SPEED_CELLS_PER_SEC := 14.0
const BLOCKED_LINE_COLOR := Color("#E5484D")

@onready var _renderer: ArrowHuntRenderer = $ArrowHuntRenderer
@onready var _camera_rig: Node3D = $CameraRig
@onready var _camera: Camera3D = $CameraRig/Camera3D
@onready var _hud: CanvasLayer = $HUD

var _level_index := 0
var _is_daily_run := false
var _daily_date_key := ""
var _unlocked_level := 0
var _move_count := 0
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
var _line_flights_by_arrow: Dictionary = {}
var _view_tweens: Dictionary = {}
var _hint_tween: Tween
var _touch_positions: Dictionary = {}
var _animating_arrow_ids: Dictionary = {}
var _mouse_down := false
var _press_position := Vector2.ZERO
var _last_position := Vector2.ZERO
var _gesture_distance := 0.0
var _touch_press_msec := 0
var _mouse_press_msec := 0
var _reduced_motion := false
var _out_of_stars_pending := false
var _out_of_stars_shown := false
const RUN_SAVE_DELAY := 2.0
var _run_save_timer: Timer
var _assist_used := false
var _assist_removal_in_progress := false
var _hint_view: MeshInstance3D
# Godot can emulate mouse events from touch. Native touch is authoritative, so
# ignore the duplicates the same way the campaign input path does.
var _ignore_mouse_until_msec := 0
var _resume_run: Dictionary = {}
var _hints_used := 0
## Playtest: plays the shipped pack, logs each attempt, and never reads or
## writes campaign progress or the saved campaign run.
var _is_playtest := false
var _attempt_open := false
var _attempt_start_msec := 0


func _touch_tap_threshold() -> float:
	return TOUCH_METRICS.drag_threshold(get_viewport(), TOUCH_TAP_FALLBACK_PX)


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_is_daily_run = SaveManager.pending_launch_mode == "daily_arrow_hunt"
	if _is_daily_run:
		_daily_date_key = PLAYER_RECORDS.current_date_key()
		SaveManager.pending_launch_mode = ""
	_unlocked_level = int(progress.get("arrow_hunt_unlocked_level", 0))
	_total_stars = int(progress.get("arrow_hunt_total_stars", 0))
	_selected_skin = int(progress.get("arrow_hunt_skin", 0))
	_level_index = _unlocked_level
	_is_playtest = SaveManager.pending_launch_mode == "playtest" and LEVEL_PACK.level_count() > 0
	var saved_run := {} if _is_playtest else SaveManager.load_arrow_hunt_run()
	if _is_playtest:
		SaveManager.pending_launch_mode = ""
		_level_index = clampi(SaveManager.pending_arrow_hunt_level, 0, LEVEL_PACK.level_count() - 1)
		SaveManager.pending_arrow_hunt_level = -1
	elif not _is_daily_run and SaveManager.pending_arrow_hunt_level >= 0:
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
	_hud.pause_requested.connect(_flush_run_save)
	_hud.pause_requested.connect(Callable(_hud, "show_pause"))
	_hud.reset_view_requested.connect(_reset_view)
	_hud.settings_requested.connect(_settings_from_pause)
	_hud.sound_toggled.connect(_set_sound_enabled)
	_hud.haptics_toggled.connect(_set_haptics_enabled)
	_hud.tutorial_step_changed.connect(_on_tutorial_step_changed)
	_hud.star_landed.connect(_on_star_landed)
	_hud.restart_requested.connect(_restart_level)
	_hud.home_requested.connect(_return_home)
	_hud.next_requested.connect(_next_level)
	_hud.style_selected.connect(_set_skin)
	_hud.tutorial_completed.connect(_on_tutorial_completed)
	_hud.daily_share_requested.connect(_on_daily_share_requested)
	_hud.set_style_progress(_total_stars, _selected_skin)
	_load_level(_resume_run)
	_resume_run = {}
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
			_flush_run_save()
		NOTIFICATION_EXIT_TREE:
			_close_playtest_attempt("left")
			if _run_save_pending():
				_flush_run_save()


## One Back press can arrive as both a notification and KEY_BACK; act once.
var _last_back_msec := -1000

func _handle_back_request() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_back_msec < 250:
		return
	_last_back_msec = now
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
	_cancel_pending_run_save()
	_clear_transient_views()
	_combo.reset()
	_out_of_stars_pending = false
	_out_of_stars_shown = false
	_assist_used = false
	_assist_removal_in_progress = false
	if _is_playtest:
		_level = LEVEL_PACK.build_level(_level_index)
		if _level == null:
			push_error("Playtest level %d could not be loaded." % (_level_index + 1))
			return
	else:
		_level = GENERATOR_SCRIPT.build_daily_level(_daily_date_key) if _is_daily_run else GENERATOR_SCRIPT.build_level(_level_index)
	_move_count = int(resume_state.get("move_count", 0))
	_hints_used = int(resume_state.get("hints_used", 0))
	var validation := _level.validate()
	if not validation.is_empty():
		for issue in validation: push_error("Arrow Hunt content: %s" % issue)
		return
	_grid = GRID_SCRIPT.new(_level) as ArrowHuntGrid
	if not resume_state.is_empty() and not _grid.restore_removed_ids(resume_state.get("removed_ids", [])):
		push_warning("Ignored an Arrow Hunt run snapshot that does not match its generated level.")
		SaveManager.clear_arrow_hunt_run()
		_move_count = 0
		_hints_used = 0
	_attempt_open = _is_playtest
	_attempt_start_msec = Time.get_ticks_msec()
	_renderer.setup(_level, _grid)
	_renderer.set_skin(_selected_skin)
	_fit_camera_to_play_area()
	var viewport := get_viewport()
	if not viewport.size_changed.is_connected(_on_viewport_size_changed):
		viewport.size_changed.connect(_on_viewport_size_changed)
	set_process(false)
	var blocked_taps := _blocked_tap_count()
	_hud.set_playtest_total(LEVEL_PACK.level_count() if _is_playtest else 0)
	_hud.set_level(_level_index, _level.arrows.size(), _grid.remaining_count(), _hud_unlocked_level(), _move_count, _is_daily_run, _daily_date_key, _level.shape.display_name, blocked_taps)
	_hud.set_hints_left(SCORING_SCRIPT.hints_left(_hints_used))
	_hud.set_assist_clear_enabled(HOME_MENU_SCRIPT.is_assist_remove_arrow_enabled())
	_hud.set_style_progress(_total_stars, _selected_skin)
	_maybe_show_arrow_type_intro()
	if _grid.remaining_count() == 0 and not resume_state.is_empty():
		call_deferred("_complete_level")
	elif SCORING_SCRIPT.is_out_of_challenge_stars(blocked_taps, _grid.remaining_count()):
		call_deferred("_show_out_of_stars")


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
	var query := PhysicsRayQueryParameters3D.create(from, to, ARROW_PICK_COLLISION_LAYER | SURFACE_PICK_COLLISION_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var exclusions: Array[RID] = []
	var candidates: Array[Dictionary] = []
	var space := get_world_3d().direct_space_state
	while true:
		query.exclude = exclusions
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		var area := hit.get("collider") as Area3D
		if area == null:
			break # The cube surface occludes lines on faces behind it.
		var arrow_id := int(area.get_meta("arrow_id", -1))
		if arrow_id >= 0 and _grid.is_active(arrow_id) and not _animating_arrow_ids.has(arrow_id):
			candidates.append({"arrow_id": arrow_id, "distance": from.distance_to(hit.position)})
		exclusions.append(area.get_rid())
	var arrow_id := PICKING_SCRIPT.nearest_ray_candidate(candidates)
	if arrow_id >= 0:
		_try_remove(arrow_id)


func _try_remove(arrow_id: int) -> void:
	if _grid == null or _out_of_stars_pending or _out_of_stars_shown or not _grid.is_active(arrow_id) or _animating_arrow_ids.has(arrow_id):
		return
	_clear_hint_presentation()
	var assisted_removal := _assist_removal_in_progress
	_assist_removal_in_progress = false
	var outcome := _grid.try_remove(arrow_id)
	if int(outcome.result) in [ArrowHuntGrid.RemovalResult.BLOCKED, ArrowHuntGrid.RemovalResult.REMOVED]:
		# Count successful assisted clears too, so move_count - removed_ids remains the blocked-tap count.
		_move_count += 1
	var line_arrow := outcome.line_arrow as LineArrow
	if int(outcome.result) == ArrowHuntGrid.RemovalResult.BLOCKED:
		if line_arrow == null:
			return
		_animating_arrow_ids[arrow_id] = true
		_play_blocked_bounce(line_arrow, outcome.sweep)
		_audio.play_blocked()
		_persist_current_run()
		var blocked_taps := _blocked_tap_count()
		_out_of_stars_pending = SCORING_SCRIPT.is_out_of_challenge_stars(blocked_taps, _grid.remaining_count())
		_hud.set_remaining(_grid.remaining_count(), _level.arrow_count(), _move_count, blocked_taps)
		return
	if int(outcome.result) != ArrowHuntGrid.RemovalResult.REMOVED:
		return
	if line_arrow == null:
		push_error("Removed Arrow Hunt line %d has no line data" % arrow_id)
		return
	if assisted_removal:
		_assist_used = true
		_hud.set_assist_clear_enabled(false)
	_persist_current_run()
	_out_of_stars_pending = SCORING_SCRIPT.is_out_of_challenge_stars(_blocked_tap_count(), _grid.remaining_count())
	_renderer.refresh_arrow(arrow_id)
	var flight := _renderer.make_line_arrow_instance(_renderer, line_arrow, _renderer.arrow_color(arrow_id))
	flight.name = "FlyingLineArrow_%d" % arrow_id
	_line_flights_by_arrow[arrow_id] = flight
	var path_steps := outcome.sweep.steps
	var total_distance := float(path_steps + line_arrow.cells.size()) + 0.65
	var fade_start_distance := minf(total_distance, float(path_steps) + 1.0)
	var animation_duration := total_distance / LINE_ARROW_SPEED_CELLS_PER_SEC
	if _reduced_motion:
		animation_duration = 0.12
	var tween := create_tween()
	var animate_line := func(progress: float) -> void:
		var distance := total_distance * progress
		_renderer.update_line_arrow_instance(flight, line_arrow, distance)
		flight.transparency = clampf((distance - fade_start_distance) / maxf(0.001, total_distance - fade_start_distance), 0.0, 1.0)
	tween.tween_method(animate_line, 0.0, 1.0, animation_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_view_tweens[flight.get_instance_id()] = tween
	tween.tween_callback(_finish_free_line_animation.bind(flight, arrow_id, bool(outcome.completed)))
	_audio.play_remove(_combo.register_removal(Time.get_ticks_msec()))
	var remaining := _grid.remaining_count()
	_hud.set_remaining(remaining, _level.arrow_count(), _move_count, _blocked_tap_count())


func _finish_free_line_animation(flight: MeshInstance3D, arrow_id: int, completed: bool) -> void:
	if is_instance_valid(flight):
		var line_arrow := _grid.line_arrow_for_id(arrow_id) as LineArrow
		if line_arrow != null and flight.mesh != null:
			var effect_position := flight.to_global(flight.mesh.get_aabb().get_center())
			_effect_pool.call("burst", effect_position, Color("#D8AE6D"), _reduced_motion, _line_arrow_world_direction(line_arrow))
		flight.queue_free()
	_line_flights_by_arrow.erase(arrow_id)
	_view_tweens.erase(flight.get_instance_id())
	if completed:
		_complete_level()
	elif _out_of_stars_pending:
		_show_out_of_stars()


func _complete_level() -> void:
	_cancel_pending_run_save()
	# Stars reflect the mistake stars left; Assist forfeits them.
	var blocked_taps := _blocked_tap_count()
	var awarded_stars := SCORING_SCRIPT.stars_for_completion(_level.arrows.size(), _move_count, blocked_taps, _assist_used)
	if _is_playtest:
		_close_playtest_attempt("cleared", awarded_stars)
		_hud.set_level(_level_index, _level.arrows.size(), 0, _hud_unlocked_level(), _move_count, false, "", _level.shape.display_name, blocked_taps)
		_hud.set_completion(awarded_stars, _total_stars, false, 0, _move_count, 0, false)
		_audio.play_complete()
		return
	SaveManager.clear_arrow_hunt_run()
	var daily_streak := 0
	var new_best := false
	var gained_stars := 0
	if _is_daily_run:
		daily_streak = SaveManager.record_arrow_hunt_daily_completion(_daily_date_key, _level.arrows.size())
	else:
		var previous_level_stars := SaveManager.arrow_hunt_level_stars(_level_index)
		var previous_total_stars := _total_stars
		_total_stars = SaveManager.record_arrow_hunt_result(_level_index, awarded_stars)
		new_best = awarded_stars > previous_level_stars
		gained_stars = maxi(0, _total_stars - previous_total_stars)
		# Level 100 is the last; finishing it unlocks nothing further.
		_unlocked_level = mini(maxi(_unlocked_level, _level_index + 1), SaveManager.ARROW_HUNT_LEVEL_COUNT - 1)
		SaveManager.save_arrow_hunt_progress(_unlocked_level)
	_hud.set_level(_level_index, _level.arrows.size(), _grid.remaining_count(), _unlocked_level, _move_count, _is_daily_run, _daily_date_key, _level.shape.display_name, _blocked_tap_count())
	_hud.set_completion(awarded_stars, _total_stars, _is_daily_run, daily_streak, _move_count, gained_stars, new_best)
	_hud.set_style_progress(_total_stars, _selected_skin)
	_audio.play_complete()
	if not _reduced_motion:
		_camera_rig.position += Vector3(0.035, 0.02, 0.0)
		var nudge := create_tween()
		nudge.tween_property(_camera_rig, "position", _starting_camera_center, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Taps mark the run dirty; the write happens at most once per RUN_SAVE_DELAY.
## Pause, backgrounding, leaving the scene, failure and Settings flush at once.
func _persist_current_run() -> void:
	if not is_inside_tree():
		_flush_run_save()
		return
	if _run_save_timer == null:
		_run_save_timer = Timer.new()
		_run_save_timer.name = "RunSaveTimer"
		_run_save_timer.one_shot = true
		_run_save_timer.wait_time = RUN_SAVE_DELAY
		_run_save_timer.timeout.connect(_flush_run_save)
		add_child(_run_save_timer)
	if _run_save_timer.is_stopped():
		_run_save_timer.start()


func _run_save_pending() -> bool:
	return _run_save_timer != null and not _run_save_timer.is_stopped()


func _cancel_pending_run_save() -> void:
	if _run_save_timer != null:
		_run_save_timer.stop()


func _flush_run_save() -> void:
	_cancel_pending_run_save()
	if _is_playtest:
		return
	if _assist_used:
		SaveManager.clear_arrow_hunt_run()
		return
	if _grid == null or _grid.remaining_count() <= 0:
		return
	SaveManager.save_arrow_hunt_run(_level_index, _grid.removed_ids_sorted(), _move_count, _is_daily_run, _daily_date_key, _hints_used)


func _blocked_tap_count() -> int:
	if _grid == null:
		return 0
	return SCORING_SCRIPT.blocked_tap_count(_move_count, _grid.removed_ids_sorted().size())


func _play_blocked_bounce(line_arrow: LineArrow, sweep: ArrowHuntSweep) -> void:
	var arrow_id := line_arrow.arrow_id
	var contact_distance := maxf(0.1, float(sweep.steps) - 0.35)
	_renderer.set_arrow_blocked(arrow_id, true)
	_renderer.set_arrow_hidden_for_animation(arrow_id, true)
	var view := _renderer.make_line_arrow_instance(_renderer, line_arrow, BLOCKED_LINE_COLOR)
	view.name = "BlockedLineArrow_%d" % arrow_id
	_line_flights_by_arrow[arrow_id] = view
	var tween := create_tween()
	var show_distance := func(distance: float) -> void:
		_renderer.update_line_arrow_instance(view, line_arrow, distance)
	var approach_duration := maxf(0.06, contact_distance / LINE_ARROW_SPEED_CELLS_PER_SEC)
	tween.tween_method(show_distance, 0.0, contact_distance, approach_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_method(show_distance, contact_distance, 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.4)
	_view_tweens[view.get_instance_id()] = tween
	tween.tween_callback(_finish_blocked_bounce.bind(arrow_id, view))


func _finish_blocked_bounce(arrow_id: int, view: MeshInstance3D) -> void:
	_animating_arrow_ids.erase(arrow_id)
	_renderer.set_arrow_blocked(arrow_id, false)
	_renderer.set_arrow_hidden_for_animation(arrow_id, false)
	if is_instance_valid(view):
		view.queue_free()
		_view_tweens.erase(view.get_instance_id())
	_line_flights_by_arrow.erase(arrow_id)
	if _out_of_stars_pending:
		_show_out_of_stars()


func _on_hint_requested() -> void:
	if _grid == null or SCORING_SCRIPT.hints_left(_hints_used) <= 0:
		return
	_clear_hint_presentation()
	var free_ids := _grid.free_arrows_sorted()
	if free_ids.is_empty():
		return
	var arrow := _grid.line_arrow_for_id(free_ids[0]) as LineArrow
	if arrow == null:
		return
	_hints_used += 1
	_hud.set_hints_left(SCORING_SCRIPT.hints_left(_hints_used))
	_persist_current_run()
	var region := _renderer.region(arrow.region_id)
	var face_normal := region.normal_3d if region.is_faceted else Vector3(region.normal)
	var up := Vector3.UP if absf(face_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	_orientation_target = Basis.looking_at(-face_normal, up).get_rotation_quaternion()
	set_process(true)
	_audio.play_hint()
	_hint_view = _renderer.make_line_arrow_hint_instance(arrow)
	if _hint_view == null:
		return
	_hint_view.transparency = 0.05
	_hint_tween = create_tween()
	if _reduced_motion:
		_hint_tween.tween_interval(0.9)
	else:
		for pulse in 3:
			_hint_tween.tween_property(_hint_view, "transparency", 0.68, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_hint_tween.tween_property(_hint_view, "transparency", 0.05, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_callback(_finish_hint_presentation)


func _finish_hint_presentation() -> void:
	if is_instance_valid(_hint_view):
		_hint_view.queue_free()
	_hint_view = null
	_hint_tween = null


func _clear_hint_presentation() -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = null
	if is_instance_valid(_hint_view):
		_hint_view.queue_free()
	_hint_view = null


func _on_accessible_clear_move_requested() -> void:
	if not HOME_MENU_SCRIPT.is_assist_remove_arrow_enabled() or _assist_used or _grid == null or _out_of_stars_pending or _out_of_stars_shown:
		return
	var free_arrows := _grid.free_arrows_sorted()
	if free_arrows.is_empty():
		return
	_assist_removal_in_progress = true
	_try_remove(free_arrows[0])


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
	var center_offset_y := ARROW_HUNT_FRAMING.camera_center_offset_y(
		_level.shape,
		viewport_size,
		_orientation_target,
		_camera_distance_target,
		_camera.fov,
		_camera.keep_aspect == Camera3D.KEEP_WIDTH
	)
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
	_cancel_pending_run_save()
	if _is_playtest:
		_close_playtest_attempt("left")
	else:
		SaveManager.clear_arrow_hunt_run()
	_load_level()


func _show_out_of_stars() -> void:
	if _out_of_stars_shown or _grid == null:
		return
	_out_of_stars_pending = false
	_out_of_stars_shown = true
	if _is_playtest:
		_close_playtest_attempt("failed")
	_flush_run_save()
	_hud.set_failed(_blocked_tap_count(), _grid.remaining_count())


func _settings_from_pause() -> void:
	_flush_run_save()
	HOME_MENU_SCRIPT.open_settings_on_next_ready = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _line_arrow_world_direction(arrow: LineArrow) -> Vector3:
	var face_region := _renderer.region(arrow.region_id)
	var u_vec := face_region.local_u_3d if face_region.is_faceted else Vector3(face_region.local_u)
	var v_vec := face_region.local_v_3d if face_region.is_faceted else Vector3(face_region.local_v)
	var direction := arrow.exit_direction()
	return (u_vec * float(direction.x) + v_vec * float(direction.y)).normalized()


func _next_level() -> void:
	if _is_playtest:
		if _level_index + 1 >= LEVEL_PACK.level_count():
			return
		_close_playtest_attempt("left")
		_level_index += 1
		_combo.reset()
		_load_level()
		return
	if _is_daily_run or _level_index + 1 > _unlocked_level:
		return
	_level_index += 1
	_combo.reset()
	_load_level()


func _return_home() -> void:
	if _is_playtest:
		_close_playtest_attempt("left")
		HOME_MENU_SCRIPT.open_playtest_on_next_ready = true
	if _run_save_pending():
		_flush_run_save()
	get_tree().change_scene_to_file("res://scenes/home_menu.tscn")


## Highest level the HUD may offer "Next" for.
func _hud_unlocked_level() -> int:
	return LEVEL_PACK.level_count() - 1 if _is_playtest else _unlocked_level


## Logs the current playtest attempt once. A level left untouched is not a try.
func _close_playtest_attempt(outcome: String, stars: int = 0) -> void:
	if not _is_playtest or not _attempt_open or _grid == null:
		return
	if outcome == "left" and _move_count == 0 and _hints_used == 0:
		return
	_attempt_open = false
	var seconds := int((Time.get_ticks_msec() - _attempt_start_msec) / 1000)
	PLAYTEST_LOG.record_attempt(_level_index, outcome, stars, _blocked_tap_count(), _hints_used, _assist_used, seconds)


func _on_daily_share_requested() -> void:
	if not _is_daily_run or not SaveManager.is_daily_complete_today():
		return
	var streak := int(SaveManager.load_progress().get("daily_streak", 0))
	DisplayServer.clipboard_set(PLAYER_RECORDS.daily_share_text(_daily_date_key, 1, streak))
	_hud.show_daily_share_feedback()


func _clear_transient_views() -> void:
	for tween_value in _view_tweens.values():
		var tween := tween_value as Tween
		if tween.is_valid(): tween.kill()
	_view_tweens.clear()
	_animating_arrow_ids.clear()
	for flight_value in _line_flights_by_arrow.values():
		var flight := flight_value as MeshInstance3D
		if is_instance_valid(flight):
			flight.queue_free()
	_line_flights_by_arrow.clear()
	_clear_hint_presentation()
func _default_orientation() -> Quaternion:
	return ARROW_HUNT_FRAMING.default_orientation()
