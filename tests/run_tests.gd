extends SceneTree
## Headless test runner.
##
##   godot --headless --path . --script res://tests/run_tests.gd
##
## Exit code 0 = all passed, 1 = failures. Nothing is reported as passing here
## unless it was actually executed by this process.

const TestPuzzleGridScript = preload("res://tests/test_puzzle_grid.gd")
const TestLevel01Script = preload("res://tests/test_level_01.gd")
const TestCampaignScript = preload("res://tests/test_campaign.gd")


func _initialize() -> void:
	var failures: Array[String] = []
	failures.append_array(TestPuzzleGridScript.run())
	failures.append_array(TestLevel01Script.run())
	failures.append_array(TestCampaignScript.run())

	print("")
	if failures.is_empty():
		print("RESULT: all puzzle-rule and campaign tests passed")
		quit(0)
		return

	print("RESULT: %d failure(s)" % failures.size())
	for failure in failures:
		print("  - ", failure)
	quit(1)
