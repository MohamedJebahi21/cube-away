extends SceneTree
## Headless test runner.
##
##   godot --headless --path . --script res://tests/run_tests.gd
##
## Exit code 0 = all passed, 1 = failures. Nothing is reported as passing here
## unless it was actually executed by this process.

const SaveFixture = preload("res://tests/test_support.gd")
const TestPuzzleGridScript = preload("res://tests/test_puzzle_grid.gd")
const TestLevel01Script = preload("res://tests/test_level_01.gd")
const TestCampaignScript = preload("res://tests/test_campaign.gd")
const TestRemovalComboScript = preload("res://tests/test_removal_combo_tracker.gd")
const TestMasteryRatingScript = preload("res://tests/test_mastery_rating.gd")
const TestMultiFaceModeScript = preload("res://tests/test_multiface_mode.gd")
const TestArrowHuntDataScript = preload("res://tests/test_arrow_hunt_data.gd")
const TestArrowHuntGenerationScript = preload("res://tests/test_arrow_hunt_generation.gd")
const TestArrowHuntFailureFlowScript = preload("res://tests/test_arrow_hunt_failure_flow.gd")
const TestFacetedShapesScript = preload("res://tests/test_faceted_shapes.gd")
const TestPlayerRecordsScript = preload("res://tests/test_player_records.gd")
const TestSaveDurabilityScript = preload("res://tests/test_save_durability.gd")
const TestRunSaveBatchingScript = preload("res://tests/test_run_save_batching.gd")
const TestLevelIndependenceScript = preload("res://tests/test_level_independence.gd")
const TestPartitionGeneratorScript = preload("res://tests/test_partition_generator.gd")
const TestFaceVarietyScript = preload("res://tests/test_face_variety.gd")
const TestCampaignPacksScript = preload("res://tests/test_campaign_packs.gd")
const TestLevelPackScript = preload("res://tests/test_level_pack.gd")
const TestHintsAndPlaytestScript = preload("res://tests/test_hints_and_playtest.gd")


func _initialize() -> void:
	if SaveFixture.configure("unit").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	var failures: Array[String] = []
	failures.append_array(TestPuzzleGridScript.run())
	failures.append_array(TestMultiFaceModeScript.run())
	failures.append_array(TestArrowHuntDataScript.run())
	failures.append_array(TestLevelIndependenceScript.run())
	failures.append_array(TestPartitionGeneratorScript.run())
	failures.append_array(TestFaceVarietyScript.run())
	failures.append_array(TestCampaignPacksScript.run())
	failures.append_array(TestLevelPackScript.run())
	failures.append_array(TestArrowHuntGenerationScript.run())
	failures.append_array(TestFacetedShapesScript.run())
	failures.append_array(TestLevel01Script.run())
	failures.append_array(TestCampaignScript.run())
	failures.append_array(TestRemovalComboScript.run())
	failures.append_array(TestMasteryRatingScript.run())
	failures.append_array(TestPlayerRecordsScript.run())
	failures.append_array(TestSaveDurabilityScript.run())
	failures.append_array(await TestArrowHuntFailureFlowScript.run(self))
	failures.append_array(await TestRunSaveBatchingScript.run(self))
	failures.append_array(await TestHintsAndPlaytestScript.run(self))

	print("")
	if failures.is_empty():
		print("RESULT: all puzzle, campaign, Arrow Hunt, combo, mastery-rating, player-record, and faceted-shapes tests passed")
		SaveFixture.cleanup()
		quit(0)
		return

	print("RESULT: %d failure(s)" % failures.size())
	for failure in failures:
		print("  - ", failure)
	SaveFixture.cleanup()
	quit(1)
