extends SceneTree
## Verifies that the removed cue prototype stays out of the HUD and the
## performance overlay is debug-only and opt-in.

const SaveFixture = preload("res://tests/test_support.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	if SaveFixture.configure("debug-overlay").is_empty():
		print("RESULT: could not configure isolated test storage")
		quit(2)
		return
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var hud := main.get_node("HUD") as HUD
	_check(hud.find_child("IndicatorPrototypeToggle", true, false) == null, "cue-mode switching UI is removed")
	_check(hud.find_child("PerformanceDebugToggle", true, false) == null or OS.is_debug_build(), "performance toggle is absent from release builds")
	if OS.is_debug_build():
		var toggle := hud.find_child("PerformanceDebugToggle", true, false) as Button
		var metrics := hud.find_child("PerformanceMetrics", true, false) as Label
		_check(toggle != null and toggle.text == "PERF: OFF", "debug performance toggle defaults off")
		_check(metrics != null and not metrics.visible, "performance metrics start hidden")
		if toggle != null and metrics != null:
			toggle.pressed.emit()
			_check(metrics.visible and toggle.text == "PERF: ON", "metrics appear only after enabling the debug toggle")
			toggle.pressed.emit()
			_check(not metrics.visible, "metrics hide when the debug toggle is disabled")
	SaveFixture.cleanup()
	main.queue_free()
	print("RESULT: %d failure(s)" % _failures.size())
	for failure in _failures:
		print("  - ", failure)
	quit(1 if not _failures.is_empty() else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_failures.append(label)
