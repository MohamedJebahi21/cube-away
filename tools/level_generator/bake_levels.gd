extends SceneTree
## Offline candidate generator for the curated campaign. Development tool only.
##
##   godot --headless --path . --script res://tools/level_generator/bake_levels.gd -- \
##       --candidates 1000 --first 0 --count 100 --out res://tools/level_generator/out/c.jsonl
##   godot ... -- --current 60      # measure the current levels 1..60 for comparison
##   add --generator partition       # use partition_generator.gd instead of the
##                                   # runtime generator (varied large faces)
##
## Each candidate is built by the existing ArrowHuntGenerator with its own seed
## and a size slot spread evenly over levels 1..100, then measured. Output is one
## JSON object per line. Nothing here is shipped; final campaign export happens
## only after the difficulty model is approved.

const METRICS := preload("res://tools/level_generator/difficulty_metrics.gd")
const RULES := preload("res://tools/level_generator/candidate_rules.gd")
const PARTITION := preload("res://tools/level_generator/partition_generator.gd")
const PLAYTHROUGHS := 200


func _initialize() -> void:
	var args := _args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/level_generator/out"))
	if args.has("current"):
		_measure_current(int(args.current))
	else:
		_bake(int(args.get("candidates", 1000)), int(args.get("first", 0)), int(args.get("count", 1)), str(args.get("out", "res://tools/level_generator/out/candidates.jsonl")), str(args.get("generator", "runtime")))
	quit(0)


func _bake(total: int, first: int, count: int, out_path: String, generator: String) -> void:
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	for index in range(first, mini(total, first + count)):
		var slot := index % 100
		var seed_value := candidate_seed(index)
		var started := Time.get_ticks_msec()
		var params := {}
		var level: ArrowHuntLevel = null
		if generator == "partition":
			params = partition_params(seed_value)
			level = PARTITION.build_level(slot, seed_value, params)
			if level == null:
				print("candidate %d slot %d generation failed" % [index, slot])
				continue
		else:
			level = ArrowHuntGenerator.build_level(slot, seed_value)
		var record := _record(level, seed_value)
		record["generator"] = generator
		record["params"] = params
		record["candidate"] = index
		record["slot"] = slot
		record["generate_ms"] = Time.get_ticks_msec() - started
		file.store_line(JSON.stringify(record))
		print("candidate %d slot %d arrows %d rejected=%d" % [index, slot, level.arrow_count(), record.rejections.size()])
	file.close()


## Seed and knobs of partition candidate `index`; export_pack.gd rebuilds
## the same level from these.
static func candidate_seed(index: int) -> int:
	return hash("exitvector-candidate-%d" % index) & 0x7fffffff


static func partition_params(seed_value: int) -> Dictionary:
	var knobs := RandomNumberGenerator.new()
	knobs.seed = seed_value ^ 0x5bd1e995
	return {"mean_length": snappedf(knobs.randf_range(3.2, 5.6), 0.01), "depth_bias": snappedf(knobs.randf(), 0.01)}


func _measure_current(count: int) -> void:
	var file := FileAccess.open("res://tools/level_generator/out/current_levels.jsonl", FileAccess.WRITE)
	for level_index in count:
		var level := ArrowHuntGenerator.build_level(level_index, 7919 + level_index * 104729)
		var record := _record(level, level.seed)
		record["current_level"] = level_index + 1
		file.store_line(JSON.stringify(record))
		print("current %d arrows %d" % [level_index + 1, level.arrow_count()])
	file.close()


func _record(level: ArrowHuntLevel, seed_value: int) -> Dictionary:
	var record := METRICS.measure(level, PLAYTHROUGHS, seed_value)
	record["seed"] = seed_value
	record["rejections"] = RULES.rejections(level)
	var arrows: Array = []
	for line in level.line_arrows:
		var cells: Array = []
		for cell in line.cells:
			cells.append([cell.x, cell.y])
		arrows.append({"region": line.region_id, "cells": cells})
	record["arrows"] = arrows
	return record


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
