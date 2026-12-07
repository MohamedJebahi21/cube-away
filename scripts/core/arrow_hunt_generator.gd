class_name ArrowHuntGenerator
extends RefCounted
## Deterministic Arrow Hunt level generator with guaranteed solvability.

const FACETED_BUILDER := preload("res://scripts/core/arrow_hunt_faceted_builder.gd")
const ARROW_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const SOLVER_SCRIPT := preload("res://scripts/core/arrow_hunt_solver.gd")
const PLAYER_RECORDS := preload("res://scripts/core/player_records.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const LINE_MIN_LENGTH := 2
const LINE_MAX_LENGTH := 10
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


static func _build_level_with_seed(safe_index: int, seed_value: int, apply_special_types: bool = true) -> ArrowHuntLevel:
	var recipe_index := _recipe_for_level(safe_index)
	var recipe_size := 3 if safe_index < 3 else mini(6, 3 + int((safe_index - 3) / 3))
	if safe_index >= 36:
		recipe_size = 12 + mini(6, int((safe_index - 36) / 50))
	var level_seed := seed_value
	var shape := _build_phone_friendly_shape(recipe_index, recipe_size)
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
	for recipe_index in 5:
		var shape := _build_shape(recipe_index, 3)
		var level := ArrowHuntLevel.new()
		level.level_index = -1 - recipe_index
		level.seed = 3001 + recipe_index * 97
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
	for region in level.face_regions:
		var occupied: Dictionary = {}
		var target_coverage := ceili(float(region.cells_2d.size()) * 0.90)
		var attempts_without_progress := 0
		while occupied.size() < target_coverage and attempts_without_progress < 24:
			var candidate := _grow_random_line(region, occupied, rng)
			if candidate.size() < LINE_MIN_LENGTH:
				attempts_without_progress += 1
				continue
			var line_arrow: Variant = LINE_ARROW_SCRIPT.new(line_arrows.size(), region.region_id, candidate)
			line_arrows.append(line_arrow)
			for cell in candidate:
				occupied[cell] = true
			attempts_without_progress = 0
		# Keep a minimum of one complete line if a very small faceted region is
		# encountered; regular cube faces always exceed the 90% threshold.
	return line_arrows


static func _grow_random_line(region: ArrowFaceRegion, occupied: Dictionary, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var starts: Array[Vector2i] = []
	for cell in region.cells_2d:
		if not occupied.has(cell):
			starts.append(cell)
	if starts.size() < LINE_MIN_LENGTH:
		return []
	for index in range(starts.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var swap_cell := starts[index]
		starts[index] = starts[swap_index]
		starts[swap_index] = swap_cell
	var best: Array[Vector2i] = []
	var start_limit := mini(18, starts.size())
	for start_index in start_limit:
		for walk in 3:
			var path: Array[Vector2i] = [starts[start_index]]
			var used: Dictionary = {starts[start_index]: true}
			while path.size() < LINE_MAX_LENGTH:
				var options: Array[Vector2i] = []
				var directions: Array[Vector2i] = DIRECTIONS.duplicate()
				for direction_index in range(directions.size() - 1, 0, -1):
					var direction_swap := rng.randi_range(0, direction_index)
					var direction_value := directions[direction_index]
					directions[direction_index] = directions[direction_swap]
					directions[direction_swap] = direction_value
				for direction in directions:
					var next_cell: Vector2i = path.back() + direction
					if region.contains_cell(next_cell) and not occupied.has(next_cell) and not used.has(next_cell):
						options.append(next_cell)
				if options.is_empty():
					break
				path.append(options[rng.randi_range(0, options.size() - 1)])
				used[path.back()] = true
				if path.size() >= LINE_MIN_LENGTH and _line_exit_is_clear(path, occupied, region) and path.size() > best.size():
					best = path.duplicate()
	return best


static func _line_exit_is_clear(path: Array[Vector2i], occupied: Dictionary, region: ArrowFaceRegion) -> bool:
	if path.size() < LINE_MIN_LENGTH:
		return false
	var direction: Vector2i = path.back() - path[path.size() - 2]
	var cursor: Vector2i = path.back() + direction
	while region.contains_cell(cursor):
		if occupied.has(cursor) or path.has(cursor):
			return false
		cursor += direction
	return true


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
	if level_index < 3:
		return 0
	if level_index < 20:
		return mini(5, int((level_index - 3) / 3))
	if level_index < 26:
		return 6 + ((level_index - 20) % 3)
	if level_index < 36:
		return 9 + mini(4, int((level_index - 26) / 2))
	return 9


static func _build_shape(recipe_index: int, size: int) -> ArrowHuntShape:
	if recipe_index >= 9:
		return FACETED_BUILDER.build_faceted_shape(recipe_index, size)
	var cells: Array[Vector3i] = []
	var n := clampi(size, 2, 6)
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
