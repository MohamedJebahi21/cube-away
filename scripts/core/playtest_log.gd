extends RefCounted
## Records how testers do on each playtest pack level, for calibrating the
## difficulty model. Stored in its own save section; never touches campaign
## stars, unlocks or the saved campaign run.
## No class_name on purpose: preload it.

const PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")


static func _blank() -> Dictionary:
	return {
		"tries": 0, "clears": 0, "fails": 0, "left": 0, "best_stars": 0,
		"mistakes": 0, "hints": 0, "assisted": 0, "seconds": 0,
		"first_clear_seconds": 0, "first_clear_try": 0, "rating": 0,
	}


static func summary(level_index: int) -> Dictionary:
	var entry := _blank()
	var saved: Dictionary = SaveManager.load_playtest_results().get("level_%d" % level_index, {})
	for key in entry.keys():
		if saved.has(key) and typeof(saved[key]) in [TYPE_INT, TYPE_FLOAT]:
			entry[key] = int(saved[key])
	return entry


## outcome: "cleared", "failed" (out of stars) or "left" (restart/exit mid-level).
static func record_attempt(level_index: int, outcome: String, stars: int, mistakes: int, hints: int, assisted: bool, seconds: int) -> void:
	var entry := summary(level_index)
	entry.tries += 1
	entry.mistakes += maxi(0, mistakes)
	entry.hints += maxi(0, hints)
	entry.seconds += maxi(0, seconds)
	if assisted:
		entry.assisted += 1
	match outcome:
		"cleared":
			entry.clears += 1
			entry.best_stars = maxi(int(entry.best_stars), clampi(stars, 0, 3))
			if int(entry.first_clear_try) == 0:
				entry.first_clear_try = entry.tries
				entry.first_clear_seconds = maxi(0, seconds)
		"failed":
			entry.fails += 1
		_:
			entry.left += 1
	SaveManager.save_playtest_result(level_index, entry)


## rating: 1 (easy) to 5 (too hard); 0 clears it.
static func set_rating(level_index: int, rating: int) -> void:
	var entry := summary(level_index)
	entry.rating = clampi(rating, 0, 5)
	SaveManager.save_playtest_result(level_index, entry)


static func reset() -> void:
	SaveManager.clear_playtest_results()


static func played_count() -> int:
	var count := 0
	for index in PACK.level_count():
		if int(summary(index).tries) > 0:
			count += 1
	return count


static func duration_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


## One line per level, e.g. "L3 (w2): cleared try 2, 3★ best, 1 mistake, 0 hints, 2:10, felt 3/5".
static func level_line(level_index: int) -> String:
	var info := PACK.entry(level_index)
	var entry := summary(level_index)
	var head := "L%d (w%d)" % [level_index + 1, int(info.get("world", 0))]
	if int(entry.tries) == 0:
		return "%s: not played" % head
	var parts: Array[String] = []
	if int(entry.clears) > 0:
		parts.append("cleared try %d in %s" % [int(entry.first_clear_try), duration_text(int(entry.first_clear_seconds))])
		parts.append("%d★ best" % int(entry.best_stars))
	else:
		parts.append("not cleared")
	parts.append("%d tries (%d out of stars, %d quit)" % [int(entry.tries), int(entry.fails), int(entry.left)])
	parts.append("%d mistakes" % int(entry.mistakes))
	parts.append("%d hints" % int(entry.hints))
	if int(entry.assisted) > 0:
		parts.append("assist used")
	parts.append("total %s" % duration_text(int(entry.seconds)))
	parts.append("felt %d/5" % int(entry.rating) if int(entry.rating) > 0 else "no rating")
	return "%s: %s" % [head, ", ".join(parts)]


static func results_text(app_version: String = "") -> String:
	var lines: Array[String] = ["Exit Vector playtest results%s" % (" (v%s)" % app_version if not app_version.is_empty() else "")]
	for index in PACK.level_count():
		lines.append(level_line(index))
	return "\n".join(lines)
