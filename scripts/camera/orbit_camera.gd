class_name OrbitCamera
extends Node3D
## Damped orbit rig for a small board.
##
## Camera3D sits at +Z of this pivot and looks at the origin, so rotating the rig
## orbits the board. Yaw is free, pitch and distance are clamped.

const DEFAULT_YAW_DEG := -32.0
const DEFAULT_PITCH_DEG := -46.0
const DEFAULT_DISTANCE := 5.9

@export var min_distance := 4.6
@export var max_distance := 14.0
# Keep camera pitch within the range where top-mounted exit arrow badges
# remain clearly visible and readable (-82° top-down to -35° shallow angle).
@export var min_pitch_deg := -82.0
@export var max_pitch_deg := -35.0
@export var orbit_speed_deg := 0.34
@export var zoom_step := 1.12
@export var damping := 11.0

var _yaw := deg_to_rad(DEFAULT_YAW_DEG)
var _pitch := deg_to_rad(DEFAULT_PITCH_DEG)
var _distance := DEFAULT_DISTANCE
var _yaw_target := _yaw
var _pitch_target := _pitch
var _distance_target := _distance
var _framing_distance := DEFAULT_DISTANCE

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_apply()


func get_camera() -> Camera3D:
	return _camera


## Drag delta in screen pixels.
func orbit_pixels(delta: Vector2) -> void:
	var step := deg_to_rad(orbit_speed_deg)
	_yaw_target -= delta.x * step
	_pitch_target = clampf(
		_pitch_target - delta.y * step,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


## Multiplicative zoom. > 1 pulls back, < 1 moves in.
func zoom_by(ratio: float) -> void:
	_distance_target = clampf(_distance_target * ratio, min_distance, max_distance)


func zoom_steps(steps: float) -> void:
	zoom_by(pow(zoom_step, steps))


func reset_view() -> void:
	_yaw_target = deg_to_rad(DEFAULT_YAW_DEG)
	_pitch_target = deg_to_rad(DEFAULT_PITCH_DEG)
	_distance_target = _framing_distance


## Compute a conservative fit for the level's full 3D bounds. This keeps later,
## larger campaign structures visible on screen without changing cell spacing.
func frame_bounds(bounds_min: Vector3i, bounds_max: Vector3i) -> void:
	var dimensions := Vector3(bounds_max - bounds_min + Vector3i.ONE)
	var half_diagonal := (dimensions * 0.5).length()
	var half_fov := deg_to_rad(_camera.fov * 0.5) if _camera != null else deg_to_rad(21.0)
	var fit_distance := half_diagonal / maxf(sin(half_fov), 0.1)
	_framing_distance = clampf(maxf(DEFAULT_DISTANCE, fit_distance), min_distance, max_distance)
	_distance_target = _framing_distance


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-damping * delta)
	_yaw = lerp_angle(_yaw, _yaw_target, weight)
	_pitch = lerp(_pitch, _pitch_target, weight)
	_distance = lerp(_distance, _distance_target, weight)
	_apply()


func _apply() -> void:
	rotation = Vector3(_pitch, _yaw, 0.0)
	if _camera != null:
		_camera.position = Vector3(0.0, 0.0, _distance)
