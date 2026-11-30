extends SceneTree
## Headless gesture tests for TapOrbitInput.
##
##   ..._console.exe --headless --path . --script res://tests/test_gestures.gd
##
## Builds a real OrbitCamera rig and feeds synthetic InputEvent objects through
## the classifier's _unhandled_input, which is the same entry point Godot uses.
## Camera motion is observed through rig.rotation / camera position after
## manually stepping the damping, so the result does not depend on frame timing.

const TAP_POSITION := Vector2(640.0, 360.0)

var _failures: Array[String] = []
var _taps: Array[Vector2] = []
var _hovers: Array[Vector2] = []
var _rig: OrbitCamera = null
var _pointer: TapOrbitInput = null


func _initialize() -> void:
	_run()


func _run() -> void:
	_rig = OrbitCamera.new()
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	_rig.add_child(camera)
	root.add_child(_rig)

	_pointer = TapOrbitInput.new()
	root.add_child(_pointer)
	_pointer.setup(_rig)
	_pointer.tap_requested.connect(
		func(position: Vector2) -> void:
			_taps.append(position)
	)
	_pointer.hover_requested.connect(
		func(position: Vector2) -> void:
			_hovers.append(position)
	)

	# @onready resolves during the first tree iteration, so the rig needs one frame
	# before get_camera() is valid.
	await process_frame

	print("[gestures]")
	_test_click_tap()
	_test_small_jitter_still_taps()
	_test_drag_orbits_without_tapping()
	_test_hover_without_buttons()
	_test_long_press_is_not_a_tap()
	_test_wheel_zooms_in()
	_test_second_finger_cancels_tap()
	_test_pinch_zooms_in()
	_test_tap_after_pinch()
	_test_reset_cancels_pending_tap()

	print("")
	if _failures.is_empty():
		print("RESULT: all gesture tests passed")
		quit(0)
		return
	print("RESULT: %d failure(s)" % _failures.size())
	for failure in _failures:
		print("  - ", failure)
	quit(1)


func _test_click_tap() -> void:
	_taps.clear()
	_send(_mouse_button(TAP_POSITION, true))
	_send(_mouse_button(TAP_POSITION, false))
	_check(_taps.size() == 1, "press + release emits exactly one tap")
	_check(
		_taps.size() == 1 and _taps[0].is_equal_approx(TAP_POSITION),
		"tap reports the release position"
	)


## Under the 10 px threshold the gesture is still a click, not a drag.
func _test_small_jitter_still_taps() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(400.0, 300.0), true))
	_send(_mouse_motion(Vector2(406.0, 303.0), Vector2(6.0, 3.0), MOUSE_BUTTON_MASK_LEFT))
	_send(_mouse_button(Vector2(406.0, 303.0), false))
	_check(_taps.size() == 1, "6 px of jitter still counts as a tap")


func _test_drag_orbits_without_tapping() -> void:
	_taps.clear()
	var yaw_before := _rig.rotation.y
	_send(_mouse_button(Vector2(400.0, 300.0), true))
	_send(_mouse_motion(Vector2(520.0, 300.0), Vector2(120.0, 0.0), MOUSE_BUTTON_MASK_LEFT))
	_send(_mouse_button(Vector2(520.0, 300.0), false))
	_check(_taps.is_empty(), "a drag never emits a tap")
	_settle()
	_check(not is_equal_approx(_rig.rotation.y, yaw_before), "a drag orbits the camera")


func _test_hover_without_buttons() -> void:
	_hovers.clear()
	_send(_mouse_motion(Vector2(300.0, 200.0), Vector2(2.0, 2.0), 0))
	_check(_hovers.size() == 1, "pointer motion with no button requests a hover")


func _test_long_press_is_not_a_tap() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(200.0, 200.0), true))
	OS.delay_msec(400)
	_send(_mouse_button(Vector2(200.0, 200.0), false))
	_check(_taps.is_empty(), "a press held past 350 ms is not a tap")


func _test_wheel_zooms_in() -> void:
	var distance_before := _rig.get_camera().position.z
	_send(_mouse_button(Vector2(10.0, 10.0), true, MOUSE_BUTTON_WHEEL_UP))
	_settle()
	_check(
		_rig.get_camera().position.z < distance_before,
		"wheel up moves the camera closer"
	)


func _test_second_finger_cancels_tap() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(300.0, 300.0), true))
	_send(_touch(0, Vector2(300.0, 300.0), true))
	_send(_touch(1, Vector2(500.0, 300.0), true))
	_send(_mouse_button(Vector2(300.0, 300.0), false))
	_check(_taps.is_empty(), "a second finger cancels the pending tap")
	_send(_touch(1, Vector2(500.0, 300.0), false))
	_send(_touch(0, Vector2(300.0, 300.0), false))


func _test_pinch_zooms_in() -> void:
	_taps.clear()
	_send(_touch(0, Vector2(400.0, 300.0), true))
	_send(_touch(1, Vector2(500.0, 300.0), true))
	var distance_before := _rig.get_camera().position.z
	_send(_touch_drag(1, Vector2(600.0, 300.0), Vector2(100.0, 0.0)))
	_settle()
	_check(
		_rig.get_camera().position.z < distance_before,
		"pinching apart moves the camera closer"
	)
	_check(_taps.is_empty(), "a pinch never emits a tap")
	_send(_touch(1, Vector2(600.0, 300.0), false))
	_send(_touch(0, Vector2(400.0, 300.0), false))


func _test_tap_after_pinch() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(500.0, 400.0), true))
	_send(_mouse_button(Vector2(500.0, 400.0), false))
	_check(_taps.size() == 1, "tapping works again after a pinch")


func _test_reset_cancels_pending_tap() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(600.0, 300.0), true))
	_pointer.reset_gesture()
	_send(_mouse_button(Vector2(600.0, 300.0), false))
	_check(_taps.is_empty(), "reset_gesture drops a pending tap (restart safety)")


# --- helpers -----------------------------------------------------------------

func _send(event: InputEvent) -> void:
	_pointer._unhandled_input(event)


## Steps the camera damping manually so assertions never race the frame timer.
func _settle() -> void:
	for step in 12:
		_rig._process(0.12)


func _mouse_button(
	position: Vector2,
	pressed: bool,
	button: MouseButton = MOUSE_BUTTON_LEFT
) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if (pressed and button == MOUSE_BUTTON_LEFT) else 0
	return event


func _mouse_motion(position: Vector2, relative: Vector2, button_mask: int) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.relative = relative
	event.button_mask = button_mask
	return event


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	return event


func _touch_drag(index: int, position: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	return event


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_failures.append(label)
