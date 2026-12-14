class_name TestArrowHuntGeneration
extends RefCounted

const ARROW_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Arrow Hunt line generation]")
	_test_spiral_rejection(failures)
	_test_reverse_generation_samples(failures)
	_test_solver_seed_bands(failures)
	_test_deterministic_seeds(failures)
	_test_cube_grid_bands(failures)
	_test_tutorials_and_fixtures(failures)
	_test_camera_framing(failures)
	_test_daily_preview_framing(failures)
	_test_scoring_rules(failures)
	return failures


static func _test_spiral_rejection(failures: Array[String]) -> void:
	var same_way_spiral: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(2, 1), Vector2i(2, 2), Vector2i(1, 2),
		Vector2i(0, 2), Vector2i(0, 1),
	]
	var head_inside_prior_bounds: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
		Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 3), Vector2i(1, 3),
	]
	var bounded_two_turn_path: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(2, 1), Vector2i(2, 2), Vector2i(1, 2),
		Vector2i(0, 2), Vector2i(-1, 2),
	]
	_check(failures, ArrowHuntGenerator._has_long_same_way_turn_run(same_way_spiral), "three consecutive turns in the same direction identify a spiral")
	_check(failures, not ArrowHuntGenerator._path_shape_is_valid(same_way_spiral), "generator rejects paths with three consecutive same-way turns")
	_check(failures, ArrowHuntGenerator._head_ends_inside_prior_bounds(head_inside_prior_bounds), "head-in-bounds guard detects a return into earlier legs")
	_check(failures, not ArrowHuntGenerator._path_shape_is_valid(head_inside_prior_bounds), "generator rejects a head ending inside its earlier-leg bounds")
	_check(failures, not ArrowHuntGenerator._has_long_same_way_turn_run(bounded_two_turn_path) and ArrowHuntGenerator._path_shape_is_valid(bounded_two_turn_path), "two same-way turns remain allowed when the head ends outside earlier bounds")


static func _test_reverse_generation_samples(failures: Array[String]) -> void:
	for level_index in [0, 4, 5, 14, 15, 29, 30, 35, 36, 79, 299]:
		for sample in 5:
			var seed_value: int = 42017 + level_index * 101 + sample * 997
			var level := ArrowHuntGenerator.build_level(level_index, seed_value)
			_check(failures, level.line_arrows.size() > 0, "level %d seed %d contains line arrows" % [level_index + 1, sample])
			_check(failures, level.validate().is_empty(), "level %d seed %d passes line validation" % [level_index + 1, sample])
			_check(failures, level.line_arrows.size() <= ArrowHuntLevel.MAX_ARROWS, "level %d seed %d stays under the line cap" % [level_index + 1, sample])
			_check(failures, _replays_known_solution(level), "level %d seed %d reverse order clears in the solver" % [level_index + 1, sample])
			_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "level %d seed %d is solver-verified" % [level_index + 1, sample])


static func _test_solver_seed_bands(failures: Array[String]) -> void:
	var bands: Array[Dictionary] = [
		{"name": "levels 1-5", "first": 1, "last": 5},
		{"name": "levels 6-15", "first": 6, "last": 15},
		{"name": "levels 16-30", "first": 16, "last": 30},
		{"name": "levels 31+", "first": 31, "last": 130},
	]
	for band_index in bands.size():
		var band: Dictionary = bands[band_index]
		var first_level := int(band.first)
		var last_level := int(band.last)
		var all_valid := true
		var all_solvable := true
		var all_covered := true
		var all_paths_obey_shape_limits := true
		var all_faces_have_balanced_heads := true
		var face_direction_totals: Dictionary = {}
		var face_line_totals: Dictionary = {}
		var head_balance_diagnostic_printed := false
		var length_counts := [0, 0, 0]
		var bend_counts := [0, 0, 0, 0]
		for sample in 300:
			var level_number := first_level + sample % (last_level - first_level + 1)
			var seed_value := 900_001 + band_index * 100_003 + sample * 9_973
			var level := ArrowHuntGenerator.build_level(level_number - 1, seed_value)
			all_valid = all_valid and level.validate().is_empty()
			all_solvable = all_solvable and bool(level.difficulty.get("solvable", false))
			if band_index > 0:
				all_covered = all_covered and _has_face_coverage(level, 0.95)
			for region in level.face_regions:
				var direction_counts: Dictionary = {}
				var face_line_count := 0
				for line_value in level.line_arrows:
					var line_arrow: Variant = line_value
					if line_arrow.region_id != region.region_id:
						continue
					face_line_count += 1
					direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
					var length: int = line_arrow.cells.size()
					length_counts[0 if length <= 3 else (1 if length <= 6 else 2)] += 1
					var bends: int = ArrowHuntGenerator._path_turn_count(line_arrow.cells)
					if bends < 0 or bends > 3 or not ArrowHuntGenerator._path_shape_is_valid(line_arrow.cells):
						all_paths_obey_shape_limits = false
					else:
						bend_counts[bends] += 1
				var maximum_direction_count := 0
				for count in direction_counts.values():
					maximum_direction_count = maxi(maximum_direction_count, int(count))
				if face_line_count > 0 and maximum_direction_count > ceili(float(face_line_count) * 0.35):
					all_faces_have_balanced_heads = false
					if not head_balance_diagnostic_printed:
						for direction in direction_counts:
							if int(direction_counts[direction]) == maximum_direction_count:
								print("  direction diagnostic: sample-level=%d face=%d direction=%s lines=%d arrows=%d" % [level_number, region.region_id, str(direction), maximum_direction_count, face_line_count])
								break
						head_balance_diagnostic_printed = true
				for direction in direction_counts:
					var key := "%d:%s" % [region.region_id, str(direction)]
					face_direction_totals[key] = int(face_direction_totals.get(key, 0)) + int(direction_counts[direction])
				var face_key := str(region.region_id)
				face_line_totals[face_key] = int(face_line_totals.get(face_key, 0)) + face_line_count
		for face_key in face_line_totals:
			var face_total := int(face_line_totals[face_key])
			for direction_key in face_direction_totals:
				if not str(direction_key).begins_with("%s:" % face_key):
					continue
				var direction_fraction := float(face_direction_totals[direction_key]) / float(maxi(1, face_total))
				if direction_fraction > 0.35:
					all_faces_have_balanced_heads = false
					print("  direction diagnostic: aggregate face=%s direction=%s arrows=%d/%d (%.1f%%)" % [face_key, str(direction_key), int(face_direction_totals[direction_key]), face_total, direction_fraction * 100.0])
		var total_lines := maxi(1, length_counts[0] + length_counts[1] + length_counts[2])
		var short_fraction := float(length_counts[0]) / float(total_lines)
		var medium_fraction := float(length_counts[1]) / float(total_lines)
		var long_fraction := float(length_counts[2]) / float(total_lines)
		_check(failures, all_valid, "%s: all 300 generated seed samples pass level validation" % str(band.name))
		_check(failures, all_solvable, "%s: all 300 generated seed samples are solver-solvable" % str(band.name))
		if band_index > 0:
			_check(failures, all_covered, "%s: all faces in 300 generated seeds reach at least 95%% cell coverage" % str(band.name))
		_check(failures, all_paths_obey_shape_limits, "%s: paths stay length 2-9 and reject spirals, tight U-turns, and serpentine runs" % str(band.name))
		_check(failures, all_faces_have_balanced_heads, "%s: face head directions stay within 35%% over 300 seeds, allowing integer rounding per layout" % str(band.name))
		print("  length mix %s: short=%.1f%% medium=%.1f%% long=%.1f%%" % [str(band.name), short_fraction * 100.0, medium_fraction * 100.0, long_fraction * 100.0])
		var length_mix_is_balanced := short_fraction >= 0.28 and short_fraction <= 0.55 \
			and medium_fraction >= 0.25 and medium_fraction <= 0.52 \
			and long_fraction >= 0.10 and long_fraction <= 0.30
		if band_index == 0:
			# 4x4 faces have only sixteen cells, so the occasional length 7-9 path
			# needed to fill them lifts the long-line share slightly.
			length_mix_is_balanced = short_fraction >= 0.25 and short_fraction <= 0.55 \
				and medium_fraction >= 0.25 and medium_fraction <= 0.55 \
				and long_fraction >= 0.10 and long_fraction <= 0.35
		_check(failures, length_mix_is_balanced, "%s: length mix stays near 40%% short, 40%% medium, and 20%% long over 300 seeds" % str(band.name))
		_check(failures, bend_counts.all(func(count: int) -> bool: return count > 0), "%s: all zero-to-three bend weights occur over 300 seeds" % str(band.name))


static func _test_deterministic_seeds(failures: Array[String]) -> void:
	for level_index in [0, 5, 15, 30, 36, 299]:
		var seed_value: int = 731991 + level_index * 173
		var first := ArrowHuntGenerator.build_level(level_index, seed_value)
		var second := ArrowHuntGenerator.build_level(level_index, seed_value)
		_check(failures, _line_signature(first) == _line_signature(second), "level %d generation is deterministic for an explicit seed" % (level_index + 1))
	var date_key := "20261207"
	var daily := ArrowHuntGenerator.build_daily_level(date_key)
	var same_seed := ArrowHuntGenerator.build_level(8, PlayerRecords.daily_seed(date_key))
	_check(failures, _line_signature(daily) == _line_signature(same_seed), "daily uses the same seeded line generator as endless levels")


static func _test_tutorials_and_fixtures(failures: Array[String]) -> void:
	for level_index in 3:
		var level := ArrowHuntGenerator.build_level(level_index)
		_check(failures, level.line_arrows.size() == level.arrows.size(), "tutorial %d compatibility views match the line count" % (level_index + 1))
		_check(failures, level.shape.dimensions() == Vector3i(4, 4, 4), "tutorial %d uses a 4x4x4 cube" % (level_index + 1))
		_check(failures, _replays_known_solution(level), "tutorial %d known reverse order clears" % (level_index + 1))
	var fixtures := ArrowHuntGenerator.build_validation_fixtures()
	_check(failures, fixtures.size() == 5, "five existing validation fixtures remain available")
	for fixture in fixtures:
		_check(failures, fixture.validate().is_empty(), "fixture %s validates" % fixture.shape.display_name)
		_check(failures, bool(ArrowHuntSolver.solve(fixture).solvable), "fixture %s is solvable" % fixture.shape.display_name)


static func _test_cube_grid_bands(failures: Array[String]) -> void:
	for level_number in [1, 5, 6, 15, 16, 30, 31, 45, 46, 60, 61, 300]:
		# The generator's size curve (campaign levels now come from the pack).
		var level := ArrowHuntGenerator._build_level_with_seed(level_number - 1, 7919 + (level_number - 1) * 104729, false)
		var size := ArrowHuntGenerator._cube_grid_size(level_number)
		_check(failures, not level.shape.is_faceted, "level %d generates a cube" % level_number)
		_check(failures, level.shape.dimensions() == Vector3i(size, size, size), "level %d cube uses a %dx%d face grid" % [level_number, size, size])
		_check(failures, level.face_regions.size() == 6, "level %d has six cube faces" % level_number)
		var has_bent_path := false
		for line_value in level.line_arrows:
			if _line_has_bend(line_value):
				has_bent_path = true
				break
		_check(failures, has_bent_path, "level %d includes bent line paths" % level_number)
		for region in level.face_regions:
			_check(failures, region.cells_2d.size() == size * size, "level %d face %d contains %d cells" % [level_number, region.region_id, size * size])
	var daily := ArrowHuntGenerator.build_daily_level("20261207")
	var same_level := ArrowHuntGenerator.build_level(8, PlayerRecords.daily_seed("20261207"))
	_check(failures, not daily.shape.is_faceted and _line_signature(daily) == _line_signature(same_level), "daily uses the same cube and line generator")


static func _test_camera_framing(failures: Array[String]) -> void:
	var level := ArrowHuntGenerator.build_level(0)
	_check(failures, is_equal_approx(ARROW_FRAMING.FIT_FRACTION, 0.88), "Arrow Hunt camera fits 88%% of the play area")
	var orientation: Quaternion = ARROW_FRAMING.default_orientation()
	var portrait := ARROW_FRAMING.fit_distance(level, Vector2(720, 1280), orientation, 42.0, true, ARROW_FRAMING.FIT_FRACTION)
	var keep_height := ARROW_FRAMING.fit_distance(level, Vector2(720, 1280), orientation, 42.0, false, ARROW_FRAMING.FIT_FRACTION)
	_check(failures, not is_equal_approx(portrait, keep_height), "KEEP_WIDTH fit uses horizontal field of view on portrait screens")
	_check(failures, is_equal_approx(ARROW_FRAMING.play_area_center_fraction(), 0.5125), "camera centers between HUD and bottom actions")
	for viewport in [Vector2(720, 1280), Vector2(1080, 2400), Vector2(1440, 3200)]:
		var silhouette := ARROW_FRAMING.projected_silhouette_metrics(level, viewport, orientation, ARROW_FRAMING.FOV_DEGREES, true, ARROW_FRAMING.FIT_FRACTION)
		_check(failures, absf(float(silhouette.get("width_fraction_of_play_area", 0.0)) - ARROW_FRAMING.FIT_FRACTION) <= 0.005, "projected eight-corner silhouette fills 88%% of play-area width at %dx%d" % [int(viewport.x), int(viewport.y)])
		_check(failures, absf(float(silhouette.get("center_y_fraction", 0.0)) - ARROW_FRAMING.play_area_center_fraction()) <= 0.005, "projected silhouette centers vertically in the play area at %dx%d" % [int(viewport.x), int(viewport.y)])
		var tile_size := ARROW_FRAMING.projected_tile_size_px(level, viewport, orientation, ARROW_FRAMING.FOV_DEGREES, true, ARROW_FRAMING.FIT_FRACTION)
		print("  projected minimum cell: level=1 viewport=%dx%d px=%.1f" % [int(viewport.x), int(viewport.y), tile_size])
		_check(failures, tile_size >= ARROW_FRAMING.TILE_MIN_PIXELS, "line head remains at least 96 px at %dx%d" % [int(viewport.x), int(viewport.y)])


static func _test_daily_preview_framing(failures: Array[String]) -> void:
	var level := ArrowHuntGenerator.build_daily_level("20261207")
	var viewport_size := Vector2(520, 360)
	var orientation := Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(34.0), 0.0)).get_rotation_quaternion()
	var distance := ARROW_FRAMING.preview_fit_distance(level, viewport_size, orientation, 38.0, true, 0.85)
	var inverse_basis := Basis(orientation).inverse()
	var tan_horizontal := tan(deg_to_rad(19.0))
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
		all_corners_fit = all_corners_fit and horizontal_fraction <= 0.86 and vertical_fraction <= 0.86
	_check(failures, all_corners_fit and largest_fraction >= 0.84, "daily 3D preview fills about 85%% of its card")


static func _test_scoring_rules(failures: Array[String]) -> void:
	var scoring := ArrowHuntScoring
	var count := 20
	_check(failures, scoring.stars_for_moves(count, count, 0) == 3, "zero blocked taps preserve all three completion stars")
	_check(failures, scoring.stars_for_moves(count, count + 1, 1) == 2, "one blocked tap leaves two completion stars")
	_check(failures, scoring.stars_for_moves(count, count + 2, 2) == 1, "two blocked taps leave one completion star")
	_check(failures, scoring.stars_for_moves(count, count + 3, 3) == 0, "three blocked taps leave no completion stars")
	_check(failures, scoring.stars_for_moves(count, count + 1) == 2, "blocked taps derive from moves minus arrows cleared")
	_check(failures, scoring.stars_for_completion(count, count) == 3, "a clean completion awards three stars")
	_check(failures, scoring.stars_for_completion(count, count, 0, true) == 0, "assist use suppresses stars")
	_check(failures, scoring.stars_for_completion(count, count + 1, 1) == 2, "completion rewards equal mistake stars left")
	_check(failures, scoring.stars_for_completion(count, count + 2, 2) == 1, "two mistakes leave one completion star")
	_check(failures, scoring.stars_for_completion(count, count + 1) == 2, "completion derives mistake stars from the unchanged move count")
	_check(failures, scoring.is_out_of_challenge_stars(3, 1), "the third blocked tap ends an unfinished run")
	_check(failures, not scoring.is_out_of_challenge_stars(3, 0), "a finished board never fails")


static func _has_face_coverage(level: ArrowHuntLevel, minimum_ratio: float) -> bool:
	if level.shape.is_faceted:
		return true
	var dimensions := level.shape.dimensions()
	if level.shape.cells.size() != dimensions.x * dimensions.y * dimensions.z:
		return true
	for region in level.face_regions:
		var occupied: Dictionary = {}
		for line_value in level.line_arrows:
			var line_arrow: Variant = line_value
			if line_arrow.region_id != region.region_id:
				continue
			for cell in line_arrow.cells:
				occupied[cell] = true
		if float(occupied.size()) / float(maxi(1, region.cells_2d.size())) < minimum_ratio:
			return false
	return true


static func _replays_known_solution(level: ArrowHuntLevel) -> bool:
	if level.solution_order.size() != level.line_arrows.size():
		return false
	var grid := ArrowHuntGrid.new(level)
	for arrow_id in level.solution_order:
		if not grid.is_free(arrow_id):
			return false
		if int(grid.try_remove(arrow_id).result) != ArrowHuntGrid.RemovalResult.REMOVED:
			return false
	return grid.remaining_count() == 0


static func _line_signature(level: ArrowHuntLevel) -> String:
	var parts: Array[String] = [str(level.level_index), str(level.seed), str(level.shape.cells)]
	for line_value in level.line_arrows:
		var line_arrow: Variant = line_value
		parts.append("%d:%d:%s" % [line_arrow.arrow_id, line_arrow.region_id, str(line_arrow.cells)])
	return "|".join(parts)


static func _line_has_bend(line_arrow: Variant) -> bool:
	if line_arrow.cells.size() < 3:
		return false
	var previous_step: Vector2i = line_arrow.cells[1] - line_arrow.cells[0]
	for index in range(2, line_arrow.cells.size()):
		var next_step: Vector2i = line_arrow.cells[index] - line_arrow.cells[index - 1]
		if next_step != previous_step:
			return true
		previous_step = next_step
	return false


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
