extends RefCounted
## Loads pre-made Arrow Hunt levels from a JSON pack shipped with the game.
## The phone only rebuilds the stored arrow paths; it never searches for a level.
##
## Pack format (version 1):
##   {"format": 1, "kind": "playtest", "levels": [
##     {"id": "pt-01", "candidate": 208, "world": 1, "score": 4.9, "cube_size": 5,
##      "arrow_count": 36, "arrows": [[region_id, [[x, y], ...]], ...]}, ...]}
## Arrows are stored in arrow-ID order (tail cell first, head cell last); the
## reverse-ID order is a valid solution, as for every generated level.
## No class_name on purpose: preload it, so a fresh checkout needs no class cache.

const GEN := preload("res://scripts/core/arrow_hunt_generator.gd")
const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")
const FORMAT_VERSION := 1
const PLAYTEST_PACK_PATH := "res://data/playtest/playtest_levels.json"
## The shipped campaign: 100 levels, 5 worlds of 20 (docs/LEVEL_DIFFICULTY_MODEL.md).
const CAMPAIGN_PACK_PATH := "res://data/campaign/campaign_levels.json"
## 366 daily puzzles; the day number picks one (see ArrowHuntGenerator.build_daily_level).
const DAILY_PACK_PATH := "res://data/daily/daily_levels.json"

static var _cache: Dictionary = {}


## Returns the pack's level entries, or [] when the file is missing or invalid.
static func load_entries(path: String = PLAYTEST_PACK_PATH) -> Array:
	if _cache.has(path):
		return _cache[path]
	var entries: Array = []
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if typeof(parsed) == TYPE_DICTIONARY and int(parsed.get("format", 0)) == FORMAT_VERSION and typeof(parsed.get("levels")) == TYPE_ARRAY:
		entries = parsed.levels
	else:
		push_error("Level pack %s is missing or has an unknown format." % path)
	_cache[path] = entries
	return entries


static func level_count(path: String = PLAYTEST_PACK_PATH) -> int:
	return load_entries(path).size()


static func entry(index: int, path: String = PLAYTEST_PACK_PATH) -> Dictionary:
	var entries := load_entries(path)
	if index < 0 or index >= entries.size() or typeof(entries[index]) != TYPE_DICTIONARY:
		return {}
	return entries[index]


## Rebuilds one stored level. Returns null when the entry is malformed.
static func build_level(index: int, path: String = PLAYTEST_PACK_PATH) -> ArrowHuntLevel:
	return from_entry(entry(index, path), index)


static func from_entry(data: Dictionary, level_index: int = 0) -> ArrowHuntLevel:
	var size := int(data.get("cube_size", 0))
	var raw_arrows: Variant = data.get("arrows", [])
	if size < 2 or typeof(raw_arrows) != TYPE_ARRAY or (raw_arrows as Array).is_empty():
		return null
	var level := ArrowHuntLevel.new()
	level.level_index = level_index
	level.seed = int(data.get("seed", 0))
	level.shape = GEN._build_shape(0, size)
	level.face_regions = ArrowHuntSurfaceBuilder.extract_regions(level.shape)
	var lines: Array = []
	for raw in raw_arrows:
		if typeof(raw) != TYPE_ARRAY or raw.size() != 2 or typeof(raw[1]) != TYPE_ARRAY:
			return null
		var cells: Array[Vector2i] = []
		for cell in raw[1]:
			if typeof(cell) != TYPE_ARRAY or cell.size() != 2:
				return null
			cells.append(Vector2i(int(cell[0]), int(cell[1])))
		lines.append(LINE_ARROW_SCRIPT.new(lines.size(), int(raw[0]), cells))
	level.line_arrows = lines
	level.solution_order = GEN._reverse_ids(lines.size())
	level.arrows = GEN._build_surface_arrow_views(lines)
	level.difficulty = GEN.measure(level)
	return level


## Serialises a level's arrows in the pack format.
static func arrows_to_data(level: ArrowHuntLevel) -> Array:
	var out: Array = []
	for line in level.line_arrows:
		var cells: Array = []
		for cell in line.cells:
			cells.append([cell.x, cell.y])
		out.append([line.region_id, cells])
	return out
