class_name TapOrbitInput
extends Node
## Single place that classifies pointer input: tap, orbit drag, or zoom.
##
## One gesture does exactly one thing. A press only becomes a tap if it stays
## inside TAP_MAX_MOVE_PX for TAP_MAX_DURATION_MS; once it becomes a drag the tap
## candidate is dead for that gesture, which is what stops "orbit then release"
## from selecting a cube.
##
## Touch handling with emulate_mouse_from_touch enabled (needed for HUD buttons):
## finger 0 arrives as mouse events, so tap/orbit use the mouse path. All touches
## are still tracked from screen events for the two-finger pinch, and finger-0
## screen events are ignored for orbiting to avoid double movement.

signal tap_requested(screen_position: Vector2)
signal hover_requested(screen_position: Vector2)

const TAP_MAX_MOVE_PX := 16.0
const TAP_MAX_DURATION_MS := 350

var _camera: OrbitCamera = null
var _pressed := false
var _press_position := Vector2.ZERO
var _press_time_msec := 0
var _dragged := false
var _touches: Dictionary = {}
var _pinch_distance := -1.0


func setup(camera: OrbitCamera) -> void:
	_camera = camera


func reset_gesture() -> void:
	_pressed = false
	_dragged = false
	_touches.clear()
	_pinch_distance = -1.0


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null:
		return

	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_touch_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _touches.size() >= 2:
					return
				_pressed = true
				_dragged = false
				_press_position = event.position
				_press_time_msec = Time.get_ticks_msec()
			else:
				var elapsed := Time.get_ticks_msec() - _press_time_msec
				if _pressed and not _dragged and elapsed <= TAP_MAX_DURATION_MS:
					tap_requested.emit(event.position)
				_pressed = false
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_camera.zoom_steps(-1.0)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_camera.zoom_steps(1.0)


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	# While two fingers are down the gesture is a pinch, not an orbit.
	if _touches.size() >= 2:
		return

	if _pressed:
		if event.position.distance_to(_press_position) > TAP_MAX_MOVE_PX:
			_dragged = true
		if _dragged:
			_camera.orbit_pixels(event.relative)
	elif event.button_mask == 0:
		hover_requested.emit(event.position)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			# A second finger always cancels the pending tap.
			_cancel_tap()
			_pinch_distance = _current_pinch_distance()
	else:
		_touches.erase(event.index)
		if _touches.size() < 2:
			_pinch_distance = -1.0


func _handle_touch_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	_touches[event.index] = event.position

	if _touches.size() >= 2:
		_cancel_tap()
		var distance := _current_pinch_distance()
		if distance > 0.0 and _pinch_distance > 0.0:
			# Fingers apart -> ratio < 1 -> camera moves closer.
			_camera.zoom_by(_pinch_distance / distance)
		_pinch_distance = distance
	elif event.index > 0:
		# Finger 0 is mirrored as mouse motion; only extra fingers orbit here.
		_camera.orbit_pixels(event.relative)


## Kills the pending tap for this gesture: a pinch (or a second finger) must
## never also select a cube.
func _cancel_tap() -> void:
	_pressed = false
	_dragged = true


func _current_pinch_distance() -> float:
	var indices := _touches.keys()
	if indices.size() < 2:
		return -1.0
	var first := _touches[indices[0]] as Vector2
	var second := _touches[indices[1]] as Vector2
	return first.distance_to(second)
