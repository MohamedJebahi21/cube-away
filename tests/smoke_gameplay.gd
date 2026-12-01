extends SceneTree
## Headless integration smoke test.
##
##   ..._console.exe --headless --path . --script res://tests/smoke_gameplay.gd
##
## Exercises the real scene: Board builds views, a screen-space raycast maps to
## the right cell, a blocked tap is refused, greedy removal through Board empties
## the board and raises the level-complete state.

const SaveFixture = preload("res://tests/test_support.gd")
const TOP_CELL := Vector3i(1, 1, 1)       # front-most cube, good raycast target

var _blocked_cell := Vector3i.ZERO
var _free_cell := Vector3i.ZERO

var _failures: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	if SaveFixture.configure("smoke").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main := packed.instantiate()
	root.add_child(main)

	await process_frame
	await physics_frame
	await physics_frame
	await process_frame

	var board: Board = main.get_node("Board")
	var hud: HUD = main.get_node("HUD")
	_choose_move_fixtures(board)
	_test_level_selector(hud)
	_test_hud_input_ownership(main, hud, board)
	await _test_player_journal(main, hud, board)

	_check(board.has_grid(), "board built a puzzle grid")
	_check(board.remaining_count() == 10, "board starts with 10 cubes (got %d)" % board.remaining_count())
	_check(board.view_at(TOP_CELL) != null, "cube view exists for the top cube")

	_check_raycast(main, board)

	var blocked_result := board.request_remove(_blocked_cell)
	_check(blocked_result == PuzzleGrid.RemovalResult.BLOCKED, "blocked cube refuses removal")
	_check(board.remaining_count() == 10, "blocked tap does not change the counter")
	var blocked_view := board.view_at(_blocked_cell)
	_check(
		blocked_view != null and not blocked_view.is_removing(),
		"blocked cube stays on the board and only reacts with feedback"
	)

	var removed_result := board.request_remove(_free_cell)
	_check(removed_result == PuzzleGrid.RemovalResult.OK, "free cube is removed")
	_check(board.remaining_count() == 9, "counter drops to 9 after removal")

	# Give the fly-out tween time to finish and free its node.
	await create_timer(0.8).timeout
	_check(board.view_at(_free_cell) == null, "removed cube's view is freed after the animation")

	# Greedy clear through the public Board API: removals only ever free cells,
	# so this must reach zero if the level is solvable.
	var removed_total := 0
	var progress := true
	while progress and board.remaining_count() > 0:
		progress = false
		var cells: Array[Vector3i] = board.cells_in_play()
		for cell in cells:
			if board.request_remove(cell) == PuzzleGrid.RemovalResult.OK:
				removed_total += 1
				progress = true
	_check(board.remaining_count() == 0, "greedy clear empties the board (%d cubes removed)" % removed_total)
	_check(hud.is_complete_visible(), "level-complete overlay is shown when the board is empty")

	await process_frame
	# Let the short procedural completion cue finish so the headless runner exits
	# without retaining AudioStreamPlayback instances in the audio server.
	await create_timer(0.6).timeout
	_finish()


func _choose_move_fixtures(board: Board) -> void:
	var level := LevelCatalog.get_level(0)
	var grid := PuzzleGrid.new(level)
	for cell in board.cells_in_play():
		if grid.is_exit_clear(cell):
			if _free_cell == Vector3i.ZERO:
				_free_cell = cell
		elif _blocked_cell == Vector3i.ZERO:
			_blocked_cell = cell
	_check(_free_cell != Vector3i.ZERO, "smoke fixture finds an initially clear cube")
	_check(_blocked_cell != Vector3i.ZERO, "smoke fixture finds an initially blocked cube")


func _test_player_journal(main: Node3D, hud: HUD, board: Board) -> void:
	var unlocked := int(main.get("_highest_unlocked"))
	var current := int(main.get("_current_level_index"))
	var daily_index := SaveManager.daily_challenge_level(unlocked)
	hud.show_journal(daily_index, SaveManager.player_stats(), SaveManager.is_daily_complete_today())
	var journal := hud.get("_journal_root") as Control
	_check(journal != null and journal.visible, "player journal opens with daily puzzle and record")
	_check(hud.blocks_gameplay_input_at(Vector2(900.0, 500.0)), "journal modal background owns all gameplay input")
	var journal_close := hud.find_child("CloseJournal", true, false) as Control
	var daily_play := hud.find_child("DailyPlayButton", true, false) as Control
	_check(journal_close != null and hud.blocks_gameplay_input_at(journal_close.get_global_rect().get_center()), "journal close control owns input")
	_check(daily_play != null and hud.blocks_gameplay_input_at(daily_play.get_global_rect().get_center()), "journal daily-play control owns input")
	_check(daily_index >= 0 and daily_index <= unlocked, "daily puzzle respects current unlock progress")
	hud.hide_journal()
	main.call("_on_daily_play_pressed")
	_check(bool(main.get("_is_daily_challenge")), "daily puzzle starts as a separate play mode")
	_check(board.total_count() == LevelCatalog.get_level(daily_index).cubes.size(), "daily board loads the selected puzzle")
	_check(int(main.get("_current_level_index")) == current, "daily play preserves campaign position")
	main.call("_exit_daily_challenge")
	_check(not bool(main.get("_is_daily_challenge")), "daily mode returns cleanly to campaign")
	_check(board.total_count() == LevelCatalog.get_level(current).cubes.size(), "return restores the prior campaign level")
	await create_timer(0.6).timeout
	await physics_frame
	await physics_frame


func _test_level_selector(hud: HUD) -> void:
	hud.show_level_select(4, 2)
	var overlay := hud.get("_level_select_root") as Control
	var grid := hud.find_child("LevelGrid", true, false) as GridContainer
	_check(overlay != null and overlay.visible, "level selector opens")
	_check(hud.blocks_gameplay_input_at(Vector2(900.0, 500.0)), "level selector modal background owns all gameplay input")
	_check(grid != null and grid.get_child_count() == 20, "selector shows one chapter of 20 levels")
	if grid != null:
		var current := grid.get_node_or_null("Level003") as Button
		var last_unlocked := grid.get_node_or_null("Level005") as Button
		var locked := grid.get_node_or_null("Level006") as Button
		_check(current != null and hud.blocks_gameplay_input_at(current.get_global_rect().get_center()), "level-selector tile owns input")
		_check(current != null and current.text.contains("NOW"), "selector marks the current level")
		_check(last_unlocked != null and not last_unlocked.disabled, "selector enables the highest unlocked level")
		_check(locked != null and locked.disabled, "selector locks later levels")
	var close := hud.find_child("CloseLevelSelect", true, false) as Control
	_check(close != null and hud.blocks_gameplay_input_at(close.get_global_rect().get_center()), "level-selector close control owns input")
	hud.call("_close_level_select")


func _test_hud_input_ownership(main: Node3D, hud: HUD, board: Board) -> void:
	await process_frame
	var control_names: Array[String] = [
		"LevelSelectButton", "JournalButton", "RecenterButton", "RestartButton", "HintButton", "SoundButton", "HapticsButton",
	]
	for control_name in control_names:
		var control := hud.find_child(control_name, true, false) as Control
		if control == null:
			_check(false, "%s exists for HUD input ownership" % control_name)
			continue
		var point := control.get_global_rect().get_center()
		_check(hud.blocks_gameplay_input_at(point), "%s region blocks board gestures" % control_name)

	var pointer := main.get_node("InputController") as TapOrbitInput
	var board_count := board.remaining_count()
	var target := Vector2(600.0, 300.0)
	var tap_count := [0]
	var tap_handler := func(_position: Vector2) -> void: tap_count[0] += 1
	pointer.tap_requested.connect(tap_handler)
	var yaw_before := (main.get_node("CameraRig") as OrbitCamera)._yaw_target
	for control_name in control_names:
		var control := hud.find_child(control_name, true, false) as Control
		if control == null:
			continue
		var point := control.get_global_rect().get_center()
		root.push_input(_touch(0, point, true), true)
		root.push_input(_touch(0, point, false), true)
	_check(tap_count[0] == 0, "taps on major HUD controls never emit cube taps")
	_check(is_equal_approx((main.get_node("CameraRig") as OrbitCamera)._yaw_target, yaw_before), "HUD touches never rotate camera")
	hud.show_journal(SaveManager.daily_challenge_level(int(main.get("_highest_unlocked"))), SaveManager.player_stats(), false)
	root.push_input(_touch(0, target, true), true)
	root.push_input(_touch(0, target, false), true)
	_check(tap_count[0] == 0, "tap beneath a modal is not forwarded to gameplay")
	_check(board.remaining_count() == board_count, "tap beneath a modal leaves board unchanged")
	hud.hide_journal()
	hud.show_complete(true, true)
	_check(hud.blocks_gameplay_input_at(Vector2(8.0, 8.0)), "completion modal background owns gameplay input")
	await create_timer(0.35).timeout
	hud.show_complete(false)
	pointer.tap_requested.disconnect(tap_handler)

	# Test in-game hint workflow
	var hint_btn := hud.find_child("HintButton", true, false) as Button
	_check(hint_btn != null, "HintButton is present in HUD")
	hint_btn.emit_signal("pressed")
	await process_frame
	var free_cubes := board.get_free_cubes()
	_check(free_cubes.size() > 0, "Level 1 has free cubes to hint")
	var hinted_view := board.view_at(free_cubes[0].cell)
	_check(hinted_view != null and hinted_view.is_hint_active(), "HintButton activates gold hint state on free cube")


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	return event


func _check_raycast(main: Node3D, board: Board) -> void:
	var camera: Camera3D = main.get_node("CameraRig").get_camera()
	if camera == null:
		_check(false, "camera is present")
		return

	var viewport_size := root.get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		print("  SKIP raycast check: headless viewport has no size (%s)" % str(viewport_size))
		return

	var world: Vector3 = board.cell_to_world(TOP_CELL)
	var screen: Vector2 = camera.unproject_position(world)
	var cell: Variant = main.call("_cell_at_screen", screen)
	var ok: bool = typeof(cell) == TYPE_VECTOR3I and (cell as Vector3i) == TOP_CELL
	_check(ok, "screen raycast maps to the cube under the cursor (got %s)" % str(cell))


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
		print("RESULT: gameplay smoke test passed")
		quit(0)
		return
	print("RESULT: %d failure(s)" % _failures.size())
	quit(1)
