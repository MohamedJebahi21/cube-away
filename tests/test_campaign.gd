class_name TestCampaign
extends RefCounted
## Tests for LevelCatalog, SaveManager, and campaign levels 1 through 5.

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[campaign & levels]")

	_check(failures, LevelCatalog.get_level_count() == 5, "LevelCatalog contains 5 levels")

	for i in LevelCatalog.get_level_count():
		var level := LevelCatalog.get_level(i)
		_check(failures, level != null, "level %d exists" % (i + 1))
		if level == null:
			continue

		var problems := level.validate()
		_check(
			failures,
			problems.is_empty(),
			"level %d ('%s') validates with 0 problems (problems: %s)" % [i + 1, level.level_name, str(problems)]
		)

		var grid := PuzzleGrid.new(level)
		var free_count := 0
		for cell in grid.remaining_cells_sorted():
			if grid.is_exit_clear(cell):
				free_count += 1
		_check(
			failures,
			free_count >= 1 and free_count < level.cubes.size(),
			"level %d has balanced initial free cubes (%d of %d)" % [i + 1, free_count, level.cubes.size()]
		)

		var removed := _greedy_clear(PuzzleGrid.new(level))
		_check(
			failures,
			removed == level.cubes.size(),
			"level %d is 100%% solvable with greedy clear (%d of %d cubes removed)" % [i + 1, removed, level.cubes.size()]
		)

	# Test SaveManager
	SaveManager.save_progress(2, 3)
	var loaded := SaveManager.load_progress()
	_check(failures, loaded.get("current_level") == 2, "SaveManager correctly persisted current_level")
	_check(failures, loaded.get("highest_unlocked") == 3, "SaveManager correctly persisted highest_unlocked")

	# Reset save back to 0 for clean state
	SaveManager.save_progress(0, 0)
	var reset_loaded := SaveManager.load_progress()
	_check(failures, reset_loaded.get("current_level") == 0, "SaveManager reset to level 0")

	return failures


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


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
