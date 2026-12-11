extends RefCounted
## Offline face generator for the curated campaign. Development tool only;
## never loaded by the game at runtime.
##
## The runtime generator grows arrows in reverse removal order. On faces larger
## than about 6x6 it usually cannot reach 95% coverage that way and falls back to
## a fixed tiling, so big faces repeat (see docs/LEVEL_DIFFICULTY_MODEL.md).
##
## This generator instead:
##   1. partitions the face into random line paths that obey the game's own
##      path-shape rules (2-9 cells, at most 3 turns, no spirals or U-turns),
##   2. picks a head end for every path so the "ray blocks" graph has no cycle
##      (a path whose exit ray crosses another path must wait for it),
##   3. optionally flips heads to lengthen the longest dependency chain,
##   4. orders arrow IDs topologically, so the existing reverse-ID solution and
##      the existing solver both apply unchanged.
## Every level it returns is solvable by construction and is re-checked by the
## solver in candidate_rules.gd.

const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
const FACE_ATTEMPTS := 60
const MIN_COVERAGE := 0.95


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
			paths = _face_paths(region, rng, target, face_cap, depth_bias)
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


## One attempt at a face. Returns oriented paths (tail first, head last) or [].
static func _face_paths(region: ArrowFaceRegion, rng: RandomNumberGenerator, target: int, cap: int, depth_bias: float) -> Array:
	var paths := _partition(region, rng, target, cap)
	if paths.is_empty():
		return []
	var options: Array = []
	for path in paths:
		var choices: Array = []
		var reversed: Array[Vector2i] = path.duplicate()
		reversed.reverse()
		for candidate in [path, reversed]:
			var typed: Array[Vector2i] = candidate
			if GEN._path_shape_is_valid(typed) and not _ray_hits_self(typed, region):
				choices.append(typed)
		if choices.is_empty():
			return []
		options.append(choices)
	var pick: Array[int] = []
	for choices in options:
		pick.append(rng.randi_range(0, choices.size() - 1))
	# Remove cycles by flipping heads of paths left over after a topological sort.
	var leftovers := _cyclic_nodes(region, options, pick)
	var guard := 0
	while not leftovers.is_empty() and guard < 400:
		guard += 1
		var flippable: Array[int] = []
		for index in leftovers:
			if options[index].size() > 1:
				flippable.append(index)
		if flippable.is_empty():
			return []
		var flip := flippable[rng.randi_range(0, flippable.size() - 1)]
		pick[flip] = 1 - pick[flip]
		leftovers = _cyclic_nodes(region, options, pick)
	if not leftovers.is_empty():
		return []
	# Optional hill climb towards longer dependency chains.
	var steps := roundi(depth_bias * 120.0)
	if steps > 0:
		var depth := _chain_depth(region, options, pick)
		for _step in steps:
			var index := rng.randi_range(0, pick.size() - 1)
			if options[index].size() < 2:
				continue
			pick[index] = 1 - pick[index]
			var new_depth := _chain_depth(region, options, pick)
			if new_depth < 0 or new_depth < depth:
				pick[index] = 1 - pick[index]
			else:
				depth = new_depth
	var result: Array = []
	for index in pick.size():
		result.append(options[index][pick[index]])
	return result


## Random partition of the face into valid-shaped paths.
static func _partition(region: ArrowFaceRegion, rng: RandomNumberGenerator, target: int, cap: int) -> Array:
	var free: Dictionary = {}
	for cell in region.cells_2d:
		free[cell] = true
	var cell_count := region.cells_2d.size()
	var mean := float(cell_count) * 0.98 / float(maxi(1, target))
	var paths: Array = []
	while not free.is_empty():
		var start := _pick_seed(free, rng)
		free.erase(start)
		var want := clampi(roundi(rng.randfn(mean, 1.5)), 2, LineArrow.MAX_LENGTH)
		var path: Array[Vector2i] = [start]
		while path.size() < want:
			var at_end := rng.randf() < 0.75
			if not _extend(path, free, rng, at_end) and not _extend(path, free, rng, not at_end):
				break
		paths.append(path)
	# Attach single cells to a neighbouring path end; otherwise leave a gap.
	var kept: Array = []
	var singles: Array = []
	for path in paths:
		if path.size() >= 2:
			kept.append(path)
		else:
			singles.append(path[0])
	for cell in singles:
		_attach_single(kept, cell)
	# Merge neighbouring paths end to end until the arrow budget is met.
	while kept.size() > target:
		if not _merge_one(kept, rng):
			break
	if kept.size() > cap:
		return []
	var covered := 0
	for path in kept:
		covered += path.size()
	if float(covered) / float(maxi(1, cell_count)) < MIN_COVERAGE:
		return []
	return kept


static func _pick_seed(free: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	# Prefer cells with few free neighbours so corners and pockets are used
	# before they become isolated (Warnsdorff's rule), ties broken at random.
	var best: Array[Vector2i] = []
	var best_degree := 5
	for cell in free.keys():
		var degree := 0
		for direction in DIRS:
			if free.has(cell + direction):
				degree += 1
		if degree < best_degree:
			best_degree = degree
			best = [cell]
		elif degree == best_degree:
			best.append(cell)
	return best[rng.randi_range(0, best.size() - 1)]


static func _extend(path: Array[Vector2i], free: Dictionary, rng: RandomNumberGenerator, at_end: bool) -> bool:
	if path.size() >= LineArrow.MAX_LENGTH:
		return false
	var tip: Vector2i = path.back() if at_end else path.front()
	var previous_step := Vector2i.ZERO
	if path.size() >= 2:
		previous_step = (tip - path[path.size() - 2]) if at_end else (tip - path[1])
	var candidates: Array[Vector2i] = []
	var weights: Array[float] = []
	for direction in DIRS:
		var next := tip + direction
		if not free.has(next):
			continue
		var trial: Array[Vector2i] = path.duplicate()
		if at_end:
			trial.append(next)
		else:
			trial.push_front(next)
		if not _partial_ok(trial):
			continue
		var degree := 0
		for step in DIRS:
			if free.has(next + step):
				degree += 1
		var weight := 1.0 + float(4 - degree) * 0.6
		if direction == previous_step:
			weight *= 2.2
		candidates.append(next)
		weights.append(weight)
	if candidates.is_empty():
		return false
	var total := 0.0
	for weight in weights:
		total += weight
	var roll := rng.randf() * total
	var chosen := candidates[candidates.size() - 1]
	for index in candidates.size():
		roll -= weights[index]
		if roll <= 0.0:
			chosen = candidates[index]
			break
	free.erase(chosen)
	if at_end:
		path.append(chosen)
	else:
		path.push_front(chosen)
	return true


static func _partial_ok(path: Array[Vector2i]) -> bool:
	return path.size() <= LineArrow.MAX_LENGTH \
		and GEN._path_turn_count(path) <= 3 \
		and not GEN._has_long_same_way_turn_run(path) \
		and not GEN._has_tight_u_turn(path) \
		and not GEN._has_serpentine_parallel_legs(path)


static func _attach_single(paths: Array, cell: Vector2i) -> void:
	for path in paths:
		var typed: Array[Vector2i] = path
		if typed.size() >= LineArrow.MAX_LENGTH:
			continue
		for at_end in [true, false]:
			var tip: Vector2i = typed.back() if at_end else typed.front()
			if absi(tip.x - cell.x) + absi(tip.y - cell.y) != 1:
				continue
			var trial: Array[Vector2i] = typed.duplicate()
			if at_end:
				trial.append(cell)
			else:
				trial.push_front(cell)
			if _partial_ok(trial):
				if at_end:
					typed.append(cell)
				else:
					typed.push_front(cell)
				return


static func _merge_one(paths: Array, rng: RandomNumberGenerator) -> bool:
	var best_pairs: Array = []
	var best_length := 99
	for a in paths.size():
		for b in paths.size():
			if a == b:
				continue
			var pa: Array[Vector2i] = paths[a]
			var pb: Array[Vector2i] = paths[b]
			var length := pa.size() + pb.size()
			if length > LineArrow.MAX_LENGTH or length > best_length:
				continue
			# Join a's end to b's start, trying both orientations of b.
			for flip_b in [false, true]:
				var tail_b: Vector2i = pb.back() if flip_b else pb.front()
				var end_a: Vector2i = pa.back()
				if absi(end_a.x - tail_b.x) + absi(end_a.y - tail_b.y) != 1:
					continue
				var joined: Array[Vector2i] = pa.duplicate()
				var rest: Array[Vector2i] = pb.duplicate()
				if flip_b:
					rest.reverse()
				joined.append_array(rest)
				if not _partial_ok(joined):
					continue
				if length < best_length:
					best_length = length
					best_pairs.clear()
				best_pairs.append([a, b, joined])
	if best_pairs.is_empty():
		return false
	var choice: Array = best_pairs[rng.randi_range(0, best_pairs.size() - 1)]
	var a_index: int = choice[0]
	var b_index: int = choice[1]
	paths[a_index] = choice[2]
	paths.remove_at(b_index)
	return true


static func _ray_hits_self(path: Array[Vector2i], region: ArrowFaceRegion) -> bool:
	var direction: Vector2i = path.back() - path[path.size() - 2]
	var cursor: Vector2i = path.back() + direction
	while region.contains_cell(cursor):
		if path.has(cursor):
			return true
		cursor += direction
	return false


## dependencies[i] = indices of paths that sit on path i's exit ray.
static func _dependencies(region: ArrowFaceRegion, options: Array, pick: Array[int]) -> Array:
	var owner: Dictionary = {}
	for index in pick.size():
		for cell in options[index][pick[index]]:
			owner[cell] = index
	var dependencies: Array = []
	for index in pick.size():
		var path: Array[Vector2i] = options[index][pick[index]]
		var direction: Vector2i = path.back() - path[path.size() - 2]
		var cursor: Vector2i = path.back() + direction
		var seen: Dictionary = {}
		while region.contains_cell(cursor):
			var other := int(owner.get(cursor, -1))
			if other >= 0 and other != index:
				seen[other] = true
			cursor += direction
		dependencies.append(seen.keys())
	return dependencies


static func _cyclic_nodes(region: ArrowFaceRegion, options: Array, pick: Array[int]) -> Array[int]:
	var dependencies := _dependencies(region, options, pick)
	var remaining: Array[int] = []
	var pending: Array[int] = []
	for index in pick.size():
		pending.append(dependencies[index].size())
	var dependents: Array = []
	for _index in pick.size():
		dependents.append([])
	for index in pick.size():
		for other in dependencies[index]:
			dependents[other].append(index)
	var ready: Array[int] = []
	for index in pick.size():
		if pending[index] == 0:
			ready.append(index)
	var done := 0
	while not ready.is_empty():
		var node: int = ready.pop_back()
		done += 1
		for dependent in dependents[node]:
			pending[dependent] -= 1
			if pending[dependent] == 0:
				ready.append(dependent)
	if done == pick.size():
		return remaining
	for index in pick.size():
		if pending[index] > 0:
			remaining.append(index)
	return remaining


## Longest dependency chain (in arrows), or -1 if the graph has a cycle.
static func _chain_depth(region: ArrowFaceRegion, options: Array, pick: Array[int]) -> int:
	var dependencies := _dependencies(region, options, pick)
	var depth: Array[int] = []
	var state: Array[int] = []
	for _index in pick.size():
		depth.append(0)
		state.append(0)
	var best := 0
	for index in pick.size():
		var value := _depth_of(index, dependencies, depth, state)
		if value < 0:
			return -1
		best = maxi(best, value)
	return best


static func _depth_of(index: int, dependencies: Array, depth: Array[int], state: Array[int]) -> int:
	if state[index] == 2:
		return depth[index]
	if state[index] == 1:
		return -1
	state[index] = 1
	var value := 1
	for other in dependencies[index]:
		var sub := _depth_of(other, dependencies, depth, state)
		if sub < 0:
			return -1
		value = maxi(value, sub + 1)
	state[index] = 2
	depth[index] = value
	return value
