extends SceneTree
## Headless structural/load profile (render counters are unavailable without a GPU).
## Run with: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/performance_profile.gd

const SaveFixture = preload("res://tests/test_support.gd")


func _initialize() -> void:
	if SaveFixture.configure("performance-profile").is_empty():
		push_error("Could not configure isolated save profile")
		quit(2)
		return
	_profile()


func _profile() -> void:
	var load_metrics: Dictionary = {}
	for level_index in [0, 49, 99]:
		var start := Time.get_ticks_usec()
		LevelCatalog.get_level(level_index)
		var cold_load_ms := float(Time.get_ticks_usec() - start) / 1000.0
		var warm_samples: Array[float] = []
		for _repeat in 8:
			start = Time.get_ticks_usec()
			LevelCatalog.get_level(level_index)
			warm_samples.append(float(Time.get_ticks_usec() - start) / 1000.0)
		var warm_total := 0.0
		for sample in warm_samples:
			warm_total += sample
		load_metrics[level_index] = {
			"cold_ms": cold_load_ms,
			"warm_mean_ms": warm_total / warm_samples.size(),
		}

	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(main)
	await process_frame
	await physics_frame
	for level_index in [0, 49, 99]:
		main.set("_current_level_index", level_index)
		main.set("_is_daily_challenge", false)
		main.call("_start_level")
		await process_frame
		await process_frame
		var board: Board = main.get_node("Board") as Board
		var counts := {"nodes": 0, "meshes": 0, "bodies": 0, "shapes": 0}
		_count_tree(board, counts)
		var timing: Dictionary = load_metrics[level_index]
		print("PROFILE level=%d cubes=%d cold_load_ms=%.3f warm_mean_ms=%.3f nodes=%d mesh_instances=%d estimated_mesh_draws=%d static_bodies=%d collision_shapes=%d" % [
			level_index + 1,
			board.total_count(),
			float(timing.cold_ms),
			float(timing.warm_mean_ms),
			counts.nodes,
			counts.meshes,
			counts.meshes,
			counts.bodies,
			counts.shapes,
		])
	print("PROFILE NOTE renderer draw-call and frame-time monitors require a real rendering device; headless runs cannot represent Android GPU performance.")
	SaveFixture.cleanup()
	quit()


func _count_tree(node: Node, counts: Dictionary) -> void:
	counts.nodes += 1
	if node is MeshInstance3D:
		counts.meshes += 1
	elif node is StaticBody3D:
		counts.bodies += 1
	elif node is CollisionShape3D:
		counts.shapes += 1
	for child in node.get_children():
		_count_tree(child, counts)
