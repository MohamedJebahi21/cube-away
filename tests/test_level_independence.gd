extends RefCounted
## Campaign levels are built independently: opening level N must not build
## levels 1..N-1, and the layouts must stay identical to the old sequential
## build (which only re-seeded on a duplicate layout; none occur in 1..36).

const ARROW_PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Arrow Hunt level independence]")
	ArrowHuntGenerator._default_levels.clear()
	var started := Time.get_ticks_msec()
	var level_36 := ArrowHuntGenerator.build_level(35)
	var elapsed := Time.get_ticks_msec() - started
	_check(failures, ArrowHuntGenerator._default_levels.size() == 1, "opening level 36 builds only that level (%d ms)" % elapsed)
	var direct := ARROW_PACK.build_level(35, ARROW_PACK.CAMPAIGN_PACK_PATH)
	_check(failures, ArrowHuntGenerator._layout_signature(level_36) == ArrowHuntGenerator._layout_signature(direct), "level 36 is the campaign pack's level 36")
	var seen: Dictionary = {}
	var unique := true
	for index in SaveManager.ARROW_HUNT_LEVEL_COUNT:
		var signature := ArrowHuntGenerator._layout_signature(ArrowHuntGenerator.build_level(index))
		if seen.has(signature):
			unique = false
		seen[signature] = true
	_check(failures, unique, "all %d campaign layouts are distinct without re-seeding" % SaveManager.ARROW_HUNT_LEVEL_COUNT)
	_check(failures, ArrowHuntGenerator.build_level(5) == ArrowHuntGenerator.build_level(5), "a built level is cached for the session")
	return failures


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + message)
	if not condition:
		failures.append(message)
