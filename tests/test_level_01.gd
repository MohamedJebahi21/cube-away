class_name TestLevel01
extends RefCounted
## Content tests for the one Phase 1 puzzle: deterministic, solvable, non-trivial.

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[level_01]")

	var level := Level01.build()
	_check(failures, level.validate().is_empty(), "level 01 has no content problems")
	_check(
		failures,
		level.cubes.size() == Level01.expected_cube_count(),
		"level 01 has %d cubes" % Level01.expected_cube_count()
	)

	var rebuilt := Level01.build()
	var identical := true
	for index in level.cubes.size():
		var a := level.cubes[index]
		var b := rebuilt.cubes[index]
		if a.id != b.id or a.cell != b.cell or a.exit_dir != b.exit_dir:
			identical = false
	_check(failures, identical, "level 01 rebuilds identically (deterministic)")

	var grid := PuzzleGrid.new(level)
	var free_count := 0
	for cell in grid.remaining_cells_sorted():
		if grid.is_exit_clear(cell):
			free_count += 1
	_check(failures, free_count == 3, "3 cubes are free at the start (got %d)" % free_count)
	_check(
		failures,
		level.cubes.size() - free_count == 7,
		"7 cubes start blocked, so the puzzle is not a free-for-all"
	)

	var removed := _greedy_clear(PuzzleGrid.new(level))
	_check(
		failures,
		removed == level.cubes.size(),
		"greedy clear removes every cube (%d of %d)" % [removed, level.cubes.size()]
	)

	var rounds := _dependency_rounds(PuzzleGrid.new(level))
	_check(failures, rounds >= 3, "level has real dependency depth (removal rounds = %d)" % rounds)

	# Double-tap safety on a real level cube: (0,0,0) exits -Y and is free.
	var single := PuzzleGrid.new(level)
	_check(
		failures,
		single.try_remove(Vector3i(0, 0, 0)) == PuzzleGrid.RemovalResult.OK,
		"free cube on level 01 can be removed"
	)
	_check(failures, single.remaining_count() == 9, "counter reads 9 after one removal")
	_check(
		failures,
		single.try_remove(Vector3i(0, 0, 0)) == PuzzleGrid.RemovalResult.NO_CUBE,
		"repeat removal of the same cube is rejected"
	)

	return failures


## Repeatedly removes every cube that is currently free. Removal only ever clears
## cells, so if this stalls the level is genuinely unsolvable.
static func _greedy_clear(grid: PuzzleGrid) -> int:
	var removed := 0
	var progress := true
	while progress and grid.remaining_count() > 0:
		progress = false
		for cell in grid.remaining_cells_sorted():
			if grid.is_exit_clear(cell):
				if grid.try_remove(cell) == PuzzleGrid.RemovalResult.OK:
					removed += 1
					progress = true
	return removed


## How many sequential "free waves" the level has. A flat level finishes in 1.
static func _dependency_rounds(grid: PuzzleGrid) -> int:
	var rounds := 0
	while grid.remaining_count() > 0:
		var batch: Array[Vector3i] = []
		for cell in grid.remaining_cells_sorted():
			if grid.is_exit_clear(cell):
				batch.append(cell)
		if batch.is_empty():
			break
		for cell in batch:
			grid.try_remove(cell)
		rounds += 1
	return rounds


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
