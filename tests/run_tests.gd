extends SceneTree
## Headless test runner.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
##
## Exit code 0 = all passed, 1 = failures. Nothing is reported as passing here
## unless it was actually executed by this process.

const SaveFixture = preload("res://tests/test_support.gd")


func _initialize() -> void:
	if SaveFixture.configure("unit").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	var failures: Array[String] = []
	failures.append_array(TestPuzzleGrid.run())
	failures.append_array(TestLevel01.run())
	failures.append_array(TestCampaign.run())
	failures.append_array(TestPlayerRecords.run())

	print("")
	if failures.is_empty():
		print("RESULT: all puzzle, campaign, and player-record tests passed")
		SaveFixture.cleanup()
		quit(0)
		return

	print("RESULT: %d failure(s)" % failures.size())
	for failure in failures:
		print("  - ", failure)
	SaveFixture.cleanup()
	quit(1)
