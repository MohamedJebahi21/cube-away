extends RefCounted
## Generated levels must not repeat face layouts within a level, and faces of
## 5x5 and larger must not repeat across levels. Before the partition generator
## became the runtime default, 85-100% of faces came from fixed templates, so the
## six faces of a cube (and every level of one size) looked the same.

const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const PARTITION := preload("res://scripts/core/arrow_hunt_partition.gd")
const SAMPLE_LEVELS: Array[int] = [0, 2, 4, 7, 9, 12, 14, 19, 24, 29, 34, 44, 59, 79, 99]


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Face variety]")
	var repeated_in_level: Array[String] = []
	var unsolvable: Array[String] = []
	var seen_by_size: Dictionary = {}
	var cross_level_repeats := 0
	var small_repeats := 0
	var small_faces := 0
	var face_count := 0
	for level_index in SAMPLE_LEVELS:
		var level: ArrowHuntLevel = GEN._build_level_with_seed(level_index, 7919 + level_index * 104729, false)
		if not bool(level.difficulty.get("solvable", false)):
			unsolvable.append(str(level_index + 1))
		var size := GEN._cube_grid_size(level_index + 1)
		var in_level: Dictionary = {}
		for key in _face_keys(level):
			face_count += 1
			if size <= 4:
				small_faces += 1
			if in_level.has(key):
				repeated_in_level.append(str(level_index + 1))
			in_level[key] = true
			var seen: Dictionary = seen_by_size.get(size, {})
			if seen.has(key):
				if size <= 4:
					small_repeats += 1
				else:
					cross_level_repeats += 1
			seen[key] = true
			seen_by_size[size] = seen
	_check(failures, unsolvable.is_empty(), "sampled generated levels are solvable %s" % str(unsolvable))
	_check(failures, repeated_in_level.is_empty(), "no level repeats a face layout, even rotated or mirrored %s" % str(repeated_in_level))
	_check(failures, cross_level_repeats == 0, "no 5x5-or-larger face layout repeats across levels of the same cube size (%d repeats in %d faces)" % [cross_level_repeats, face_count - small_faces])
	# A 4x4 face has only 16 cells, so a few layouts recur between levels 1-5.
	_check(failures, small_repeats * 5 <= small_faces, "4x4 faces repeat across levels at most 20%% of the time (%d of %d)" % [small_repeats, small_faces])
	var daily_a: ArrowHuntLevel = GEN.build_daily_level("2027-01-01")
	var daily_b: ArrowHuntLevel = GEN.build_daily_level("2027-01-02")
	var shared := 0
	var keys_a := _face_keys(daily_a)
	for key in _face_keys(daily_b):
		if keys_a.has(key):
			shared += 1
	_check(failures, shared == 0, "two consecutive daily puzzles share no face layout (%d shared)" % shared)
	return failures


## One key per face, normalised over rotations and mirrors by the game's own
## ArrowHuntPartition.face_key.
static func _face_keys(level: ArrowHuntLevel) -> Array[String]:
	var by_region: Dictionary = {}
	for line_value in level.line_arrows:
		var lines: Array = by_region.get(line_value.region_id, [])
		lines.append(line_value)
		by_region[line_value.region_id] = lines
	var keys: Array[String] = []
	for lines in by_region.values():
		keys.append(PARTITION.face_key(lines))
	return keys


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + message)
	if not condition:
		failures.append(message)
