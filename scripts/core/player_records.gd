class_name PlayerRecords
extends RefCounted
## Pure, offline retention rules: date keys, daily selection, and milestones.

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_clear", "title": "First Clear", "description": "Solve your first campaign level."},
	{"id": "ten_clears", "title": "Puzzle Habit", "description": "Solve 10 different campaign levels."},
	{"id": "twenty_five", "title": "Pattern Reader", "description": "Solve 25 different campaign levels."},
	{"id": "fifty_clears", "title": "Halfway There", "description": "Solve 50 different campaign levels."},
	{"id": "campaign_complete", "title": "Century Club", "description": "Solve all 100 campaign levels."},
	{"id": "daily_first", "title": "Daily Orbit", "description": "Complete a daily puzzle."},
]


static func current_date_key() -> String:
	var date := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(date.year), int(date.month), int(date.day)]


static func day_number(date_key: String) -> int:
	var parts := date_key.split("-", false)
	if parts.size() != 3:
		return -1
	var year := parts[0].to_int()
	var month := parts[1].to_int()
	var day := parts[2].to_int()
	if year < 1970 or month < 1 or month > 12 or day < 1 or day > 31:
		return -1
	var timestamp := Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0,
	})
	var normalized := Time.get_datetime_dict_from_unix_time(int(timestamp))
	if int(normalized.year) != year or int(normalized.month) != month or int(normalized.day) != day:
		return -1
	return floori(timestamp / 86400.0)


static func daily_level_index(date_key: String, highest_unlocked: int) -> int:
	var day := day_number(date_key)
	if day < 0:
		return 0
	return posmod(day * 37 + 11, maxi(1, highest_unlocked + 1))


static func daily_share_text(date_key: String, level_number: int) -> String:
	return "Cube Away · Daily Challenge %s\nLevel %d cleared! Can you solve today’s puzzle?" % [date_key, maxi(1, level_number)]


static func unlocked_achievements(stats: Dictionary) -> Array[String]:
	var unlocked: Array[String] = []
	var campaign_count := int(stats.get("unique_campaign_clears", 0))
	if campaign_count >= 1:
		unlocked.append("first_clear")
	if campaign_count >= 10:
		unlocked.append("ten_clears")
	if campaign_count >= 25:
		unlocked.append("twenty_five")
	if campaign_count >= 50:
		unlocked.append("fifty_clears")
	if campaign_count >= LevelCatalog.get_level_count():
		unlocked.append("campaign_complete")
	if int(stats.get("daily_clears", 0)) >= 1:
		unlocked.append("daily_first")
	return unlocked
