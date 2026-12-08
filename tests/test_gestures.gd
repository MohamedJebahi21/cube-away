extends SceneTree
## Headless gesture tests for TapOrbitInput.
##
##   ..._console.exe --headless --path . --script res://tests/test_gestures.gd
##
## Builds a real OrbitCamera rig. Most cases call the classifier directly as
## unit tests; focused cases push events through the SceneTree viewport.
## Camera motion is observed through rig.rotation / camera position after
## manually stepping the damping, so the result does not depend on frame timing.

const TAP_POSITION := Vector2(640.0, 360.0)

var _failures: Array[String] = []
var _taps: Array[Vector2] = []
var _hovers: Array[Vector2] = []
var _rig: OrbitCamera = null
var _pointer: TapOrbitInput = null
var _ui_test_rect := Rect2(100.0, 100.0, 180.0, 100.0)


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
	_pointer.set_ui_hit_test(Callable(self, "_is_ui_for_test"))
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
	_test_viewport_mouse_routing()
	_test_viewport_touch_routing()
	# Native touch intentionally suppresses emulated mouse input for one second;
	# reset between viewport integration coverage and isolated mouse unit cases.
	_pointer.reset_gesture()
	_test_click_tap()
	_test_small_jitter_still_taps()
	_test_drag_orbits_without_tapping()
	_test_orbit_is_unrestricted()
	_test_four_direction_arrow_vectors_across_supported_views()
	_test_hover_without_buttons()
	_test_long_press_is_not_a_tap()
	_test_wheel_zooms_in()
	_test_second_finger_cancels_tap()
	_test_pinch_zooms_in()
	_test_tap_after_pinch()
	_test_native_touch_tap()
	_test_native_touch_ignores_emulated_mouse_duplicate()
	_test_native_touch_jitter()
	_test_native_touch_drag_orbits()
	_test_touch_gradual_threshold_drag_applies_accumulated_delta()
	_test_touch_below_threshold_stays_a_tap()
	_test_touch_slow_drag_does_not_tap()
	_test_touch_cancellation_does_not_tap()
	_test_ui_owned_touch_does_not_reach_board()
	_test_board_touch_keeps_ownership_when_crossing_ui()
	_test_mixed_ui_board_touches_are_suppressed()
	_test_focus_loss_cancels_pending_touch()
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
		"tap reports the original press position"
	)


func _test_viewport_mouse_routing() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	_send_viewport(_mouse_button(TAP_POSITION, true))
	_send_viewport(_mouse_button(TAP_POSITION, false))
	_check(_taps.size() == 1, "viewport-routed mouse press and release emit one tap")
	_check(
		_taps.size() == 1 and _taps[0].is_equal_approx(TAP_POSITION),
		"viewport-routed mouse tap keeps viewport coordinates"
	)


func _test_viewport_touch_routing() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	var point := Vector2(500.0, 400.0)
	_send_viewport(_touch(0, point, true))
	_send_viewport(_touch(0, point, false))
	_check(_taps.size() == 1, "viewport-routed native touch emits one tap")
	_check(
		_taps.size() == 1 and _taps[0].is_equal_approx(point),
		"viewport-routed touch preserves its contact point"
	)


## Under the 18 px threshold the gesture is still a click, not a drag.
func _test_small_jitter_still_taps() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(400.0, 300.0), true))
	_send(_mouse_motion(Vector2(406.0, 303.0), Vector2(6.0, 3.0), MOUSE_BUTTON_MASK_LEFT))
	_send(_mouse_button(Vector2(406.0, 303.0), false))
	_check(_taps.size() == 1, "6 px of jitter still counts as a tap")
	_check(
		_taps.size() == 1 and _taps[0].is_equal_approx(Vector2(400.0, 300.0)),
		"jitter does not move the cube selection point"
	)


func _test_drag_orbits_without_tapping() -> void:
	_taps.clear()
	var orientation_before := _rig.quaternion
	_send(_mouse_button(Vector2(400.0, 300.0), true))
	_send(_mouse_motion(Vector2(520.0, 300.0), Vector2(120.0, 0.0), MOUSE_BUTTON_MASK_LEFT))
	_send(_mouse_button(Vector2(520.0, 300.0), false))
	_check(_taps.is_empty(), "a drag never emits a tap")
	_settle()
	_check(not _rig.quaternion.is_equal_approx(orientation_before), "a drag orbits the camera")


func _test_orbit_is_unrestricted() -> void:
	_pointer.reset_gesture()
	_rig.set_view_orientation(Quaternion.IDENTITY, true)
	_rig.orbit_pixels(Vector2(0.0, -120.0 / _rig.orbit_speed_deg))
	_settle()
	_check(_rig.basis.z.y < -0.8, "orbit can pass beneath the board through the pole")
	var underside_orientation := _rig.quaternion
	_rig.orbit_pixels(Vector2(0.0, -270.0 / _rig.orbit_speed_deg))
	_settle()
	_check(not _rig.quaternion.is_equal_approx(underside_orientation), "camera can continue orbiting past a half-turn")
	var full_turn_start := _rig.basis
	_rig.orbit_pixels(Vector2(360.0 / _rig.orbit_speed_deg, 0.0))
	_settle()
	_check(_rig.basis.is_equal_approx(full_turn_start), "a complete 360 degree orbit returns smoothly to the same view")
	_check(_rig.max_distance > 0.0 and _rig.max_distance <= 40.0, "maximum zoom stays within the framed camera range")


func _test_four_direction_arrow_vectors_across_supported_views() -> void:
	var horizontal_dirs: Array[Directions.Dir] = [
		Directions.Dir.PX, Directions.Dir.NX, Directions.Dir.PZ, Directions.Dir.NZ,
	]
	# The Classic glyph mesh points along local +X. CubeView's glyph basis maps
	# that axis to face-local +Z before the face basis maps it to the exit ray.
	var glyph_local_forward := Basis(
		Vector3(0.0, 0.0, 1.0),
		Vector3(1.0, 0.0, 0.0),
		Vector3(0.0, 1.0, 0.0)
	) * Vector3.RIGHT
	for direction in horizontal_dirs:
		var arrow_world := Directions.arrow_face_basis(Directions.Dir.PY, direction) * glyph_local_forward
		var exit_world := Vector3(Directions.vector(direction))
		_check(arrow_world.is_equal_approx(exit_world), "%s arrow points along its rule exit vector" % Directions.name_of(direction))
		for camera_yaw in [-PI, -PI * 0.5, 0.0, PI * 0.5]:
			for camera_pitch in [deg_to_rad(-82.0), deg_to_rad(-46.0), deg_to_rad(-35.0)]:
				var view_basis := Basis.from_euler(Vector3(camera_pitch, camera_yaw, 0.0))
				var arrow_screen := Vector2(arrow_world.dot(view_basis.x), arrow_world.dot(view_basis.y))
				var exit_screen := Vector2(exit_world.dot(view_basis.x), exit_world.dot(view_basis.y))
				_check(arrow_screen.normalized().is_equal_approx(exit_screen.normalized()), "%s arrow and exit agree at supported camera yaw/pitch" % Directions.name_of(direction))


func _test_hover_without_buttons() -> void:
	_hovers.clear()
	_send(_mouse_motion(Vector2(300.0, 200.0), Vector2(2.0, 2.0), 0))
	_check(_hovers.size() == 1, "pointer motion with no button requests a hover")


func _test_long_press_is_not_a_tap() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(200.0, 200.0), true))
	OS.delay_msec(750)
	_send(_mouse_button(Vector2(200.0, 200.0), false))
	_check(_taps.is_empty(), "a press held past 700 ms is not a tap")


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
	_send(_touch(0, Vector2(500.0, 400.0), true))
	_send(_touch(0, Vector2(500.0, 400.0), false))
	_check(_taps.size() == 1, "native touch still taps after a pinch")


func _test_native_touch_tap() -> void:
	_taps.clear()
	_send(_touch(0, Vector2(520.0, 410.0), true))
	_send(_touch(0, Vector2(525.0, 412.0), false))
	_check(_taps.size() == 1, "a native single-finger touch emits one tap")
	_check(
		_taps.size() == 1 and _taps[0].is_equal_approx(Vector2(520.0, 410.0)),
		"native touch taps use the original contact point"
	)


func _test_native_touch_ignores_emulated_mouse_duplicate() -> void:
	_taps.clear()
	var position := Vector2(520.0, 410.0)
	_send(_touch(0, position, true))
	_send(_touch(0, position, false))
	_send(_mouse_button(position, true))
	_send(_mouse_button(position, false))
	_check(_taps.size() == 1, "native touch plus emulated mouse produces only one tap")


func _test_native_touch_jitter() -> void:
	_taps.clear()
	_send(_touch(0, Vector2(520.0, 410.0), true))
	_send(_touch_drag(0, Vector2(528.0, 414.0), Vector2(8.0, 4.0)))
	_send(_touch(0, Vector2(528.0, 414.0), false))
	_check(_taps.size() == 1, "native touch movement below the drag threshold still taps")
	_check(
		_taps.size() == 1 and _taps[0].is_equal_approx(Vector2(520.0, 410.0)),
		"native touch jitter preserves the original cube target"
	)


func _test_native_touch_drag_orbits() -> void:
	_taps.clear()
	var orientation_before := _rig.quaternion
	_send(_touch(0, Vector2(360.0, 300.0), true))
	_send(_touch_drag(0, Vector2(490.0, 330.0), Vector2(130.0, 30.0)))
	_send(_touch(0, Vector2(490.0, 330.0), false))
	_check(_taps.is_empty(), "a native single-finger drag does not tap")
	_settle()
	_check(not _rig.quaternion.is_equal_approx(orientation_before), "a native single-finger drag orbits")


func _test_touch_gradual_threshold_drag_applies_accumulated_delta() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	var target_before := _rig.get_target_orientation()
	_send(_touch(0, Vector2(300.0, 300.0), true))
	_send(_touch_drag(0, Vector2(304.0, 300.0), Vector2(4.0, 0.0)))
	_check(_rig.get_target_orientation().is_equal_approx(target_before), "sub-threshold touch movement waits without moving camera")
	_send(_touch_drag(0, Vector2(308.0, 300.0), Vector2(4.0, 0.0)))
	_send(_touch_drag(0, Vector2(312.0, 300.0), Vector2(4.0, 0.0)))
	_check(not _rig.get_target_orientation().is_equal_approx(target_before), "threshold crossing applies the entire gradual drag delta")
	_send(_touch(0, Vector2(312.0, 300.0), false))
	_check(_taps.is_empty(), "a threshold-crossing gradual drag cannot also tap")


func _test_touch_below_threshold_stays_a_tap() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	var target_before := _rig.get_target_orientation()
	_send(_touch(0, Vector2(350.0, 300.0), true))
	_send(_touch_drag(0, Vector2(361.9, 300.0), Vector2(11.9, 0.0)))
	_send(_touch(0, Vector2(361.9, 300.0), false))
	_check(_taps.size() == 1, "touch movement just below 12 px remains a tap")
	_check(_rig.get_target_orientation().is_equal_approx(target_before), "below-threshold movement does not rotate camera")


func _test_touch_slow_drag_does_not_tap() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	_send(_touch(0, Vector2(360.0, 300.0), true))
	OS.delay_msec(1250)
	_send(_touch_drag(0, Vector2(375.0, 300.0), Vector2(15.0, 0.0)))
	_send(_touch(0, Vector2(375.0, 300.0), false))
	_check(_taps.is_empty(), "a slow intentional drag is not turned into a tap")


func _test_touch_cancellation_does_not_tap() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	_send(_touch(0, Vector2(420.0, 320.0), true))
	var canceled := _touch(0, Vector2(420.0, 320.0), false)
	canceled.canceled = true
	_send(canceled)
	_check(_taps.is_empty(), "canceled native touch does not emit a tap")


func _test_ui_owned_touch_does_not_reach_board() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	var target_before := _rig.get_target_orientation()
	_send(_touch(0, Vector2(130.0, 130.0), true))
	_send(_touch_drag(0, Vector2(260.0, 130.0), Vector2(130.0, 0.0)))
	_send(_touch(0, Vector2(260.0, 130.0), false))
	_check(_taps.is_empty(), "touch beginning on HUD does not select a cube")
	_check(_rig.get_target_orientation().is_equal_approx(target_before), "drag beginning on HUD does not orbit the camera")


func _test_board_touch_keeps_ownership_when_crossing_ui() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	var target_before := _rig.get_target_orientation()
	_send(_touch(0, Vector2(80.0, 130.0), true))
	_send(_touch_drag(0, Vector2(140.0, 130.0), Vector2(60.0, 0.0)))
	_send(_touch(0, Vector2(140.0, 130.0), false))
	_check(_taps.is_empty(), "board-origin drag that crosses HUD does not tap")
	_check(not _rig.get_target_orientation().is_equal_approx(target_before), "board-origin drag stays board-owned across HUD")


func _test_mixed_ui_board_touches_are_suppressed() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	var target_before := _rig.get_target_orientation()
	_send(_touch(0, Vector2(80.0, 130.0), true))
	_send(_touch(1, Vector2(130.0, 130.0), true))
	_send(_touch_drag(0, Vector2(125.0, 130.0), Vector2(45.0, 0.0)))
	_send(_touch(1, Vector2(130.0, 130.0), false))
	_send(_touch(0, Vector2(125.0, 130.0), false))
	_check(_taps.is_empty(), "mixed HUD and board multitouch is canceled")
	_check(_rig.get_target_orientation().is_equal_approx(target_before), "mixed HUD and board multitouch cannot orbit")


func _test_focus_loss_cancels_pending_touch() -> void:
	_taps.clear()
	_pointer.reset_gesture()
	_send(_touch(0, Vector2(480.0, 320.0), true))
	_pointer._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_send(_touch(0, Vector2(480.0, 320.0), false))
	_check(_taps.is_empty(), "application focus loss cancels an interrupted touch")


func _test_reset_cancels_pending_tap() -> void:
	_taps.clear()
	_send(_mouse_button(Vector2(600.0, 300.0), true))
	_pointer.reset_gesture()
	_send(_mouse_button(Vector2(600.0, 300.0), false))
	_check(_taps.is_empty(), "reset_gesture drops a pending tap (restart safety)")


# --- helpers -----------------------------------------------------------------

func _send(event: InputEvent) -> void:
	_pointer._input(event)


func _send_viewport(event: InputEvent) -> void:
	root.push_input(event, true)


func _is_ui_for_test(position: Vector2) -> bool:
	return _ui_test_rect.has_point(position)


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
