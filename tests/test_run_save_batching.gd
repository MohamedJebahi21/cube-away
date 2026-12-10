extends RefCounted
## Checks that Arrow Hunt run changes are batched into one save write, and that
## backgrounding, pausing and leaving flush a pending write immediately.

const ARROW_HUNT_SCENE := preload("res://scenes/arrow_hunt.tscn")
const HOME_MENU := preload("res://scripts/ui/home_menu.gd")


static func run(tree: SceneTree) -> Array[String]:
	var failures: Array[String] = []
	print("[Arrow Hunt save batching]")
	SaveManager.clear_arrow_hunt_run()
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, true)
	HOME_MENU.set_assist_remove_arrow_enabled(false)
	var mode := ARROW_HUNT_SCENE.instantiate() as Node3D
	tree.root.add_child(mode)
	await tree.process_frame
	await tree.process_frame
	var grid := mode.get("_grid") as ArrowHuntGrid

	# Remove a few free arrows directly in the grid, then mark the run dirty
	# once per change, as taps do.
	var writes_before := SaveManager.write_count
	var removed := 0
	for tap in 50:
		var free_ids := grid.free_arrows_sorted()
		if removed < 5 and not free_ids.is_empty() and grid.remaining_count() > 1:
			grid.try_remove(free_ids[0])
			mode.set("_move_count", int(mode.get("_move_count")) + 1)
			removed += 1
		mode.call("_persist_current_run")
	_check(failures, removed > 0, "the level has removable arrows for the batching check")
	_check(failures, SaveManager.write_count == writes_before, "50 run changes inside the 2 s window write nothing yet (wrote %d)" % (SaveManager.write_count - writes_before))
	_check(failures, bool(mode.call("_run_save_pending")), "a run save is pending after the changes")

	# Backgrounding flushes immediately, with every change so far.
	mode.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(failures, SaveManager.write_count == writes_before + 1, "backgrounding the app flushes the pending run save in one write")
	_check(failures, not bool(mode.call("_run_save_pending")), "nothing is pending after the flush")
	var saved := SaveManager.load_arrow_hunt_run()
	_check(failures, saved.get("removed_ids", []).size() == removed, "the flushed run holds every removal made before backgrounding")

	# The timer itself writes once when it fires.
	mode.call("_persist_current_run")
	var writes_before_timer := SaveManager.write_count
	var timer := mode.get("_run_save_timer") as Timer
	timer.wait_time = 0.05
	timer.start()
	await tree.create_timer(0.2).timeout
	_check(failures, SaveManager.write_count == writes_before_timer + 1, "the batching timer writes once when it fires")

	# Leaving the scene with a pending change flushes it.
	mode.call("_persist_current_run")
	var writes_before_exit := SaveManager.write_count
	tree.root.remove_child(mode)
	_check(failures, SaveManager.write_count == writes_before_exit + 1, "leaving the scene flushes a pending run save")
	mode.free()
	await tree.process_frame
	SaveManager.clear_arrow_hunt_run()
	return failures


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	if condition:
		print("  PASS  %s" % message)
	else:
		print("  FAIL  %s" % message)
		failures.append(message)
