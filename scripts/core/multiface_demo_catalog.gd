class_name MultiFaceDemoCatalog
extends RefCounted

const DEMO_NAMES: Array[String] = [
	"Turn the Pack",
	"Six Ways Out",
	"Around the Core",
]


static func get_demo_count() -> int:
	return DEMO_NAMES.size()


static func get_level(index: int) -> LevelDefinition:
	if index < 0 or index >= DEMO_NAMES.size():
		return null
	var entries: Array = []
	match index:
		0:
			entries = [
				[Vector3i(0, 2, 0), Directions.Dir.PY, Directions.Dir.PX],
				[Vector3i(2, 1, 0), Directions.Dir.NX, Directions.Dir.PZ],
				[Vector3i(0, 0, 2), Directions.Dir.NY, Directions.Dir.NX],
				[Vector3i(2, 0, 2), Directions.Dir.PZ, Directions.Dir.NY],
			]
		1:
			entries = [
				[Vector3i(0, 0, 0), Directions.Dir.PX, Directions.Dir.PY],
				[Vector3i(2, 0, 0), Directions.Dir.NY, Directions.Dir.NZ],
				[Vector3i(0, 2, 2), Directions.Dir.PY, Directions.Dir.PX],
				[Vector3i(2, 0, 2), Directions.Dir.NY, Directions.Dir.NX],
				[Vector3i(0, 0, 1), Directions.Dir.PZ, Directions.Dir.NX],
				[Vector3i(2, 2, 1), Directions.Dir.NZ, Directions.Dir.PY],
			]
		2:
			entries = [
				[Vector3i(0, 0, 0), Directions.Dir.NX, Directions.Dir.PY],
				[Vector3i(2, 0, 0), Directions.Dir.PX, Directions.Dir.NY],
				[Vector3i(0, 2, 0), Directions.Dir.PY, Directions.Dir.PX],
				[Vector3i(0, 0, 2), Directions.Dir.NY, Directions.Dir.NX],
				[Vector3i(2, 2, 2), Directions.Dir.PZ, Directions.Dir.NY],
				[Vector3i(2, 2, 0), Directions.Dir.NZ, Directions.Dir.PX],
				[Vector3i(1, 0, 0), Directions.Dir.NX, Directions.Dir.PZ],
				[Vector3i(1, 2, 2), Directions.Dir.NY, Directions.Dir.NZ],
		]

	var level := LevelDefinition.new()
	level.level_name = "Multi-face %d - %s" % [index + 1, DEMO_NAMES[index]]
	level.level_number = index + 1
	level.rule_mode = LevelDefinition.RuleMode.MULTI_FACE
	level.design_note = "Hand-authored six-axis arrow-reading demonstration."
	level.bounds_min = Vector3i.ZERO
	level.bounds_max = Vector3i(2, 2, 2)
	for cube_index in entries.size():
		var entry: Array = entries[cube_index]
		level.cubes.append(
			GridCube.new(cube_index, entry[0], entry[1], cube_index % 6, entry[2])
		)
	level.structural_metrics = LevelMetrics.analyze(level)
	level.difficulty_score = LevelMetrics.difficulty_score(level.structural_metrics)
	level.difficulty_name = LevelMetrics.difficulty_label(level.difficulty_score)
	return level
