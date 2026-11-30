class_name SaveManager
extends RefCounted
## Manages game progression and settings persistence.
##
## Uses ConfigFile saved to user://progress.cfg. Gracefully handles missing
## or corrupted files by resetting to safe defaults without crashing.

const SAVE_PATH := "user://progress.cfg"
const SECTION_GAME := "game"
const KEY_CURRENT_LEVEL := "current_level_index"
const KEY_HIGHEST_UNLOCKED := "highest_unlocked_level"

const SECTION_SETTINGS := "settings"
const KEY_SOUND := "sound_enabled"
const KEY_HAPTICS := "haptics_enabled"


static func save_progress(current_level: int, highest_unlocked: int) -> void:
	var config := ConfigFile.new()
	var _err := config.load(SAVE_PATH)
	config.set_value(SECTION_GAME, KEY_CURRENT_LEVEL, current_level)
	config.set_value(SECTION_GAME, KEY_HIGHEST_UNLOCKED, highest_unlocked)
	config.save(SAVE_PATH)


static func load_progress() -> Dictionary:
	var config := ConfigFile.new()
	var err := config.load(SAVE_PATH)
	var max_levels := LevelCatalog.get_level_count()
	if err != OK:
		return {
			"current_level": 0,
			"highest_unlocked": 0,
			"sound_enabled": true,
			"haptics_enabled": true,
		}

	var current: int = config.get_value(SECTION_GAME, KEY_CURRENT_LEVEL, 0)
	var highest: int = config.get_value(SECTION_GAME, KEY_HIGHEST_UNLOCKED, 0)
	var sound: bool = config.get_value(SECTION_SETTINGS, KEY_SOUND, true)
	var haptics: bool = config.get_value(SECTION_SETTINGS, KEY_HAPTICS, true)

	return {
		"current_level": clampi(current, 0, maxi(0, max_levels - 1)),
		"highest_unlocked": clampi(highest, 0, maxi(0, max_levels - 1)),
		"sound_enabled": sound,
		"haptics_enabled": haptics,
	}


static func save_setting(key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	var _err := config.load(SAVE_PATH)
	config.set_value(SECTION_SETTINGS, key, value)
	config.save(SAVE_PATH)
