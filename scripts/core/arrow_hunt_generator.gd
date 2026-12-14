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
const FACE_MAIN_COVERAGE_TARGET := 0.90
const FACE_FILL_COVERAGE_TARGET := 0.95
const FACE_LAYOUT_RESTARTS := 8
const MAX_PATH_HEAD_CANDIDATES := 8
const MAX_PATH_SEARCH_NODES := 256
const PARTITION_SCRIPT_PATH := "res://scripts/core/arrow_hunt_partition.gd"
const PARTITION_MEAN_LENGTH_MIN := 3.4
const PARTITION_MEAN_LENGTH_MAX := 4.8
const PARTITION_DEPTH_BIAS_MAX := 0.6
## Retries when a face comes out the same as another face of the same cube.
const FACE_REPEAT_RETRIES := 12
const RECIPE_NAMES: Array[String] = [
	"cube", "elbow", "staircase", "cross", "bridge", "towers",
	"heart", "duck", "cup",
	"wedge", "pyramid", "triangular_prism", "gem", "hexagonal_prism"
]
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]

## Campaign levels built this session, by index. Each level depends only on its
## own index and seed, so opening level N no longer builds levels 1..N-1 first.
static var _default_levels: Dictionary = {}
static var _partition_script_cache: GDScript = null
static var _level_pack_script_cache: GDScript = null
const LEVEL_PACK_SCRIPT_PATH := "res://scripts/core/arrow_hunt_level_pack.gd"


## Campaign level `level_index`. Without a seed it comes from the shipped
## campaign pack, so the phone never searches for a level; an explicit seed (or
## an index past the pack, which the game never opens) uses the generator.
static func build_level(level_index: int, seed_value: int = -1) -> ArrowHuntLevel:
	var safe_index := maxi(0, level_index)
	if seed_value >= 0:
		return _build_level_with_seed(safe_index, seed_value)
	if not _default_levels.has(safe_index):
		var level: ArrowHuntLevel = null
		var pack := _level_pack_script()
		if safe_index < pack.level_count(pack.CAMPAIGN_PACK_PATH):
			level = pack.build_level(safe_index, pack.CAMPAIGN_PACK_PATH)
		if level == null:
			level = _build_level_with_seed(safe_index, 7919 + safe_index * 104729, false)
		_default_levels[safe_index] = level
	return _default_levels[safe_index]


## Number of campaign levels the game offers (the shipped pack's size).
static func campaign_level_count() -> int:
	var pack := _level_pack_script()
	return pack.level_count(pack.CAMPAIGN_PACK_PATH)


## Cube size of a campaign level without building it (level map labels).
static func campaign_cube_size(level_index: int) -> int:
	var pack := _level_pack_script()
	var size := int(pack.entry(level_index, pack.CAMPAIGN_PACK_PATH).get("cube_size", 0))
	return size if size > 0 else _cube_grid_size(level_index + 1)


## Today's daily puzzle: entry (day number mod pack size) of the daily pack, so
## consecutive days get different puzzles and the list repeats after 366 days.
static func build_daily_level(utc_date_key: String) -> ArrowHuntLevel:
	var pack := _level_pack_script()
	var count: int = pack.level_count(pack.DAILY_PACK_PATH)
	var day := PLAYER_RECORDS.day_number(utc_date_key)
	if count > 0 and day >= 0:
		var level: ArrowHuntLevel = pack.from_entry(pack.entry(day % count, pack.DAILY_PACK_PATH), 8)
		if level != null:
			return level
	return _build_level_with_seed(8, PLAYER_RECORDS.daily_seed(utc_date_key))


static func _level_pack_script() -> GDScript:
	# Loaded lazily: arrow_hunt_level_pack.gd preloads this script.
	if _level_pack_script_cache == null:
		_level_pack_script_cache = load(LEVEL_PACK_SCRIPT_PATH)
	return _level_pack_script_cache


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
		"wave_count": result.wave_count,
		"chain_depth": int(result.chain_depth),
		"density": float(occupied_cells) / float(maxi(1, surface_cells)),
		"region_count": level.face_regions.size(),
		"occupied_sides": side_counts.size(),
		"side_counts": side_counts,
		"arrow_count": level.arrow_count(),
		"shape_cells": level.shape.cells.size(),
		"measured_difficulty": float(level.arrow_count()) + float(level.shape.cells.size()) * 0.15
			+ float(level.face_regions.size()) * 3.0 + float(result.chain_depth) * 8.0
			+ float(result.wave_count) * 2.0,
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
	var used_face_keys: Dictionary = {}
	for region in regions:
		if line_arrows.size() >= ArrowHuntLevel.MAX_ARROWS:
			break
		var face_cap := mini(ArrowHuntLevel.MAX_ARROWS - line_arrows.size(), ArrowHuntLevel.MAX_ARROWS / maxi(1, regions.size()))
		# Each face gets its own average arrow length so faces of one cube differ.
		var mean_length := rng.randf_range(PARTITION_MEAN_LENGTH_MIN, PARTITION_MEAN_LENGTH_MAX)
		var partition := _partition_script()
		var face_lines: Array = []
		for _retry in FACE_REPEAT_RETRIES:
			face_lines = partition.generate_face(region, rng, line_arrows.size(), face_cap, mean_length, _partition_depth_bias(level.level_index))
			if face_lines.is_empty():
				break
			var key: String = partition.face_key(face_lines)
			if not used_face_keys.has(key):
				used_face_keys[key] = true
				break
		if face_lines.is_empty():
			var target_coverage := FACE_FILL_COVERAGE_TARGET if level.level_index >= 5 else FACE_MAIN_COVERAGE_TARGET
			face_lines = _generate_face_line_arrows(region, rng, line_arrows.size(), ArrowHuntLevel.MAX_ARROWS - line_arrows.size(), target_coverage)
		line_arrows.append_array(face_lines)
	return line_arrows


static func _partition_script() -> GDScript:
	# Loaded lazily: arrow_hunt_partition.gd preloads this script.
	if _partition_script_cache == null:
		_partition_script_cache = load(PARTITION_SCRIPT_PATH)
	return _partition_script_cache


## Later levels search harder for long "this arrow waits for that one" chains.
static func _partition_depth_bias(level_index: int) -> float:
	return clampf(float(level_index) / 60.0, 0.0, PARTITION_DEPTH_BIAS_MAX)


static func _generate_face_line_arrows(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int,
	target_coverage: float
) -> Array:
	var best: Array = []
	var best_score := -INF
	for _attempt in FACE_LAYOUT_RESTARTS:
		var candidate := _generate_face_layout_once(region, rng, first_arrow_id, arrow_limit, target_coverage)
		var candidate_score := _face_layout_score(candidate, region, target_coverage)
		if candidate_score > best_score:
			best = candidate
			best_score = candidate_score
		if _face_layout_is_good_enough(candidate, region, target_coverage):
			return candidate
	if _face_coverage(best, region) >= target_coverage and _face_layout_is_good_enough(best, region, target_coverage):
		return best
	return _generate_tiled_face_fallback(region, rng, first_arrow_id, arrow_limit)


static func _face_coverage(lines: Array, region: ArrowFaceRegion) -> float:
	var occupied: Dictionary = {}
	for line_value in lines:
		var line_arrow: Variant = line_value
		for cell in line_arrow.cells:
			occupied[cell] = true
	return float(occupied.size()) / float(maxi(1, region.cells_2d.size()))


## Deterministic, reverse-safe tiling used only when randomized growth leaves too
## many gaps. Lines are ordered so every newly placed head ray is clear.
static func _generate_tiled_face_fallback(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int
) -> Array:
	var rectangle := _region_rectangle_cells(region)
	if rectangle.is_empty():
		return []
	var bounds: Rect2i = rectangle.bounds
	var size := bounds.size.x
	if bounds.size.y != size or size < 4:
		return []
	if size == 4 or size == 5 or size >= 7:
		return _generate_macro_face_fallback(region, rng, first_arrow_id, arrow_limit, bounds)
	var generated: Array = []
	var row_specs: Array[Dictionary] = []
	var vertical_specs: Array[Dictionary] = []
	var bottom_y := bounds.position.y + 4
	var bottom_height := size - 4
	var left_x := bounds.position.x

	match size:
		4:
			vertical_specs.append({"x": left_x + 3, "y": bounds.position.y, "height": 2, "direction": Vector2i.UP})
			vertical_specs.append({"x": left_x + 3, "y": bounds.position.y + 2, "height": 2, "direction": Vector2i.DOWN})
		5:
			vertical_specs.append({"x": left_x + 3, "y": bounds.position.y, "height": 4, "direction": Vector2i.UP})
			vertical_specs.append({"x": left_x + 4, "y": bounds.position.y, "height": 4, "direction": Vector2i.UP})
			row_specs.append({"y": bounds.position.y + 4, "x": left_x, "chunks": [3, 2], "direction": Vector2i.RIGHT})
		6:
			vertical_specs.append({"x": left_x, "y": bottom_y, "height": 2, "direction": Vector2i.DOWN})
			row_specs.append({"y": bottom_y, "x": left_x + 1, "chunks": [5], "direction": Vector2i.LEFT})
			row_specs.append({"y": bottom_y + 1, "x": left_x + 1, "chunks": [5], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bounds.position.y + 3, "x": left_x + 3, "chunks": [3], "direction": Vector2i.RIGHT})
		7:
			for column in 3:
				vertical_specs.append({"x": left_x + column, "y": bottom_y, "height": 3, "direction": Vector2i.UP if column == 0 else Vector2i.DOWN})
			row_specs.append({"y": bottom_y, "x": left_x + 3, "chunks": [4], "direction": Vector2i.LEFT})
			row_specs.append({"y": bottom_y + 1, "x": left_x + 3, "chunks": [4], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bottom_y + 2, "x": left_x + 3, "chunks": [4], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bounds.position.y + 3, "x": left_x + 3, "chunks": [4], "direction": Vector2i.RIGHT})
		8:
			for column in 3:
				vertical_specs.append({"x": left_x + column, "y": bottom_y, "height": 4, "direction": Vector2i.UP if column == 0 else Vector2i.DOWN})
			row_specs.append({"y": bottom_y, "x": left_x + 3, "chunks": [5], "direction": Vector2i.LEFT})
			row_specs.append({"y": bottom_y + 1, "x": left_x + 3, "chunks": [5], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bottom_y + 2, "x": left_x + 3, "chunks": [3, 2], "direction": Vector2i.LEFT})
			row_specs.append({"y": bottom_y + 3, "x": left_x + 3, "chunks": [5], "direction": Vector2i.RIGHT})
			for column in 2:
				vertical_specs.append({"x": left_x + 6 + column, "y": bounds.position.y, "height": 3, "direction": Vector2i.UP if column == 0 else Vector2i.DOWN})
			row_specs.append({"y": bounds.position.y + 3, "x": left_x + 3, "chunks": [5], "direction": Vector2i.RIGHT})
		9:
			for column in 5:
				vertical_specs.append({"x": left_x + column, "y": bottom_y, "height": 5, "direction": Vector2i.UP if column < 2 else Vector2i.DOWN})
			row_specs.append({"y": bottom_y, "x": left_x + 5, "chunks": [4], "direction": Vector2i.LEFT})
			row_specs.append({"y": bottom_y + 1, "x": left_x + 5, "chunks": [4], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bottom_y + 2, "x": left_x + 5, "chunks": [4], "direction": Vector2i.LEFT})
			row_specs.append({"y": bottom_y + 3, "x": left_x + 5, "chunks": [4], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bottom_y + 4, "x": left_x + 5, "chunks": [4], "direction": Vector2i.LEFT})
			for column in 3:
				vertical_specs.append({"x": left_x + 6 + column, "y": bounds.position.y, "height": 3, "direction": Vector2i.UP if column == 0 else Vector2i.DOWN})
			row_specs.append({"y": bounds.position.y + 3, "x": left_x + 3, "chunks": [6], "direction": Vector2i.RIGHT})
		10:
			for column in 4:
				if column == 3:
					vertical_specs.append({"x": left_x + column, "y": bottom_y, "height": 2, "direction": Vector2i.UP})
					vertical_specs.append({"x": left_x + column, "y": bottom_y + 2, "height": 4, "direction": Vector2i.DOWN})
				else:
					var direction := Vector2i.UP if column == 0 else Vector2i.DOWN
					vertical_specs.append({"x": left_x + column, "y": bottom_y, "height": 6, "direction": direction})
			for row in 6:
				var row_chunks: Array[int] = [6]
				var row_direction := Vector2i.LEFT if row < 2 else Vector2i.RIGHT
				if row == 4 or row == 5:
					row_chunks = [3, 3]
					row_direction = Vector2i.LEFT if row == 4 else Vector2i.RIGHT
				row_specs.append({"y": bottom_y + row, "x": left_x + 4, "chunks": row_chunks, "direction": row_direction})
			row_specs.append({"y": bounds.position.y, "x": left_x + 3, "chunks": [4, 3], "direction": Vector2i.LEFT})
			row_specs.append({"y": bounds.position.y + 1, "x": left_x + 3, "chunks": [7], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bounds.position.y + 2, "x": left_x + 3, "chunks": [7], "direction": Vector2i.RIGHT})
			row_specs.append({"y": bounds.position.y + 3, "x": left_x + 3, "chunks": [7], "direction": Vector2i.RIGHT})
		_:
			return []

	# Start with the lower face so upward exits have a clear ray. Horizontal
	# bottom paths avoid columns reserved for the vertical paths in their band.
	for spec in row_specs:
		if int(spec.y) < bottom_y:
			continue
		var bottom_chunks: Array[int] = []
		for chunk in spec.chunks:
			bottom_chunks.append(int(chunk))
		_add_fallback_row(generated, region.region_id, first_arrow_id, int(spec.y), int(spec.x), bottom_chunks, spec.direction)
	for spec in vertical_specs:
		if int(spec.y) < bottom_y:
			continue
		_add_fallback_vertical(generated, region.region_id, first_arrow_id, int(spec.x), int(spec.y), int(spec.height), spec.direction)

	if size >= 6 and size <= 9:
		_add_two_turn_macro(generated, region.region_id, first_arrow_id, Vector2i(left_x + 3, bounds.position.y), size)
		_add_three_turn_macro(generated, region.region_id, first_arrow_id, Vector2i(left_x, bounds.position.y))

	# Top-right pieces are queued before the turn templates. Their rays may pass
	# through those later templates, which leave first in the known reverse order.
	for spec in row_specs:
		if int(spec.y) >= bottom_y:
			continue
		var top_chunks: Array[int] = []
		for chunk in spec.chunks:
			top_chunks.append(int(chunk))
		_add_fallback_row(generated, region.region_id, first_arrow_id, int(spec.y), int(spec.x), top_chunks, spec.direction)
	for spec in vertical_specs:
		if int(spec.y) >= bottom_y:
			continue
		_add_fallback_vertical(generated, region.region_id, first_arrow_id, int(spec.x), int(spec.y), int(spec.height), spec.direction)

	if size < 6 or size > 9:
		_add_three_turn_macro(generated, region.region_id, first_arrow_id, Vector2i(left_x, bounds.position.y))

	if generated.size() > arrow_limit:
		return []
	return _finish_fallback_paths(generated, region, rng, first_arrow_id, arrow_limit, bounds)


static func _generate_macro_face_fallback(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int,
	bounds: Rect2i
) -> Array:
	var generated: Array = []
	var origin := bounds.position
	var size := bounds.size.x
	match size:
		4:
			_add_fallback_path(generated, region.region_id, first_arrow_id, origin, [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
				Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3),
			])
			_add_fallback_path(generated, region.region_id, first_arrow_id, origin, [
				Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2),
			])
			_add_fallback_path(generated, region.region_id, first_arrow_id, origin, [
				Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3),
			])
			_add_fallback_path(generated, region.region_id, first_arrow_id, origin, [
				Vector2i(0, 2), Vector2i(1, 2),
			])
		5:
			_add_fallback_path(generated, region.region_id, first_arrow_id, origin, [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2),
				Vector2i(2, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
			])
			var split_column := rng.randi_range(0, 1)
			for column in 2:
				var chunks: Array[int] = [4]
				if column == split_column:
					chunks = [2, 2]
				_add_fallback_vertical_chunks(
					generated, region.region_id, first_arrow_id,
					origin.x + column, origin.y + 1, chunks, Vector2i.DOWN
				)
			for column in 2:
				_add_fallback_vertical(generated, region.region_id, first_arrow_id, origin.x + 3 + column, origin.y, 4, Vector2i.UP)
		7:
			_add_three_turn_macro(generated, region.region_id, first_arrow_id, origin)
			_add_one_turn_macro(generated, region.region_id, first_arrow_id, origin + Vector2i(3, 0))
			for row in 3:
				_add_fallback_row(generated, region.region_id, first_arrow_id, origin.y + 4 + row, origin.x, [4], Vector2i.LEFT)
			_add_two_turn_3x3_macro(generated, region.region_id, first_arrow_id, origin + Vector2i(4, 4))
		8:
			_add_three_turn_macro(generated, region.region_id, first_arrow_id, origin)
			_add_one_turn_macro(generated, region.region_id, first_arrow_id, origin + Vector2i(3, 0))
			_add_fallback_vertical(generated, region.region_id, first_arrow_id, origin.x + 7, origin.y, 4, Vector2i.UP)
			for row in 4:
				_add_fallback_row(generated, region.region_id, first_arrow_id, origin.y + 4 + row, origin.x, [5], Vector2i.LEFT)
			_add_two_turn_3x3_macro(generated, region.region_id, first_arrow_id, origin + Vector2i(5, 5))
			_add_fallback_row(generated, region.region_id, first_arrow_id, origin.y + 4, origin.x + 5, [3], Vector2i.RIGHT)
		9:
			_add_three_turn_macro(generated, region.region_id, first_arrow_id, origin)
			_add_one_turn_macro(generated, region.region_id, first_arrow_id, origin + Vector2i(3, 0))
			for column in 2:
				_add_fallback_vertical(generated, region.region_id, first_arrow_id, origin.x + 7 + column, origin.y, 4, Vector2i.UP)
			for column in 4:
				var chunks: Array[int] = [5]
				if column == 2 or column == 3:
					chunks = [2, 3]
				var direction := Vector2i.UP if column == 1 or column == 2 else Vector2i.DOWN
				_add_fallback_vertical_chunks(
					generated, region.region_id, first_arrow_id,
					origin.x + column, origin.y + 4, chunks, direction
				)
			_add_two_turn_5x5_macro(generated, region.region_id, first_arrow_id, origin + Vector2i(4, 4))
		10:
			_generate_size_ten_straight_fallback(generated, region.region_id, first_arrow_id, origin, rng)
		_:
			return []
	if generated.size() > arrow_limit:
		return []
	return _finish_fallback_paths(generated, region, rng, first_arrow_id, arrow_limit, bounds)


static func _generate_size_ten_straight_fallback(
	generated: Array,
	region_id: int,
	first_arrow_id: int,
	origin: Vector2i,
	rng: RandomNumberGenerator
) -> void:
	var split_columns: Array[int] = [0, 1, 2, 3]
	_shuffle_ints(split_columns, rng)
	var bent_start_row := rng.randi_range(0, 1)
	var other_row := bent_start_row + 1
	for row in 3:
		if row == bent_start_row:
			_add_fallback_path(generated, region_id, first_arrow_id, origin, [
				Vector2i(0, row), Vector2i(1, row), Vector2i(2, row), Vector2i(2, row + 1),
			])
			_add_fallback_row(generated, region_id, first_arrow_id, origin.y + row, origin.x + 5, [2], Vector2i.RIGHT)
		elif row == other_row:
			_add_fallback_row(generated, region_id, first_arrow_id, origin.y + row, origin.x, [2], Vector2i.RIGHT)
			_add_fallback_row(generated, region_id, first_arrow_id, origin.y + row, origin.x + 3, [4], Vector2i.RIGHT)
		else:
			_add_fallback_row(generated, region_id, first_arrow_id, origin.y + row, origin.x, [7], Vector2i.RIGHT)
	for column in 3:
		_add_fallback_vertical(generated, region_id, first_arrow_id, origin.x + 7 + column, origin.y, 3, Vector2i.UP)
	for column in 4:
		var chunks: Array[int] = [7]
		if column == split_columns[0]:
			chunks = [3, 4]
		_add_fallback_vertical_chunks(
			generated, region_id, first_arrow_id, origin.x + column, origin.y + 3, chunks, Vector2i.DOWN
		)
	for row in 7:
		_add_fallback_row(generated, region_id, first_arrow_id, origin.y + 3 + row, origin.x + 4, [6], Vector2i.LEFT)


static func _finish_fallback_paths(
	paths: Array,
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int,
	bounds: Rect2i
) -> Array:
	if paths.size() > arrow_limit:
		return []
	var size := bounds.size.x
	var rotations := rng.randi_range(0, 3)
	var mirror_x := rng.randi_range(0, 1) == 1
	var mirror_y := rng.randi_range(0, 1) == 1
	for line_value in paths:
		var line_arrow: Variant = line_value
		var reflected: Array[Vector2i] = []
		for cell in line_arrow.cells:
			var local: Vector2i = cell - bounds.position
			for _turn in rotations:
				local = Vector2i(size - 1 - local.y, local.x)
			if mirror_x:
				local.x = size - 1 - local.x
			if mirror_y:
				local.y = size - 1 - local.y
			reflected.append(bounds.position + local)
		line_arrow.cells = reflected
	return _order_fallback_paths_for_reverse_solution(paths, region, first_arrow_id)


static func _add_one_turn_macro(generated: Array, region_id: int, first_arrow_id: int, origin: Vector2i) -> void:
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [
		Vector2i(0, 3), Vector2i(0, 2), Vector2i(0, 1), Vector2i(0, 0),
		Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	])
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [
		Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(3, 2),
	])
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [
		Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3),
	])
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [Vector2i(1, 2), Vector2i(2, 2)])


static func _add_two_turn_3x3_macro(generated: Array, region_id: int, first_arrow_id: int, origin: Vector2i) -> void:
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2),
	])
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [Vector2i(0, 1), Vector2i(0, 2)])
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [Vector2i(2, 0), Vector2i(2, 1)])


static func _add_two_turn_5x5_macro(generated: Array, region_id: int, first_arrow_id: int, origin: Vector2i) -> void:
	_add_fallback_path(generated, region_id, first_arrow_id, origin, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2),
		Vector2i(2, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
	])
	_add_fallback_vertical(generated, region_id, first_arrow_id, origin.x, origin.y + 1, 4, Vector2i.DOWN)
	_add_fallback_vertical(generated, region_id, first_arrow_id, origin.x + 1, origin.y + 1, 4, Vector2i.DOWN)
	_add_fallback_vertical(generated, region_id, first_arrow_id, origin.x + 3, origin.y, 4, Vector2i.UP)
	_add_fallback_vertical(generated, region_id, first_arrow_id, origin.x + 4, origin.y, 4, Vector2i.UP)


static func _add_fallback_vertical_chunks(
	generated: Array,
	region_id: int,
	first_arrow_id: int,
	x: int,
	y: int,
	chunks: Array[int],
	direction: Vector2i
) -> void:
	if direction == Vector2i.DOWN:
		var cursor := y
		for length in chunks:
			var path: Array[Vector2i] = []
			for step in length:
				path.append(Vector2i(x, cursor + step))
			generated.append(LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region_id, path))
			cursor += length
		return
	var total_height := 0
	for length in chunks:
		total_height += length
	var cursor := y + total_height
	for chunk_index in range(chunks.size() - 1, -1, -1):
		var length := chunks[chunk_index]
		cursor -= length
		_add_fallback_vertical(generated, region_id, first_arrow_id, x, cursor, length, Vector2i.UP)


## A path must be placed before any line occupying its head ray. Topologically
## sorting those constraints keeps the documented reverse-ID solution valid
## even when the fallback tiling contains intersecting exit rays.
static func _order_fallback_paths_for_reverse_solution(
	paths: Array,
	region: ArrowFaceRegion,
	first_arrow_id: int
) -> Array:
	var outgoing: Array[Array] = []
	var incoming_count: Array[int] = []
	for _index in paths.size():
		outgoing.append([])
		incoming_count.append(0)
	for source_index in paths.size():
		var source: Variant = paths[source_index]
		for blocker_index in paths.size():
			if source_index == blocker_index:
				continue
			var blocker: Variant = paths[blocker_index]
			if not _fallback_ray_intersects_path(source, blocker, region):
				continue
			outgoing[source_index].append(blocker_index)
			incoming_count[blocker_index] += 1

	var ready: Array[int] = []
	for index in incoming_count.size():
		if incoming_count[index] == 0:
			ready.append(index)
	var ordered: Array = []
	while not ready.is_empty():
		ready.sort()
		var source_index: int = ready.pop_front()
		ordered.append(paths[source_index])
		for blocker_index in outgoing[source_index]:
			incoming_count[blocker_index] -= 1
			if incoming_count[blocker_index] == 0:
				ready.append(blocker_index)
	if ordered.size() != paths.size():
		return []

	var result: Array = []
	for path_value in ordered:
		var path_arrow: Variant = path_value
		result.append(LINE_ARROW_SCRIPT.new(first_arrow_id + result.size(), region.region_id, path_arrow.cells.duplicate()))
	return result


static func _fallback_ray_intersects_path(source: Variant, blocker: Variant, region: ArrowFaceRegion) -> bool:
	var cursor: Vector2i = source.head_cell() + source.exit_direction()
	var blocker_cells: Dictionary = {}
	for cell in blocker.cells:
		blocker_cells[cell] = true
	while region.contains_cell(cursor):
		if blocker_cells.has(cursor):
			return true
		cursor += source.exit_direction()
	return false


static func _add_three_turn_macro(generated: Array, region_id: int, first_arrow_id: int, origin: Vector2i) -> void:
	var long_path: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1),
		Vector2i(2, 2), Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 3),
	]
	var short_path_a: Array[Vector2i] = [Vector2i(1, 1), Vector2i(0, 1)]
	var short_path_b: Array[Vector2i] = [Vector2i(2, 3), Vector2i(1, 3)]
	_add_fallback_path(generated, region_id, first_arrow_id, origin, long_path)
	_add_fallback_path(generated, region_id, first_arrow_id, origin, short_path_a)
	_add_fallback_path(generated, region_id, first_arrow_id, origin, short_path_b)


static func _add_two_turn_macro(generated: Array, region_id: int, first_arrow_id: int, origin: Vector2i, size: int) -> void:
	if size == 7:
		var long_path_7: Array[Vector2i] = [
			Vector2i(2, 0), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2),
			Vector2i(2, 2), Vector2i(1, 2), Vector2i(0, 2),
		]
		var medium_path_7: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)]
		var short_path_7: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 2)]
		_add_fallback_path(generated, region_id, first_arrow_id, origin, long_path_7)
		_add_fallback_path(generated, region_id, first_arrow_id, origin, medium_path_7)
		_add_fallback_path(generated, region_id, first_arrow_id, origin, short_path_7)
		return
	var long_path: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2),
		Vector2i(1, 2), Vector2i(0, 2),
	]
	var short_path: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]
	_add_fallback_path(generated, region_id, first_arrow_id, origin, long_path)
	_add_fallback_path(generated, region_id, first_arrow_id, origin, short_path)


static func _add_fallback_path(generated: Array, region_id: int, first_arrow_id: int, origin: Vector2i, offsets: Array[Vector2i]) -> void:
	var path: Array[Vector2i] = []
	for cell in offsets:
		path.append(origin + cell)
	generated.append(LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region_id, path))


static func _add_fallback_row(generated: Array, region_id: int, first_arrow_id: int, y: int, x: int, chunks: Array[int], direction: Vector2i) -> void:
	var lengths: Array[int] = []
	lengths.append_array(chunks)
	var total := 0
	for length in lengths:
		total += length
	if direction == Vector2i.LEFT:
		lengths.reverse()
	var cursor: int = x if direction == Vector2i.RIGHT else x + total
	for length in lengths:
		var path: Array[Vector2i] = []
		for step in length:
			var cell_x: int = cursor + step if direction == Vector2i.RIGHT else cursor - 1 - step
			path.append(Vector2i(cell_x, y))
		generated.append(LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region_id, path))
		cursor += length if direction == Vector2i.RIGHT else -length


static func _add_fallback_vertical(generated: Array, region_id: int, first_arrow_id: int, x: int, y: int, height: int, direction: Vector2i) -> void:
	var path: Array[Vector2i] = []
	for step in height:
		var cell_y: int = y + step if direction == Vector2i.DOWN else y + height - 1 - step
		path.append(Vector2i(x, cell_y))
	generated.append(LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region_id, path))


static func _generate_face_layout_once(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	arrow_limit: int,
	target_coverage: float
) -> Array:
	var generated: Array = []
	var occupied: Dictionary = {}
	var direction_counts: Dictionary = {}
	var length_counts: Array[int] = [0, 0, 0]
	for direction in DIRECTIONS:
		direction_counts[direction] = 0
	var main_target_occupied := ceili(float(region.cells_2d.size()) * FACE_MAIN_COVERAGE_TARGET)
	var fill_target_occupied := ceili(float(region.cells_2d.size()) * target_coverage)
	var occupied_count := 0
	while occupied_count < main_target_occupied and generated.size() < arrow_limit:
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
	while occupied_count < fill_target_occupied and generated.size() < arrow_limit:
		var path := _try_short_face_path(region, occupied, direction_counts, rng)
		if path.is_empty():
			break
		var line_arrow: LineArrow = LINE_ARROW_SCRIPT.new(first_arrow_id + generated.size(), region.region_id, path)
		generated.append(line_arrow)
		occupied_count += _occupy_path(path, occupied)
		direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
		length_counts[_line_length_category(line_arrow.cells.size())] += 1
	return generated


static func _face_layout_score(lines: Array, region: ArrowFaceRegion, target_coverage: float) -> float:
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
	var score := float(occupied_cells) * 1000.0
	var meets_coverage := occupied_cells >= ceili(float(region.cells_2d.size()) * target_coverage)
	var direction_balanced := line_count != 5
	if line_count > 0:
		var maximum_direction_count := 0
		for count in direction_counts.values():
			maximum_direction_count = maxi(maximum_direction_count, int(count))
		direction_balanced = direction_balanced and float(maximum_direction_count) / float(line_count) <= 0.35
		var expected := [0.4, 0.4, 0.2]
		for category in 3:
			var fraction := float(length_counts[category]) / float(line_count)
			score -= absf(fraction - expected[category]) * 10.0
	if meets_coverage and direction_balanced:
		score += 10000.0
	elif direction_balanced:
		score += 5000.0
	elif meets_coverage:
		score += 2500.0
	return score


static func _face_layout_is_good_enough(lines: Array, region: ArrowFaceRegion, target_coverage: float) -> bool:
	var occupied_cells := 0
	var direction_counts: Dictionary = {}
	var length_counts := [0, 0, 0]
	for line_value in lines:
		var line_arrow: Variant = line_value
		occupied_cells += line_arrow.cells.size()
		direction_counts[line_arrow.exit_direction()] = int(direction_counts.get(line_arrow.exit_direction(), 0)) + 1
		var length: int = line_arrow.cells.size()
		length_counts[0 if length <= 3 else (1 if length <= 6 else 2)] += 1
	if occupied_cells < ceili(float(region.cells_2d.size()) * target_coverage) or lines.size() == 5:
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
	if _path_turn_count(path) > 3 \
		or _has_long_same_way_turn_run(path) \
		or _head_ends_inside_prior_bounds(path) \
		or _has_tight_u_turn(path) \
		or _has_serpentine_parallel_legs(path):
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


static func _has_long_same_way_turn_run(path: Array[Vector2i]) -> bool:
	var previous_turn := 0
	var consecutive_same_way_turns := 0
	for index in range(2, path.size()):
		var previous_step := path[index - 1] - path[index - 2]
		var current_step := path[index] - path[index - 1]
		var cross := previous_step.x * current_step.y - previous_step.y * current_step.x
		if cross == 0:
			continue
		if cross == previous_turn:
			consecutive_same_way_turns += 1
		else:
			previous_turn = cross
			consecutive_same_way_turns = 1
		if consecutive_same_way_turns > 2:
			return true
	return false


static func _head_ends_inside_prior_bounds(path: Array[Vector2i]) -> bool:
	if path.size() < 3:
		return false
	var minimum: Vector2i = path[0]
	var maximum: Vector2i = path[0]
	for index in range(path.size() - 1):
		var cell: Vector2i = path[index]
		minimum = Vector2i(mini(minimum.x, cell.x), mini(minimum.y, cell.y))
		maximum = Vector2i(maxi(maximum.x, cell.x), maxi(maximum.y, cell.y))
	var head: Vector2i = path.back()
	return head.x >= minimum.x and head.x <= maximum.x and head.y >= minimum.y and head.y <= maximum.y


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
