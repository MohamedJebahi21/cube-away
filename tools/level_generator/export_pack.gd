extends SceneTree
## Exports chosen partition candidates as a level pack the game ships.
## Development tool only.
##
##   godot --headless --path . --script res://tools/level_generator/export_pack.gd -- \
##       --kind playtest --candidates 208,605,424 --out res://data/playtest/playtest_levels.json
##   add --balance to re-head arrows so no face has one direction above 35%
##   (campaign and daily packs; the playtest pack was exported without it).
##   finalize_packs.py merges chunks, re-scores and orders campaign and daily packs.
##
## Each candidate is rebuilt from its index exactly as bake_levels.gd built it,
## checked against the hard rules and the solver, and written in arrow-ID order.
## Score and world come from analysis/partition_metrics.csv.

const BAKE := preload("res://tools/level_generator/bake_levels.gd")
const PARTITION := preload("res://tools/level_generator/partition_generator.gd")
const RULES := preload("res://tools/level_generator/candidate_rules.gd")
const PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")
const METRICS := preload("res://tools/level_generator/difficulty_metrics.gd")
const CORE := preload("res://scripts/core/arrow_hunt_partition.gd")
const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const METRICS_CSV := "res://tools/level_generator/analysis/partition_metrics.csv"
# World score ranges from docs/LEVEL_DIFFICULTY_MODEL.md section 5 (upper bounds).
const WORLD_UPPER := [22.0, 42.0, 58.0, 72.0, 1000.0]


func _initialize() -> void:
	var args := _args()
	var kind := str(args.get("kind", "playtest"))
	var out_path := str(args.get("out", PACK.PLAYTEST_PACK_PATH))
	var scores := _scores()
	var levels: Array = []
	var failed := false
	for raw in str(args.get("candidates", "")).split(",", false):
		var index := int(raw)
		var seed_value := BAKE.candidate_seed(index)
		var slot := index % 100
		var level: ArrowHuntLevel = PARTITION.build_level(slot, seed_value, BAKE.partition_params(seed_value))
		if level == null:
			print("candidate %d: generation failed" % index); failed = true; continue
		if bool(args.get("balance", false)):
			level = _balanced(level, seed_value)
			if level == null:
				print("candidate %d: balancing failed" % index); failed = true; continue
		var problems: Array = level.validate()
		problems.append_array(RULES.rejections(level))
		var solve := ArrowHuntSolver.solve(level)
		if not solve.solvable:
			problems.append("solver could not clear it")
		if not problems.is_empty():
			print("candidate %d rejected: %s" % [index, ", ".join(problems)]); failed = true; continue
		var score := float(scores.get(index, -1.0))
		var world := 1
		while world < 5 and score >= WORLD_UPPER[world - 1]:
			world += 1
		levels.append({
			"id": "%s-%02d" % ["pt" if kind == "playtest" else kind, levels.size() + 1],
			"candidate": index, "seed": seed_value, "world": world, "score": score,
			"cube_size": level.shape.dimensions().x,
			"arrow_count": level.arrow_count(), "waves": solve.wave_count,
			"arrows": PACK.arrows_to_data(level),
		})
		if bool(args.get("balance", false)):
			var measured := METRICS.measure(level, 0, seed_value)
			levels[-1]["blocked_share"] = measured.get("blocked_share", 0.0)
			levels[-1]["chain_depth"] = measured.get("chain_depth", 0)
		print("candidate %d -> %s world %d score %.1f arrows %d" % [index, levels[-1].id, world, score, level.arrow_count()])
	if failed:
		print("RESULT: export failed; nothing written")
		quit(1)
		return
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": PACK.FORMAT_VERSION, "kind": kind, "source": "partition_generator, candidates from analysis/partition_metrics.csv", "levels": levels}, "", false) + "\n")
	file.close()
	print("RESULT: wrote %d levels to %s" % [levels.size(), out_path])
	quit(0)


## Same level with each face re-headed by ArrowHuntPartition.balance_paths and
## arrow IDs renumbered so reverse-ID order still clears it.
func _balanced(level: ArrowHuntLevel, seed_value: int) -> ArrowHuntLevel:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x2545f491
	var lines: Array = []
	var used_keys: Dictionary = {}
	for region in level.face_regions:
		var paths: Array = []
		for line in level.line_arrows:
			if line.region_id == region.region_id:
				paths.append(line.cells)
		var temp := _lines(region, CORE.balance_paths(region, paths, rng))
		# Small faces can balance into a copy of another face of the cube;
		# keep the original heads then.
		var key: String = CORE.face_key(temp)
		if used_keys.has(key):
			temp = _lines(region, paths)
			key = CORE.face_key(temp)
		used_keys[key] = true
		var ordered := GEN._order_fallback_paths_for_reverse_solution(temp, region, lines.size())
		if ordered.size() != temp.size():
			return null
		lines.append_array(ordered)
	level.line_arrows = lines
	level.solution_order = GEN._reverse_ids(lines.size())
	level.arrows = GEN._build_surface_arrow_views(lines)
	level.difficulty = GEN.measure(level)
	return level


func _lines(region: ArrowFaceRegion, paths: Array) -> Array:
	var out: Array = []
	for path in paths:
		out.append(LINE_ARROW_SCRIPT.new(0, region.region_id, path))
	return out


func _scores() -> Dictionary:
	var out := {}
	var file := FileAccess.open(METRICS_CSV, FileAccess.READ)
	if file == null:
		return out
	var header := file.get_csv_line()
	var candidate_col := header.find("candidate")
	var score_col := header.find("score")
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() > maxi(candidate_col, score_col) and not row[candidate_col].is_empty():
			out[int(row[candidate_col])] = float(row[score_col])
	return out


func _args() -> Dictionary:
	var result := {}
	var raw := OS.get_cmdline_user_args()
	var index := 0
	while index < raw.size():
		var key := raw[index].trim_prefix("--")
		if index + 1 < raw.size() and not raw[index + 1].begins_with("--"):
			result[key] = raw[index + 1]
			index += 2
		else:
			result[key] = true
			index += 1
	return result
