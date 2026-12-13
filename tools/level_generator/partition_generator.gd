extends RefCounted
## Offline level builder for the curated campaign. Development tool only.
## The face partition itself lives in scripts/core/arrow_hunt_partition.gd,
## which the game also uses; this file keeps the offline build_level entry point
## (and its RNG sequence, so baked candidate seeds still reproduce).

const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const CORE := preload("res://scripts/core/arrow_hunt_partition.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const FACE_ATTEMPTS := CORE.FACE_ATTEMPTS
const MIN_COVERAGE := CORE.MIN_COVERAGE


## params: cube_size (default: the campaign size for level_index),
## mean_length (target average cells per arrow, default 4.0),
## depth_bias (0..1, how hard to search for longer dependency chains).
static func build_level(level_index: int, seed_value: int, params: Dictionary = {}) -> ArrowHuntLevel:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var size := int(params.get("cube_size", GEN._cube_grid_size(level_index + 1)))
	var level := ArrowHuntLevel.new()
	level.level_index = level_index
	level.seed = seed_value
	level.shape = GEN._build_shape(0, size)
	level.face_regions = ArrowHuntSurfaceBuilder.extract_regions(level.shape)
	var mean_length := float(params.get("mean_length", 4.0))
	var depth_bias := clampf(float(params.get("depth_bias", 0.0)), 0.0, 1.0)
	var face_cap := ArrowHuntLevel.MAX_ARROWS / maxi(1, level.face_regions.size())
	var lines: Array = []
	for region in level.face_regions:
		var cell_count := region.cells_2d.size()
		var target := clampi(roundi(float(cell_count) * 0.98 / mean_length), 1, face_cap)
		var paths := []
		for _attempt in FACE_ATTEMPTS:
			paths = CORE.face_paths(region, rng, target, face_cap, depth_bias)
			if not paths.is_empty():
				break
		if paths.is_empty():
			return null
		var temp: Array = []
		for path in paths:
			temp.append(LINE_ARROW_SCRIPT.new(0, region.region_id, path))
		var ordered := GEN._order_fallback_paths_for_reverse_solution(temp, region, lines.size())
		if ordered.size() != temp.size():
			return null
		lines.append_array(ordered)
	level.line_arrows = lines
	level.solution_order = GEN._reverse_ids(lines.size())
	level.arrows = GEN._build_surface_arrow_views(lines)
	level.difficulty = GEN.measure(level)
	return level
