class_name LevelMetrics
extends RefCounted
## Deterministic, rules-derived measurements used to evaluate campaign recipes.
## These values describe puzzle structure; they are not a substitute for playtests.


static func analyze(level: LevelDefinition) -> Dictionary:
	var grid := PuzzleGrid.new(level)
	var cells := grid.remaining_cells_sorted()
	var widths: Array[int] = []
	var remaining := PuzzleGrid.new(level)

	while remaining.remaining_count() > 0:
		var ready: Array[Vector3i] = []
		for cell in remaining.remaining_cells_sorted():
			if remaining.is_exit_clear(cell):
				ready.append(cell)
		if ready.is_empty():
			break
		widths.append(ready.size())
		for cell in ready:
			remaining.try_remove(cell)

	var direction_counts: Dictionary = {}
	var dependent_counts: Dictionary = {}
	var blocked_constraints := 0
	var possible_ray_cells := 0
	var surface_faces := 0
	var layers: Dictionary = {}
	var interior_voids := 0

	for cube in level.cubes:
		layers[cube.cell.y] = true
		direction_counts[cube.exit_dir] = int(direction_counts.get(cube.exit_dir, 0)) + 1
		var step := Directions.vector(cube.exit_dir)
		var probe := cube.cell + step
		while grid.is_in_bounds(probe):
			possible_ray_cells += 1
			if grid.is_occupied(probe):
				blocked_constraints += 1
				dependent_counts[probe] = int(dependent_counts.get(probe, 0)) + 1
			probe += step

		surface_faces += 6
		for direction in Directions.ALL:
			if grid.is_occupied(cube.cell + Directions.vector(direction)):
				surface_faces -= 1

	var dimensions := level.bounds_max - level.bounds_min + Vector3i.ONE
	if dimensions.x > 2 and dimensions.y > 2 and dimensions.z > 2:
		for y in range(level.bounds_min.y + 1, level.bounds_max.y):
			for z in range(level.bounds_min.z + 1, level.bounds_max.z):
				for x in range(level.bounds_min.x + 1, level.bounds_max.x):
					if not grid.is_occupied(Vector3i(x, y, z)):
						interior_voids += 1

	var max_fanout := 0
	var branching_blockers := 0
	for value in dependent_counts.values():
		var fanout := int(value)
		max_fanout = maxi(max_fanout, fanout)
		if fanout > 1:
			branching_blockers += 1

	var initial_choices := widths[0] if not widths.is_empty() else 0
	var dependency_depth := maxi(0, widths.size() - 1)
	var lower_bound_order_bits := 0.0
	for width in widths:
		lower_bound_order_bits += _log2_factorial(width)

	return {
		"cube_count": cells.size(),
		"initial_choices": initial_choices,
		"initial_choice_ratio": float(initial_choices) / float(maxi(1, cells.size())),
		"dependency_depth": dependency_depth,
		"removal_wave_widths": widths,
		"blocked_constraints": blocked_constraints,
		"blocked_constraint_density": float(blocked_constraints) / float(maxi(1, possible_ray_cells)),
		"axis_directions_used": direction_counts.size(),
		"max_blocker_fanout": max_fanout,
		"branching_blockers": branching_blockers,
		"surface_faces": surface_faces,
		"interior_voids": interior_voids,
		"layer_count": layers.size(),
		"solution_order_lower_bound_bits": lower_bound_order_bits,
		"solvable": remaining.remaining_count() == 0,
	}


static func difficulty_score(stats: Dictionary) -> float:
	## A transparent structural index, not a player-derived difficulty rating.
	## Depth and scarce starts matter most; path constraints, branching, and the
	## number of horizontal directions add smaller contributions.
	var depth := clampf(float(stats.get("dependency_depth", 0)) / 8.0, 0.0, 1.0)
	var choice_ratio := clampf(float(stats.get("initial_choice_ratio", 1.0)), 0.0, 1.0)
	var choice_scarcity := 1.0 - sqrt(choice_ratio)
	var constraint_density := clampf(float(stats.get("blocked_constraint_density", 0.0)), 0.0, 1.0)
	var direction_variety := clampf(float(stats.get("axis_directions_used", 0)) / 4.0, 0.0, 1.0)
	var count := maxf(1.0, float(stats.get("cube_count", 1)))
	var branching_density := clampf(float(stats.get("branching_blockers", 0)) / count, 0.0, 1.0)
	return (
		depth * 0.40
		+ choice_scarcity * 0.25
		+ constraint_density * 0.15
		+ direction_variety * 0.10
		+ branching_density * 0.10
	)


static func difficulty_label(score: float) -> String:
	if score < 0.50:
		return "Very Easy"
	if score < 0.59:
		return "Easy"
	if score < 0.69:
		return "Medium"
	if score < 0.79:
		return "Hard"
	return "Expert"


static func _log2_factorial(value: int) -> float:
	var total := 0.0
	for item in range(2, value + 1):
		total += log(float(item)) / log(2.0)
	return total
