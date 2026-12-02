class_name LevelCatalog
extends RefCounted
## Central campaign catalog: five preserved hand-authored puzzles and 95 fixed recipes.
##
## The later recipes use connected structural motifs and acyclic arrow dependencies.

const LEVEL_COUNT := 100
const LEVELS_PER_CHAPTER := 20
static var _level_templates: Dictionary = {}

const CHAPTER_NAMES: Array[String] = [
	"Getting Started",
	"Building Skills",
	"Advanced Thinking",
	"Expert Challenges",
	"Master Challenges",
]


static func get_level_count() -> int:
	return LEVEL_COUNT


static func get_level(index: int) -> LevelDefinition:
	if index < 0 or index >= LEVEL_COUNT:
		return null
	if _level_templates.has(index):
		return _duplicate_level(_level_templates[index] as LevelDefinition)

	var level: LevelDefinition
	match index:
		0: level = Level01.build()
		1: level = Level02.build()
		2: level = Level03.build()
		3: level = Level04.build()
		4: level = Level05.build()
		_: level = CampaignLevelBuilder.build(index)
	if index >= 5:
		CampaignLevelBuilder.apply_horizontal_exits(level, index)
	_apply_metadata(level, index)
	_level_templates[index] = _duplicate_level(level)
	return level


static func _duplicate_level(source: LevelDefinition) -> LevelDefinition:
	var copy := LevelDefinition.new()
	copy.level_name = source.level_name
	copy.level_number = source.level_number
	copy.chapter_index = source.chapter_index
	copy.chapter_name = source.chapter_name
	copy.difficulty_name = source.difficulty_name
	copy.difficulty_score = source.difficulty_score
	copy.structural_metrics = source.structural_metrics.duplicate(true)
	copy.design_note = source.design_note
	copy.rule_mode = source.rule_mode
	copy.bounds_min = source.bounds_min
	copy.bounds_max = source.bounds_max
	for cube in source.cubes:
		copy.cubes.append(
			GridCube.new(cube.id, cube.cell, cube.exit_dir, cube.palette_index, cube.arrow_face)
		)
	return copy


static func has_next_level(index: int) -> bool:
	return (index + 1) < get_level_count()


static func get_level_name(index: int) -> String:
	var def := get_level(index)
	return def.level_name if def != null else ""


static func get_chapter_count() -> int:
	return CHAPTER_NAMES.size()


static func get_chapter_name(chapter_index: int) -> String:
	if chapter_index < 0 or chapter_index >= CHAPTER_NAMES.size():
		return ""
	return CHAPTER_NAMES[chapter_index]


static func get_chapter_index(level_index: int) -> int:
	if level_index < 0 or level_index >= LEVEL_COUNT:
		return -1
	return floori(float(level_index) / float(LEVELS_PER_CHAPTER))


static func get_difficulty_name(level_index: int) -> String:
	var level := get_level(level_index)
	return level.difficulty_name if level != null else ""


static func _apply_metadata(level: LevelDefinition, index: int) -> void:
	level.level_number = index + 1
	level.chapter_index = get_chapter_index(index)
	level.chapter_name = get_chapter_name(level.chapter_index)
	level.structural_metrics = LevelMetrics.analyze(level)
	level.difficulty_score = LevelMetrics.difficulty_score(level.structural_metrics)
	level.difficulty_name = LevelMetrics.difficulty_label(level.difficulty_score)
	if level.design_note.is_empty():
		level.design_note = "Hand-authored directional puzzle with a verified clear path."
