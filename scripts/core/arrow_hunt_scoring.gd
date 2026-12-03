class_name ArrowHuntScoring
extends RefCounted
## Calcule une limite tolérante et une note sans influencer les règles de résolution.

const MAX_EXTRA_MOVES := 18


static func move_limit(arrow_count: int) -> int:
	var safe_count := maxi(1, arrow_count)
	return safe_count + mini(MAX_EXTRA_MOVES, maxi(8, ceili(float(safe_count) * 0.6)))


static func stars_for_moves(arrow_count: int, move_count: int) -> int:
	var safe_count := maxi(1, arrow_count)
	var extra_moves := maxi(0, move_count - safe_count)
	var three_star_limit := maxi(2, ceili(float(safe_count) * 0.12))
	var two_star_limit := maxi(5, ceili(float(safe_count) * 0.30))
	if extra_moves <= three_star_limit:
		return 3
	if extra_moves <= two_star_limit:
		return 2
	return 1
