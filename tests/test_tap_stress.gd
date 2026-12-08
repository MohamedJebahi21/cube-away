extends SceneTree
## Headless tap-stress test.
##
##   ..._console.exe --headless --path . --script res://tests/test_tap_stress.gd
##
## Fires ~300 synthetic taps into the game's TapOrbitInput classifier, then
## follows the same tap signal -> GameManager raycast -> Board -> PuzzleGrid
## path used by play, and asserts the accounting invariant a manual emulator run
## once put in doubt:
##
##   a tap removes at most one cube, only when the tapped cube's exit is clear,
##   and the counter falls by exactly one for every removal.
##
## Tap outcomes are predicted by an independent rule oracle (level data plus a
## local set of live cells), never by asking PuzzleGrid, so a bug in the rules or
## in the input path cannot hide itself. InputEvents are dispatched directly to
## the classifier because Input.parse_input_event depends on native window focus
## and stretch transforms, which are unstable in headless automation. Gesture
## classification itself is covered by test_gestures.gd.

const SaveFixture = preload("res://tests/test_support.gd")
const TAPS_PER_CELL := 2
const ROUNDS := 15
const TAP_BUDGET := 300
const ANIMATION_WAIT := 0.35

var _failures: Array[String] = []
var _main: Node3D = null
var _board: Board = null
var _hud: HUD = null
var _camera: Camera3D = null
var _pointer: TapOrbitInput = null
var _level: LevelDefinition = null

## Independent mirror of the live cells, used to predict tap outcomes.
var _alive: Dictionary = {}
## Cells reported removed since the current tap started.
var _removals_this_tap: Array[Vector3i] = []

var _taps_sent := 0
var _tap_events := 0
var _removals := 0
var _expected_removals := 0
var _clears := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	if SaveFixture.configure("tap-stress").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	# Without this, taps issued back to back are accumulated and audited against
	# the wrong frame.
	Input.use_accumulated_input = false

	var packed: PackedScene = load("res://scenes/main.tscn")
	_main = packed.instantiate() as Node3D
	root.add_child(_main)

	await process_frame
	await physics_frame
	await physics_frame
	await process_frame

	# Save data can leave the player on any campaign level. This stress test's
	# independent oracle is intentionally based on Level 1, so make the fixture
	# deterministic before collecting board/camera references.
	_main.call("_on_level_selected", 0)
	await physics_frame
	await physics_frame
	await process_frame

	_board = _main.get_node("Board") as Board
	_hud = _main.get_node("HUD") as HUD
	_pointer = _main.get_node("InputController") as TapOrbitInput
	_pointer.tap_requested.connect(func(_position: Vector2) -> void: _tap_events += 1)
	_board.cube_removed.connect(_on_cube_removed)
	_camera = (_main.get_node("CameraRig") as OrbitCamera).get_camera()
	_level = Level01.build()

	var viewport_size := root.get_visible_rect().size
	print("[tap stress] viewport=%s window=%s transform=%s"
		% [str(viewport_size), str(root.size), str(root.get_final_transform())])

	if _camera == null:
		_check(false, "camera is present")
		_finish()
		return
	if viewport_size.x < 2.0 or viewport_size.y < 2.0:
		_check(false, "headless viewport has a usable size (%s)" % str(viewport_size))
		_finish()
		return

	_check(_board.remaining_count() == Level01.expected_cube_count(), "board starts full")
	_rebuild_alive()

	await _probe_bottom_raycast()
	await _probe_path()
	await _probe_blocked_feedback_underneath()
	await _storm()
	_report()

	_finish()


## Pitches the camera underneath the board and verifies projected bottom-row
## cube centers still select the corresponding 3D collider.
func _probe_bottom_raycast() -> void:
	var rig := _main.get_node("CameraRig") as OrbitCamera
	rig.set_view_orientation(Basis.from_euler(Vector3(deg_to_rad(75.0), 0.0, 0.0)).get_rotation_quaternion(), true)
	await physics_frame
	await physics_frame

	var found_bottom_hit := false
	for cell in _board.cells_in_play():
		if cell.y != 0:
			continue
		var point := _camera.unproject_position(_board.cell_to_world(cell))
		var hit: Variant = _main.call("_cell_at_screen", point)
		if typeof(hit) == TYPE_VECTOR3I and (hit as Vector3i) == cell:
			found_bottom_hit = true
			break
	_check(found_bottom_hit, "bottom-row cube is ray-pickable from underneath")

	rig.reset_view()
	await physics_frame


## One tap on a known-free cube proves the synthetic events reach the game at all
## before the storm is allowed to interpret its own numbers.
func _probe_path() -> void:
	var free_cell: Variant = _free_cell()
	_check(free_cell != null, "a free cube exists at start")
	if free_cell == null:
		return
	var before := _board.remaining_count()
	await _fire_tap(_viewport_point(free_cell as Vector3i))
	_check(_tap_events == 1, "a synthetic tap reaches TapOrbitInput")
	_check(
		_board.remaining_count() == before - 1,
		"the probe tap removed exactly one cube (%d -> %d)" % [before, _board.remaining_count()]
	)
	await create_timer(ANIMATION_WAIT).timeout


## Runs the invalid-move animation through the same tap/raycast path while the
## camera is below the board, then checks safe contact, lockout, and exact reset.
func _probe_blocked_feedback_underneath() -> void:
	var rig := _main.get_node("CameraRig") as OrbitCamera
	rig.set_view_orientation(Basis.from_euler(Vector3(deg_to_rad(75.0), 0.0, 0.0)).get_rotation_quaternion(), true)
	await physics_frame
	await physics_frame

	var selected := Vector3i.ZERO
	var blocker := Vector3i.ZERO
	var found := false
	for cell in _board.cells_in_play():
		if cell.y != 0 or _board._grid.find_blocker(cell) == PuzzleGrid.NO_BLOCKER:
			continue
		var point := _viewport_point(cell)
		var hit: Variant = _main.call("_cell_at_screen", point)
		if typeof(hit) == TYPE_VECTOR3I and (hit as Vector3i) == cell:
			selected = cell
			blocker = _board._grid.find_blocker(cell)
			found = true
			break
	_check(found, "blocked bottom-row cube is tappable from underneath")
	if not found:
		rig.reset_view()
		return

	var view := _board.view_at(selected)
	var blocker_view := _board.view_at(blocker)
	var original_position := view.position
	var blocker_position := blocker_view.position
	var original_color := view._body_color
	var direction := Vector3(Directions.vector(_board._grid.get_cube(selected).exit_dir))
	var travel := maxf(0.0, absf((blocker_position - original_position).dot(direction)) - CubeView.SIZE)
	var contact_position := original_position + direction * travel

	await _fire_tap(_viewport_point(selected))
	_check(view._blocked_active, "blocked feedback marks the selected cube as animating")
	_check(
		_board.request_remove(selected) == PuzzleGrid.RemovalResult.BLOCKED and view._blocked_active,
		"a repeated tap cannot duplicate or interrupt the blocked animation"
	)
	await create_timer(CubeView.BLOCKED_SLIDE_DURATION + 0.07).timeout
	_check(view.position.distance_to(contact_position) < 0.14, "blocked cube reaches safe touching distance")
	_check(view._arrow_visual.material_override == view._blocked_arrow_material, "blocked cube flashes its arrow red")
	_check(
		view._body_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			and is_zero_approx(view._body_material.metallic)
			and is_equal_approx(view._body_material.roughness, 0.9)
			and view._body_material.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX,
		"body material keeps the opaque, matte Soft Toy finish during blocked feedback"
	)
	_check(blocker_view.position.is_equal_approx(blocker_position), "blocking cube stays stationary")
	await create_timer(CubeView.BLOCKED_HOLD_DURATION + CubeView.BLOCKED_RETURN_DURATION + 0.10).timeout
	_check(view.position.is_equal_approx(original_position), "blocked cube returns exactly to its grid position")
	_check(not view._blocked_active, "blocked animation state clears after feedback")
	_check(view._body_material.albedo_color.is_equal_approx(original_color), "original opaque color is restored")
	_check(
		view._arrow_visual.material_override == view._badge_arrow_material,
		"blocked arrow returns to its idle material"
	)
	_check(
		view._body_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			and is_zero_approx(view._body_material.metallic)
			and is_equal_approx(view._body_material.roughness, 0.9)
			and view._body_material.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX,
		"cube body restores the opaque, matte Soft Toy finish after feedback"
	)

	rig.reset_view()
	for _frame in 30:
		rig._process(1.0 / 60.0)
	await physics_frame


func _storm() -> void:
	while _taps_sent < TAP_BUDGET:
		if _board.remaining_count() == 0:
			_clears += 1
			_check(_hud.is_complete_visible(), "completion overlay is shown before restarting")
			_main.call("_restart_level")
			await physics_frame
			await physics_frame
			_rebuild_alive()
			_check(
				_board.remaining_count() == Level01.expected_cube_count(),
				"restart refills the board"
			)

		var rounds_done := 0
		for _round in ROUNDS:
			var cells: Array[Vector3i] = _board.cells_in_play()
			if _taps_sent >= TAP_BUDGET or cells.is_empty():
				break
			for cell in cells:
				var point := _viewport_point(cell)
				for _repeat in TAPS_PER_CELL:
					if _taps_sent >= TAP_BUDGET:
						break
					# Once the board clears, further taps would hit the completion
					# overlay, which deliberately swallows them.
					if _board.remaining_count() == 0:
						break
					await _fire_tap(point)
			rounds_done += 1
			# Let fly-out tweens end so their colliders cannot swallow later taps.
			await create_timer(ANIMATION_WAIT).timeout
		if rounds_done == 0:
			break


## Sends one press+release pair and audits what it did.
func _fire_tap(viewport_point: Vector2) -> void:
	var hit: Variant = _main.call("_cell_at_screen", viewport_point)
	var hit_cell := Vector3i.ZERO
	var has_hit: bool = typeof(hit) == TYPE_VECTOR3I
	if has_hit:
		hit_cell = hit as Vector3i
	var expect_removal := has_hit and _is_free(hit_cell)

	var before := _board.remaining_count()
	var label_before := _counter_label_text()
	_removals_this_tap.clear()
	var taps_before := _taps_sent
	_taps_sent += 1

	# Dispatch at the input classifier with viewport coordinates. Injecting through
	# Input.parse_input_event depends on OS window focus and stretch transforms,
	# which are unreliable in headless runs; gesture classification has its own
	# synthetic InputEvent coverage in test_gestures.gd.
	_dispatch_press(viewport_point)
	_dispatch_release(viewport_point)

	# Tap delivery is not guaranteed to land in the very next frame, so wait for
	# the game to report this specific tap before judging it. Removals are emitted
	# synchronously from inside that tap, so nothing can arrive after this point.
	await _await_tap_event(taps_before + 1)

	if _tap_events != taps_before + 1:
		_check(
			false,
			"tap at %s did not reach TapOrbitInput (%d events for %d taps)"
			% [str(viewport_point), _tap_events, _taps_sent]
		)

	var removed := _removals_this_tap.size()
	if removed > 1:
		_check(
			false,
			"one tap removed %d cubes at %s (expected at most 1)"
			% [removed, str(viewport_point)]
		)
		return

	if expect_removal:
		_expected_removals += 1

	if removed == 1:
		_removals += 1
		var removed_cell := _removals_this_tap[0]
		if not expect_removal:
			_check(
				false,
				"tap at %s removed %s although that cube could not leave"
				% [str(viewport_point), str(removed_cell)]
			)
		elif removed_cell != hit_cell:
			_check(
				false,
				"tap at %s removed %s, not the cube under the cursor %s"
				% [str(viewport_point), str(removed_cell), str(hit_cell)]
			)
		if _board.remaining_count() != before - 1:
			_check(
				false,
				"counter went %d -> %d for a single removal" % [before, _board.remaining_count()]
			)
		var cleared_count := _board.total_count() - _board.remaining_count()
		if _counter_label_text() != "%d / %d" % [cleared_count, _board.total_count()]:
			_check(false, "HUD counter does not match the board after a removal")
		_alive.erase(hit_cell)
		return

	if expect_removal:
		_check(
			false,
			"tap at %s hit free cube %s but removed nothing"
			% [str(viewport_point), str(hit_cell)]
		)
	if _board.remaining_count() != before:
		_check(false, "counter changed on a tap that removed nothing")
	if _counter_label_text() != label_before:
		_check(false, "HUD counter changed on a tap that removed nothing")


func _report() -> void:
	print(
		"[tap stress] taps=%d tap_events=%d removals=%d predicted=%d clears=%d"
		% [_taps_sent, _tap_events, _removals, _expected_removals, _clears]
	)
	_check(_taps_sent >= TAP_BUDGET, "at least %d taps were sent (got %d)" % [TAP_BUDGET, _taps_sent])
	_check(_tap_events == _taps_sent, "every tap reached the game input path")
	_check(_removals >= 20, "the storm actually removed cubes (got %d)" % _removals)
	_check(_removals == _expected_removals, "removals matched the predicted removals")
	_check(_clears >= 1, "the storm cleared the board at least once")


# --- helpers -----------------------------------------------------------------

func _on_cube_removed(cell: Vector3i, _remaining: int) -> void:
	_removals_this_tap.append(cell)


func _dispatch_press(viewport_point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = viewport_point
	event.global_position = viewport_point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _dispatch_release(viewport_point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = false
	event.position = viewport_point
	event.global_position = viewport_point
	root.push_input(event, true)


## Waits until the game has seen `target` taps, or gives up after a few frames
## (a tap swallowed by the completion overlay never arrives).
func _await_tap_event(target: int) -> void:
	var waited := 0
	while _tap_events < target and waited < 12:
		await process_frame
		waited += 1


func _viewport_point(cell: Vector3i) -> Vector2:
	return _camera.unproject_position(_board.cell_to_world(cell))


func _counter_label_text() -> String:
	var label := _hud.get("_counter_label") as Label
	return label.text if label != null else ""


## A free cube that is also actually clickable at its projected centre: with
## larger cubes a neighbouring cube can cover the centre of a free one, and a tap
## there would legitimately hit the neighbour instead.
func _free_cell() -> Variant:
	for cell in _board.cells_in_play():
		if not _is_free(cell):
			continue
		var hit: Variant = _main.call("_cell_at_screen", _viewport_point(cell))
		if typeof(hit) == TYPE_VECTOR3I and (hit as Vector3i) == cell:
			return cell
	return null


func _rebuild_alive() -> void:
	_alive.clear()
	for cell in _board.cells_in_play():
		_alive[cell] = true


## Independent copy of the exit rule, over the local live-cell set.
func _is_free(cell: Vector3i) -> bool:
	if not _alive.has(cell):
		return false
	var cube: GridCube = _cube_at(cell)
	if cube == null:
		return false
	var step := Directions.vector(cube.exit_dir)
	var probe := cell + step
	while _level.is_in_bounds(probe):
		if _alive.has(probe):
			return false
		probe += step
	return true


func _cube_at(cell: Vector3i) -> GridCube:
	for cube in _level.cubes:
		if cube.cell == cell:
			return cube
	return null


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_failures.append(label)


func _finish() -> void:
	SaveFixture.cleanup()
	print("")
	if _failures.is_empty():
		print("RESULT: tap stress test passed")
		quit(0)
		return
	print("RESULT: %d failure(s)" % _failures.size())
	for failure in _failures:
		print("  - ", failure)
	quit(1)
