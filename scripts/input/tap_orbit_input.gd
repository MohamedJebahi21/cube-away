class_name TapOrbitInput
extends Node

const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
## Single place that classifies pointer input: tap, orbit drag, or zoom.
##
## One gesture does exactly one thing. A press only becomes a tap if it stays
## inside its platform drag threshold for the tap time limit; once it becomes a drag the tap
## candidate is dead for that gesture, which is what stops "orbit then release"
## from selecting a cube.
##
## Touch is handled from native screen events so gameplay does not depend on
## Android's optional touch-to-mouse emulation. HUD controls still use Godot's
## emulation; its duplicate pointer events are ignored after a touch event.

signal tap_requested(screen_position: Vector2)
signal hover_requested(screen_position: Vector2)

const TAP_MAX_DURATION_MS := 700
const TOUCH_TAP_MAX_DURATION_MS := 1200

@export_range(4.0, 24.0, 1.0) var touch_drag_threshold_px := 12.0
@export_range(2.0, 18.0, 1.0) var mouse_drag_threshold_px := 8.0

var _camera: OrbitCamera = null
var _ui_hit_test: Callable = Callable()
var _pressed := false
var _press_position := Vector2.ZERO
var _press_time_msec := 0
var _dragged := false
var _touches: Dictionary = {}
var _ui_touches: Dictionary = {}
var _gesture_suppressed := false
var _mouse_owned_by_ui := false
var _pending_drag_delta := Vector2.ZERO
var _pinch_distance := -1.0
var _ignore_mouse_until_msec := 0


func _touch_drag_threshold() -> float:
	return TOUCH_METRICS.drag_threshold(get_viewport(), touch_drag_threshold_px)


func setup(camera: OrbitCamera) -> void:
	_camera = camera


func set_ui_hit_test(hit_test: Callable) -> void:
	_ui_hit_test = hit_test


func reset_gesture() -> void:
	_pressed = false
	_dragged = false
	_touches.clear()
	_ui_touches.clear()
	_gesture_suppressed = false
	_mouse_owned_by_ui = false
	_pending_drag_delta = Vector2.ZERO
	_pinch_distance = -1.0
	_ignore_mouse_until_msec = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_gesture()


func _input(event: InputEvent) -> void:
	if _camera == null:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var was_board_touch: bool = _touches.has(touch.index)
		var started_on_ui := touch.pressed and _is_ui_position(touch.position)
		_handle_touch(touch)
		if was_board_touch or _touches.has(touch.index) or (touch.pressed and not started_on_ui):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var board_touch := _touches.has(drag.index)
		_handle_touch_drag(drag)
		if board_touch:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if _is_emulated_mouse_event():
			return
		var mouse_button := event as InputEventMouseButton
		var owns_mouse := _handle_mouse_button(mouse_button)
		if owns_mouse:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _is_emulated_mouse_event():
			return
		var owns_mouse := _handle_mouse_motion(event as InputEventMouseMotion)
		if owns_mouse:
			get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> bool:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				if not _touches.is_empty() or not _ui_touches.is_empty():
					return false
				_mouse_owned_by_ui = _is_ui_position(event.position)
				if _mouse_owned_by_ui:
					return false
				_pressed = true
				_dragged = false
				_pending_drag_delta = Vector2.ZERO
				_press_position = event.position
				_press_time_msec = Time.get_ticks_msec()
			else:
				if _mouse_owned_by_ui:
					_mouse_owned_by_ui = false
					return false
				var elapsed := Time.get_ticks_msec() - _press_time_msec
				if _pressed and not _dragged and elapsed <= TAP_MAX_DURATION_MS:
					# Pick where the finger/mouse went down. Release positions often
					# drift a few pixels on touch screens and can fall across a narrow
					# gap between cubes even though the user clearly tapped a cube.
					tap_requested.emit(_press_position)
				_pressed = false
				_pending_drag_delta = Vector2.ZERO
				return true
			return not _mouse_owned_by_ui and (_pressed or not _is_ui_position(event.position))
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed and not _is_ui_position(event.position):
				_camera.zoom_steps(-1.0)
				return true
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and not _is_ui_position(event.position):
				_camera.zoom_steps(1.0)
				return true
	return false


func _handle_mouse_motion(event: InputEventMouseMotion) -> bool:
	if _mouse_owned_by_ui:
		return false
	# While two fingers are down the gesture is a pinch, not an orbit.
	if _touches.size() >= 2:
		return false

	if _pressed:
		if not _dragged:
			_pending_drag_delta += event.relative
			if event.position.distance_to(_press_position) >= mouse_drag_threshold_px:
				_dragged = true
				_camera.orbit_pixels(_pending_drag_delta)
				_pending_drag_delta = Vector2.ZERO
		elif not _gesture_suppressed:
			_camera.orbit_pixels(event.relative)
		return true
	elif event.button_mask == 0 and not _is_ui_position(event.position):
		hover_requested.emit(event.position)
		return true
	return false


func _handle_touch(event: InputEventScreenTouch) -> void:
	_ignore_mouse_until_msec = Time.get_ticks_msec() + 1000
	if event.pressed:
		var started_on_ui := _is_ui_position(event.position)
		if started_on_ui:
			_ui_touches[event.index] = event.position
		else:
			_touches[event.index] = event.position
		if not _ui_touches.is_empty():
			# Mixed UI/board multi-touch is ambiguous. Keep it inert until every
			# finger lifts so no control gesture can leak into gameplay.
			_gesture_suppressed = true
			_cancel_tap()
		elif _touches.size() == 1:
			_pressed = true
			_dragged = false
			_pending_drag_delta = Vector2.ZERO
			_press_position = event.position
			_press_time_msec = Time.get_ticks_msec()
		elif _touches.size() >= 2:
			# A second finger always cancels the pending tap.
			_cancel_tap()
			_pinch_distance = _current_pinch_distance()
	else:
		if _ui_touches.has(event.index):
			_ui_touches.erase(event.index)
		elif _touches.has(event.index):
			var was_single_touch := _touches.size() == 1
			if event.canceled:
				_cancel_tap()
			if was_single_touch and _pressed and not _gesture_suppressed and not event.canceled:
				# Some Android devices report the final position only on touch-up.
				# Include that delta so a real drag always rotates and never taps.
				var last_position := _touches[event.index] as Vector2
				var final_delta := event.position - last_position
				_pending_drag_delta += final_delta
				if event.position.distance_to(_press_position) >= _touch_drag_threshold():
					_dragged = true
					_camera.orbit_pixels(_pending_drag_delta)
					_pending_drag_delta = Vector2.ZERO
			_touches.erase(event.index)
			if was_single_touch:
				var elapsed := Time.get_ticks_msec() - _press_time_msec
				if _pressed and not _dragged and not _gesture_suppressed and elapsed <= TOUCH_TAP_MAX_DURATION_MS:
					tap_requested.emit(_press_position)
				_pressed = false
				_pending_drag_delta = Vector2.ZERO
		if _touches.size() < 2:
			_pinch_distance = -1.0
		if _touches.is_empty() and _ui_touches.is_empty():
			_gesture_suppressed = false


func _handle_touch_drag(event: InputEventScreenDrag) -> void:
	_ignore_mouse_until_msec = Time.get_ticks_msec() + 1000
	if _ui_touches.has(event.index):
		_ui_touches[event.index] = event.position
		return
	if not _touches.has(event.index) or _gesture_suppressed:
		return
	_touches[event.index] = event.position

	if _touches.size() >= 2:
		_cancel_tap()
		var distance := _current_pinch_distance()
		if distance > 0.0 and _pinch_distance > 0.0:
			# Fingers apart -> ratio < 1 -> camera moves closer.
			_camera.zoom_by(_pinch_distance / distance)
		_pinch_distance = distance
	else:
		if not _dragged:
			_pending_drag_delta += event.relative
			if _pressed and event.position.distance_to(_press_position) >= _touch_drag_threshold():
				_dragged = true
				_camera.orbit_pixels(_pending_drag_delta)
				_pending_drag_delta = Vector2.ZERO
		elif _pressed:
			_camera.orbit_pixels(event.relative)


## Kills the pending tap for this gesture: a pinch (or a second finger) must
## never also select a cube.
func _cancel_tap() -> void:
	_pressed = false
	_dragged = true
	_pending_drag_delta = Vector2.ZERO


func _is_ui_position(position: Vector2) -> bool:
	return _ui_hit_test.is_valid() and bool(_ui_hit_test.call(position))


func _current_pinch_distance() -> float:
	var indices := _touches.keys()
	if indices.size() < 2:
		return -1.0
	var first := _touches[indices[0]] as Vector2
	var second := _touches[indices[1]] as Vector2
	return first.distance_to(second)


func _is_emulated_mouse_event() -> bool:
	return Time.get_ticks_msec() < _ignore_mouse_until_msec
