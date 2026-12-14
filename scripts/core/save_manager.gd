class_name SaveManager
extends RefCounted
## Manages campaign progression, settings, and offline player records.

const SAVE_PATH := "user://progress.cfg"
const TEST_SAVE_PREFIX := "user://progress.test-"
static var _active_save_path := SAVE_PATH
static var _legacy_user_dir_migration_checked := false
static var pending_launch_mode: String = ""
## One-shot navigation intent. These are runtime handoff values, never saved.
static var pending_campaign_level := -1
static var pending_arrow_hunt_level := -1
const SCHEMA_VERSION := 1
const SECTION_META := "meta"
const KEY_SCHEMA_VERSION := "schema_version"
const SECTION_GAME := "game"
const KEY_CURRENT_LEVEL := "current_level_index"
const KEY_HIGHEST_UNLOCKED := "highest_unlocked_level"
const SECTION_SETTINGS := "settings"
const KEY_SOUND := "sound_enabled"
const KEY_HAPTICS := "haptics_enabled"
const KEY_REDUCED_MOTION := "reduced_motion_enabled"
const KEY_HIGH_CONTRAST_PALETTE := "high_contrast_palette_enabled"
const KEY_LARGE_TEXT := "large_text_enabled"
const KEY_TUTORIAL_COMPLETED := "tutorial_completed"
const KEY_ARROW_HUNT_TUTORIAL_COMPLETED := "arrow_hunt_tutorial_completed"
const KEY_WRAP_ARROW_INTRO_SEEN := "wrap_arrow_intro_seen"
const KEY_DOUBLE_ARROW_INTRO_SEEN := "double_arrow_intro_seen"
const SECTION_RECORDS := "records"
const KEY_UNIQUE_LEVELS := "unique_campaign_levels"
const KEY_TOTAL_CLEARS := "total_clears"
const KEY_CUBES_REMOVED := "cubes_removed"
const KEY_DAILY_CLEARS := "daily_clears"
const KEY_LAST_DAILY_DATE := "last_daily_date"
const KEY_DAILY_CHALLENGE_DATE := "daily_challenge_date"
const KEY_DAILY_CHALLENGE_LEVEL := "daily_challenge_level"
const KEY_ARROW_HUNT_UNLOCKED_LEVEL := "arrow_hunt_unlocked_level"
const SECTION_ARROW_HUNT := "arrow_hunt"
const SECTION_ARROW_HUNT_RUN := "arrow_hunt_run"
## Playtest results (Settings → Playtest). Kept apart from campaign progress.
const SECTION_PLAYTEST := "playtest"
const KEY_ARROW_HUNT_SKIN := "arrow_hunt_skin"
const KEY_MASTER_VOLUME := "master_volume"
const DEFAULT_MASTER_VOLUME := 0.8
const KEY_DAILY_STREAK := "daily_streak"
const KEY_DAILY_STREAK_DATE := "daily_streak_date"
const KEY_DAILY_ARROWS_REMOVED := "daily_arrows_removed"
## Campaign size: the shipped pack data/campaign/campaign_levels.json
## (tests/test_campaign_packs.gd checks they match).
const ARROW_HUNT_LEVEL_COUNT := 100
## v3: the removed second mode is gone; older in-progress runs are discarded.
## v4: generated faces now come from the partition generator, so saved runs
## from the old layouts are discarded (stars and unlocks are kept).
const ARROW_HUNT_RUN_VERSION := 5
const ARROW_HUNT_SKIN_UNLOCKS: Array[int] = [0, 5, 20, 45]


static func save_progress(current_level: int, highest_unlocked: int) -> void:
	var config := _load_config()
	var last_level := maxi(0, LevelCatalog.get_level_count() - 1)
	var safe_highest := clampi(highest_unlocked, 0, last_level)
	var safe_current := clampi(current_level, 0, safe_highest)
	config.set_value(SECTION_GAME, KEY_CURRENT_LEVEL, safe_current)
	config.set_value(SECTION_GAME, KEY_HIGHEST_UNLOCKED, safe_highest)
	_save_config(config, "game progress")


static func load_progress() -> Dictionary:
	var config := _load_config()
	var max_levels := LevelCatalog.get_level_count()
	var last_level := maxi(0, max_levels - 1)
	var current_value: Variant = config.get_value(SECTION_GAME, KEY_CURRENT_LEVEL, 0)
	var highest_value: Variant = config.get_value(SECTION_GAME, KEY_HIGHEST_UNLOCKED, 0)
	var sound_value: Variant = config.get_value(SECTION_SETTINGS, KEY_SOUND, true)
	var haptics_value: Variant = config.get_value(SECTION_SETTINGS, KEY_HAPTICS, true)
	var reduced_motion_value: Variant = config.get_value(SECTION_SETTINGS, KEY_REDUCED_MOTION, false)
	var high_contrast_value: Variant = config.get_value(SECTION_SETTINGS, KEY_HIGH_CONTRAST_PALETTE, false)
	var large_text_value: Variant = config.get_value(SECTION_SETTINGS, KEY_LARGE_TEXT, false)
	var tutorial_completed_value: Variant = config.get_value(SECTION_SETTINGS, KEY_TUTORIAL_COMPLETED, false)
	var arrow_tutorial_completed_value: Variant = config.get_value(SECTION_SETTINGS, KEY_ARROW_HUNT_TUTORIAL_COMPLETED, false)
	var wrap_intro_value: Variant = config.get_value(SECTION_SETTINGS, KEY_WRAP_ARROW_INTRO_SEEN, false)
	var double_intro_value: Variant = config.get_value(SECTION_SETTINGS, KEY_DOUBLE_ARROW_INTRO_SEEN, false)
	var arrow_hunt_unlocked_value: Variant = config.get_value(SECTION_GAME, KEY_ARROW_HUNT_UNLOCKED_LEVEL, 0)
	var arrow_hunt_stars: Array[int] = []
	var arrow_hunt_total_stars := 0
	var saved_star_values: Dictionary = {}
	var highest_star_level := ARROW_HUNT_LEVEL_COUNT - 1
	if config.has_section(SECTION_ARROW_HUNT):
		for key in config.get_section_keys(SECTION_ARROW_HUNT):
			if not key.begins_with("stars_"):
				continue
			var level_index := key.trim_prefix("stars_").to_int()
			if level_index < 0 or level_index > 1000000:
				continue
			var saved_stars: Variant = config.get_value(SECTION_ARROW_HUNT, key, 0)
			var safe_stars := clampi(int(saved_stars), 0, 3) if typeof(saved_stars) == TYPE_INT else 0
			saved_star_values[level_index] = safe_stars
			highest_star_level = maxi(highest_star_level, level_index)
	for level_index in range(highest_star_level + 1):
		var safe_stars := int(saved_star_values.get(level_index, 0))
		arrow_hunt_stars.append(safe_stars)
		arrow_hunt_total_stars += safe_stars
	var volume_value: Variant = config.get_value(SECTION_SETTINGS, KEY_MASTER_VOLUME, DEFAULT_MASTER_VOLUME)
	var streak_value: Variant = config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK, 0)
	var daily_arrows_value: Variant = config.get_value(SECTION_RECORDS, KEY_DAILY_ARROWS_REMOVED, 0)
	var skin_value: Variant = config.get_value(SECTION_ARROW_HUNT, KEY_ARROW_HUNT_SKIN, 0)
	var selected_skin := clampi(int(skin_value), 0, ARROW_HUNT_SKIN_UNLOCKS.size() - 1) if typeof(skin_value) == TYPE_INT else 0
	while selected_skin > 0 and arrow_hunt_total_stars < ARROW_HUNT_SKIN_UNLOCKS[selected_skin]:
		selected_skin -= 1
	var highest := clampi(int(highest_value), 0, last_level) if typeof(highest_value) == TYPE_INT else 0
	var current := clampi(int(current_value), 0, highest) if typeof(current_value) == TYPE_INT else 0
	return {
		"current_level": clampi(current, 0, last_level),
		"highest_unlocked": highest,
		"sound_enabled": sound_value if typeof(sound_value) == TYPE_BOOL else true,
		"haptics_enabled": haptics_value if typeof(haptics_value) == TYPE_BOOL else true,
		"reduced_motion_enabled": reduced_motion_value if typeof(reduced_motion_value) == TYPE_BOOL else false,
		"high_contrast_palette_enabled": high_contrast_value if typeof(high_contrast_value) == TYPE_BOOL else false,
		"large_text_enabled": large_text_value if typeof(large_text_value) == TYPE_BOOL else false,
		"tutorial_completed": tutorial_completed_value if typeof(tutorial_completed_value) == TYPE_BOOL else false,
		"arrow_hunt_tutorial_completed": arrow_tutorial_completed_value if typeof(arrow_tutorial_completed_value) == TYPE_BOOL else false,
		"wrap_arrow_intro_seen": wrap_intro_value if typeof(wrap_intro_value) == TYPE_BOOL else false,
		"double_arrow_intro_seen": double_intro_value if typeof(double_intro_value) == TYPE_BOOL else false,
		"arrow_hunt_unlocked_level": clampi(int(arrow_hunt_unlocked_value), 0, ARROW_HUNT_LEVEL_COUNT - 1) if typeof(arrow_hunt_unlocked_value) == TYPE_INT else 0,
		"arrow_hunt_stars": arrow_hunt_stars,
		"arrow_hunt_total_stars": arrow_hunt_total_stars,
		"arrow_hunt_skin": selected_skin,
		"master_volume": clampf(float(volume_value), 0.0, 1.0) if typeof(volume_value) in [TYPE_FLOAT, TYPE_INT] else DEFAULT_MASTER_VOLUME,
		"daily_streak": _safe_nonnegative_int(streak_value),
		"daily_arrows_removed": _safe_nonnegative_int(daily_arrows_value),
	}


static func save_arrow_hunt_progress(unlocked_level: int) -> void:
	var config := _load_config()
	config.set_value(SECTION_GAME, KEY_ARROW_HUNT_UNLOCKED_LEVEL, clampi(unlocked_level, 0, ARROW_HUNT_LEVEL_COUNT - 1))
	_save_config(config, "Arrow Hunt progress")


## Persists the deterministic level identity and removed IDs for an active run.
## hints_used was added inside v3; older v3 runs load with 0 hints used.
static func save_arrow_hunt_run(level_index: int, removed_ids: Array[int], move_count: int, is_daily: bool = false, daily_date: String = "", hints_used: int = 0) -> void:
	var config := _load_config()
	config.set_value(SECTION_ARROW_HUNT_RUN, "run_version", ARROW_HUNT_RUN_VERSION)
	config.set_value(SECTION_ARROW_HUNT_RUN, "level_index", maxi(0, level_index))
	config.set_value(SECTION_ARROW_HUNT_RUN, "removed_ids", removed_ids.duplicate())
	config.set_value(SECTION_ARROW_HUNT_RUN, "move_count", maxi(0, move_count))
	config.set_value(SECTION_ARROW_HUNT_RUN, "is_daily", is_daily)
	config.set_value(SECTION_ARROW_HUNT_RUN, "daily_date", daily_date if is_daily else "")
	config.set_value(SECTION_ARROW_HUNT_RUN, "hints_used", maxi(0, hints_used))
	_save_config(config, "Arrow Hunt run")


static func load_arrow_hunt_run() -> Dictionary:
	var config := _load_config()
	if not config.has_section(SECTION_ARROW_HUNT_RUN):
		return {}
	var version_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "run_version", 0)
	if typeof(version_value) != TYPE_INT or int(version_value) != ARROW_HUNT_RUN_VERSION:
		clear_arrow_hunt_run()
		return {}
	var level_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "level_index", -1)
	var removed_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "removed_ids", [])
	var moves_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "move_count", -1)
	var daily_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "is_daily", false)
	var date_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "daily_date", "")
	if typeof(level_value) != TYPE_INT or typeof(removed_value) != TYPE_ARRAY or typeof(moves_value) != TYPE_INT or typeof(daily_value) != TYPE_BOOL or typeof(date_value) != TYPE_STRING:
		clear_arrow_hunt_run()
		return {}
	var removed_ids: Array[int] = []
	for value in removed_value:
		if typeof(value) != TYPE_INT or value < 0 or removed_ids.has(value):
			clear_arrow_hunt_run()
			return {}
		removed_ids.append(value)
	var hints_value: Variant = config.get_value(SECTION_ARROW_HUNT_RUN, "hints_used", 0)
	var hints_used := maxi(0, int(hints_value)) if typeof(hints_value) == TYPE_INT else 0
	return {"run_version": ARROW_HUNT_RUN_VERSION, "level_index": maxi(0, level_value), "removed_ids": removed_ids, "move_count": maxi(0, moves_value), "is_daily": daily_value, "daily_date": date_value, "hints_used": hints_used}


static func clear_arrow_hunt_run() -> void:
	var config := _load_config()
	if config.has_section(SECTION_ARROW_HUNT_RUN):
		config.erase_section(SECTION_ARROW_HUNT_RUN)
		_save_config(config, "Arrow Hunt run cleanup")


## Playtest results: one Dictionary per pack level, keyed "level_<index>".
static func load_playtest_results() -> Dictionary:
	var config := _load_config()
	var out := {}
	if not config.has_section(SECTION_PLAYTEST):
		return out
	for key in config.get_section_keys(SECTION_PLAYTEST):
		var value: Variant = config.get_value(SECTION_PLAYTEST, key, {})
		if typeof(value) == TYPE_DICTIONARY:
			out[key] = value
	return out


static func save_playtest_result(level_index: int, entry: Dictionary) -> void:
	var config := _load_config()
	config.set_value(SECTION_PLAYTEST, "level_%d" % maxi(0, level_index), entry.duplicate())
	_save_config(config, "playtest result")


static func clear_playtest_results() -> void:
	var config := _load_config()
	if config.has_section(SECTION_PLAYTEST):
		config.erase_section(SECTION_PLAYTEST)
		_save_config(config, "playtest reset")


static func record_arrow_hunt_result(level_index: int, stars: int) -> int:
	var safe_level := maxi(0, level_index)
	var safe_stars := clampi(stars, 0, 3)
	var config := _load_config()
	var key := "stars_%02d" % safe_level
	var previous: Variant = config.get_value(SECTION_ARROW_HUNT, key, 0)
	var best := maxi(clampi(int(previous), 0, 3) if typeof(previous) == TYPE_INT else 0, safe_stars)
	config.set_value(SECTION_ARROW_HUNT, key, best)
	_save_config(config, "Arrow Hunt stars")
	return arrow_hunt_total_stars()


static func arrow_hunt_total_stars() -> int:
	var config := _load_config()
	var total := 0
	if config.has_section(SECTION_ARROW_HUNT):
		for key in config.get_section_keys(SECTION_ARROW_HUNT):
			if key.begins_with("stars_"):
				var value: Variant = config.get_value(SECTION_ARROW_HUNT, key, 0)
				if typeof(value) == TYPE_INT:
					total += clampi(int(value), 0, 3)
	return total


static func arrow_hunt_level_stars(level_index: int) -> int:
	var config := _load_config()
	var value: Variant = config.get_value(SECTION_ARROW_HUNT, "stars_%02d" % maxi(0, level_index), 0)
	return clampi(int(value), 0, 3) if typeof(value) == TYPE_INT else 0


static func set_arrow_hunt_skin(skin_index: int) -> bool:
	var safe_skin := clampi(skin_index, 0, ARROW_HUNT_SKIN_UNLOCKS.size() - 1)
	if arrow_hunt_total_stars() < ARROW_HUNT_SKIN_UNLOCKS[safe_skin]:
		return false
	var config := _load_config()
	config.set_value(SECTION_ARROW_HUNT, KEY_ARROW_HUNT_SKIN, safe_skin)
	_save_config(config, "Arrow Hunt style")
	return true


static func player_stats() -> Dictionary:
	var config := _load_config()
	var raw_levels: Variant = config.get_value(SECTION_RECORDS, KEY_UNIQUE_LEVELS, [])
	var unique_levels: Array[int] = []
	if typeof(raw_levels) == TYPE_ARRAY or typeof(raw_levels) == TYPE_PACKED_INT32_ARRAY:
		for value in raw_levels:
			if typeof(value) == TYPE_INT and value >= 0 and value < LevelCatalog.get_level_count() and not unique_levels.has(value):
				unique_levels.append(value)
	unique_levels.sort()
	var stats := {
		"unique_campaign_clears": unique_levels.size(),
		"total_clears": _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_TOTAL_CLEARS, 0)),
		"cubes_removed": _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_CUBES_REMOVED, 0)),
		"daily_clears": _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_CLEARS, 0)),
		"daily_streak": _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK, 0)),
		"daily_arrows_removed": _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_ARROWS_REMOVED, 0)),
		"unique_levels": unique_levels,
	}
	stats["achievements"] = PlayerRecords.unlocked_achievements(stats)
	return stats


static func is_daily_complete_today() -> bool:
	var config := _load_config()
	return str(config.get_value(SECTION_RECORDS, KEY_LAST_DAILY_DATE, "")) == PlayerRecords.current_date_key()


static func record_arrow_hunt_daily_completion(date_key: String, arrow_count: int) -> int:
	var completion_date := date_key if not date_key.is_empty() else PlayerRecords.current_date_key()
	var config := _load_config()
	var last_date := str(config.get_value(SECTION_RECORDS, KEY_LAST_DAILY_DATE, ""))
	if last_date != completion_date:
		var previous_streak := _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK, 0))
		var streak_date := str(config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK_DATE, ""))
		config.set_value(SECTION_RECORDS, KEY_DAILY_CLEARS, _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_CLEARS, 0)) + 1)
		config.set_value(SECTION_RECORDS, KEY_LAST_DAILY_DATE, completion_date)
		config.set_value(SECTION_RECORDS, KEY_DAILY_STREAK, PlayerRecords.streak_after(previous_streak, streak_date, completion_date))
		config.set_value(SECTION_RECORDS, KEY_DAILY_STREAK_DATE, completion_date)
		config.set_value(SECTION_RECORDS, KEY_TOTAL_CLEARS, _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_TOTAL_CLEARS, 0)) + 1)
		config.set_value(SECTION_RECORDS, KEY_DAILY_ARROWS_REMOVED, _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_ARROWS_REMOVED, 0)) + maxi(0, arrow_count))
	_save_config(config, "Arrow Hunt daily completion")
	return _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK, 0))


static func daily_challenge_level(highest_unlocked: int) -> int:
	var today := PlayerRecords.current_date_key()
	var config := _load_config()
	var saved_date: Variant = config.get_value(SECTION_RECORDS, KEY_DAILY_CHALLENGE_DATE, "")
	var saved_level: Variant = config.get_value(SECTION_RECORDS, KEY_DAILY_CHALLENGE_LEVEL, -1)
	if saved_date == today and typeof(saved_level) == TYPE_INT and saved_level >= 0 and saved_level <= highest_unlocked:
		return saved_level
	var safe_highest := clampi(highest_unlocked, 0, LevelCatalog.get_level_count() - 1)
	var selected := PlayerRecords.daily_level_index(today, safe_highest)
	config.set_value(SECTION_RECORDS, KEY_DAILY_CHALLENGE_DATE, today)
	config.set_value(SECTION_RECORDS, KEY_DAILY_CHALLENGE_LEVEL, selected)
	_save_config(config, "daily challenge")
	return selected


## Records a completed campaign or daily puzzle. Daily credit is idempotent per date.
## Returns achievement IDs newly unlocked by this completion.
static func record_completion(level_index: int, cube_count: int, is_daily: bool = false, date_key: String = "") -> Array[String]:
	var config := _load_config()
	var before := player_stats()
	var raw_levels: Variant = config.get_value(SECTION_RECORDS, KEY_UNIQUE_LEVELS, [])
	var unique_levels: Array[int] = []
	if typeof(raw_levels) == TYPE_ARRAY or typeof(raw_levels) == TYPE_PACKED_INT32_ARRAY:
		for value in raw_levels:
			if typeof(value) == TYPE_INT and value >= 0 and value < LevelCatalog.get_level_count() and not unique_levels.has(value):
				unique_levels.append(value)
	if not is_daily and level_index >= 0 and level_index < LevelCatalog.get_level_count() and not unique_levels.has(level_index):
		unique_levels.append(level_index)
		unique_levels.sort()
	config.set_value(SECTION_RECORDS, KEY_UNIQUE_LEVELS, unique_levels)
	config.set_value(SECTION_RECORDS, KEY_TOTAL_CLEARS, _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_TOTAL_CLEARS, 0)) + 1)
	config.set_value(SECTION_RECORDS, KEY_CUBES_REMOVED, _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_CUBES_REMOVED, 0)) + maxi(0, cube_count))
	if is_daily:
		var completion_date := date_key if not date_key.is_empty() else PlayerRecords.current_date_key()
		var last_date := str(config.get_value(SECTION_RECORDS, KEY_LAST_DAILY_DATE, ""))
		if last_date != completion_date:
			config.set_value(SECTION_RECORDS, KEY_DAILY_CLEARS, _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_CLEARS, 0)) + 1)
			config.set_value(SECTION_RECORDS, KEY_LAST_DAILY_DATE, completion_date)
			var previous_streak := _safe_nonnegative_int(config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK, 0))
			var streak_date := str(config.get_value(SECTION_RECORDS, KEY_DAILY_STREAK_DATE, ""))
			config.set_value(SECTION_RECORDS, KEY_DAILY_STREAK, PlayerRecords.streak_after(previous_streak, streak_date, completion_date))
			config.set_value(SECTION_RECORDS, KEY_DAILY_STREAK_DATE, completion_date)
	_save_config(config, "player records")
	var after := player_stats()
	var unlocked_before := PlayerRecords.unlocked_achievements(before)
	var unlocked_after := PlayerRecords.unlocked_achievements(after)
	var newly_unlocked: Array[String] = []
	for achievement_id in unlocked_after:
		if not unlocked_before.has(achievement_id):
			newly_unlocked.append(achievement_id)
	return newly_unlocked


## Volume is a float, so it has its own setter instead of the boolean-only
## save_setting() whitelist.
static func save_master_volume(value: float) -> void:
	var config := _load_config()
	config.set_value(SECTION_SETTINGS, KEY_MASTER_VOLUME, clampf(value, 0.0, 1.0))
	_save_config(config, "master volume")


static func save_setting(key: String, value: Variant) -> void:
	if key != KEY_SOUND and key != KEY_HAPTICS and key != KEY_REDUCED_MOTION \
		and key != KEY_HIGH_CONTRAST_PALETTE and key != KEY_LARGE_TEXT and key != KEY_TUTORIAL_COMPLETED \
		and key != KEY_ARROW_HUNT_TUTORIAL_COMPLETED \
		and key != KEY_WRAP_ARROW_INTRO_SEEN and key != KEY_DOUBLE_ARROW_INTRO_SEEN:
		push_warning("Ignoring unknown setting key: %s" % key)
		return
	if typeof(value) != TYPE_BOOL:
		push_warning("Ignoring non-boolean value for setting: %s" % key)
		return
	var config := _load_config()
	config.set_value(SECTION_SETTINGS, key, value)
	_save_config(config, "setting '%s'" % key)


## Selects a dedicated test profile. The production path is deliberately rejected
## so test setup cannot accidentally redirect writes back to player data.
static func set_test_storage_path(path: String) -> bool:
	if not path.begins_with(TEST_SAVE_PREFIX) or not path.ends_with(".cfg") or path == SAVE_PATH:
		push_error("Rejected unsafe test save path: %s" % path)
		return false
	_active_save_path = path
	return true


static func clear_test_storage_path() -> void:
	_active_save_path = SAVE_PATH


static func _load_config() -> ConfigFile:
	_migrate_legacy_user_directory_save()
	var config := ConfigFile.new()
	var err := config.load(_active_save_path)
	# A crash between the backup rotation and the rename of the temporary file
	# leaves no primary but an intact backup. Recover from it instead of
	# resetting to defaults; a fresh install has neither file and stays quiet.
	if err == ERR_FILE_NOT_FOUND and not FileAccess.file_exists(_backup_path()):
		return config
	# Some damaged files parse as an empty config without an error; a real save
	# always has at least one section, so an empty non-empty file is treated as
	# damaged rather than as a fresh install.
	if err == OK and (not config.get_sections().is_empty() or _file_is_empty(_active_save_path)):
		_migrate_if_needed(config)
		return config
	# A damaged file must not silently reset progression to defaults.
	push_warning("Save file %s could not be read (%s); trying the backup."
		% [_active_save_path, error_string(err)])
	var backup := ConfigFile.new()
	var backup_err := backup.load(_backup_path())
	if backup_err == OK:
		_migrate_if_needed(backup)
		push_warning("Recovered progress from %s." % _backup_path())
		# Repair the primary now, so the next save does not rotate the damaged
		# file over the only readable copy.
		var restore_err := backup.save(_active_save_path)
		if restore_err != OK:
			push_warning("Could not rewrite the recovered save: %s" % error_string(restore_err))
		return backup
	push_error("No readable save or backup at %s; using defaults." % _active_save_path)
	return ConfigFile.new()


## The former default user:// folder was derived from the project title. Preserve
## existing local progress when upgrading from the old Cube Away directory.
static func _migrate_legacy_user_directory_save() -> void:
	if _legacy_user_dir_migration_checked or _active_save_path != SAVE_PATH:
		return
	_legacy_user_dir_migration_checked = true
	if FileAccess.file_exists(ProjectSettings.globalize_path(SAVE_PATH)):
		return
	var app_data_dir := OS.get_data_dir().path_join("app_userdata")
	for old_dir_name in ["Cube Away", "CubeAway", "cube_away"]:
		var legacy_path := app_data_dir.path_join(old_dir_name).path_join("progress.cfg")
		if _migrate_save_from_path(legacy_path):
			push_warning("Migrated local progress from the previous Cube Away save folder.")
			return


static func _migrate_save_from_path(legacy_path: String) -> bool:
	var legacy := ConfigFile.new()
	var load_err := legacy.load(legacy_path)
	if load_err != OK:
		var legacy_backup := ConfigFile.new()
		load_err = legacy_backup.load(legacy_path + ".bak")
		if load_err == OK:
			legacy = legacy_backup
	if load_err != OK:
		return false
	_migrate_if_needed(legacy)
	_save_config(legacy, "legacy Exit Vector save migration")
	return FileAccess.file_exists(ProjectSettings.globalize_path(_active_save_path))


## Forward-only save migrations. A save written by a newer build is left
## untouched rather than guessed at or reset.
## Keys of the removed Zen mode. Dropped silently on load; earned stars stay.
const REMOVED_MODE_KEYS := [
	["settings", "arrow_hunt_zen_mode"],
	["arrow_hunt", "last_clear_was_zen"],
]


static func _drop_removed_mode_keys(config: ConfigFile) -> void:
	for entry in REMOVED_MODE_KEYS:
		if config.has_section_key(entry[0], entry[1]):
			config.erase_section_key(entry[0], entry[1])


static func _migrate_if_needed(config: ConfigFile) -> void:
	_drop_removed_mode_keys(config)
	var raw_version: Variant = config.get_value(SECTION_META, KEY_SCHEMA_VERSION, 0)
	var version := int(raw_version) if typeof(raw_version) == TYPE_INT else 0
	if version > SCHEMA_VERSION:
		push_warning("Save schema version %d is newer than this build (%d); leaving it untouched."
			% [version, SCHEMA_VERSION])
		return
	if version == SCHEMA_VERSION:
		return
	# Version 0 saves predate the meta section. No key has been renamed yet, so
	# stamping the current version is the whole migration and the next save
	# persists it.
	config.set_value(SECTION_META, KEY_SCHEMA_VERSION, SCHEMA_VERSION)


static func _backup_path() -> String:
	return _active_save_path + ".bak"


static func _file_is_empty(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return true
	var empty := file.get_length() == 0
	file.close()
	return empty


## Writes to a temporary file, keeps the previous file as `.bak`, then renames
## the temporary file into place, so a process kill cannot leave a half file.
## Number of save writes attempted this session; tests use it to check batching.
static var write_count := 0


static func _save_config(config: ConfigFile, label: String) -> void:
	write_count += 1
	config.set_value(SECTION_META, KEY_SCHEMA_VERSION, SCHEMA_VERSION)
	var target := _active_save_path
	var temp := target + ".tmp"
	var absolute_directory := ProjectSettings.globalize_path(target.get_base_dir())
	var make_directory_err := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if make_directory_err != OK and make_directory_err != ERR_ALREADY_EXISTS:
		push_error("Could not create the save directory for %s: %s" % [label, error_string(make_directory_err)])
		return
	var err := config.save(temp)
	if err != OK:
		push_error("Could not save %s: %s" % [label, error_string(err)])
		return
	var dir := DirAccess.open(target.get_base_dir())
	if dir == null:
		push_error("Could not open the save directory for %s" % label)
		DirAccess.remove_absolute(temp)
		return
	var target_name := target.get_file()
	var temp_name := temp.get_file()
	var backup_name := target_name + ".bak"
	if dir.file_exists(target_name):
		if dir.file_exists(backup_name):
			dir.remove(backup_name)
		var backup_err := dir.rename(target_name, backup_name)
		if backup_err != OK:
			push_warning("Could not refresh the save backup: %s" % error_string(backup_err))
	var rename_err := dir.rename(temp_name, target_name)
	if rename_err != OK:
		push_error("Could not replace %s: %s" % [label, error_string(rename_err)])
		DirAccess.remove_absolute(temp)


static func _safe_nonnegative_int(value: Variant) -> int:
	return maxi(0, value) if typeof(value) == TYPE_INT else 0
