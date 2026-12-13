extends RefCounted
## The shipped playtest pack loads on the phone without generation, passes the
## game's rules and the solver, and rises in difficulty.

const PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Level pack]")
	var entries := PACK.load_entries()
	_check(failures, entries.size() == 10, "the playtest pack has 10 levels (%d)" % entries.size())
	var previous_score := -1.0
	var rising := true
	var all_ok := true
	for index in entries.size():
		var info: Dictionary = entries[index]
		var level := PACK.build_level(index)
		if level == null:
			all_ok = false
			failures.append("playtest level %d does not load" % (index + 1))
			continue
		var problems := level.validate()
		var solve := ArrowHuntSolver.solve(level)
		if not problems.is_empty() or not solve.solvable:
			all_ok = false
			failures.append("playtest level %d: %s" % [index + 1, ", ".join(problems) if not problems.is_empty() else "solver could not clear it"])
		if level.arrow_count() != int(info.get("arrow_count", -1)) or level.shape.dimensions().x != int(info.get("cube_size", -1)):
			all_ok = false
			failures.append("playtest level %d does not match its stored size or arrow count" % (index + 1))
		var score := float(info.get("score", -1.0))
		rising = rising and score > previous_score
		previous_score = score
	_check(failures, all_ok, "every playtest level loads, passes the rules and is solvable")
	_check(failures, rising, "playtest levels are ordered from easiest to hardest score")
	var started := Time.get_ticks_msec()
	PACK.build_level(entries.size() - 1)
	var build_ms := Time.get_ticks_msec() - started
	_check(failures, build_ms < 500, "loading the hardest pack level takes %d ms on desktop (no generation)" % build_ms)
	_check(failures, PACK.from_entry({}) == null and PACK.from_entry({"cube_size": 5, "arrows": [[0, [[0]]]]}) == null, "malformed entries are rejected instead of crashing")
	return failures


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	if condition:
		print("  PASS: ", message)
	else:
		print("  FAIL: ", message)
		failures.append(message)
