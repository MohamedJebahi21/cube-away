class_name TestRemovalComboTracker
extends RefCounted
## Verifies combo tracking without depending on the real clock.

const REMOVAL_COMBO_TRACKER_SCRIPT: Script = preload("res://scripts/game/removal_combo_tracker.gd")

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[removal combo]")
	var tracker = REMOVAL_COMBO_TRACKER_SCRIPT.new()
	_check(failures, tracker.register_removal(1000) == 0, "first removal starts at baseline level")
	_check(failures, tracker.register_removal(1800) == 1, "removal within 800 ms advances combo")
	_check(failures, tracker.register_removal(2601) == 0, "pause longer than 800 ms resets combo")
	var step := 0
	for index in 10:
		step = tracker.register_removal(2700 + index)
	_check(failures, step == 5, "combo is capped at max step")
	_check(failures, tracker.register_removal(2000) == 0, "backward timestamp resets combo")
	tracker.reset()
	_check(failures, tracker.register_removal(3000) == 0, "manual reset returns to baseline")
	return failures


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
