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
	SaveManager.save_setting(SaveManager.KEY_TUTORIAL_COMPLETED, false)
	_check(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == 1, "Android defaults to portrait orientation")
	_check(
		int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 720
			and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 1280,
		"base viewport uses portrait 720 by 1280 dimensions"
	)
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main := packed.instantiate()
	root.add_child(main)

	await process_frame
	await physics_frame
	await physics_frame
	await process_frame
	_test_tutorial(main.get_node("HUD") as HUD)

	var board: Board = main.get_node("Board")
	var hud: HUD = main.get_node("HUD")
	_choose_move_fixtures(board)
	_test_level_selector(hud)
	await _test_hud_input_ownership(main, hud, board)
	await _test_multi_face_mode_flow(main, hud, board)
	_test_removal_audio_pitch(main)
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

	var removed_view := board.view_at(_free_cell)
	var collider := removed_view.get_node("Body/CollisionShape3D") as CollisionShape3D
	var view_position := removed_view.position
	var view_scale := removed_view.scale
	var collider_transform := collider.transform
	var removed_result := board.request_remove(_free_cell)
	_check(removed_result == PuzzleGrid.RemovalResult.OK, "free cube is removed")
	_check(board.remaining_count() == 9, "counter drops to 9 after removal")
	_check(
		removed_view.position == view_position
			and removed_view.scale == view_scale
			and collider.transform == collider_transform,
		"removal presentation leaves the cube and collider transforms unchanged"
	)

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
	var mastery_label := hud.find_child("CompletionMastery", true, false) as Label
	_check(
		mastery_label != null and mastery_label.visible and mastery_label.text.contains("★★★"),
		"completion overlay displays the non-blocking mastery rating"
	)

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
	var share_text := PlayerRecords.daily_share_text(PlayerRecords.current_date_key(), daily_index + 1)
	_check(
		share_text.contains("Daily Arrow Hunt")
			and share_text.contains(PlayerRecords.current_date_key())
			and not share_text.contains("direction"),
		"daily result generates a dated, spoiler-free share message"
	)
	SaveManager.record_completion(daily_index, LevelCatalog.get_level(daily_index).cubes.size(), true, PlayerRecords.current_date_key())
	hud.show_journal(daily_index, SaveManager.player_stats(), true)
	var share_button := hud.find_child("ShareDailyResultButton", true, false) as Button
	_check(share_button != null and share_button.visible, "completed daily puzzle exposes the copy-result action")
	_check(share_button != null and hud.blocks_gameplay_input_at(share_button.get_global_rect().get_center()), "share-result action owns its touch area")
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
	var hud_root := hud.find_child("ClassicGameHUD", true, false) as Control
	var pause_button := hud.find_child("PauseButton", true, false) as Button
	var hint_button := hud.get_node_or_null("ClassicGameHUD/BottomActions/HintAction/ActionButton") as Button
	var reset_button := hud.get_node_or_null("ClassicGameHUD/BottomActions/ResetAction/ActionButton") as Button
	_check(hud_root != null and pause_button != null, "current Classic HUD header is present")
	_check(hint_button != null, "current Classic HUD Hint action is present")
	_check(reset_button != null, "current Classic HUD Reset action is present")
	for control in [pause_button, hint_button, reset_button]:
		var active_control := control as Control
		if active_control != null:
			_check(hud.blocks_gameplay_input_at(active_control.get_global_rect().get_center()), "%s region blocks board gestures" % active_control.name)

	var pointer := main.get_node("InputController") as TapOrbitInput
	var board_count := board.remaining_count()
	var target := Vector2(600.0, 300.0)
	var tap_count := [0]
	var tap_handler := func(_position: Vector2) -> void: tap_count[0] += 1
	pointer.tap_requested.connect(tap_handler)
	var orientation_before := (main.get_node("CameraRig") as OrbitCamera).get_target_orientation()
	for control in [hint_button, reset_button, pause_button]:
		var active_control := control as Control
		if active_control == null:
			continue
		var point := active_control.get_global_rect().get_center()
		root.push_input(_touch(0, point, true), true)
		root.push_input(_touch(0, point, false), true)
	_check(tap_count[0] == 0, "taps on major HUD controls never emit cube taps")
	_check((main.get_node("CameraRig") as OrbitCamera).get_target_orientation().is_equal_approx(orientation_before), "HUD touches never rotate camera")
	_check(hud.is_pause_visible(), "Pause button opens the current Pause menu")
	if not hud.is_pause_visible():
		hud.show_pause()
	var pause_control_names: Array[String] = [
		"RestartButton", "LevelsButton", "JournalButton", "SettingsButton", "SoundButton", "HapticsButton", "ReducedMotionButton",
	]
	for control_name in pause_control_names:
		var control := hud.find_child(control_name, true, false) as Control
		_check(control != null, "%s exists in the Pause menu" % control_name)
		if control != null:
			_check(hud.blocks_gameplay_input_at(control.get_global_rect().get_center()), "%s region blocks board gestures" % control_name)
	var reduced_motion_button := hud.find_child("ReducedMotionButton", true, false) as Button
	var camera_rig := main.get_node("CameraRig") as OrbitCamera
	if reduced_motion_button != null:
		reduced_motion_button.emit_signal("pressed")
	_check(
		reduced_motion_button != null
			and board.reduced_motion_enabled
			and camera_rig.reduced_motion_enabled
			and bool(SaveManager.load_progress().get("reduced_motion_enabled", false)),
		"Reduce motion control updates the game and persists its setting"
	)
	if reduced_motion_button != null:
		reduced_motion_button.emit_signal("pressed")
	_check(not board.reduced_motion_enabled and not camera_rig.reduced_motion_enabled, "Reduce motion can be turned off again")
	var accessibility_button := hud.find_child("SettingsButton", true, false) as Button
	if accessibility_button != null:
		accessibility_button.emit_signal("pressed")
	var accessibility := hud.find_child("AccessibilityOptions", true, false) as Control
	_check(
		accessibility != null
			and accessibility.visible
			and hud.blocks_gameplay_input_at(Vector2(8.0, 8.0)),
		"Pause menu Settings opens input-blocking accessibility options"
	)
	var palette_button := hud.find_child("HighContrastPaletteButton", true, false) as Button
	var large_text_button := hud.find_child("LargeTextButton", true, false) as Button
	var palette_cell := board.cells_in_play()[0]
	var original_color := (board.view_at(palette_cell) as CubeView).removal_color()
	if palette_button != null:
		palette_button.emit_signal("pressed")
	_check(
		palette_button != null
			and (board.view_at(palette_cell) as CubeView).removal_color() != original_color
			and bool(SaveManager.load_progress().get("high_contrast_palette_enabled", false)),
		"color-blind friendly palette changes cube colors and persists"
	)
	if large_text_button != null:
		large_text_button.emit_signal("pressed")
	_check(
		large_text_button != null
			and bool(hud.get("_large_text_enabled"))
			and bool(SaveManager.load_progress().get("large_text_enabled", false)),
		"larger text applies across the HUD and persists"
	)
	var accessibility_close := hud.find_child("CloseAccessibility", true, false) as Button
	if accessibility_close != null:
		accessibility_close.emit_signal("pressed")
	hud.hide_pause()
	hud.call("_apply_responsive_layout_for_size", Vector2(360, 800))
	var bottom_actions := hud.find_child("BottomActions", true, false) as HBoxContainer
	var level_grid := hud.find_child("LevelGrid", true, false) as GridContainer
	var level_tabs := hud.get("_level_tabs") as GridContainer
	_check(
		hud_root != null
			and pause_button != null and pause_button.get_parent() == hud_root
			and bottom_actions != null and bottom_actions.get_parent() == hud_root
			and level_grid != null and level_grid.columns == 2
			and level_tabs != null and level_tabs.columns == 2,
		"portrait layout keeps the HUD header and footer and adapts the level selector grids"
	)
	_check(
		(hud.get("_level_select_panel") as Control).custom_minimum_size.x < 360,
		"portrait modal fits within a narrow phone viewport"
	)
	var multi_face_picker_panel := hud.find_child("MultiFacePickerPanel", true, false) as Control
	_check(
		multi_face_picker_panel != null and multi_face_picker_panel.custom_minimum_size.x <= 328.0,
		"multi-face picker adapts to a narrow phone viewport"
	)
	hud.call("_apply_responsive_layout_for_size", Vector2(1280, 720))
	_check(
		hud_root != null
			and pause_button != null and pause_button.get_parent() == hud_root
			and bottom_actions != null and bottom_actions.get_parent() == hud_root
			and level_grid != null and level_grid.columns == 5,
		"landscape layout keeps the HUD header and footer and restores the wide level grid"
	)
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
	var hint_btn := hud.get_node_or_null("ClassicGameHUD/BottomActions/HintAction/ActionButton") as Button
	_check(hint_btn != null, "Hint action is present in HUD")
	hint_btn.emit_signal("pressed")
	await process_frame
	var free_cubes := board.get_free_cubes()
	_check(free_cubes.size() > 0, "Level 1 has free cubes to hint")
	var hinted_view := board.view_at(free_cubes[0].cell)
	_check(hinted_view != null and hinted_view.is_hint_active(), "HintButton activates gold hint state on free cube")
	_check(
		(hud.get("_instruction_label") as Label).text.contains(Directions.name_of(board._grid.get_cube(free_cubes[0].cell).exit_dir)),
		"hint explains the cube’s clear exit direction"
	)


func _test_tutorial(hud: HUD) -> void:
	var tutorial := hud.find_child("FirstRunTutorial", true, false) as Control
	_check(tutorial != null and tutorial.visible, "first launch opens the controls tutorial")
	_check(hud.blocks_gameplay_input_at(Vector2(640.0, 360.0)), "tutorial modal owns gameplay input")
	var next_button := hud.find_child("NextTutorialButton", true, false) as Button
	for step in 3:
		if next_button != null:
			next_button.emit_signal("pressed")
	_check(
		next_button != null and next_button.text == "Start playing",
		"tutorial presents four navigable learning steps"
	)
	if next_button != null:
		next_button.emit_signal("pressed")
	_check(tutorial != null and not tutorial.visible, "tutorial closes after the player finishes")
	_check(bool(SaveManager.load_progress().get("tutorial_completed", false)), "tutorial completion persists for next launch")


func _test_multi_face_mode_flow(main: Node3D, hud: HUD, board: Board) -> void:
	var manager := main
	var original_progress := SaveManager.load_progress()
	hud.close_level_select()
	var mode_button := hud.find_child("MultiFaceModeButton", true, false) as Button
	_check(mode_button == null, "6-SIDE demo picker stays out of the player-facing HUD")
	hud.show_multi_face_picker()
	await process_frame
	_check(hud.is_multi_face_picker_visible(), "internal 6-SIDE demo route opens a dedicated picker")
	_check(hud.blocks_gameplay_input_at(Vector2(640.0, 360.0)), "multi-face picker owns board input")
	var first_demo_button := hud.find_child("MultiFaceDemo1Button", true, false) as Button
	if first_demo_button != null:
		first_demo_button.emit_signal("pressed")
	await process_frame
	await physics_frame
	_check(board.is_multi_face_mode(), "demo entry loads a separate multi-face level")
	_check(board.total_count() == MultiFaceDemoCatalog.get_level(0).cubes.size(), "demo board uses its hand-authored level data")
	_check(hud.is_tutorial_visible(), "first entry opens the multi-face tutorial")
	_check(hud._tutorial_step_label.text.contains("face"), "multi-face tutorial explains outer-face arrows")
	hud.complete_tutorial()
	var demo_definition := MultiFaceDemoCatalog.get_level(0)
	var arrow_matches := true
	for cube in demo_definition.cubes:
		var view := board.view_at(cube.cell)
		var badge := view.get_node("Visual/ExitBadge") as Node3D if view != null else null
		if badge == null or not badge.global_basis.z.normalized().is_equal_approx(Vector3(cube.exit_vector())) or not badge.global_basis.y.normalized().is_equal_approx(Vector3(Directions.vector(cube.arrow_face))):
			arrow_matches = false
	_check(arrow_matches, "each demo arrow sits on its authored face and points in world space")
	_check(main.get_node_or_null("LivingRoomBackdrop") == null, "the campaign renders no living-room shell")

	await _clear_current_board(board)
	_check(board.remaining_count() == 0 and hud.is_complete_visible(), "solving the demo shows its completion panel without campaign progress")
	for expected_demo_index in [1, 2]:
		var next_demo := hud.find_child("NextLevelButton", true, false) as Button
		if next_demo != null and next_demo.visible:
			next_demo.emit_signal("pressed")
			await process_frame
		_check(int(manager.get("_active_demo_index")) == expected_demo_index and board.is_multi_face_mode(), "completion advances to demo %d" % (expected_demo_index + 1))
		await _clear_current_board(board)
	_check(board.remaining_count() == 0 and hud.is_complete_visible(), "all three hand-authored demos remain fully clearable")
	manager.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	_check(not board.is_multi_face_mode(), "back from the final demo returns to the campaign")
	_check(main.get_node_or_null("LivingRoomBackdrop") == null, "returning from a multi-face demo adds no room geometry")
	var restored_progress := SaveManager.load_progress()
	_check(
		int(restored_progress.get("current_level", -1)) == int(original_progress.get("current_level", -2))
			and int(restored_progress.get("highest_unlocked", -1)) == int(original_progress.get("highest_unlocked", -2)),
		"multi-face demos do not advance or replace campaign save progress"
	)


func _clear_current_board(board: Board) -> void:
	var made_progress := true
	while made_progress and board.remaining_count() > 0:
		made_progress = false
		for cell in board.cells_in_play():
			if board.request_remove(cell) == PuzzleGrid.RemovalResult.OK:
				made_progress = true
		await create_timer(0.55).timeout


func _test_removal_audio_pitch(main: Node3D) -> void:
	var audio := main.get("_audio") as AudioManager
	var player := audio.get("_player_remove") as AudioStreamPlayer
	_check(player != null, "remove audio player is initialized")
	if player == null:
		return
	audio.play_remove(0)
	_check(is_equal_approx(player.pitch_scale, 1.0), "first combo removal keeps the base pitch")
	audio.play_remove(2)
	_check(is_equal_approx(player.pitch_scale, 1.12), "combo step raises the remove pitch")
	audio.play_remove(20)
	_check(is_equal_approx(player.pitch_scale, 1.3), "remove pitch stays within its cap")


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
