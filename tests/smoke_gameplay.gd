extends SceneTree
## Headless integration smoke test.
##
##   ..._console.exe --headless --path . --script res://tests/smoke_gameplay.gd
##
## Exercises the real scene: Board builds views, a screen-space raycast maps to
## the right cell, a blocked tap is refused, greedy removal through Board empties
## the board and raises the level-complete state.

const BLOCKED_CELL := Vector3i(2, 1, 0)   # exits +Y into cube (2,2,0)
const FREE_CELL := Vector3i(2, 2, 0)      # exits +X past the boundary
const TOP_CELL := Vector3i(1, 1, 1)       # front-most cube, good raycast target

var _failures: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main := packed.instantiate()
	root.add_child(main)

	await process_frame
	await physics_frame
	await physics_frame
	await process_frame

	var board: Board = main.get_node("Board")
	var hud: HUD = main.get_node("HUD")

	_check(board.has_grid(), "board built a puzzle grid")
	_check(board.remaining_count() == 10, "board starts with 10 cubes (got %d)" % board.remaining_count())
	_check(board.view_at(TOP_CELL) != null, "cube view exists for the top cube")

	_check_raycast(main, board)

	var blocked_result := board.request_remove(BLOCKED_CELL)
	_check(blocked_result == PuzzleGrid.RemovalResult.BLOCKED, "blocked cube refuses removal")
	_check(board.remaining_count() == 10, "blocked tap does not change the counter")
	var blocked_view := board.view_at(BLOCKED_CELL)
	_check(
		blocked_view != null and not blocked_view.is_removing(),
		"blocked cube stays on the board and only reacts with feedback"
	)

	var removed_result := board.request_remove(FREE_CELL)
	_check(removed_result == PuzzleGrid.RemovalResult.OK, "free cube is removed")
	_check(board.remaining_count() == 9, "counter drops to 9 after removal")

	# Give the fly-out tween time to finish and free its node.
	await create_timer(0.8).timeout
	_check(board.view_at(FREE_CELL) == null, "removed cube's view is freed after the animation")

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
	_finish()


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
	print("")
	if _failures.is_empty():
		print("RESULT: gameplay smoke test passed")
		quit(0)
		return
	print("RESULT: %d failure(s)" % _failures.size())
	quit(1)
