extends SceneTree
## Verifies that rapid blocked taps do NOT cause positional drift.

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node3D = packed.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame

	var board: Board = main.get_node("Board")
	var blocked_cell := Vector3i.ZERO
	for cell in board.cells_in_play():
		if board._grid.find_blocker(cell) != PuzzleGrid.NO_BLOCKER:
			blocked_cell = cell
			break
	var view: CubeView = board.view_at(blocked_cell)
	var orig_pos: Vector3 = view.position

	# Fire 25 rapid blocked taps
	for i in range(25):
		board.request_remove(blocked_cell)
		await physics_frame

	await create_timer(0.4).timeout
	var final_pos: Vector3 = view.position
	var delta: Vector3 = final_pos - orig_pos

	print("[drift audit] original=%s final=%s delta=%s" % [str(orig_pos), str(final_pos), str(delta)])
	if delta.length() > 0.0001:
		print("FAIL: Positional drift detected: ", delta)
		quit(1)
		return

	print("PASS: Zero positional drift after 25 rapid blocked taps.")
	quit(0)
