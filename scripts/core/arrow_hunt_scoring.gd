class_name ArrowHuntScoring
extends RefCounted
## Tracks Challenge mistake stars and completion rewards without changing puzzle rules.

const CHALLENGE_MISTAKE_STARS := 3
## Free hints per level attempt (Arrow Hunt and Classic). Restart refills them.
const HINTS_PER_LEVEL := 3


static func hints_left(hints_used: int) -> int:
	return maxi(0, HINTS_PER_LEVEL - maxi(0, hints_used))


static func blocked_tap_count(move_count: int, removed_count: int) -> int:
	return maxi(0, maxi(0, move_count) - maxi(0, removed_count))


static func challenge_stars_left(blocked_taps: int) -> int:
	return maxi(0, CHALLENGE_MISTAKE_STARS - maxi(0, blocked_taps))


static func is_out_of_challenge_stars(blocked_taps: int, remaining_count: int) -> bool:
	return remaining_count > 0 and blocked_taps >= CHALLENGE_MISTAKE_STARS


static func stars_for_moves(arrow_count: int, move_count: int, blocked_taps: int = -1) -> int:
	var mistakes := blocked_tap_count(move_count, arrow_count) if blocked_taps < 0 else maxi(0, blocked_taps)
	return challenge_stars_left(mistakes)


static func stars_for_completion(
	arrow_count: int,
	move_count: int,
	blocked_taps: int = -1,
	assist_used: bool = false
) -> int:
	if assist_used:
		return 0
	return stars_for_moves(arrow_count, move_count, blocked_taps)
