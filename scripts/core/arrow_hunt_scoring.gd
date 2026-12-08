class_name ArrowHuntScoring
extends RefCounted
## Tracks Challenge mistake stars and completion rewards without changing puzzle rules.

const CHALLENGE_MISTAKE_STARS := 3


static func blocked_tap_count(move_count: int, removed_count: int) -> int:
	return maxi(0, maxi(0, move_count) - maxi(0, removed_count))


static func challenge_stars_left(blocked_taps: int) -> int:
	return maxi(0, CHALLENGE_MISTAKE_STARS - maxi(0, blocked_taps))


static func is_out_of_challenge_stars(blocked_taps: int, remaining_count: int, zen_mode: bool) -> bool:
	return not zen_mode and remaining_count > 0 and blocked_taps >= CHALLENGE_MISTAKE_STARS

static func stars_for_moves(arrow_count: int, move_count: int, blocked_taps: int = -1) -> int:
	var mistakes := blocked_tap_count(move_count, arrow_count) if blocked_taps < 0 else maxi(0, blocked_taps)
	return challenge_stars_left(mistakes)


static func stars_for_completion(
	arrow_count: int,
	move_count: int,
	zen_mode: bool,
	blocked_taps: int = -1,
	assist_used: bool = false
) -> int:
	if assist_used:
		return 0
	if zen_mode:
		return 1
	return stars_for_moves(arrow_count, move_count, blocked_taps)
