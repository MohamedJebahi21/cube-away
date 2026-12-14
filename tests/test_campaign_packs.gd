extends RefCounted
## The shipped campaign (100 levels, 5 worlds of 20) and the 366 daily puzzles
## are fixed packs made offline (docs/LEVEL_DIFFICULTY_MODEL.md). The phone only
## rebuilds them, so every entry must load, validate and be solvable.

const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")
const PARTITION := preload("res://scripts/core/arrow_hunt_partition.gd")
const PLAYER_RECORDS := preload("res://scripts/core/player_records.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Campaign and daily packs]")
	var campaign := PACK.load_entries(PACK.CAMPAIGN_PACK_PATH)
	var daily := PACK.load_entries(PACK.DAILY_PACK_PATH)
	_check(failures, campaign.size() == 100, "campaign pack has 100 levels (%d)" % campaign.size())
	_check(failures, campaign.size() == SaveManager.ARROW_HUNT_LEVEL_COUNT and GEN.campaign_level_count() == SaveManager.ARROW_HUNT_LEVEL_COUNT, "ARROW_HUNT_LEVEL_COUNT matches the campaign pack")
	_check(failures, daily.size() == 366, "daily pack has 366 puzzles (%d)" % daily.size())

	var bad: Array[String] = []
	var faces: Dictionary = {}
	var shared_faces := 0
	var previous_score := -1.0
	var score_drops := 0
	var worlds_ok := true
	for index in campaign.size():
		var entry: Dictionary = campaign[index]
		var level: ArrowHuntLevel = PACK.build_level(index, PACK.CAMPAIGN_PACK_PATH)
		if level == null or not level.validate().is_empty() or not ArrowHuntSolver.solve(level).solvable:
			bad.append(str(entry.get("id", index)))
			continue
		shared_faces += _count_shared(level, faces)
		var score := float(entry.get("score", 0.0))
		if score < previous_score:
			score_drops += 1
		previous_score = score
		worlds_ok = worlds_ok and int(entry.get("world", 0)) == index / 20 + 1
		if index < 5:
			worlds_ok = worlds_ok and int(entry.get("cube_size", 0)) == 4
	_check(failures, bad.is_empty(), "every campaign level loads, validates and is solver-solvable %s" % str(bad))
	_check(failures, score_drops == 0, "campaign difficulty score never goes down (%d drops)" % score_drops)
	_check(failures, worlds_ok, "levels 1-5 are 4x4 tutorials and each world holds 20 levels")

	var bad_daily: Array[String] = []
	var same_size_neighbours := 0
	for index in daily.size():
		var level: ArrowHuntLevel = PACK.build_level(index, PACK.DAILY_PACK_PATH)
		if level == null or not level.validate().is_empty() or not ArrowHuntSolver.solve(level).solvable:
			bad_daily.append(str(index + 1))
			continue
		shared_faces += _count_shared(level, faces)
		if index > 0 and int(daily[index].get("cube_size", 0)) == int(daily[index - 1].get("cube_size", 0)):
			same_size_neighbours += 1
	_check(failures, bad_daily.is_empty(), "every daily puzzle loads, validates and is solver-solvable %s" % str(bad_daily))
	_check(failures, shared_faces == 0, "no face is used twice across the campaign and dailies (%d repeats)" % shared_faces)
	_check(failures, same_size_neighbours == 0, "two days in a row never use the same cube size")

	# The game reads levels from the packs, never from the generator.
	var first: ArrowHuntLevel = GEN.build_level(0)
	_check(failures, first.arrow_count() == int(campaign[0].get("arrow_count", -1)) and first.shape.dimensions().x == int(campaign[0].get("cube_size", -1)), "build_level(0) returns campaign level 1 from the pack")
	_check(failures, GEN.campaign_cube_size(99) == int(campaign[99].get("cube_size", -1)), "level map sizes come from the pack")
	var day_a := GEN.build_daily_level("2027-03-01")
	var day_b := GEN.build_daily_level("2027-03-02")
	var day_a_again := GEN.build_daily_level("2027-03-01")
	_check(failures, GEN._layout_signature(day_a) == GEN._layout_signature(day_a_again), "a date always gets the same daily puzzle")
	_check(failures, GEN._layout_signature(day_a) != GEN._layout_signature(day_b), "consecutive dates get different daily puzzles")
	var day_index := PLAYER_RECORDS.day_number("2027-03-01") % daily.size()
	_check(failures, day_a.arrow_count() == int(daily[day_index].get("arrow_count", -1)), "the daily puzzle is pack entry (day number mod 366)")
	return failures


static func _count_shared(level: ArrowHuntLevel, seen: Dictionary) -> int:
	var by_region: Dictionary = {}
	for line in level.line_arrows:
		var lines: Array = by_region.get(line.region_id, [])
		lines.append(line)
		by_region[line.region_id] = lines
	var repeats := 0
	for lines in by_region.values():
		var key: String = PARTITION.face_key(lines)
		if seen.has(key):
			repeats += 1
		seen[key] = true
	return repeats


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + message)
	if not condition:
		failures.append(message)
