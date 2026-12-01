extends SceneTree
## Deliberate failure probe for verifying tests write only to an isolated save.

const SaveFixture = preload("res://tests/test_support.gd")


func _initialize() -> void:
	var path := SaveFixture.configure("forced-failure")
	if path.is_empty():
		quit(2)
		return
	SaveManager.save_progress(4, 7)
	print("FORCED_FAILURE_PROBE: expected exit 23 after isolated write")
	quit(23)
