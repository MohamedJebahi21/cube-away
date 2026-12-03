extends Node3D
## Contrôleur isolé du mode Arrow Hunt.

const GRID_SCRIPT := preload("res://scripts/core/arrow_hunt_grid.gd")
const GENERATOR_SCRIPT := preload("res://scripts/core/arrow_hunt_generator.gd")
const TRACKBALL_SCRIPT := preload("res://scripts/camera/arrow_hunt_trackball.gd")
const PICKING_SCRIPT := preload("res://scripts/core/arrow_hunt_picking.gd")
const COMBO_SCRIPT := preload("res://scripts/game/removal_combo_tracker.gd")
const EFFECT_POOL_SCRIPT := preload("res://scripts/game/removal_effect_pool.gd")
const AUDIO_SCRIPT := preload("res://scripts/game/audio_manager.gd")
const SCORING_SCRIPT := preload("res://scripts/core/arrow_hunt_scoring.gd")
const CAMERA_CENTER_Y := 5.5
const CAMERA_SPEED := 0.34
const MAX_FLYING_VIEWS := 5

@onready var _renderer: ArrowHuntRenderer = $ArrowHuntRenderer
@onready var _camera_rig: Node3D = $CameraRig
@onready var _camera: Camera3D = $CameraRig/Camera3D
@onready var _hud: CanvasLayer = $HUD

var _level_index := 0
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
var _combo: RemovalComboTracker
var _audio: AudioManager
var _effect_pool: Node
var _flying_views: Array[MeshInstance3D] = []
var _view_tweens: Dictionary = {}
var _hint_tween: Tween
var _flying_index := 0
var _touch_positions: Dictionary = {}
var _mouse_down := false
var _press_position := Vector2.ZERO
var _last_position := Vector2.ZERO
var _gesture_distance := 0.0
var _reduced_motion := false
var _hint_view: MeshInstance3D


func _ready() -> void:
	var progress := SaveManager.load_progress()
	_unlocked_level = int(progress.get("arrow_hunt_unlocked_level", 0))
	_zen_mode = bool(progress.get("arrow_hunt_zen_mode", true))
	_total_stars = int(progress.get("arrow_hunt_total_stars", 0))
	_selected_skin = int(progress.get("arrow_hunt_skin", 0))
	_level_index = _unlocked_level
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
	_hud.restart_requested.connect(_load_level)
	_hud.home_requested.connect(_return_home)
	_hud.next_requested.connect(_next_level)
	_hud.zen_mode_toggled.connect(_set_zen_mode)
	_hud.style_selected.connect(_set_skin)
	_hud.set_style_progress(_total_stars, _selected_skin)
	_load_level()
	_build_flying_view_pool()


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-10.0 * delta)
	_orientation = _orientation.slerp(_orientation_target, weight).normalized()
	_camera_distance = lerpf(_camera_distance, _camera_distance_target, weight)
	_camera_rig.quaternion = _orientation
	_camera.position = Vector3(0.0, 0.0, _camera_distance)



func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back_request()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_touch_positions.clear()
			_mouse_down = false
			_gesture_distance = 0.0


func _handle_back_request() -> void:
	if _hud != null and _hud.has_method("handle_back_action") and _hud.handle_back_action():
		return
	_return_home()

func _unhandled_input(event: InputEvent) -> void:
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
		var motion := event as InputEventMouseMotion
		_update_drag(motion.position)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	var touch_id := event.index
	if event.pressed:
		_touch_positions[touch_id] = event.position
		if _touch_positions.size() == 1:
			_press_position = event.position
			_last_position = event.position
			_gesture_distance = 0.0
		else:
			_gesture_distance = 1000000.0
		return
	if not _touch_positions.has(touch_id):
		return
	var previous_position: Vector2 = _touch_positions[touch_id]
	_touch_positions.erase(touch_id)
	if _touch_positions.is_empty():
		if _gesture_distance < 12.0 and previous_position.distance_to(_press_position) < 12.0:
			_select_arrow(previous_position)
		_gesture_distance = 0.0


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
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
		_gesture_distance = 1000000.0


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = event.pressed
		if event.pressed:
			_press_position = event.position
			_last_position = event.position
			_gesture_distance = 0.0
		elif _gesture_distance < 12.0:
			_select_arrow(event.position)
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_camera_distance_target = maxf(6.0, _camera_distance_target * 0.9)
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_camera_distance_target = minf(28.0, _camera_distance_target * 1.1)


func _update_drag(position: Vector2) -> void:
	var delta := position - _last_position
	_last_position = position
	_gesture_distance += delta.length()
	_orbit(delta)


func _orbit(delta: Vector2) -> void:
	_orientation_target = TRACKBALL_SCRIPT.rotate_pixels(_orientation_target, delta, CAMERA_SPEED)


func _load_level() -> void:
	_clear_transient_views()
	_combo.reset()
	_level = GENERATOR_SCRIPT.build_level(_level_index)
	_move_count = 0
	_move_limit = SCORING_SCRIPT.move_limit(_level.arrows.size())
	var validation := _level.validate()
	if not validation.is_empty():
		for issue in validation: push_error("Arrow Hunt content: %s" % issue)
		return
	_grid = GRID_SCRIPT.new(_level) as ArrowHuntGrid
	_renderer.setup(_level, _grid)
	_renderer.set_skin(_selected_skin)
	var dimensions := Vector3(_level.shape.dimensions())
	var radius := maxf(1.0, dimensions.length() * 0.5)
	_camera_distance_target = clampf(radius / sin(deg_to_rad(_camera.fov * 0.5)) + 1.2, 7.0, 28.0)
	_camera_distance = _camera_distance_target
	_orientation_target = _default_orientation()
	_orientation = _orientation_target
	_hud.set_level(_level_index, _level.arrows.size(), _grid.remaining_count(), _unlocked_level, _zen_mode, _move_count, _move_limit)
	_hud.set_style_progress(_total_stars, _selected_skin)


func _select_arrow(screen_position: Vector2) -> void:
	if _grid == null or _grid.remaining_count() == 0:
		return
	var from := _camera.project_ray_origin(screen_position)
	var to := from + _camera.project_ray_normal(screen_position) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var local_position := _renderer.to_local(hit.position)
	var local_normal: Vector3 = (_renderer.global_basis.inverse() * hit.normal).normalized()
	var hit_region: ArrowFaceRegion = null
	if _level.shape.is_faceted:
		hit_region = PICKING_SCRIPT.find_hit_region_3d(_level.face_regions, local_normal, local_position)
	else:
		var normal := _nearest_cardinal(local_normal)
		if normal == Vector3i.ZERO:
			return
		var plane := _plane_coordinate(local_position, normal)
		hit_region = PICKING_SCRIPT.find_hit_region(_level.face_regions, normal, plane, local_position)
	if hit_region == null:
		return
	var candidates: Array[Dictionary] = []
	for arrow_id in _grid.active_ids_sorted():
		var arrow := _grid.arrow_for_id(arrow_id)
		if arrow.region_id != hit_region.region_id:
			continue
		var anchor := _renderer.arrow_world_position(arrow)
		if _camera.is_position_behind(anchor):
			continue
		candidates.append({
			"arrow_id": arrow_id,
			"region_id": arrow.region_id,
			"cell": arrow.cell_2d,
			"screen_point": _camera.unproject_position(anchor),
		})
	var viewport_size := get_viewport().get_visible_rect().size
	var radius := maxf(48.0, minf(viewport_size.x, viewport_size.y) * 0.055)
	var selected_id := PICKING_SCRIPT.nearest_screen_candidate(candidates, hit_region.region_id, screen_position, radius)
	if selected_id >= 0:
		_try_remove(selected_id)


func _try_remove(arrow_id: int) -> void:
	_move_count += 1
	if not _zen_mode and _move_count > _move_limit:
		_hud.set_failed(_move_count, _move_limit)
		return
	var outcome := _grid.try_remove(arrow_id)
	var arrow := outcome.arrow as SurfaceArrow
	if int(outcome.result) == ArrowHuntGrid.RemovalResult.BLOCKED:
		_play_blocked_bounce(arrow, outcome.sweep)
		_audio.play_blocked()
		return
	if int(outcome.result) != ArrowHuntGrid.RemovalResult.REMOVED:
		return
	_renderer.show_stamp(arrow_id)
	var start := _renderer.arrow_world_position(arrow)
	_effect_pool.call("burst", start, Color("#D8AE6D"), _reduced_motion, _arrow_world_direction(arrow))
	_renderer.refresh_arrows()
	var flight := _acquire_flying_view(arrow, Color("#10285D"))
	var region := _renderer.region(arrow.region_id)
	var u_vec := region.local_u_3d if region.is_faceted else Vector3(region.local_u)
	var v_vec := region.local_v_3d if region.is_faceted else Vector3(region.local_v)
	var direction := u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)
	var spacing := region.cell_spacing if region.is_faceted else 1.0
	var path_steps := int(outcome.sweep.steps)
	var end_position := flight.position + direction * (float(path_steps) * spacing + 0.85)
	if _reduced_motion:
		flight.visible = false
	else:
		var tween := create_tween()
		tween.tween_property(flight, "position", end_position, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_view_tweens[flight.get_instance_id()] = tween
		tween.tween_callback(_finish_flying_view.bind(flight))
	_audio.play_remove(_combo.register_removal(Time.get_ticks_msec()))
	var remaining := _grid.remaining_count()
	_hud.set_remaining(remaining, _level.arrows.size(), _move_count, _move_limit)
	if bool(outcome.completed):
		var awarded_stars := 3 if _zen_mode else SCORING_SCRIPT.stars_for_moves(_level.arrows.size(), _move_count)
		_total_stars = SaveManager.record_arrow_hunt_result(_level_index, awarded_stars)
		_unlocked_level = mini(SaveManager.ARROW_HUNT_LEVEL_COUNT - 1, maxi(_unlocked_level, _level_index + 1))
		SaveManager.save_arrow_hunt_progress(_unlocked_level)
		_hud.set_level(_level_index, _level.arrows.size(), remaining, _unlocked_level, _zen_mode, _move_count, _move_limit)
		_hud.set_completion(awarded_stars, _total_stars)
		_hud.set_style_progress(_total_stars, _selected_skin)
		_audio.play_complete()
		if not _reduced_motion:
			_camera_rig.position += Vector3(0.035, 0.02, 0.0)
			var nudge := create_tween()
			nudge.tween_property(_camera_rig, "position", Vector3(0.0, CAMERA_CENTER_Y, 0.0), 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _play_blocked_bounce(arrow: SurfaceArrow, sweep: Dictionary) -> void:
	var region := _renderer.region(arrow.region_id)
	var view := _acquire_flying_view(arrow, Color("#D86255"))
	var start := view.position
	var u_vec := region.local_u_3d if region.is_faceted else Vector3(region.local_u)
	var v_vec := region.local_v_3d if region.is_faceted else Vector3(region.local_v)
	var direction := u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)
	var spacing := region.cell_spacing if region.is_faceted else 1.0
	var contact := start + direction * maxf(0.12, (float(sweep.steps) - 0.18) * spacing)
	var tween := create_tween()
	tween.tween_property(view, "position", contact, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "position", start, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_view_tweens[view.get_instance_id()] = tween
	tween.tween_callback(_finish_flying_view.bind(view))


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


func _set_zen_mode(enabled: bool) -> void:
	if _zen_mode == enabled:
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


func _arrow_world_direction(arrow: SurfaceArrow) -> Vector3:
	var face_region := _renderer.region(arrow.region_id)
	var u_vec := face_region.local_u_3d if face_region.is_faceted else Vector3(face_region.local_u)
	var v_vec := face_region.local_v_3d if face_region.is_faceted else Vector3(face_region.local_v)
	return (u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)).normalized()


func _next_level() -> void:
	if _level_index >= SaveManager.ARROW_HUNT_LEVEL_COUNT - 1 or _level_index + 1 > _unlocked_level:
		return
	_level_index += 1
	_combo.reset()
	_load_level()


func _return_home() -> void:
	get_tree().change_scene_to_file("res://scenes/home_menu.tscn")


func _build_flying_view_pool() -> void:
	for index in MAX_FLYING_VIEWS:
		var view := MeshInstance3D.new()
		view.name = "FlyingArrowView%d" % index
		view.mesh = _renderer.arrow_mesh()
		view.visible = false
		_renderer.add_child(view)
		_flying_views.append(view)


func _acquire_flying_view(arrow: SurfaceArrow, tint: Color) -> MeshInstance3D:
	var view := _flying_views[_flying_index]
	_flying_index = (_flying_index + 1) % _flying_views.size()
	var view_id := view.get_instance_id()
	if _view_tweens.has(view_id):
		var previous_tween := _view_tweens[view_id] as Tween
		if previous_tween.is_valid(): previous_tween.kill()
		_view_tweens.erase(view_id)
	view.mesh = _renderer.arrow_mesh()
	view.transform = Transform3D(_renderer.arrow_world_basis(arrow), _renderer.arrow_local_position(arrow))
	view.material_override = _renderer.material_for_tint(tint)
	view.scale = Vector3.ONE
	view.visible = true
	return view


func _finish_flying_view(view: MeshInstance3D) -> void:
	if not is_instance_valid(view):
		return
	view.visible = false
	view.scale = Vector3.ONE
	_view_tweens.erase(view.get_instance_id())


func _clear_transient_views() -> void:
	for tween_value in _view_tweens.values():
		var tween := tween_value as Tween
		if tween.is_valid(): tween.kill()
	_view_tweens.clear()
	for view in _flying_views:
		if is_instance_valid(view):
			view.visible = false
			view.scale = Vector3.ONE
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_view = null


func _nearest_cardinal(normal: Vector3) -> Vector3i:
	var selected := Vector3i.ZERO
	var best_dot := 0.8
	for candidate in ArrowHuntSurfaceBuilder.FACE_NORMALS:
		var dot_value := normal.normalized().dot(Vector3(candidate))
		if dot_value > best_dot:
			best_dot = dot_value
			selected = candidate
	return selected


func _plane_coordinate(local_position: Vector3, normal: Vector3i) -> int:
	if normal.x != 0: return roundi(absf(local_position.x))
	if normal.y != 0: return roundi(absf(local_position.y))
	return roundi(absf(local_position.z))


func _default_orientation() -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(-34.0), deg_to_rad(-32.0), 0.0)).get_rotation_quaternion()
