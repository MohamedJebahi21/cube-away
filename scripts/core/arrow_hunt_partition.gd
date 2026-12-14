extends RefCounted
## Face partition generator used by the game and by the offline level tools.
##
## Partitions a face into random line paths that obey the game's path-shape
## rules (2-9 cells, at most 3 turns, no spirals or U-turns), picks a head end
## for every path so the "ray blocks" graph has no cycle, optionally lengthens
## the longest dependency chain, and orders arrow IDs topologically so the
## reverse-ID solution and the solver apply unchanged. Every face it returns is
## solvable by construction.
##
## It replaced reverse growth as the first choice in ArrowHuntGenerator because
## reverse growth reached the coverage target on fewer than 15% of faces and fell
## back to fixed templates, so most faces looked alike.

const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
const FACE_ATTEMPTS := 60
const MIN_COVERAGE := 0.95
const HEAD_DIRECTION_SHARE := 0.35


## Ordered LineArrows for one face, IDs starting at first_arrow_id, or [] when
## no valid partition was found within FACE_ATTEMPTS.
static func generate_face(
	region: ArrowFaceRegion,
	rng: RandomNumberGenerator,
	first_arrow_id: int,
	face_cap: int,
	mean_length: float = 4.0,
	depth_bias: float = 0.0
) -> Array:
	if face_cap <= 0:
		return []
	var cell_count := region.cells_2d.size()
	# The game keeps every natural path (merging only to respect the arrow cap) so
	# the 40/40/20 length mix survives; mean_length still sets the offline target.
	var target := face_cap
	var paths := []
	var best_excess := 1 << 20
	for _attempt in FACE_ATTEMPTS:
		var candidate := face_paths(region, rng, target, face_cap, clampf(depth_bias, 0.0, 1.0), true)
		if candidate.is_empty():
			continue
		var excess := direction_excess(candidate)
		if excess < best_excess:
			best_excess = excess
			paths = candidate
		if excess == 0:
			break
	if paths.is_empty():
		return []
	var temp: Array = []
	for path in paths:
		temp.append(LINE_ARROW_SCRIPT.new(0, region.region_id, path))
	var ordered := GEN._order_fallback_paths_for_reverse_solution(temp, region, first_arrow_id)
	if ordered.size() != temp.size():
		return []
	return ordered


## One attempt at a face. Returns oriented paths (tail first, head last) or [].
static func face_paths(region: ArrowFaceRegion, rng: RandomNumberGenerator, target: int, cap: int, depth_bias: float, runtime_mix: bool = false) -> Array:
	var paths := _partition(region, rng, target, cap, runtime_mix)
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
	if runtime_mix:
		_balance_heads(region, options, pick, rng)
	var result: Array = []
	for index in pick.size():
		result.append(options[index][pick[index]])
	return result


## Re-heads finished paths of one face so no direction passes 35%, flipping a
## path only while the face stays free of blocking loops. Used by the offline
## level exporter on curated levels; returns the paths unchanged when it can't.
static func balance_paths(region: ArrowFaceRegion, paths: Array, rng: RandomNumberGenerator) -> Array:
	var options: Array = []
	var pick: Array[int] = []
	for path in paths:
		var typed: Array[Vector2i] = path
		var choices: Array = [typed]
		var reversed: Array[Vector2i] = typed.duplicate()
		reversed.reverse()
		if GEN._path_shape_is_valid(reversed) and not _ray_hits_self(reversed, region):
			choices.append(reversed)
		options.append(choices)
		pick.append(0)
	if not _cyclic_nodes(region, options, pick).is_empty():
		return paths
	_balance_heads(region, options, pick, rng)
	var result: Array = []
	for index in pick.size():
		result.append(options[index][pick[index]])
	return result


## How many arrows the most common head direction has above 35% of the face
## (rounded up), so 0 means the face's heads are balanced.
static func direction_excess(paths: Array) -> int:
	var counts: Dictionary = {}
	for path in paths:
		var direction: Vector2i = path.back() - path[path.size() - 2]
		counts[direction] = int(counts.get(direction, 0)) + 1
	var maximum := 0
	for count in counts.values():
		maximum = maxi(maximum, int(count))
	return maxi(0, maximum - ceili(float(paths.size()) * HEAD_DIRECTION_SHARE))


## Flip heads away from the most common direction while the face stays solvable.
static func _balance_heads(region: ArrowFaceRegion, options: Array, pick: Array[int], rng: RandomNumberGenerator) -> void:
	for _step in 3 * pick.size():
		var current: Array = []
		for index in pick.size():
			current.append(options[index][pick[index]])
		if direction_excess(current) == 0:
			return
		var counts: Dictionary = {}
		for path in current:
			var direction: Vector2i = path.back() - path[path.size() - 2]
			counts[direction] = int(counts.get(direction, 0)) + 1
		var top := Vector2i.ZERO
		for direction in counts:
			if top == Vector2i.ZERO or int(counts[direction]) > int(counts[top]):
				top = direction
		var movable: Array[int] = []
		for index in pick.size():
			if options[index].size() < 2:
				continue
			var path: Array[Vector2i] = current[index]
			if path.back() - path[path.size() - 2] != top:
				continue
			var other: Array[Vector2i] = options[index][1 - pick[index]]
			var other_direction: Vector2i = other.back() - other[other.size() - 2]
			if int(counts.get(other_direction, 0)) + 1 < int(counts[top]):
				movable.append(index)
		_shuffle(movable, rng)
		var flipped := false
		for index in movable:
			pick[index] = 1 - pick[index]
			if _cyclic_nodes(region, options, pick).is_empty():
				flipped = true
				break
			pick[index] = 1 - pick[index]
		if not flipped:
			return


static func _shuffle(values: Array[int], rng: RandomNumberGenerator) -> void:
	for index in range(values.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var value := values[index]
		values[index] = values[swap_index]
		values[swap_index] = value


## Runtime length draw. Paths often stop short of their drawn length when they
## run into neighbours, so the draw leans long (25/40/35) to land near a played
## mix of 40% short (2-3), 40% medium (4-6) and 20% long (7-9).
static func _mixed_length(rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	if roll < 0.25:
		return rng.randi_range(2, 3)
	if roll < 0.65:
		return rng.randi_range(4, 6)
	return rng.randi_range(7, 9)


## Random partition of the face into valid-shaped paths.
static func _partition(region: ArrowFaceRegion, rng: RandomNumberGenerator, target: int, cap: int, runtime_mix: bool = false) -> Array:
	var free: Dictionary = {}
	for cell in region.cells_2d:
		free[cell] = true
	var cell_count := region.cells_2d.size()
	var mean := float(cell_count) * 0.98 / float(maxi(1, target))
	var paths: Array = []
	while not free.is_empty():
		var start := _pick_seed(free, rng)
		free.erase(start)
		var want := _mixed_length(rng) if runtime_mix else clampi(roundi(rng.randfn(mean, 1.5)), 2, LineArrow.MAX_LENGTH)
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


## Shape key for one face's arrows, the same for all 8 rotations and mirrors,
## so the generator can tell when a face repeats another one.
static func face_key(lines: Array) -> String:
	var best := ""
	for transform in 8:
		var mapped_lines: Array = []
		var origin := Vector2i(1 << 20, 1 << 20)
		for line_value in lines:
			var mapped: Array[Vector2i] = []
			for cell in line_value.cells:
				var p: Vector2i = cell
				if transform >= 4:
					p = Vector2i(-p.x, p.y)
				for _turn in transform % 4:
					p = Vector2i(-p.y, p.x)
				mapped.append(p)
				origin = Vector2i(mini(origin.x, p.x), mini(origin.y, p.y))
			mapped_lines.append(mapped)
		var parts: Array[String] = []
		for mapped in mapped_lines:
			var text := ""
			for p in mapped:
				text += "%d,%d;" % [p.x - origin.x, p.y - origin.y]
			parts.append(text)
		parts.sort()
		var key := "|".join(parts)
		if best == "" or key < best:
			best = key
	return best
