class_name TestSaveDurability
extends RefCounted
## Verifies the save file's schema version, atomic replacement and backup
## recovery, using the isolated test storage fixture.

const SaveFixture = preload("res://tests/test_support.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Save durability]")
	var path := SaveFixture.configure("durability")
	if path.is_empty():
		_check(failures, false, "isolated save storage is configured")
		return failures
	_test_schema_version(failures, path)
	_test_backup_rotation(failures, path)
	_test_corrupt_primary_recovers(failures, path)
	_test_missing_primary_recovers(failures, path)
	_test_legacy_save_migrates(failures, path)
	_test_previous_project_folder_migration(failures, path)
	_test_arrow_hunt_run_round_trip(failures, path)
	_test_no_temp_file_left_behind(failures, path)
	SaveFixture.cleanup()
	return failures


static func _test_schema_version(failures: Array[String], path: String) -> void:
	SaveManager.save_progress(1, 3)
	var config := ConfigFile.new()
	var err := config.load(path)
	_check(failures, err == OK, "a saved file loads")
	if err != OK:
		return
	var version: Variant = config.get_value(SaveManager.SECTION_META, SaveManager.KEY_SCHEMA_VERSION, -1)
	_check(
		failures,
		typeof(version) == TYPE_INT and int(version) == SaveManager.SCHEMA_VERSION,
		"the save records the current schema version (%s)" % str(version)
	)


static func _test_backup_rotation(failures: Array[String], path: String) -> void:
	SaveManager.save_progress(2, 7)
	_check(failures, FileAccess.file_exists(path + ".bak"), "a second save keeps the previous file as a backup")
	var backup := ConfigFile.new()
	var err := backup.load(path + ".bak")
	_check(failures, err == OK, "the backup file loads")
	if err != OK:
		return
	_check(
		failures,
		int(backup.get_value(SaveManager.SECTION_GAME, SaveManager.KEY_HIGHEST_UNLOCKED, -1)) == 3,
		"the backup keeps the previous unlock value"
	)


static func _test_corrupt_primary_recovers(failures: Array[String], path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_check(failures, file != null, "the primary save can be overwritten for the corruption case")
	if file == null:
		return
	file.store_string("this is not a config file\n[[[")
	file.close()
	var progress := SaveManager.load_progress()
	_check(
		failures,
		int(progress.get("highest_unlocked", -1)) == 3,
		"an unreadable primary file falls back to the backup instead of defaults"
	)
	# The repaired state must persist again over the damaged file.
	SaveManager.save_progress(4, 9)
	_check(
		failures,
		int(SaveManager.load_progress().get("highest_unlocked", -1)) == 9,
		"a save after recovery replaces the damaged file"
	)


static func _test_missing_primary_recovers(failures: Array[String], path: String) -> void:
	# Simulates a process kill between "rotate to .bak" and "rename .tmp".
	DirAccess.remove_absolute(path)
	_check(failures, not FileAccess.file_exists(path), "the primary save can be missing for the interruption case")
	var progress := SaveManager.load_progress()
	_check(
		failures,
		int(progress.get("highest_unlocked", -1)) == 3,
		"a missing primary file recovers from the backup instead of resetting"
	)


static func _test_legacy_save_migrates(failures: Array[String], path: String) -> void:
	# A pre-schema save has game data but no meta section. Loading it must keep
	# the data, and the next save must stamp the current schema version.
	var legacy := ConfigFile.new()
	legacy.set_value(SaveManager.SECTION_GAME, SaveManager.KEY_HIGHEST_UNLOCKED, 5)
	var write_err := legacy.save(path)
	_check(failures, write_err == OK, "a legacy save without a schema section can be written")
	_check(
		failures,
		int(SaveManager.load_progress().get("highest_unlocked", -1)) == 5,
		"a legacy save loads its data instead of being discarded"
	)
	SaveManager.save_progress(5, 5)
	var migrated := ConfigFile.new()
	var load_err := migrated.load(path)
	_check(failures, load_err == OK, "the migrated save still loads")
	_check(
		failures,
		int(migrated.get_value(SaveManager.SECTION_META, SaveManager.KEY_SCHEMA_VERSION, -1)) == SaveManager.SCHEMA_VERSION,
		"a legacy save is stamped with the current schema version"
	)


static func _test_no_temp_file_left_behind(failures: Array[String], path: String) -> void:
	_check(failures, not FileAccess.file_exists(path + ".tmp"), "no temporary save file is left behind")


static func _test_arrow_hunt_run_round_trip(failures: Array[String], path: String) -> void:
	var removed: Array[int] = [2, 7]
	SaveManager.save_arrow_hunt_run(4, removed, 2)
	var run := SaveManager.load_arrow_hunt_run()
	_check(failures, int(run.get("run_version", -1)) == SaveManager.ARROW_HUNT_RUN_VERSION, "new Arrow Hunt runs carry their in-progress version")
	_check(failures, int(run.get("level_index", -1)) == 4, "an in-progress run keeps its campaign level")
	_check(failures, run.get("removed_ids", []) == removed and int(run.get("move_count", -1)) == 2, "an in-progress run restores removed arrows and move count")
	_check(failures, not run.has("zen_mode") and not bool(run.get("is_daily", true)), "an in-progress run restores its campaign identity")
	SaveManager.save_arrow_hunt_run(0, [3], 1, true, "20261206")
	run = SaveManager.load_arrow_hunt_run()
	_check(failures, bool(run.get("is_daily", false)) and str(run.get("daily_date", "")) == "20261206", "a daily run retains its date identity")
	SaveManager.clear_arrow_hunt_run()
	_check(failures, SaveManager.load_arrow_hunt_run().is_empty(), "completed or discarded run state can be cleared")
	SaveManager.save_arrow_hunt_progress(7)
	SaveManager.record_arrow_hunt_result(3, 2)
	SaveManager.save_arrow_hunt_run(3, [2], 1)
	var legacy_run_config := ConfigFile.new()
	_check(failures, legacy_run_config.load(path) == OK, "an old single-tile run fixture can be loaded")
	legacy_run_config.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "run_version", SaveManager.ARROW_HUNT_RUN_VERSION - 1)
	_check(failures, legacy_run_config.save(path) == OK, "an old run version fixture can be written")
	_check(failures, SaveManager.load_arrow_hunt_run().is_empty(), "an old single-tile Arrow Hunt run is discarded safely")
	var progress_after_discard := SaveManager.load_progress()
	var preserved_stars: Array = progress_after_discard.get("arrow_hunt_stars", [])
	_check(
		failures,
		int(progress_after_discard.get("arrow_hunt_unlocked_level", -1)) == 7 and preserved_stars.size() > 3 and int(preserved_stars[3]) == 2,
		"discarding an old run preserves Arrow Hunt unlocks and stars"
	)
	_check(failures, SaveManager.SCHEMA_VERSION == 1, "the progress schema version stays unchanged")
	var malformed := ConfigFile.new()
	malformed.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "level_index", 0)
	malformed.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "run_version", SaveManager.ARROW_HUNT_RUN_VERSION)
	malformed.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "removed_ids", ["not-an-arrow-id"])
	malformed.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "move_count", 1)
	malformed.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "is_daily", false)
	malformed.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "daily_date", "")
	_check(failures, malformed.save(path) == OK, "a malformed run snapshot fixture can be written")
	_check(failures, SaveManager.load_arrow_hunt_run().is_empty(), "malformed run data is discarded instead of trusted")
	_test_removed_mode_keys_dropped(failures, path)


static func _test_removed_mode_keys_dropped(failures: Array[String], path: String) -> void:
	var legacy := ConfigFile.new()
	legacy.set_value(SaveManager.SECTION_META, SaveManager.KEY_SCHEMA_VERSION, SaveManager.SCHEMA_VERSION)
	legacy.set_value(SaveManager.SECTION_SETTINGS, "arrow_hunt_zen_mode", true)
	legacy.set_value(SaveManager.SECTION_ARROW_HUNT, "last_clear_was_zen", true)
	legacy.set_value(SaveManager.SECTION_ARROW_HUNT, "stars_02", 1)
	legacy.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "run_version", 2)
	legacy.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "level_index", 2)
	legacy.set_value(SaveManager.SECTION_ARROW_HUNT_RUN, "zen_mode", true)
	_check(failures, legacy.save(path) == OK, "a save with the removed mode's keys can be written")
	var progress := SaveManager.load_progress()
	var stars: Array = progress.get("arrow_hunt_stars", [])
	_check(failures, stars.size() > 2 and int(stars[2]) == 1, "stars earned under the removed mode are kept")
	_check(failures, not progress.has("arrow_hunt_zen_mode"), "progress no longer exposes the removed mode")
	_check(failures, SaveManager.load_arrow_hunt_run().is_empty(), "an in-progress run from the removed mode is discarded")
	SaveManager.save_master_volume(0.5)
	var rewritten := ConfigFile.new()
	rewritten.load(path)
	_check(failures, not rewritten.has_section_key(SaveManager.SECTION_SETTINGS, "arrow_hunt_zen_mode") and not rewritten.has_section_key(SaveManager.SECTION_ARROW_HUNT, "last_clear_was_zen"), "the removed mode's keys are dropped on the next save")


static func _test_previous_project_folder_migration(failures: Array[String], path: String) -> void:
	var legacy_path := path + ".old-project-folder"
	var legacy := ConfigFile.new()
	legacy.set_value(SaveManager.SECTION_GAME, SaveManager.KEY_HIGHEST_UNLOCKED, 8)
	_check(failures, legacy.save(legacy_path) == OK, "a previous-folder save fixture can be written")
	for target in [path, path + ".bak"]:
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
	_check(failures, SaveManager._migrate_save_from_path(legacy_path), "a prior project-folder save imports to the configured user directory")
	_check(failures, int(SaveManager.load_progress().get("highest_unlocked", -1)) == 8, "folder migration preserves unlocked progress")
	DirAccess.remove_absolute(legacy_path)
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
