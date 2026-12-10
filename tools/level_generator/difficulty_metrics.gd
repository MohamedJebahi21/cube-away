extends RefCounted
## Offline difficulty metrics for one Arrow Hunt level. Development tool only;
## never loaded by the game at runtime.
##
## Structural metrics come from the existing ArrowHuntSolver and ArrowHuntGrid.
## Sampled metrics come from seeded random playthroughs: a "player" taps a
## uniformly random remaining arrow. This does not model a skilled player; it
## measures how forgiving the board is to guessing, which is what punishes a
## careless tap under the three-mistake rule. Calibrate against human play.


static func measure(level: ArrowHuntLevel, playthroughs: int = 200, seed_value: int = 1) -> Dictionary:
	var solve := ArrowHuntSolver.solve(level)
	var grid := ArrowHuntGrid.new(level)
	var ids := grid.active_ids_sorted()
	var arrow_count := ids.size()
	var start_free := grid.free_arrows_sorted().size()
	var lengths := 0
	var bend_mix: Array[int] = [0, 0, 0, 0]
	for line in level.line_arrows:
		lengths += line.cells.size()
		bend_mix[mini(3, _turns(line.cells))] += 1
	var surface_cells := 0
	for region in level.face_regions:
		surface_cells += region.cells_2d.size()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var choice_sum := 0.0
	var choice_steps := 0
	var min_choices := arrow_count
	var forced_steps := 0
	var total_taps := 0
	var blocked_taps := 0
	var progress_at_third_mistake := 0.0
	for _run in playthroughs:
		var play := ArrowHuntGrid.new(level)
		# Free set kept incrementally: removing X can only free arrows whose
		# first blocker was X, so only those are re-swept.
		var free_set: Dictionary = {}
		var waiting_on: Dictionary = {}
		for arrow_id in ids:
			_classify(play, arrow_id, free_set, waiting_on)
		var active: Array[int] = ids.duplicate()
		var mistakes := 0
		var removed := 0
		var counted_step := false
		var third_recorded := false
		while not active.is_empty() and not free_set.is_empty():
			if not counted_step:
				choice_sum += free_set.size()
				choice_steps += 1
				min_choices = mini(min_choices, free_set.size())
				if free_set.size() == 1:
					forced_steps += 1
				counted_step = true
			var pick := rng.randi_range(0, active.size() - 1)
			var tapped := active[pick]
			total_taps += 1
			if not free_set.has(tapped):
				blocked_taps += 1
				mistakes += 1
				if mistakes == 3 and not third_recorded:
					progress_at_third_mistake += float(removed) / float(maxi(1, arrow_count))
					third_recorded = true
				continue
			play.try_remove(tapped)
			removed += 1
			free_set.erase(tapped)
			active[pick] = active[active.size() - 1]
			active.pop_back()
			counted_step = false
			var dependents: Array = waiting_on.get(tapped, [])
			waiting_on.erase(tapped)
			for dependent in dependents:
				if play.is_active(dependent):
					_classify(play, dependent, free_set, waiting_on)
		if not third_recorded:
			progress_at_third_mistake += 1.0

	return {
		"solvable": bool(solve.solvable),
		"arrow_count": arrow_count,
		"cube_size": int(round(sqrt(float(surface_cells) / 6.0))),
		"density": float(lengths) / float(maxi(1, surface_cells)),
		"avg_length": float(lengths) / float(maxi(1, arrow_count)),
		"bend_mix": bend_mix,
		"start_moves": start_free,
		"start_move_share": float(start_free) / float(maxi(1, arrow_count)),
		"blocked_share": 1.0 - float(start_free) / float(maxi(1, arrow_count)),
		"chain_depth": int(solve.chain_depth),
		"wave_count": int(solve.get("wave_count", 0)),
		"avg_choices": choice_sum / float(maxi(1, choice_steps)),
		"min_choices": min_choices,
		"forced_share": float(forced_steps) / float(maxi(1, choice_steps)),
		"random_blocked_rate": float(blocked_taps) / float(maxi(1, total_taps)),
		"random_progress_at_fail": progress_at_third_mistake / float(maxi(1, playthroughs)),
	}


static func _classify(play: ArrowHuntGrid, arrow_id: int, free_set: Dictionary, waiting_on: Dictionary) -> void:
	var blocker := int(play.sweep(arrow_id).blocker_id)
	if blocker < 0:
		free_set[arrow_id] = true
	else:
		if not waiting_on.has(blocker):
			waiting_on[blocker] = []
		waiting_on[blocker].append(arrow_id)


static func _turns(cells: Array[Vector2i]) -> int:
	var turns := 0
	for index in range(1, cells.size() - 1):
		if cells[index] - cells[index - 1] != cells[index + 1] - cells[index]:
			turns += 1
	return turns
