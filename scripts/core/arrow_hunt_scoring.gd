class_name ArrowHuntScoring
extends RefCounted
## Calculates a forgiving move limit and score without changing puzzle rules.

static func move_limit(arrow_count: int, level_index: int = 0) -> int:
	var safe_count := maxi(1, arrow_count)
	var late_progress := clampf(float(maxi(0, level_index)) / 35.0, 0.0, 1.0)
	var buffer_fraction := lerpf(0.30, 0.10, late_progress)
	var buffer := maxi(3, ceili(float(safe_count) * buffer_fraction))
	return safe_count + buffer


static func stars_for_moves(arrow_count: int, move_count: int, blocked_taps: int = 0, move_limit: int = 0) -> int:
	var safe_count := maxi(1, arrow_count)
	if maxi(0, blocked_taps) == 0 and move_count <= safe_count:
		return 3
	if move_count <= (move_limit if move_limit > 0 else safe_count):
		return 2
	return 1


static func stars_for_completion(
	arrow_count: int,
	move_count: int,
	zen_mode: bool,
	blocked_taps: int = 0,
	move_limit: int = 0,
	assist_used: bool = false
) -> int:
	if assist_used:
		return 0
	if zen_mode:
		return 1
	return stars_for_moves(arrow_count, move_count, blocked_taps, move_limit)


static func is_out_of_moves(move_count: int, move_limit: int, remaining_count: int, zen_mode: bool) -> bool:
	return not zen_mode and remaining_count > 0 and move_count >= move_limit
