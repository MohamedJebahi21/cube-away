class_name MasteryRating
extends RefCounted
## Calculates a non-blocking completion rating from blocked cube taps.

const TWO_STAR_MAX_BLOCKED_TAPS := 2


static func stars(blocked_tap_count: int) -> int:
	var safe_count := maxi(0, blocked_tap_count)
	if safe_count == 0:
		return 3
	if safe_count <= TWO_STAR_MAX_BLOCKED_TAPS:
		return 2
	return 1
