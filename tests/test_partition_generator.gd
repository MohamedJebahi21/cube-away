extends RefCounted
## Offline partition generator (tools/level_generator/partition_generator.gd):
## every level it returns must pass the game's own rules and the solver, be
## deterministic for a seed, and give different large faces for different seeds.

const PARTITION := preload("res://tools/level_generator/partition_generator.gd")
const RULES := preload("res://tools/level_generator/candidate_rules.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[Offline partition generator]")
	var all_valid := true
	var deepest := 0
	for size in [4, 6, 8, 10]:
		for seed_offset in 3:
			var level: ArrowHuntLevel = PARTITION.build_level(60, 9001 + size * 31 + seed_offset, {"cube_size": size, "mean_length": 3.4 + seed_offset, "depth_bias": 0.5})
			if level == null or not RULES.rejections(level).is_empty() or not bool(ArrowHuntSolver.solve(level).solvable):
				all_valid = false
				continue
			deepest = maxi(deepest, int(ArrowHuntSolver.solve(level).chain_depth))
	_check(failures, all_valid, "12 levels across sizes 4-10 pass the game's rules and the solver")
	_check(failures, deepest > 4, "dependency chains go deeper than the runtime generator's 4 (%d)" % deepest)
	var a: ArrowHuntLevel = PARTITION.build_level(80, 424242, {"cube_size": 9})
	var b: ArrowHuntLevel = PARTITION.build_level(80, 424242, {"cube_size": 9})
	var c: ArrowHuntLevel = PARTITION.build_level(80, 424243, {"cube_size": 9})
	_check(failures, ArrowHuntGenerator._layout_signature(a) == ArrowHuntGenerator._layout_signature(b), "same seed gives the same level")
	_check(failures, ArrowHuntGenerator._layout_signature(a) != ArrowHuntGenerator._layout_signature(c), "a different seed gives a different 9x9 level")
	return failures


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	print(("  PASS  " if condition else "  FAIL  ") + message)
	if not condition:
		failures.append(message)
