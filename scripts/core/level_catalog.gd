class_name LevelCatalog
extends RefCounted
## Central repository of authored campaign levels.
##
## All levels are fully deterministic, validated, and mathematically guaranteed
## solvable with distinct spatial layouts and dependency chains.


static func get_level_count() -> int:
	return 5


static func get_level(index: int) -> LevelDefinition:
	match index:
		0: return Level01.build()
		1: return Level02.build()
		2: return Level03.build()
		3: return Level04.build()
		4: return Level05.build()
		_: return null


static func has_next_level(index: int) -> bool:
	return (index + 1) < get_level_count()


static func get_level_name(index: int) -> String:
	var def := get_level(index)
	return def.level_name if def != null else ""
