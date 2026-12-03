class_name OrbitCamera
extends Node3D
## Orbite quaternion libre autour du plateau.
##
## Camera3D reste sur l'axe local +Z du pivot. Le quaternion évite le verrouillage
## aux pôles et permet d'inspecter le plateau depuis ses six faces.

const DEFAULT_YAW_DEG := -32.0
const DEFAULT_PITCH_DEG := -46.0
const DEFAULT_DISTANCE := 5.9

@export var min_distance := 4.6
@export var max_distance := 26.0
@export var orbit_speed_deg := 0.34
@export var zoom_step := 1.12
@export var damping := 11.0

var _orientation := _default_orientation()
var _orientation_target := _orientation
var _distance := DEFAULT_DISTANCE
var _distance_target := _distance
var _framing_distance := DEFAULT_DISTANCE
var reduced_motion_enabled := false
var _celebration_offset := Vector3.ZERO
var _celebration_tween: Tween = null

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_apply()
	set_process(false)


func get_camera() -> Camera3D:
	return _camera


## Drag delta in screen pixels.
func orbit_pixels(delta: Vector2) -> void:
	var yaw_delta := Quaternion(Vector3.UP, deg_to_rad(-delta.x * orbit_speed_deg))
	var after_yaw := (yaw_delta * _orientation_target).normalized()
	var screen_right := (after_yaw * Vector3.RIGHT).normalized()
	var pitch_delta := Quaternion(screen_right, deg_to_rad(-delta.y * orbit_speed_deg))
	_orientation_target = (pitch_delta * after_yaw).normalized()
	set_process(true)


func set_view_orientation(value: Quaternion, immediate: bool = false) -> void:
	_orientation_target = value.normalized()
	if immediate:
		_orientation = _orientation_target
		_apply()
		set_process(_celebration_offset.length() > 0.001 or absf(_distance - _distance_target) > 0.001)
	else:
		set_process(true)


func get_target_orientation() -> Quaternion:
	return _orientation_target


static func _default_orientation() -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(DEFAULT_PITCH_DEG), deg_to_rad(DEFAULT_YAW_DEG), 0.0)).get_rotation_quaternion()


## Multiplicative zoom. > 1 pulls back, < 1 moves in.
func zoom_by(ratio: float) -> void:
	_distance_target = clampf(_distance_target * ratio, min_distance, max_distance)
	set_process(true)


func zoom_steps(steps: float) -> void:
	zoom_by(pow(zoom_step, steps))


func reset_view() -> void:
	_orientation_target = _default_orientation()
	_distance_target = _framing_distance
	_celebration_offset = Vector3.ZERO
	if _celebration_tween != null and _celebration_tween.is_valid():
		_celebration_tween.kill()
	_celebration_tween = null
	set_process(true)


func play_completion_nudge() -> void:
	if reduced_motion_enabled or _camera == null:
		return
	if _celebration_tween != null and _celebration_tween.is_valid():
		_celebration_tween.kill()
	_celebration_offset = Vector3(0.025, 0.018, 0.0)
	set_process(true)
	_celebration_tween = create_tween()
	_celebration_tween.tween_property(self, "_celebration_offset", Vector3.ZERO, 0.24) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Compute a conservative fit for the level's full 3D bounds. This keeps later,
## larger campaign structures visible on screen without changing cell spacing.
func frame_bounds(bounds_min: Vector3i, bounds_max: Vector3i) -> void:
	var dimensions := Vector3(bounds_max - bounds_min + Vector3i.ONE)
	var viewport_size := _camera.get_viewport().get_visible_rect().size if _camera != null else Vector2.ONE
	var aspect := viewport_size.x / viewport_size.y if viewport_size.y > 0.0 else 1.0
	var vertical_fov := _camera.fov if _camera != null else 42.0
	var fit_distance := fit_distance_for_aspect(dimensions, vertical_fov, aspect)
	_framing_distance = clampf(maxf(DEFAULT_DISTANCE, fit_distance), min_distance, max_distance)
	_distance_target = _framing_distance
	set_process(true)


static func fit_distance_for_aspect(dimensions: Vector3, vertical_fov_deg: float, aspect: float) -> float:
	var half_diagonal := (dimensions * 0.5).length()
	var vertical_half_fov := deg_to_rad(vertical_fov_deg * 0.5)
	var horizontal_half_fov := atan(tan(vertical_half_fov) * maxf(aspect, 0.01))
	var limiting_half_fov := minf(vertical_half_fov, horizontal_half_fov)
	return half_diagonal / maxf(sin(limiting_half_fov), 0.1)


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-damping * delta)
	_orientation = _orientation.slerp(_orientation_target, weight).normalized()
	_distance = lerp(_distance, _distance_target, weight)
	_apply()
	if _orientation.is_equal_approx(_orientation_target) and absf(_distance - _distance_target) <= 0.001 and _celebration_offset.length() <= 0.001:
		_orientation = _orientation_target
		_distance = _distance_target
		_celebration_offset = Vector3.ZERO
		_apply()
		set_process(false)


func _apply() -> void:
	quaternion = _orientation
	if _camera != null:
		_camera.position = Vector3(0.0, 0.0, _distance) + _celebration_offset
