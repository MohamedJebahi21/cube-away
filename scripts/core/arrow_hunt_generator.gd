class_name ArrowHuntGenerator
extends RefCounted
## Deterministic Arrow Hunt level generator with guaranteed solvability.

const FACETED_BUILDER := preload("res://scripts/core/arrow_hunt_faceted_builder.gd")
const RECIPE_NAMES: Array[String] = [
	"cube", "elbow", "staircase", "cross", "bridge", "towers",
	"heart", "duck", "cup",
	"wedge", "pyramid", "triangular_prism", "gem", "hexagonal_prism"
]
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]


static func build_level(level_index: int, seed_value: int = -1) -> ArrowHuntLevel:
	var safe_index := clampi(level_index, 0, 35)
	var recipe_index := _recipe_for_level(safe_index)
	var recipe_size := 3 if safe_index < 3 else mini(6, 3 + int((safe_index - 3) / 3))
	var level_seed := seed_value if seed_value >= 0 else 7919 + safe_index * 104729
	var shape := _build_shape(recipe_index, recipe_size)
	var level := ArrowHuntLevel.new()
	level.level_index = safe_index
	level.seed = level_seed
	level.shape = shape
	level.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
	level.arrows = _generate_arrows(level, _target_count(safe_index), level_seed)
	level.difficulty = measure(level)
	return level


static func build_validation_fixtures() -> Array[ArrowHuntLevel]:
	var fixtures: Array[ArrowHuntLevel] = []
	for recipe_index in 5:
		var shape := _build_shape(recipe_index, 3)
		var level := ArrowHuntLevel.new()
		level.level_index = -1 - recipe_index
		level.seed = 3001 + recipe_index * 97
		level.shape = shape
		level.face_regions = ArrowHuntSurfaceBuilder.extract_regions(shape)
		level.arrows = _generate_arrows(level, mini(48, _surface_capacity(level)), level.seed)
		level.difficulty = measure(level)
		fixtures.append(level)
	return fixtures


static func measure(level: ArrowHuntLevel) -> Dictionary:
	var result := ArrowHuntSolver.solve(level)
	var surface_cells := 0
	var side_counts: Dictionary = {}
	for region in level.face_regions:
		surface_cells += region.cells_2d.size()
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
		"density": float(level.arrows.size()) / float(maxi(1, surface_cells)),
		"region_count": level.face_regions.size(),
		"occupied_sides": side_counts.size(),
		"side_counts": side_counts,
		"arrow_count": level.arrows.size(),
	}


static func _generate_arrows(level: ArrowHuntLevel, requested_count: int, seed_value: int) -> Array[SurfaceArrow]:
	var arrows: Array[SurfaceArrow] = []
	var occupied: Dictionary = {}
	var capacity := _surface_capacity(level)
	var target := mini(ArrowHuntLevel.MAX_ARROWS, mini(requested_count, capacity))
	if target <= 0:
		return arrows
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var sorted_regions := level.face_regions.duplicate()
	sorted_regions.sort_custom(func(a: ArrowFaceRegion, b: ArrowFaceRegion) -> bool:
		if a.cells_2d.size() != b.cells_2d.size():
			return a.cells_2d.size() > b.cells_2d.size()
		return a.region_id < b.region_id
	)
	var chain_budget := mini(target, mini(12, 2 + maxi(0, level.level_index)))
	if level.level_index >= 20:
		# Themed and faceted shapes stay simple and readable.
		# Dependencies come from reverse-order placement.
		chain_budget = 0
	elif level.level_index < 0:
		chain_budget = mini(target, 5)
	if not sorted_regions.is_empty() and chain_budget > 0:
		var chain_region: ArrowFaceRegion = sorted_regions[0]
		var chain_path := _snake_path(chain_region.cells_2d)
		var chain_length := mini(chain_budget, chain_path.size())
		for index in chain_length:
			var cell: Vector2i = chain_path[index]
			var direction := _direction_with_clear_sweep(chain_region, cell, occupied) if index == chain_length - 1 else _direction_outward(chain_region, cell)
			if index + 1 < chain_length:
				var next_cell: Vector2i = chain_path[index + 1]
				direction = next_cell - cell
			var arrow := SurfaceArrow.new(arrows.size(), chain_region.region_id, cell, direction)
			arrows.append(arrow)
			occupied[_cell_key(chain_region.region_id, cell)] = true
	# Make the opening cube visibly wrap all six sides, even at its lowest density.
	if not level.shape.is_faceted and target >= ArrowHuntLevel.FACE_NORMALS.size():
		for normal in ArrowHuntLevel.FACE_NORMALS:
			var side_has_arrow := false
			for existing_arrow in arrows:
				var existing_region := _region(level, existing_arrow.region_id)
				if existing_region != null and existing_region.normal == normal:
					side_has_arrow = true
					break
			if side_has_arrow:
				continue
			for region in sorted_regions:
				if region.normal != normal:
					continue
				var start_index := rng.randi_range(0, maxi(0, region.cells_2d.size() - 1))
				for offset in region.cells_2d.size():
					var cell: Vector2i = region.cells_2d[(start_index + offset) % region.cells_2d.size()]
					if occupied.has(_cell_key(region.region_id, cell)):
						continue
					var arrow := SurfaceArrow.new(arrows.size(), region.region_id, cell, _direction_outward(region, cell))
					arrows.append(arrow)
					occupied[_cell_key(region.region_id, cell)] = true
					side_has_arrow = true
					break
				if side_has_arrow:
					break
	var candidates: Array[Dictionary] = []
	for region in level.face_regions:
		for cell in region.cells_2d:
			if occupied.has(_cell_key(region.region_id, cell)):
				continue
			for direction in DIRECTIONS:
				candidates.append({"region": region, "cell": cell, "direction": direction})
	var trial := ArrowHuntLevel.new()
	trial.shape = level.shape
	trial.face_regions = level.face_regions
	if not candidates.is_empty():
		for i in range(candidates.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: Dictionary = candidates[i]
			candidates[i] = candidates[j]
			candidates[j] = tmp
		if target >= 36 and not level.shape.is_faceted:
			for normal in ArrowHuntLevel.FACE_NORMALS:
				var side_capacity := _side_capacity(level, normal)
				var side_target := 10 if side_capacity >= 10 and target >= 60 else (6 if side_capacity >= 6 else side_capacity)
				while _side_arrow_count(arrows, level, normal) < side_target and arrows.size() < target:
					var added := false
					for candidate in candidates:
						var region := candidate.region as ArrowFaceRegion
						var cell: Vector2i = candidate.cell
						if region.normal != normal or occupied.has(_cell_key(region.region_id, cell)):
							continue
						var arrow := SurfaceArrow.new(arrows.size(), region.region_id, cell, candidate.direction)
						trial.arrows = arrows.duplicate()
						trial.arrows.append(arrow)
						if ArrowHuntGrid.new(trial).is_free(arrow.arrow_id):
							arrows.append(arrow)
							occupied[_cell_key(region.region_id, cell)] = true
							added = true
							break
					if not added:
						break
	for candidate in candidates:
		if arrows.size() >= target:
			break
		var region := candidate.region as ArrowFaceRegion
		var cell: Vector2i = candidate.cell
		var key := _cell_key(region.region_id, cell)
		if occupied.has(key):
			continue
		var arrow := SurfaceArrow.new(arrows.size(), region.region_id, cell, candidate.direction)
		trial.arrows = arrows.duplicate()
		trial.arrows.append(arrow)
		var probe_grid := ArrowHuntGrid.new(trial)
		if probe_grid.is_free(arrow.arrow_id):
			arrows.append(arrow)
			occupied[_cell_key(region.region_id, cell)] = true
	# Never add an arrow that breaks the guaranteed removal order.
	return arrows


static func _target_count(level_index: int) -> int:
	if level_index < 3:
		return 36 + level_index * 6
	if level_index < 5:
		return 16 + (level_index - 3) * 9
	if level_index < 8:
		return 36 + (level_index - 5) * 9
	if level_index < 12:
		return 66 + (level_index - 8) * 7
	if level_index < 16:
		return 96 + (level_index - 12) * 7
	if level_index < 20:
		return 126 + (level_index - 16) * 6
	if level_index < 26:
		return 24 + (level_index - 20) * 4
	return 26 + (level_index - 26) * 3


static func _recipe_for_level(level_index: int) -> int:
	if level_index < 3:
		return 0
	if level_index < 20:
		return mini(5, int((level_index - 3) / 3))
	if level_index < 26:
		return 6 + ((level_index - 20) % 3)
	return 9 + mini(4, int((level_index - 26) / 2))


static func _build_shape(recipe_index: int, size: int) -> ArrowHuntShape:
	if recipe_index >= 9:
		return FACETED_BUILDER.build_faceted_shape(recipe_index, size)
	var cells: Array[Vector3i] = []
	var n := clampi(size, 3, 6)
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
				for z in 2: cells.append(Vector3i(0, y, z))
				for z in 2: cells.append(Vector3i(n - 1, y, z))
			for x in range(1, n - 1):
				for z in 2: cells.append(Vector3i(x, int(n / 2), z))
		5:
			for y in n:
				for z in 2:
					cells.append(Vector3i(0, y, z))
					cells.append(Vector3i(n - 1, y, z))
			for x in range(1, n - 1):
				for z in 2: cells.append(Vector3i(x, n - 1, z))
		6:
			# Voxel heart: two upper lobes meet at a lower point.
			var rows: Array[Array] = [[2, 3], [1, 2, 3, 4], [0, 1, 2, 3, 4, 5], [0, 1, 4, 5]]
			for y in rows.size():
				for x in rows[y]:
					for z in 2: cells.append(Vector3i(x, y, z))
		7:
			# Side-view duck built entirely from rectangular cells.
			for x in range(0, 4):
				for y in range(0, 3):
					for z in 2: cells.append(Vector3i(x, y, z))
			for x in range(2, 4):
				for y in range(3, 5):
					for z in 2: cells.append(Vector3i(x, y, z))
			for x in range(4, 6): cells.append(Vector3i(x, 3, 0))
		8:
			# Solid cup with an open handle, visible from the side.
			for x in range(0, 3):
				for y in range(0, 4):
					for z in 2: cells.append(Vector3i(x, y, z))
			for cell in [Vector3i(3, 1, 0), Vector3i(4, 1, 0), Vector3i(4, 2, 0), Vector3i(3, 2, 0)]:
				cells.append(cell)
	return ArrowHuntShape.new(cells, RECIPE_NAMES[recipe_index])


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
	return _direction_outward(region, cell)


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
