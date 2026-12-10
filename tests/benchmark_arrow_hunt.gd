extends SceneTree
## Headless micro-benchmark for Arrow Hunt hot paths. CPU only (no GPU cost).
##   godot --headless --path . --script res://tests/benchmark_arrow_hunt.gd
## Uses only APIs that exist before and after the performance pass, so the same
## file can be run on an older checkout for a before/after comparison.

const RENDERER_SCRIPT := preload("res://scripts/visuals/arrow_hunt_renderer.gd")
const LEVELS := [11, 35]


func _initialize() -> void:
	for level_index in LEVELS:
		var level := ArrowHuntGenerator.new().build_level(level_index, 7919 + level_index * 104729)
		var grid := ArrowHuntGrid.new(level)
		var ids := grid.active_ids_sorted()
		var renderer := RENDERER_SCRIPT.new() as Node3D
		root.add_child(renderer)
		renderer.call("setup", level, grid)
		# Rules: free-arrow scan, as hints/tutorial/assist do.
		var t := Time.get_ticks_usec()
		var rounds := 20
		for _r in rounds:
			for arrow_id in ids:
				grid.is_free(arrow_id)
		var is_free_us := float(Time.get_ticks_usec() - t) / float(rounds * ids.size())
		# One tap's recolour: blocked on, then off.
		t = Time.get_ticks_usec()
		var taps := 200
		for tap in taps:
			var arrow_id: int = ids[tap % ids.size()]
			renderer.call("set_arrow_blocked", arrow_id, true)
			renderer.call("set_arrow_blocked", arrow_id, false)
		var recolor_us := float(Time.get_ticks_usec() - t) / float(taps * 2)
		# Fly-out: one frame of the moving line on the longest arrow.
		var longest: LineArrow = null
		for line in level.line_arrows:
			if longest == null or line.cells.size() > longest.cells.size():
				longest = line
		var instance := renderer.call("make_line_arrow_instance", renderer, longest) as MeshInstance3D
		var frames := 600
		t = Time.get_ticks_usec()
		for frame in frames:
			renderer.call("update_line_arrow_instance", instance, longest, float(frame % 60) * 0.1)
		var flyout_us := float(Time.get_ticks_usec() - t) / float(frames)
		print("BENCH level=%d arrows=%d is_free_us=%.2f recolor_us=%.1f flyout_frame_us=%.1f" % [level_index + 1, ids.size(), is_free_us, recolor_us, flyout_us])
		renderer.free()
	quit(0)
