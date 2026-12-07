class_name TestArrowHuntGeneration
extends RefCounted

const RECIPE_LEVELS: Array[int] = [3, 6, 9, 12, 15, 18]
const ARROW_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Arrow Hunt generation — 50 seeds per recipe]")
	_test_tutorials_and_fixtures(failures)
	_test_arrow_count_bands(failures)
	_test_projected_tile_sizes(failures)
	_test_camera_framing(failures)
	_test_daily_preview_framing(failures)
	_test_endless_progression(failures)
	for recipe_index in RECIPE_LEVELS.size():
		_test_recipe_samples(recipe_index, RECIPE_LEVELS[recipe_index], failures)
	return failures


static func _test_tutorials_and_fixtures(failures: Array[String]) -> void:
	for level_index in 3:
		var level := ArrowHuntGenerator.build_level(level_index)
		var expected_count := ArrowHuntGenerator._target_count(level_index)
		var metrics := ArrowHuntGenerator.measure(level)
		print("  tutorial=%d arrows=%d waves=%d chain=%d" % [level_index + 1, expected_count, metrics.wave_count, metrics.chain_depth])
		_check(failures, level.arrows.size() == expected_count, "tutorial %d has %d arrows" % [level_index + 1, expected_count])
		_check(failures, level.shape.dimensions() == Vector3i(3, 3, 3), "tutorial %d is a solid 3x3x3 cube" % (level_index + 1))
		_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "tutorial %d is solvable" % (level_index + 1))
	var fixtures := ArrowHuntGenerator.build_validation_fixtures()
	var names: Dictionary = {}
	for i in fixtures.size():
		var fixture: ArrowHuntLevel = fixtures[i]
		names[fixture.shape.display_name] = true
		var validation := fixture.validate()
		_check(failures, validation.is_empty(), "fixture %s is valid" % fixture.shape.display_name)
		_check(failures, bool(ArrowHuntSolver.solve(fixture).solvable), "fixture %s is solvable" % fixture.shape.display_name)
		var m := fixture.difficulty
		print("  [DEMO %d] shape=%s seed=%d arrows=%d waves=%d chain=%d density=%.2f solvable=%s" % [
			i + 1, fixture.shape.display_name, fixture.seed, fixture.arrows.size(),
			m.wave_count, m.chain_depth, float(m.get("density", 0.0)), str(m.solvable)
		])
	_check(failures, fixtures.size() == 5 and names.size() == 5, "cinq fixtures couvrent cinq formes distinctes")
	for level_index in range(3, 36):
		var level := ArrowHuntGenerator.build_level(level_index)
		var metrics := ArrowHuntGenerator.measure(level)
		print("  level=%02d recipe=%s arrows=%d waves=%d chain=%d" % [level_index + 1, level.shape.display_name, level.arrows.size(), metrics.wave_count, metrics.chain_depth])
		_check(failures, level.arrows.size() <= 110, "level %d stays within the phone-friendly campaign band" % (level_index + 1))
		_check(failures, level.validate().is_empty(), "level %d passes content validation" % (level_index + 1))
		_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "level %d is solvable" % (level_index + 1))
		if level_index < 20 and level.arrows.size() >= 60:
			for normal in ArrowHuntLevel.FACE_NORMALS:
				var side_capacity := 0
				var side_count := 0
				for region in level.face_regions:
					if region.normal == normal: side_capacity += region.cells_2d.size()
				for arrow in level.arrows:
					var region := level.face_regions[arrow.region_id]
					if region.normal == normal: side_count += 1
				if side_capacity >= 10:
					_check(failures, side_count >= 10, "side %s gets at least ten arrows at level %d" % [str(normal), level_index + 1])
				elif side_capacity >= 6:
					_check(failures, side_count >= 6, "side %s gets six arrows at level %d" % [str(normal), level_index + 1])
	_test_thematic_shapes(failures)
	_test_scoring_rules(failures)
	_test_arrow_hunt_save_namespace(failures)


static func _test_arrow_count_bands(failures: Array[String]) -> void:
	print("[Arrow Hunt phone-friendly arrow bands]")
	for level_index in 300:
		var level_number := level_index + 1
		var level := ArrowHuntGenerator.build_level(level_index)
		var count := level.arrows.size()
		var target := ArrowHuntGenerator._target_count(level_index)
		var band := _arrow_count_band(level_number)
		var projected_tile := ARROW_FRAMING.projected_tile_size_px(level, Vector2(720, 1280), ARROW_FRAMING.default_orientation())
		_check(failures, target >= band.x and target <= band.y, "level %d targets the requested %d..%d arrow band" % [level_number, band.x, band.y])
		_check(failures, (count >= band.x and count <= band.y) or (count < band.x and projected_tile >= ARROW_FRAMING.TILE_MIN_PIXELS), "level %d stays in band or lowers density for its %d px tile size" % [level_number, roundi(projected_tile)])
		_check(failures, count <= target, "level %d never exceeds its difficulty target" % level_number)
		_check(failures, count <= 120, "level %d stays at or below the hard cap" % level_number)


static func _test_projected_tile_sizes(failures: Array[String]) -> void:
	print("[Arrow Hunt projected tile minimum at 720x1280]")
	for level_index in 300:
		var level := ArrowHuntGenerator.build_level(level_index)
		var tile_size := ARROW_FRAMING.projected_tile_size_px(level, Vector2(720, 1280), ARROW_FRAMING.default_orientation(), ARROW_FRAMING.FOV_DEGREES, true, ARROW_FRAMING.FIT_FRACTION)
		_check(failures, tile_size + 0.5 >= ARROW_FRAMING.TILE_MIN_PIXELS, "level %d projects a tile at least 96 px" % (level_index + 1))


static func _test_camera_framing(failures: Array[String]) -> void:
	print("[Arrow Hunt portrait camera framing]")
	var level := ArrowHuntGenerator.build_level(0)
	_check(failures, is_equal_approx(ARROW_FRAMING.FIT_FRACTION, 0.90), "Arrow Hunt frames the board to about 90% of the play-area width")
	var orientation: Quaternion = ARROW_FRAMING.default_orientation()
	var portrait := ARROW_FRAMING.fit_distance(level, Vector2(720, 1280), orientation, 42.0, true, ARROW_FRAMING.FIT_FRACTION)
	var keep_height := ARROW_FRAMING.fit_distance(level, Vector2(720, 1280), orientation, 42.0, false, ARROW_FRAMING.FIT_FRACTION)
	_check(failures, not is_equal_approx(portrait, keep_height), "KEEP_WIDTH fit uses the horizontal field of view on portrait screens")
	_check(failures, is_equal_approx(ARROW_FRAMING.play_area_center_fraction(), 0.5125), "camera target is centered between the gameplay HUD and bottom actions")


static func _test_daily_preview_framing(failures: Array[String]) -> void:
	var level := ArrowHuntGenerator.build_daily_level("2026-12-07")
	var viewport_size := Vector2(520, 360)
	var orientation := Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(34.0), 0.0)).get_rotation_quaternion()
	var fov := 38.0
	var fill_fraction := 0.85
	var distance := ARROW_FRAMING.preview_fit_distance(level, viewport_size, orientation, fov, true, fill_fraction)
	var inverse_basis := Basis(orientation).inverse()
	var tan_horizontal := tan(deg_to_rad(fov * 0.5))
	var tan_vertical := tan_horizontal / (viewport_size.x / viewport_size.y)
	var largest_fraction := 0.0
	var all_corners_fit := true
	for vertex in ARROW_FRAMING.preview_fit_vertices(level.shape):
		var camera_point := inverse_basis * vertex - Vector3(0.0, 0.0, distance)
		var depth := -camera_point.z
		if depth <= 0.0:
			all_corners_fit = false
			continue
		var horizontal_fraction := absf(camera_point.x) / (depth * tan_horizontal)
		var vertical_fraction := absf(camera_point.y) / (depth * tan_vertical)
		largest_fraction = maxf(largest_fraction, maxf(horizontal_fraction, vertical_fraction))
		all_corners_fit = all_corners_fit and horizontal_fraction <= fill_fraction + 0.01 and vertical_fraction <= fill_fraction + 0.01
	_check(failures, all_corners_fit, "the daily 3D preview keeps the projected shape inside its card")
	_check(failures, largest_fraction >= fill_fraction - 0.01, "the daily preview frames the shape to fill about 85% of its card")


static func _arrow_count_band(level_number: int) -> Vector2i:
	if level_number <= 5:
		return Vector2i(8, 20)
	if level_number <= 15:
		return Vector2i(20, 45)
	if level_number <= 30:
		return Vector2i(40, 75)
	if level_number <= 36:
		return Vector2i(70, 110)
	return Vector2i(111, 120)


static func _test_endless_progression(failures: Array[String]) -> void:
	var signatures: Dictionary = {}
	var measured_difficulties: Array[float] = []
	for level_index in 300:
		var level := ArrowHuntGenerator.build_level(level_index)
		var solve_result := ArrowHuntSolver.solve(level)
		_check(failures, solve_result.solvable and solve_result.remaining == 0, "endless level %d is solver-verified" % (level_index + 1))
		_check(failures, level.arrows.size() <= ArrowHuntLevel.MAX_ARROWS, "endless level %d stays at or below 120 arrows" % (level_index + 1))
		var signature := _layout_signature(level)
		_check(failures, not signatures.has(signature), "endless level %d has a unique shape and arrow layout" % (level_index + 1))
		signatures[signature] = true
		var score := float(level.difficulty.get("measured_difficulty", 0.0))
		if level_index >= 5:
			var rolling_total := 0.0
			for previous_index in range(level_index - 5, level_index):
				rolling_total += measured_difficulties[previous_index]
			var rolling_average := rolling_total / 5.0
			_check(failures, score >= rolling_average * 0.60, "level %d remains above the phone-fit-aware progression floor" % (level_index + 1))
		measured_difficulties.append(score)
	var repeated := ArrowHuntGenerator.build_level(299)
	_check(failures, repeated.seed == ArrowHuntGenerator.build_level(299).seed and _layout_signature(repeated) == _layout_signature(ArrowHuntGenerator.build_level(299)), "endless level generation is deterministic")


static func _test_recipe_samples(recipe_index: int, level_index: int, failures: Array[String]) -> void:
	var total_waves := 0
	var total_chain := 0
	var total_arrows := 0
	var min_waves := 999
	var max_waves := 0
	var min_chain := 999
	var max_chain := 0
	for sample in 50:
		var seed_value := 900001 + recipe_index * 5003 + sample * 97
		var level := ArrowHuntGenerator.build_level(level_index, seed_value)
		var metrics := ArrowHuntGenerator.measure(level)
		var repeated := ArrowHuntGenerator.build_level(level_index, seed_value)
		_check(failures, _signature(level) == _signature(repeated), "recipe %d seed %d is deterministic" % [recipe_index + 1, sample])
		_check(failures, bool(metrics.solvable), "recipe %d seed %d is solvable" % [recipe_index + 1, sample])
		var waves := int(metrics.wave_count)
		var chain := int(metrics.chain_depth)
		total_waves += waves
		total_chain += chain
		total_arrows += int(metrics.arrow_count)
		min_waves = mini(min_waves, waves)
		max_waves = maxi(max_waves, waves)
		min_chain = mini(min_chain, chain)
		max_chain = maxi(max_chain, chain)
	print("  recipe=%s seeds=50 avg_arrows=%.1f waves=%d..%d (avg %.2f) chain=%d..%d (avg %.2f)" % [
		ArrowHuntGenerator.RECIPE_NAMES[recipe_index], float(total_arrows) / 50.0,
		min_waves, max_waves, float(total_waves) / 50.0,
		min_chain, max_chain, float(total_chain) / 50.0,
	])


static func _signature(level: ArrowHuntLevel) -> String:
	var output := "%d:%d:%s|" % [level.level_index, level.seed, str(level.shape.cells)]
	for arrow in level.arrows:
		output += "%d,%d,%s,%s;" % [arrow.arrow_id, arrow.region_id, str(arrow.cell_2d), str(arrow.direction_2d)]
	return output


static func _layout_signature(level: ArrowHuntLevel) -> String:
	var output := "%s|%s|" % [level.shape.display_name, str(level.shape.cells)]
	for arrow in level.arrows:
		output += "%d,%s,%s,%d;" % [arrow.region_id, str(arrow.cell_2d), str(arrow.direction_2d), arrow.arrow_type]
	return output


static func _test_thematic_shapes(failures: Array[String]) -> void:
	var expected_names: Array[String] = ["heart", "duck", "cup"]
	for offset in expected_names.size():
		for level_index in [20 + offset, 23 + offset]:
			for seed_value in [7919 + level_index * 104729, 40001 + offset * 101, 90001 + offset * 307]:
				var level := ArrowHuntGenerator.build_level(level_index, seed_value)
				_check(failures, level.shape.display_name == expected_names[offset], "level %d uses the %s shape" % [level_index + 1, expected_names[offset]])
				_check(failures, level.validate().is_empty(), "the %s shape produces a valid level" % expected_names[offset])
				_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "shape %s remains fully solvable" % expected_names[offset])


static func _test_scoring_rules(failures: Array[String]) -> void:
	var scoring := ArrowHuntScoring
	var count := 20
	var early_budget: int = scoring.move_limit(count, 0)
	var late_budget: int = scoring.move_limit(count, 35)
	_check(failures, early_budget == count + 6 and late_budget == count + 3, "challenge buffer shrinks from 30% early to a minimum of three late")
	_check(failures, scoring.stars_for_moves(count, count, 0, early_budget) == 3, "a run with no blocked taps earns three stars")
	_check(failures, scoring.stars_for_moves(count + 1, count + 1, 1, early_budget) == 2, "a blocked tap earns two stars when cleared within the move limit")
	_check(failures, scoring.stars_for_moves(count + 2, count + 2, 2, count + 1) == 1, "a run beyond its move limit earns at most one star")
	_check(failures, scoring.stars_for_completion(count, count, true) == 1, "Zen completion awards one star regardless of moves")
	_check(failures, scoring.stars_for_completion(count, count, false) == 3, "Challenge completion uses the move score")
	_check(failures, scoring.stars_for_completion(count, count, false, 0, early_budget, true) == 0, "using the optional free-arrow assist awards no stars")
	var level := ArrowHuntGenerator.build_level(2)
	var grid := ArrowHuntGrid.new(level)
	var blocked_id := -1
	for arrow in level.arrows:
		if not grid.is_free(arrow.arrow_id):
			blocked_id = arrow.arrow_id
			break
	_check(failures, blocked_id >= 0, "challenge fixture contains an arrow that is blocked in normal play")
	if blocked_id >= 0:
		var blocked_budget: int = scoring.move_limit(level.arrows.size(), 2)
		var blocked_attempts := 0
		for _tap in blocked_budget:
			var outcome := grid.try_remove(blocked_id)
			if int(outcome.result) != ArrowHuntGrid.RemovalResult.BLOCKED:
				break
			blocked_attempts += 1
		_check(failures, blocked_attempts == blocked_budget and grid.remaining_count() > 0 and scoring.is_out_of_moves(blocked_attempts, blocked_budget, grid.remaining_count(), false), "repeated blocked taps trigger the reachable out-of-moves condition")


static func _test_arrow_hunt_save_namespace(failures: Array[String]) -> void:
	var before := SaveManager.load_progress()
	_check(failures, int(before.get("arrow_hunt_unlocked_level", -1)) == 0, "missing Arrow Hunt progress defaults to zero")
	_check(failures, bool(before.get("arrow_hunt_zen_mode", false)), "Zen mode is the default, penalty-free ruleset")
	var campaign_current := int(before.get("current_level", 0))
	var campaign_unlocked := int(before.get("highest_unlocked", 0))
	SaveManager.save_arrow_hunt_progress(4)
	var after := SaveManager.load_progress()
	_check(failures, int(after.arrow_hunt_unlocked_level) == 4, "Arrow Hunt progress is stored under its dedicated key")
	SaveManager.save_arrow_hunt_progress(40)
	_check(failures, int(SaveManager.load_progress().arrow_hunt_unlocked_level) == 40, "endless Arrow Hunt progression is not clamped to the launch catalog")
	_check(failures, int(after.current_level) == campaign_current and int(after.highest_unlocked) == campaign_unlocked, "Arrow Hunt progress does not change campaign progress")
	var previous_stars := int(SaveManager.load_progress().arrow_hunt_total_stars)
	var new_total := SaveManager.record_arrow_hunt_result(0, 3)
	_check(failures, new_total >= previous_stars + 3, "Arrow Hunt stars are saved separately from campaign progress")
	var replay_total := SaveManager.record_arrow_hunt_result(0, 1)
	_check(failures, replay_total == new_total, "replaying does not lower the saved best score")
	var replay_stars: int = SaveManager.load_progress().arrow_hunt_stars[0]
	_check(failures, replay_stars == 3, "a lower-scoring replay preserves the level's best stars")
	SaveManager.record_arrow_hunt_result(1, 1, true)
	_check(failures, bool(SaveManager.load_progress().arrow_hunt_last_clear_was_zen), "the last Zen clear is remembered for the menu hint")
	SaveManager.record_arrow_hunt_result(1, 3, false)
	_check(failures, not bool(SaveManager.load_progress().arrow_hunt_last_clear_was_zen), "a Challenge clear clears the Zen menu hint")
	_check(failures, SaveManager.set_arrow_hunt_skin(0), "the default style is always selectable")
	_check(failures, not SaveManager.set_arrow_hunt_skin(3), "a premium style stays locked below its threshold")
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, false)
	_check(failures, not bool(SaveManager.load_progress().arrow_hunt_zen_mode), "the challenge mode selection is saved")
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, true)
	SaveManager.save_arrow_hunt_progress(0)


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		return
	print("  FAIL ", label)
	failures.append(label)
