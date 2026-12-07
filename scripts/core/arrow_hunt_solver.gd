class_name ArrowHuntSolver
extends RefCounted
## Solveur indépendant de la caméra et de la présentation.


static func solve(level: ArrowHuntLevel) -> Dictionary:
	if level == null:
		return {"solvable": false, "waves": [], "chain_depth": 0, "remaining": 0}
	var grid := ArrowHuntGrid.new(level)
	var waves: Array[Array] = []
	while grid.remaining_count() > 0:
		var free_now := grid.free_arrows_sorted()
		if free_now.is_empty():
			return {"solvable": false, "waves": waves, "chain_depth": grid.remaining_count(), "remaining": grid.remaining_count()}
		waves.append(free_now.duplicate())
		for arrow_id in free_now:
			grid.try_remove(arrow_id)
	return {
		"solvable": true,
		"waves": waves,
		"chain_depth": _longest_dependency_chain(level),
		"remaining": 0,
		"wave_count": waves.size(),
	}


static func _longest_dependency_chain(level: ArrowHuntLevel) -> int:
	var grid := ArrowHuntGrid.new(level)
	var dependencies: Dictionary = {}
	for arrow_id in grid.active_ids_sorted():
		var path := grid.sweep(arrow_id)
		if int(path.blocker_id) >= 0:
			dependencies[arrow_id] = int(path.blocker_id)
	var memo: Dictionary = {}
	var longest := 0
	for arrow_id in grid.active_ids_sorted():
		longest = maxi(longest, _chain_length(arrow_id, dependencies, memo, {}))
	return longest


static func _chain_length(arrow_id: int, dependencies: Dictionary, memo: Dictionary, visiting: Dictionary) -> int:
	if memo.has(arrow_id):
		return int(memo[arrow_id])
	if visiting.has(arrow_id):
		return 0
	visiting[arrow_id] = true
	var next_id := int(dependencies.get(arrow_id, -1))
	var length := 1 + _chain_length(next_id, dependencies, memo, visiting) if next_id >= 0 else 0
	visiting.erase(arrow_id)
	memo[arrow_id] = length
	return length
