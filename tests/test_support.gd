extends RefCounted
## Shared isolated-save fixture for headless tests that touch SaveManager.

static var _active_path := ""


static func configure(label: String) -> String:
	if label.is_empty() or label.contains("/") or label.contains("\\"):
		push_error("Test save fixture requires a simple label")
		return ""
	var path := "%s%s-%d-%d.cfg" % [
		SaveManager.TEST_SAVE_PREFIX,
		label,
		OS.get_process_id(),
		Time.get_ticks_usec(),
	]
	if path == SaveManager.SAVE_PATH or not SaveManager.set_test_storage_path(path):
		return ""
	_active_path = path
	var absolute_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(absolute_path):
		var err := DirAccess.remove_absolute(absolute_path)
		if err != OK:
			push_error("Could not clear stale isolated test save: %s" % error_string(err))
			SaveManager.clear_test_storage_path()
			_active_path = ""
			return ""
	print("ISOLATED_SAVE_PATH=%s" % path)
	SaveManager.save_setting(SaveManager.KEY_TUTORIAL_COMPLETED, true)
	return path


static func cleanup() -> void:
	if _active_path.is_empty():
		return
	var absolute_path := ProjectSettings.globalize_path(_active_path)
	if FileAccess.file_exists(absolute_path):
		var err := DirAccess.remove_absolute(absolute_path)
		if err != OK:
			push_error("Could not remove isolated test save: %s" % error_string(err))
	SaveManager.clear_test_storage_path()
	_active_path = ""
