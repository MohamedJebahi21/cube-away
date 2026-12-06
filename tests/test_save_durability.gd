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


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
