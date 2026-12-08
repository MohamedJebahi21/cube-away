extends RefCounted
## Exercises real Arrow Hunt failure, resume, Assist, and Zen flows in a scene.

const ARROW_HUNT_SCENE := preload("res://scenes/arrow_hunt.tscn")
const HOME_MENU := preload("res://scripts/ui/home_menu.gd")
const SCORING := preload("res://scripts/core/arrow_hunt_scoring.gd")


static func run(tree: SceneTree) -> Array[String]:
	var failures: Array[String] = []
	print("[Arrow Hunt failure flow]")
	SaveManager.clear_arrow_hunt_run()
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, false)
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, true)
	HOME_MENU.set_assist_remove_arrow_enabled(false)

	var mode := ARROW_HUNT_SCENE.instantiate() as Node3D
	tree.root.add_child(mode)
	await tree.process_frame
	await tree.process_frame
	var grid := mode.get("_grid") as ArrowHuntGrid
	var blocked_id := _find_blocked_id(grid)
	_check(failures, blocked_id >= 0, "generated Challenge level contains a blocked arrow for the tap flow")
	if blocked_id >= 0:
		for mistake in 3:
			mode.call("_try_remove", blocked_id)
			await _wait_for_bounce(tree, mode, blocked_id)
			if mistake == 1:
				_check(failures, not _failure_card_visible(mode), "the first two blocked taps do not end Challenge")
		_check(failures, int(mode.call("_blocked_tap_count")) == 3, "the third blocked tap is recorded in the existing move count")
		_check(failures, _failure_card_visible(mode), "the third blocked tap opens the out-of-stars card")
		var saved_run := SaveManager.load_arrow_hunt_run()
		_check(failures, int(saved_run.get("move_count", 0)) == 3 and saved_run.get("removed_ids", []).is_empty(), "failed Challenge run saves the same move-count and removed-ID fields")

	mode.free()
	await tree.process_frame
	var resumed_mode := ARROW_HUNT_SCENE.instantiate() as Node3D
	tree.root.add_child(resumed_mode)
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	_check(failures, int(resumed_mode.call("_blocked_tap_count")) == 3, "resumed Challenge restores all three blocked taps")
	_check(failures, _failure_card_visible(resumed_mode), "resuming a three-mistake run reopens the failure card")

	resumed_mode.call("_set_zen_mode", true)
	await tree.process_frame
	var zen_grid := resumed_mode.get("_grid") as ArrowHuntGrid
	var zen_blocked_id := _find_blocked_id(zen_grid)
	if zen_blocked_id >= 0:
		resumed_mode.call("_try_remove", zen_blocked_id)
		await _wait_for_bounce(tree, resumed_mode, zen_blocked_id)
	_check(failures, not _failure_card_visible(resumed_mode), "Zen remains playable after blocked taps and never shows the failure card")
	_check(failures, not SCORING.is_out_of_challenge_stars(3, 1, true), "Zen is excluded from the Challenge failure rule")

	resumed_mode.call("_set_zen_mode", false)
	await tree.process_frame
	HOME_MENU.set_assist_remove_arrow_enabled(true)
	resumed_mode.call("_on_accessible_clear_move_requested")
	var assist_grid := resumed_mode.get("_grid") as ArrowHuntGrid
	var removed_count := assist_grid.removed_ids_sorted().size() if assist_grid != null else 0
	var move_count := int(resumed_mode.get("_move_count"))
	_check(failures, bool(resumed_mode.get("_assist_used")), "assisted clear marks the run as assisted")
	_check(failures, removed_count == 1 and move_count == 1 and SCORING.blocked_tap_count(move_count, removed_count) == 0, "assisted clears increase move and removal counts equally, so they do not consume mistake stars")
	for _frame in 180:
		await tree.process_frame
		var flights: Dictionary = resumed_mode.get("_line_flights_by_arrow")
		if flights.is_empty():
			break

	HOME_MENU.set_assist_remove_arrow_enabled(false)
	SaveManager.clear_arrow_hunt_run()
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, true)
	resumed_mode.free()
	await tree.process_frame
	await tree.process_frame
	if not failures.is_empty():
		for failure in failures:
			print("  FAIL: ", failure)
	return failures


static func _find_blocked_id(grid: ArrowHuntGrid) -> int:
	if grid == null:
		return -1
	for arrow_id in grid.active_ids_sorted():
		if not grid.is_free(arrow_id):
			return arrow_id
	return -1


static func _wait_for_bounce(tree: SceneTree, mode: Node, arrow_id: int) -> void:
	for _frame in 180:
		await tree.process_frame
		var animating: Dictionary = mode.get("_animating_arrow_ids")
		if not animating.has(arrow_id):
			return


static func _failure_card_visible(mode: Node) -> bool:
	var hud := mode.get_node_or_null("HUD") as CanvasLayer
	var fail_overlay := hud.get("_fail_overlay") as Control if hud != null else null
	return fail_overlay != null and fail_overlay.visible


static func _check(failures: Array[String], condition: bool, description: String) -> void:
	if condition:
		return
	failures.append(description)
