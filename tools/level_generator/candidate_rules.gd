extends RefCounted
## Hard rejection rules for offline candidates, reusing the runtime generator's
## own validity checks so the tool and the game agree. Development tool only.

const GENERATOR := preload("res://scripts/core/arrow_hunt_generator.gd")


static func rejections(level: ArrowHuntLevel) -> Array[String]:
	var reasons: Array[String] = []
	for problem in level.validate():
		reasons.append("invalid_level: %s" % problem)
	if not bool(level.difficulty.get("solvable", false)):
		reasons.append("unsolvable")
	if level.arrow_count() > ArrowHuntLevel.MAX_ARROWS:
		reasons.append("too_many_arrows")
	for region in level.face_regions:
		var side := int(round(sqrt(float(region.cells_2d.size()))))
		if side > 4 and GENERATOR._face_coverage(_lines_on(level, region.region_id), region) < GENERATOR.FACE_FILL_COVERAGE_TARGET:
			reasons.append("face_coverage_below_95")
			break
	for line in level.line_arrows:
		if not GENERATOR._path_shape_is_valid(line.cells):
			reasons.append("bad_path_shape")
			break
	return reasons


static func _lines_on(level: ArrowHuntLevel, region_id: int) -> Array:
	var result: Array = []
	for line in level.line_arrows:
		if line.region_id == region_id:
			result.append(line)
	return result
