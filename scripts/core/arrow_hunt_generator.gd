class_name ArrowHuntGenerator
extends RefCounted
## Deterministic Arrow Hunt level generator with guaranteed solvability.

const FACETED_BUILDER := preload("res://scripts/core/arrow_hunt_faceted_builder.gd")
const ARROW_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const SOLVER_SCRIPT := preload("res://scripts/core/arrow_hunt_solver.gd")
const PLAYER_RECORDS := preload("res://scripts/core/player_records.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const LINE_MIN_LENGTH := 2
const LINE_MAX_LENGTH := 9
const FACE_COVERAGE_TARGET := 0.90
const FACE_LAYOUT_RESTARTS := 4
const MAX_PATH_HEAD_CANDIDATES := 8
const MAX_PATH_SEARCH_NODES := 256
const RECIPE_NAMES: Array[String] = [
	"cube", "elbow", "staircase", "cross", "bridge", "towers",
	"heart", "duck", "cup",
	"wedge", "pyramid", "triangular_prism", "gem", "hexagonal_prism"
]
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]

static var _default_levels: Array[ArrowHuntLevel] = []
static var _default_signatures: Dictionary = {}


static func build_level(level_index: int, seed_value: int = -1) -> ArrowHuntLevel:
	var safe_index := maxi(0, level_index)
	if seed_value >= 0:
		return _build_level_with_seed(safe_index, seed_value)
	while _default_levels.size() <= safe_index:
		_append_default_level(_default_levels.size())
	return _default_levels[safe_index]


static func build_daily_level(utc_date_key: String) -> ArrowHuntLevel:
	return _build_level_with_seed(8, PLAYER_RECORDS.daily_seed(utc_date_key))


static func _build_level_with_seed(safe_index: int, seed_value: int, _apply_special_types: bool = true) -> ArrowHuntLevel:
	var level_number := safe_index + 1
	var cube_grid_size := _cube_grid_size(level_number)
	var level_seed := seed_value
	var shape := _build_shape(0, cube_grid_size)
	var level := ArrowHuntLevel.new()
	level.level_index = safe_index
	level.seed = level_seed
	level.shape = shape
	level.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
	level.line_arrows = _generate_line_arrows(level, level_seed)
	level.solution_order = _reverse_ids(level.line_arrows.size())
	level.arrows = _build_surface_arrow_views(level.line_arrows)
	level.difficulty = measure(level)
	return level


static func _build_phone_friendly_shape(recipe_index: int, requested_size: int) -> ArrowHuntShape:
	if recipe_index >= 9:
		var shape := _build_shape(recipe_index, 3)
		var preview := ArrowHuntLevel.new()
		preview.shape = shape
		preview.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
		var spacing := ARROW_FRAMING.minimum_cell_spacing(shape)
		var tile_size := ARROW_FRAMING.projected_tile_size_px(preview, Vector2(720, 1280), ARROW_FRAMING.default_orientation())
		var spacing_attempt := 0
		while tile_size < ARROW_FRAMING.TILE_MIN_PIXELS and spacing_attempt < 24:
			spacing *= 1.12
			shape = FACETED_BUILDER.rebuild_regions_with_cell_spacing(shape, spacing)
			preview.shape = shape
			preview.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
			tile_size = ARROW_FRAMING.projected_tile_size_px(preview, Vector2(720, 1280), ARROW_FRAMING.default_orientation())
			spacing_attempt += 1
		return shape

	var candidate_size := clampi(requested_size, 2, 6)
	var shape := _build_shape(recipe_index, candidate_size)
	var preview := ArrowHuntLevel.new()
	preview.shape = shape
	preview.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
	while candidate_size > 2:
		var tile_size := ARROW_FRAMING.projected_tile_size_px(preview, Vector2(720, 1280), ARROW_FRAMING.default_orientation())
		if tile_size >= ARROW_FRAMING.TILE_MIN_PIXELS:
			break
		candidate_size -= 1
		shape = _build_shape(recipe_index, candidate_size)
		preview.shape = shape
		preview.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
	return shape


static func _append_default_level(level_index: int) -> void:
	var base_seed := 7919 + level_index * 104729
	var level := _build_level_with_seed(level_index, base_seed, false)
	var signature := _layout_signature(level)
	if _default_signatures.has(signature):
		var retry := 1
		while _default_signatures.has(signature):
			level = _build_level_with_seed(level_index, base_seed + retry, false)
			signature = _layout_signature(level)
			retry += 1
	_default_signatures[signature] = true
	level.difficulty = measure(level)
	_default_levels.append(level)


static func _layout_signature(level: ArrowHuntLevel) -> String:
	var signature := "%s|%s|" % [level.shape.display_name, str(level.shape.cells)]
	for region in level.face_regions:
		signature += "%d:%s|" % [region.region_id, str(region.cells_2d)]
	for line_arrow_value in level.line_arrows:
		var line_arrow: Variant = line_arrow_value
		signature += "%d,%d,%s;" % [line_arrow.arrow_id, line_arrow.region_id, str(line_arrow.cells)]
	return signature


static func _apply_arrow_types(level: ArrowHuntLevel) -> void:
	# Legacy surface arrow types remain supported by ArrowHuntGrid for historical
	# content, but generated line-arrow levels do not use them.
	return


static func build_validation_fixtures() -> Array[ArrowHuntLevel]:
	var fixtures: Array[ArrowHuntLevel] = []
	var fixture_sizes: Array[int] = [4, 5, 6, 8, 10]
	for fixture_index in fixture_sizes.size():
		var size := fixture_sizes[fixture_index]
		var shape := _build_shape(0, size)
		var level := ArrowHuntLevel.new()
		level.level_index = fixture_index
		level.seed = 3001 + fixture_index * 97
		level.shape = shape
		level.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
		level.line_arrows = _generate_line_arrows(level, level.seed)
		level.solution_order = _reverse_ids(level.line_arrows.size())
		level.arrows = _build_surface_arrow_views(level.line_arrows)
		level.difficulty = measure(level)
		fixtures.append(level)
	return fixtures


static func measure(level: ArrowHuntLevel) -> Dictionary:
	var result := ArrowHuntSolver.solve(level)
	var surface_cells := 0
	var occupied_cells := 0
	var side_counts: Dictionary = {}
	for region in level.face_regions:
		surface_cells += region.cells_2d.size()
	if not level.line_arrows.is_empty():
		for line_value in level.line_arrows:
			occupied_cells += line_value.cells.size()
	else:
		occupied_cells = level.arrows.size()
	var arrows_by_region: Dictionary = {}
	for arrow in level.arrows:
		arrows_by_region[arrow.region_id] = int(arrows_by_region.get(arrow.region_id, 0)) + 1
		var region := _region(level, arrow.region_id)
		if region != null:
			var normal_key := str(region.normal_3d.round()) if region.is_faceted else str(region.normal)
			side_counts[normal_key] = int(side_counts.get(normal_key, 0)) + 1
	return {
		"solvable": bool(result.solvable),
		"wave_count": int(result.get("wave_count", 0)),
		"chain_depth": int(result.chain_depth),
		"density": float(occupied_cells) / float(maxi(1, surface_cells)),
		"region_count": level.face_regions.size(),
		"occupied_sides": side_counts.size(),
		"side_counts": side_counts,
		"arrow_count": level.arrow_count(),
		"shape_cells": level.shape.cells.size(),
		"measured_difficulty": float(level.arrow_count()) + float(level.shape.cells.size()) * 0.15
			+ float(level.face_regions.size()) * 3.0 + float(result.chain_depth) * 8.0
			+ float(result.get("wave_count", 0)) * 2.0,
	}


static func _generate_line_arrows(level: ArrowHuntLevel, seed_value: int) -> Array:
	var line_arrows: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var regions := level.face_regions.duplicate()
	for index in range(regions.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var swap_region: ArrowFaceRegion = regions[index]
		regions[index] = regions[swap_index]
		regions[swap_index] = swap_region
	for region in regions:
		if line_arrows.size() >= ArrowHuntLevel.MAX_ARROWS:
			break
		var face_lines := _generate_face_line_arrows(region, rng, line_arrows.size(), ArrowHuntLevel.MAX_ARROWS - line_arrows.size())
		line_arrows.append_array(face_lines)
	return line_arrows


static func _generate_face_line_arrows(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int
) -> Array:
	var best: Array = []
	var best_score := -INF
	for _attempt in FACE_LAYOUT_RESTARTS:
		var candidate := _generate_face_layout_once(region, rng, first_arrow_id, arrow_limit)
		var candidate_score := _face_layout_score(candidate, region)
		if candidate_score > best_score:
			best = candidate
			best_score = candidate_score
		if _face_layout_is_good_enough(candidate, region):
			return candidate
	return best


static func _generate_face_layout_once(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int
) -> Array:
	var generated: Array = []
	var occupied: Dictionary = {}
	var direction_counts: Dictionary = {}
	var length_counts: Array[int] = [0, 0, 0]
	for direction in DIRECTIONS:
		direction_counts[direction] = 0
	var target_occupied := ceili(float(region.cells_2d.size()) * FACE_COVERAGE_TARGET)
	var occupied_count := 0
	while occupied_count < target_occupied and generated.size() < arrow_limit:
		var path := _try_weighted_face_path(region, occupied, direction_counts, length_counts, rng)
		if path.is_empty():
			break
		var line_arrow: LineArrow = LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region.region_id, path)
		generated.append(line_arrow)
		occupied_count += _occupy_path(path, occupied)
		direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
		length_counts[_line_length_category(line_arrow.cells.size())] += 1
	# Keep an explicit short-line fill pass for residual gaps when the weighted
	# main pass cannot place its requested length and turn combination.
	while occupied_count < target_occupied and generated.size() < arrow_limit:
		var path := _try_short_face_path(region, occupied, direction_counts, rng)
		if path.is_empty():
			break
		var line_arrow: LineArrow = LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region.region_id, path)
		generated.append(line_arrow)
		occupied_count += _occupy_path(path, occupied)
		direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
		length_counts[_line_length_category(line_arrow.cells.size())] += 1
	return generated


static func _face_layout_score(lines: Array, region: ArrowFaceRegion) -> float:
	var occupied_cells := 0
	var direction_counts: Dictionary = {}
	var length_counts := [0, 0, 0]
	for line_value in lines:
		var line_arrow: Variant = line_value
		occupied_cells += line_arrow.cells.size()
		direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
		var length: int = line_arrow.cells.size()
		length_counts[0 if length <= 3 else (1 if length <= 6 else 2)] += 1
	var line_count := lines.size()
	var score := float(occupied_cells) * 10.0
	var meets_coverage := occupied_cells >= ceili(float(region.cells_2d.size()) * FACE_COVERAGE_TARGET)
	var direction_balanced := line_count != 5
	if line_count > 0:
		var maximum_direction_count := 0
		for count in direction_counts.values():
			maximum_direction_count = maxi(maximum_direction_count, int(count))
		direction_balanced = direction_balanced and float(maximum_direction_count) / float(line_count) <= 0.35
		var expected := [0.4, 0.4, 0.2]
		for category in 3:
			var fraction := float(length_counts[category]) / float(line_count)
			score -= absf(fraction - expected[category]) * 30.0
	if meets_coverage and direction_balanced:
		score += 10000.0
	elif direction_balanced:
		score += 5000.0
	elif meets_coverage:
		score += 2500.0
	return score


static func _face_layout_is_good_enough(lines: Array, region: ArrowFaceRegion) -> bool:
	var occupied_cells := 0
	var direction_counts: Dictionary = {}
	var length_counts := [0, 0, 0]
	for line_value in lines:
		var line_arrow: Variant = line_value
		occupied_cells += line_arrow.cells.size()
		direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
		var length: int = line_arrow.cells.size()
		length_counts[0 if length <= 3 else (1 if length <= 6 else 2)] += 1
	if occupied_cells < ceili(float(region.cells_2d.size()) * FACE_COVERAGE_TARGET) or lines.size() == 5:
		return false
	var maximum_direction_count := 0
	for count in direction_counts.values():
		maximum_direction_count = maxi(maximum_direction_count, int(count))
	if float(maximum_direction_count) / float(lines.size()) > 0.35:
		return false
	var total := float(maxi(1, lines.size()))
	var short_fraction := float(length_counts[0]) / total
	var medium_fraction := float(length_counts[1]) / total
	var long_fraction := float(length_counts[2]) / total
	return short_fraction >= 0.20 and short_fraction <= 0.60 \
		and medium_fraction >= 0.20 and medium_fraction <= 0.60 \
		and long_fraction >= 0.10 and long_fraction <= 0.35


static func _try_weighted_face_path(
	region: ArrowFaceRegion,
	occupied: Dictionary,
	direction_counts: Dictionary,
	length_counts: Array[int],
	rng: RandomNumberGenerator
) -> Array[Vector2i]:
	for category in _length_category_priority(length_counts, rng):
		var lengths := _lengths_for_category(category)
		_shuffle_ints(lengths, rng)
		if lengths.size() > 2:
			lengths.resize(2)
		for path_length in lengths:
			var turn_options: Array[int] = []
			for turn_count in mini(3, path_length - 2) + 1:
				turn_options.append(turn_count)
			var preferred_turns := _weighted_turn_count(path_length, rng)
			turn_options.erase(preferred_turns)
			_shuffle_ints(turn_options, rng)
			turn_options.push_front(preferred_turns)
			for target_turns in turn_options:
				for exit_direction in _balanced_exit_directions(direction_counts, rng):
					var path := _try_path_for_exit(region, occupied, exit_direction, path_length, target_turns, rng)
					if not path.is_empty():
						return path
	return []


static func _length_category_priority(length_counts: Array[int], rng: RandomNumberGenerator) -> Array[int]:
	var categories: Array[int] = [0, 1, 2]
	_shuffle_ints(categories, rng)
	var expected := [0.4, 0.4, 0.2]
	var total := float(length_counts[0] + length_counts[1] + length_counts[2])
	categories.sort_custom(func(a: int, b: int) -> bool:
		var deficit_a: float = total * expected[a] - float(length_counts[a])
		var deficit_b: float = total * expected[b] - float(length_counts[b])
		return deficit_a > deficit_b
	)
	return categories


static func _lengths_for_category(category: int) -> Array[int]:
	match category:
		0:
			return [2, 3]
		1:
			return [4, 5, 6]
		_:
			return [7, 8, 9]


static func _line_length_category(length: int) -> int:
	return 0 if length <= 3 else (1 if length <= 6 else 2)


static func _shuffle_ints(values: Array[int], rng: RandomNumberGenerator) -> void:
	for index in range(values.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var swap_value := values[index]
		values[index] = values[swap_index]
		values[swap_index] = swap_value


static func _try_short_face_path(region: ArrowFaceRegion, occupied: Dictionary, direction_counts: Dictionary, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var short_lengths: Array[int] = [3, 2]
	if rng.randi_range(0, 1) == 0:
		short_lengths.reverse()
	for path_length in short_lengths:
		for target_turns in range(mini(1, path_length - 2) + 1):
			for exit_direction in _balanced_exit_directions(direction_counts, rng):
				var path := _try_path_for_exit(region, occupied, exit_direction, path_length, target_turns, rng)
				if not path.is_empty():
					return path
	return []


static func _try_path_for_exit(
	region: ArrowFaceRegion,
	occupied: Dictionary,
	exit_direction: Vector2i,
	path_length: int,
	target_turns: int,
	rng: RandomNumberGenerator
) -> Array[Vector2i]:
	var heads: Array[Vector2i] = []
	var ray_by_head: Dictionary = {}
	for head in region.cells_2d:
		if occupied.has(head):
			continue
		var clear_ray: Dictionary = {}
		var ray_cell := head + exit_direction
		var ray_is_clear := true
		while region.contains_cell(ray_cell):
			if occupied.has(ray_cell):
				ray_is_clear = false
				break
			clear_ray[ray_cell] = true
			ray_cell += exit_direction
		if not ray_is_clear:
			continue
		var predecessor := head - exit_direction
		if not region.contains_cell(predecessor) or occupied.has(predecessor) or clear_ray.has(predecessor):
			continue
		heads.append(head)
		ray_by_head[head] = clear_ray
	_shuffle_cells(heads, rng)
	if heads.size() > MAX_PATH_HEAD_CANDIDATES:
		heads.resize(MAX_PATH_HEAD_CANDIDATES)
	for head in heads:
		var clear_ray: Dictionary = ray_by_head[head]
		var predecessor := head - exit_direction
		var path_reverse: Array[Vector2i] = [head, predecessor]
		var search_budget: Array[int] = [MAX_PATH_SEARCH_NODES]
		if not _grow_path_reverse(region, occupied, clear_ray, path_reverse, -exit_direction, 0, target_turns, path_length, rng, search_budget):
			continue
		path_reverse.reverse()
		if _path_shape_is_valid(path_reverse):
			return path_reverse
	return []


static func _grow_path_reverse(
	region: ArrowFaceRegion,
	occupied: Dictionary,
	clear_ray: Dictionary,
	path_reverse: Array[Vector2i],
	previous_step: Vector2i,
	turns_used: int,
	target_turns: int,
	path_length: int,
	rng: RandomNumberGenerator,
	search_budget: Array[int]
) -> bool:
	if path_reverse.size() == path_length:
		if turns_used != target_turns:
			return false
		var candidate := path_reverse.duplicate()
		candidate.reverse()
		return _path_shape_is_valid(candidate)
	if search_budget[0] <= 0:
		return false
	search_budget[0] -= 1
	var next_steps: Array[Vector2i] = DIRECTIONS.duplicate()
	_shuffle_cells(next_steps, rng)
	for step in next_steps:
		var next_turns := turns_used + (1 if step != previous_step else 0)
		var next_cell: Vector2i = path_reverse.back() + step
		var remaining_edges := path_length - (path_reverse.size() + 1)
		if next_turns > target_turns or target_turns - next_turns > remaining_edges:
			continue
		if not region.contains_cell(next_cell) or occupied.has(next_cell) or clear_ray.has(next_cell) or path_reverse.has(next_cell):
			continue
		path_reverse.append(next_cell)
		if _grow_path_reverse(region, occupied, clear_ray, path_reverse, step, next_turns, target_turns, path_length, rng, search_budget):
			return true
		path_reverse.pop_back()
	return false


static func _weighted_turn_count(path_length: int, rng: RandomNumberGenerator) -> int:
	var roll := rng.randi_range(0, 99)
	var requested := 0 if roll < 20 else (1 if roll < 60 else (2 if roll < 90 else 3))
	return mini(requested, maxi(0, path_length - 2))


static func _balanced_exit_directions(direction_counts: Dictionary, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var minimum_count := 2147483647
	for direction in DIRECTIONS:
		minimum_count = mini(minimum_count, int(direction_counts.get(direction, 0)))
	var least_used: Array[Vector2i] = []
	for direction in DIRECTIONS:
		if int(direction_counts.get(direction, 0)) == minimum_count:
			least_used.append(direction)
	_shuffle_cells(least_used, rng)
	return least_used


static func _shuffle_cells(cells: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for index in range(cells.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var swap_cell := cells[index]
		cells[index] = cells[swap_index]
		cells[swap_index] = swap_cell


static func _occupy_path(path: Array[Vector2i], occupied: Dictionary) -> int:
	var added := 0
	for cell in path:
		if not occupied.has(cell):
			occupied[cell] = true
			added += 1
	return added


static func _path_shape_is_valid(path: Array[Vector2i]) -> bool:
	if path.size() < LINE_MIN_LENGTH or path.size() > LINE_MAX_LENGTH:
		return false
	if _path_turn_count(path) > 3 or _has_tight_u_turn(path) or _has_serpentine_parallel_legs(path):
		return false
	return true


static func _path_turn_count(path: Array[Vector2i]) -> int:
	var turns := 0
	if path.size() < 3:
		return turns
	var previous_step := path[1] - path[0]
	for index in range(2, path.size()):
		var step := path[index] - path[index - 1]
		if step != previous_step:
			turns += 1
		previous_step = step
	return turns


static func _path_runs(path: Array[Vector2i]) -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	if path.size() < 2:
		return runs
	var run_start := Vector2(path[0])
	var previous_step := path[1] - path[0]
	for index in range(2, path.size()):
		var step := path[index] - path[index - 1]
		if step != previous_step:
			runs.append({"start": run_start, "end": Vector2(path[index - 1]), "direction": previous_step})
			run_start = Vector2(path[index - 1])
			previous_step = step
	runs.append({"start": run_start, "end": Vector2(path.back()), "direction": previous_step})
	return runs


static func _has_tight_u_turn(path: Array[Vector2i]) -> bool:
	var runs := _path_runs(path)
	for first_index in runs.size():
		var first: Dictionary = runs[first_index]
		for second_index in range(first_index + 2, runs.size()):
			var second: Dictionary = runs[second_index]
			var first_direction: Vector2i = first.direction
			if second.direction != -first_direction:
				continue
			var first_start: Vector2 = first.start
			var first_end: Vector2 = first.end
			var second_start: Vector2 = second.start
			var second_end: Vector2 = second.end
			if first_direction.x != 0:
				var separation := absf(first_start.y - second_start.y)
				var overlap := minf(maxf(first_start.x, first_end.x), maxf(second_start.x, second_end.x)) - maxf(minf(first_start.x, first_end.x), minf(second_start.x, second_end.x))
				if separation < 2.0 and overlap > 0.0:
					return true
			else:
				var separation := absf(first_start.x - second_start.x)
				var overlap := minf(maxf(first_start.y, first_end.y), maxf(second_start.y, second_end.y)) - maxf(minf(first_start.y, first_end.y), minf(second_start.y, second_end.y))
				if separation < 2.0 and overlap > 0.0:
					return true
	return false


static func _has_serpentine_parallel_legs(path: Array[Vector2i]) -> bool:
	var horizontal_legs := 0
	var vertical_legs := 0
	for run in _path_runs(path):
		var direction: Vector2i = run.direction
		if direction.x != 0:
			horizontal_legs += 1
		else:
			vertical_legs += 1
	return horizontal_legs > 2 or vertical_legs > 2


static func _region_rectangle_cells(region: ArrowFaceRegion) -> Dictionary:
	if region.cells_2d.is_empty():
		return {}
	var minimum := region.cells_2d[0]
	var maximum := region.cells_2d[0]
	for cell in region.cells_2d:
		minimum = Vector2i(mini(minimum.x, cell.x), mini(minimum.y, cell.y))
		maximum = Vector2i(maxi(maximum.x, cell.x), maxi(maximum.y, cell.y))
	var bounds := Rect2i(minimum, maximum - minimum + Vector2i.ONE)
	if bounds.get_area() != region.cells_2d.size():
		return {}
	return {"bounds": bounds}
static func _build_surface_arrow_views(line_arrows: Array) -> Array[SurfaceArrow]:
	var views: Array[SurfaceArrow] = []
	for line_value in line_arrows:
		var line_arrow: Variant = line_value
		views.append(SurfaceArrow.new(line_arrow.arrow_id, line_arrow.region_id, line_arrow.head_cell(), line_arrow.exit_direction()))
	return views


static func _reverse_ids(count: int) -> Array[int]:
	var ids: Array[int] = []
	for arrow_id in range(count - 1, -1, -1):
		ids.append(arrow_id)
	return ids

static func _random_outward_direction(region: ArrowFaceRegion, cell: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	var outward: Array[Vector2i] = []
	for direction in DIRECTIONS:
		if not region.contains_cell(cell + direction):
			outward.append(direction)
	if outward.is_empty():
		return _direction_outward(region, cell)
	return outward[rng.randi_range(0, outward.size() - 1)]

static func _target_count(level_index: int) -> int:
	var level_number := level_index + 1
	if level_number <= 5:
		return 8 + (level_number - 1) * 3
	if level_number <= 15:
		return roundi(lerpf(22.0, 45.0, float(level_number - 6) / 9.0))
	if level_number <= 30:
		return roundi(lerpf(48.0, 75.0, float(level_number - 16) / 14.0))
	if level_number <= 36:
		return 80 + (level_number - 31) * 6
	return mini(ArrowHuntLevel.MAX_ARROWS, 110 + ceili(float(level_number - 36) / 6.0))


static func _recipe_for_level(level_index: int) -> int:
	# Generated campaign, daily, and endless levels use cubes only.
	return 0


static func _cube_grid_size(level_number: int) -> int:
	var safe_level := maxi(1, level_number)
	if safe_level <= 5:
		return 4
	if safe_level <= 15:
		return roundi(lerpf(5.0, 6.0, float(safe_level - 6) / 9.0))
	if safe_level <= 30:
		return roundi(lerpf(6.0, 8.0, float(safe_level - 16) / 14.0))
	return mini(10, 8 + int((safe_level - 31) / 15))


static func _build_shape(recipe_index: int, size: int) -> ArrowHuntShape:
	if recipe_index >= 9:
		return FACETED_BUILDER.build_faceted_shape(recipe_index, size)
	var cells: Array[Vector3i] = []
	var n := clampi(size, 2, ArrowHuntShape.MAX_DIMENSION)
	match recipe_index:
		0:
			for x in n:
				for y in n:
					for z in n:
						cells.append(Vector3i(x, y, z))
		1:
			for x in n: cells.append(Vector3i(x, 0, 0))
			for y in range(1, n): cells.append(Vector3i(n - 1, y, 0))
			for z in range(1, n): cells.append(Vector3i(n - 1, n - 1, z))
		2:
			for step in n:
				for y in range(step + 1):
					for z in 3: cells.append(Vector3i(step, y, z))
		3:
			var middle := int(n / 2)
			for x in n:
				for y in n:
					for z in n:
						if x == middle or y == middle or z == middle:
							cells.append(Vector3i(x, y, z))
		4:
			for y in n:
				for z in mini(n, 6): cells.append(Vector3i(0, y, z))
				for z in mini(n, 6): cells.append(Vector3i(n - 1, y, z))
			for x in range(1, n - 1):
				for z in mini(n, 6): cells.append(Vector3i(x, int(n / 2), z))
		5:
			for y in n:
				for z in mini(n, 6):
					cells.append(Vector3i(0, y, z))
					cells.append(Vector3i(n - 1, y, z))
			for x in range(1, n - 1):
				for z in mini(n, 6): cells.append(Vector3i(x, n - 1, z))
		6:
			# Voxel heart: two upper lobes meet at a lower point.
			var rows: Array[Array] = [[2, 3], [1, 2, 3, 4], [0, 1, 2, 3, 4, 5], [0, 1, 4, 5]]
			for y in rows.size():
				for x in rows[y]:
					for z in mini(n, 6): cells.append(Vector3i(x, y, z))
		7:
			# Side-view duck built entirely from rectangular cells.
			for x in range(0, 4):
				for y in range(0, 3):
					for z in mini(n, 6): cells.append(Vector3i(x, y, z))
			for x in range(2, 4):
				for y in range(3, 5):
					for z in mini(n, 6): cells.append(Vector3i(x, y, z))
			for x in range(4, 6): cells.append(Vector3i(x, 3, 0))
		8:
			# Solid cup with an open handle, visible from the side.
			for x in range(0, 3):
				for y in n:
					for z in mini(n, 6): cells.append(Vector3i(x, y, z))
			for cell in [Vector3i(3, 1, 0), Vector3i(4, 1, 0), Vector3i(4, 2, 0), Vector3i(3, 2, 0)]:
				cells.append(cell)
	if recipe_index >= 6 and n < 6:
		cells = _rescale_voxel_cells(cells, n)
	return ArrowHuntShape.new(cells, RECIPE_NAMES[recipe_index])


static func _rescale_voxel_cells(cells: Array[Vector3i], target_size: int) -> Array[Vector3i]:
	if cells.is_empty():
		return cells
	var minimum := cells[0]
	var maximum := cells[0]
	for cell in cells:
		minimum = Vector3i(mini(minimum.x, cell.x), mini(minimum.y, cell.y), mini(minimum.z, cell.z))
		maximum = Vector3i(maxi(maximum.x, cell.x), maxi(maximum.y, cell.y), maxi(maximum.z, cell.z))
	var span := maximum - minimum
	var result: Array[Vector3i] = []
	for cell in cells:
		var mapped := Vector3i(
			roundi(float(cell.x - minimum.x) * float(target_size - 1) / float(maxi(1, span.x))),
			roundi(float(cell.y - minimum.y) * float(target_size - 1) / float(maxi(1, span.y))),
			roundi(float(cell.z - minimum.z) * float(target_size - 1) / float(maxi(1, span.z)))
		)
		if not result.has(mapped):
			result.append(mapped)
	return result


static func _snake_path(cells: Array[Vector2i]) -> Array[Vector2i]:
	var rows: Dictionary = {}
	for cell in cells:
		if not rows.has(cell.y): rows[cell.y] = []
		rows[cell.y].append(cell)
	var row_keys: Array[int] = []
	for key in rows.keys(): row_keys.append(int(key))
	row_keys.sort()
	var result: Array[Vector2i] = []
	var reverse := false
	for row_key in row_keys:
		var row: Array[Vector2i] = []
		for value in rows[row_key]: row.append(value as Vector2i)
		row.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		if reverse: row.reverse()
		for cell in row:
			if result.is_empty() or absi(cell.x - result[-1].x) + absi(cell.y - result[-1].y) == 1:
				result.append(cell)
		reverse = not reverse
	if result.size() != cells.size():
		result = _best_greedy_path(cells)
	return result


static func _best_greedy_path(cells: Array[Vector2i]) -> Array[Vector2i]:
	var ordered := cells.duplicate()
	ordered.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y: return a.y < b.y
		return a.x < b.x
	)
	var steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]
	var best: Array[Vector2i] = []
	for start in ordered:
		for first_step in steps:
			var path: Array[Vector2i] = [start]
			var visited: Dictionary = {start: true}
			var next: Vector2i = start + first_step
			if next not in cells:
				continue
			path.append(next)
			visited[next] = true
			while true:
				var current: Vector2i = path[-1]
				var choices: Array[Dictionary] = []
				for step in steps:
					var neighbor := current + step
					if neighbor in cells and not visited.has(neighbor):
						var onward := 0
						for onward_step in steps:
							var onward_cell := neighbor + onward_step
							if onward_cell in cells and not visited.has(onward_cell):
								onward += 1
						choices.append({"cell": neighbor, "degree": onward, "step": steps.find(step)})
				if choices.is_empty():
					break
				choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
					if a.degree != b.degree: return int(a.degree) < int(b.degree)
					return int(a.step) < int(b.step)
				)
				var chosen: Vector2i = choices[0].cell
				path.append(chosen)
				visited[chosen] = true
			if path.size() > best.size():
				best = path
	return best


static func _longest_row(cells: Array[Vector2i]) -> Array[Vector2i]:
	var rows: Dictionary = {}
	for cell in cells:
		if not rows.has(cell.y): rows[cell.y] = []
		rows[cell.y].append(cell)
	var best: Array[Vector2i] = []
	for row_value in rows.values():
		var row: Array[Vector2i] = []
		for value in row_value: row.append(value as Vector2i)
		row.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		var run: Array[Vector2i] = []
		for cell in row:
			if run.is_empty() or cell.x == run[-1].x + 1:
				run.append(cell)
			else:
				if run.size() > best.size(): best = run.duplicate()
				run = [cell]
		if run.size() > best.size(): best = run.duplicate()
	return best


static func _direction_outward(region: ArrowFaceRegion, cell: Vector2i) -> Vector2i:
	for direction in DIRECTIONS:
		if not region.contains_cell(cell + direction):
			return direction
	return Vector2i.RIGHT


static func _direction_with_clear_sweep(region: ArrowFaceRegion, cell: Vector2i, occupied: Dictionary) -> Vector2i:
	var clear_direction := _clear_sweep_direction(region, cell, occupied)
	return clear_direction if clear_direction != Vector2i.ZERO else _direction_outward(region, cell)


static func _clear_sweep_direction(region: ArrowFaceRegion, cell: Vector2i, occupied: Dictionary) -> Vector2i:
	for direction in DIRECTIONS:
		var cursor := cell + direction
		var clear := true
		while region.contains_cell(cursor):
			if occupied.has(_cell_key(region.region_id, cursor)):
				clear = false
				break
			cursor += direction
		if clear:
			return direction
	return Vector2i.ZERO


static func _surface_capacity(level: ArrowHuntLevel) -> int:
	var total := 0
	for region in level.face_regions:
		total += region.cells_2d.size()
	return total


static func _side_capacity(level: ArrowHuntLevel, normal: Vector3i) -> int:
	var total := 0
	for region in level.face_regions:
		if region.normal == normal:
			total += region.cells_2d.size()
	return total


static func _side_arrow_count(arrows: Array[SurfaceArrow], level: ArrowHuntLevel, normal: Vector3i) -> int:
	var total := 0
	for arrow in arrows:
		var region := _region(level, arrow.region_id)
		if region != null and region.normal == normal:
			total += 1
	return total


static func _region(level: ArrowHuntLevel, region_id: int) -> ArrowFaceRegion:
	for region in level.face_regions:
		if region.region_id == region_id: return region
	return null


static func _cell_key(region_id: int, cell: Vector2i) -> String:
	return "%d:%d:%d" % [region_id, cell.x, cell.y]
