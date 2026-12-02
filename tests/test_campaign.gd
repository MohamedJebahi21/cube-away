class_name TestCampaign
extends RefCounted
## Solver and progression tests for the complete 100-level campaign.

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[campaign & levels]")

	_check(failures, LevelCatalog.get_level_count() == 100, "LevelCatalog contains 100 levels")
	var signatures: Dictionary = {}
	var previous_cube_count := 0
	var all_horizontal_directions: Dictionary = {}
	var chapter_difficulty_totals: Array[float] = []
	var generated_motifs: Dictionary = {}

	for chapter in LevelCatalog.get_chapter_count():
		chapter_difficulty_totals.append(0.0)
	for i in LevelCatalog.get_level_count():
		var level := LevelCatalog.get_level(i)
		_check(failures, level != null, "level %d exists" % (i + 1))
		if level == null:
			continue
		_check(
			failures,
			level.level_number == i + 1 and level.chapter_index == LevelCatalog.get_chapter_index(i),
			"level %d has correct chapter metadata" % (i + 1)
		)
		_check(
			failures,
			level.cubes.size() > previous_cube_count,
			"level %d advances the cube-count progression (%d after %d)"
			% [i + 1, level.cubes.size(), previous_cube_count]
		)
		previous_cube_count = level.cubes.size()
		chapter_difficulty_totals[level.chapter_index] += level.difficulty_score
		if i >= 5 and i < 30:
			generated_motifs[level.design_note] = true
		_check(failures, level.difficulty_name == LevelMetrics.difficulty_label(level.difficulty_score) and LevelCatalog.get_difficulty_name(i) == level.difficulty_name, "level %d difficulty getter and label match its structural score" % (i + 1))
		_check(failures, bool(level.structural_metrics.get("solvable", false)), "level %d structural metrics confirm a complete clear" % (i + 1))

		for cube in level.cubes:
			if not Directions.is_vertical(cube.exit_dir):
				all_horizontal_directions[cube.exit_dir] = true
		var problems := level.validate()
		_check(
			failures,
			problems.is_empty(),
			"level %d ('%s') validates with 0 problems (problems: %s)" % [i + 1, level.level_name, str(problems)]
		)
		var signature := _level_signature(level)
		_check(failures, not signatures.has(signature), "level %d has a unique layout and exit set" % (i + 1))
		signatures[signature] = true

		var grid := PuzzleGrid.new(level)
		var free_count := 0
		for cell in grid.remaining_cells_sorted():
			if grid.is_exit_clear(cell):
				free_count += 1
		_check(
			failures,
			free_count >= 1 and free_count < level.cubes.size(),
			"level %d has at least one but not all cubes initially clear (%d of %d)" % [i + 1, free_count, level.cubes.size()]
		)

		var removed := _greedy_clear(PuzzleGrid.new(level))
		_check(
			failures,
			removed == level.cubes.size(),
			"level %d is solver-verified solvable (%d of %d cubes removed)" % [i + 1, removed, level.cubes.size()]
		)

	var previous_chapter_average := -INF
	for chapter in LevelCatalog.get_chapter_count():
		var chapter_average := chapter_difficulty_totals[chapter] / float(LevelCatalog.LEVELS_PER_CHAPTER)
		_check(failures, chapter_average > previous_chapter_average, "chapter %d average structural difficulty rises" % (chapter + 1))
		previous_chapter_average = chapter_average
	_check(failures, all_horizontal_directions.size() == 4, "campaign uses all four horizontal arrow directions")
	_check(failures, generated_motifs.size() >= 8, "early campaign rotates through a broad set of distinct structural motifs")

	var cache_source := LevelCatalog.get_level(99)
	var expected_direction := cache_source.cubes[0].exit_dir
	cache_source.cubes[0].exit_dir = Directions.Dir.PX if expected_direction != Directions.Dir.PX else Directions.Dir.NX
	var cache_copy := LevelCatalog.get_level(99)
	_check(failures, cache_copy.cubes[0].exit_dir == expected_direction, "cached level templates return independent cube data")
	var far_exit_distance := Board.exit_travel_distance_for_bounds(Vector3i.ZERO, Vector3i.RIGHT, Vector3i.ZERO, Vector3i(4, 4, 4))
	_check(failures, far_exit_distance >= 5.3, "exit animation travels beyond the far edge of a large board")
	var portrait_fit := OrbitCamera.fit_distance_for_aspect(Vector3(5, 5, 5), 42.0, 9.0 / 16.0)
	var landscape_fit := OrbitCamera.fit_distance_for_aspect(Vector3(5, 5, 5), 42.0, 16.0 / 9.0)
	_check(failures, portrait_fit > landscape_fit, "portrait camera framing allows for its narrower horizontal field of view")
	_check(failures, CubeView._create_flat_arrow_mesh().get_surface_count() == 1, "cube arrow shaft and head share one opaque mesh surface")

	# Test SaveManager
	SaveManager.save_progress(2, 3)
	var loaded := SaveManager.load_progress()
	_check(failures, loaded.get("current_level") == 2, "SaveManager correctly persisted current_level")
	_check(failures, loaded.get("highest_unlocked") == 3, "SaveManager correctly persisted highest_unlocked")

	SaveManager.save_setting(SaveManager.KEY_HAPTICS, false)
	var settings_loaded := SaveManager.load_progress()
	_check(failures, settings_loaded.get("haptics_enabled") == false, "SaveManager persists the haptics preference")
	SaveManager.save_setting(SaveManager.KEY_HAPTICS, true)

	SaveManager.save_progress(999, 999)
	var clamped := SaveManager.load_progress()
	var last_level := LevelCatalog.get_level_count() - 1
	_check(
		failures,
		clamped.get("current_level") == last_level and clamped.get("highest_unlocked") == last_level,
		"SaveManager clamps progress to the 100-level campaign bounds"
	)

	# Reset this isolated profile; the shared fixture deletes it at process end.
	SaveManager.save_progress(0, 0)
	var reset_loaded := SaveManager.load_progress()
	_check(failures, reset_loaded.get("current_level") == 0, "SaveManager reset to level 0")

	return failures


static func _level_signature(level: LevelDefinition) -> String:
	var parts: Array[String] = [str(level.bounds_min), str(level.bounds_max)]
	for cube in level.cubes:
		parts.append("%s:%s" % [str(cube.cell), Directions.name_of(cube.exit_dir)])
	return ";".join(parts)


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
