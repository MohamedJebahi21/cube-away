extends SceneTree
## Headless test runner.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
##
## Exit code 0 = all passed, 1 = failures. Nothing is reported as passing here
## unless it was actually executed by this process.


func _initialize() -> void:
	var failures: Array[String] = []
	failures.append_array(TestPuzzleGrid.run())
	failures.append_array(TestLevel01.run())
	failures.append_array(TestCampaign.run())

	print("")
	if failures.is_empty():
		print("RESULT: all puzzle-rule and campaign tests passed")
		quit(0)
		return

	print("RESULT: %d failure(s)" % failures.size())
	for failure in failures:
		print("  - ", failure)
	quit(1)
