extends SceneTree
## Fast subset for local iteration: save, data, failure flow and batching.

const SaveFixture = preload("res://tests/test_support.gd")


func _initialize() -> void:
	if SaveFixture.configure("focused").is_empty():
		quit(2)
		return
	var failures: Array[String] = []
	failures.append_array(preload("res://tests/test_level_independence.gd").run())
	failures.append_array(preload("res://tests/test_arrow_hunt_data.gd").run())
	failures.append_array(preload("res://tests/test_save_durability.gd").run())
	failures.append_array(await preload("res://tests/test_arrow_hunt_failure_flow.gd").run(self))
	failures.append_array(await preload("res://tests/test_run_save_batching.gd").run(self))
	print("RESULT: %d failure(s)" % failures.size())
	SaveFixture.cleanup()
	quit(0 if failures.is_empty() else 1)
