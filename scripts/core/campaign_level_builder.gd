class_name CampaignLevelBuilder
extends RefCounted
## Deterministic campaign recipe builder for levels 6 through 100.
##
## Levels 6–100 combine five connected polycube motifs, chapter-specific size
## bands, and layer-specific signed X/Z potentials. Levels 1–5 keep their
## explicit, solver-verified directions in their own definitions. Each generated
## layer is acyclic by construction. No runtime random state or difficulty
## scaling is used.

const CHAPTER_DIMENSIONS: Array[Vector3i] = [
	Vector3i(4, 4, 3),
	Vector3i(4, 4, 4),
	Vector3i(5, 5, 4),
	Vector3i(5, 5, 5),
	Vector3i(5, 5, 5),
]
const CHAPTER_FIRST_INDEX: Array[int] = [5, 20, 40, 60, 80]
const CHAPTER_FIRST_CUBE_COUNT: Array[int] = [27, 42, 62, 82, 102]
const SIGN_PATTERNS: Array[Vector3i] = [
	Vector3i(1, 1, 1), Vector3i(-1, 1, 1), Vector3i(1, -1, 1), Vector3i(1, 1, -1),
	Vector3i(-1, -1, 1), Vector3i(-1, 1, -1), Vector3i(1, -1, -1), Vector3i(-1, -1, -1),
]
const LAYER_XZ_SIGNS: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
]
const MOTIF_NAMES: Array[String] = [
	"Crossing paths",
	"Rising staircase",
	"Stacked towers",
	"Open bridge",
	"Layered core",
	"Twin towers",
	"Stepped terrace",
	"Central courtyard",
	"Diagonal ridge",
	"Offset arch",
]
const MOTIF_NOTES: Array[String] = [
	"Three connected arms meet around a compact center.",
	"A connected diagonal staircase changes direction across layers.",
	"Vertical columns grow outward from a narrow central spine.",
	"A pair of rails and crosspieces form an open bridge structure.",
	"A connected core expands in distinct outer layers.",
	"Two raised columns stand apart from a low connected base.",
	"A broad platform rises through offset steps.",
	"A ring-like shell wraps around a connected inner route.",
	"A sloping ridge shifts across the cube layers.",
	"Offset rails connect through a narrow raised spine.",
]


static func build(level_index: int) -> LevelDefinition:
	if level_index < 5 or level_index >= 100:
		return null

	var chapter := floori(float(level_index) / 20.0)
	var recipe_index := level_index - CHAPTER_FIRST_INDEX[chapter]
	var dimensions := CHAPTER_DIMENSIONS[chapter]
	var cube_count := CHAPTER_FIRST_CUBE_COUNT[chapter] + recipe_index
	var motif := posmod(recipe_index + chapter * 3, MOTIF_NAMES.size())
	var variation := recipe_index / MOTIF_NAMES.size()
	var cells := _build_shape(dimensions, cube_count, motif, variation)
	var sign_pattern := SIGN_PATTERNS[level_index % SIGN_PATTERNS.size()]
	var exits := _build_exit_directions(cells, dimensions, sign_pattern, variation)

	var level := LevelDefinition.new()
	level.level_number = level_index + 1
	level.chapter_index = chapter
	level.chapter_name = LevelCatalog.get_chapter_name(chapter)
	level.level_name = "Level %d - %s %02d" % [level.level_number, MOTIF_NAMES[motif], variation + 1]
	level.design_note = MOTIF_NOTES[motif]
	level.bounds_min = Vector3i.ZERO
	level.bounds_max = dimensions - Vector3i.ONE

	cells.sort_custom(_cell_less)
	for id in cells.size():
		level.cubes.append(GridCube.new(id, cells[id], exits[cells[id]], id % 6))
	return level


static func apply_horizontal_exits(level: LevelDefinition, level_index: int) -> void:
	var cells: Array[Vector3i] = []
	for cube in level.cubes:
		cells.append(cube.cell)
	var dimensions := level.bounds_max - level.bounds_min + Vector3i.ONE
	var signs := SIGN_PATTERNS[posmod(level_index, SIGN_PATTERNS.size())]
	var exits := _build_exit_directions(cells, dimensions, signs, level_index)
	for cube in level.cubes:
		cube.exit_dir = exits[cube.cell]


static func _build_shape(
	dimensions: Vector3i,
	target_count: int,
	motif: int,
	variation: int
) -> Array[Vector3i]:
	var maximum := dimensions - Vector3i.ONE
	var starts: Array[Vector3i] = [
		Vector3i.ZERO,
		Vector3i(maximum.x, 0, 0),
		Vector3i(0, maximum.y, maximum.z),
		Vector3i(maximum.x, maximum.y, 0),
		Vector3i(maximum.x, 0, maximum.z),
	]
	var cells: Array[Vector3i] = [starts[variation % starts.size()]]
	var occupied: Dictionary = {cells[0]: true}
	var steps: Array[Vector3i] = []
	for direction in Directions.ALL:
		steps.append(Directions.vector(direction))

	while cells.size() < target_count:
		var frontier: Dictionary = {}
		for cell in cells:
			for step in steps:
				var next_cell: Vector3i = cell + step
				if _inside(next_cell, dimensions) and not occupied.has(next_cell):
					frontier[next_cell] = true
		if frontier.is_empty():
			break

		var best_cell := Vector3i.ZERO
		var best_score := INF
		var best_tie := 0
		var has_best := false
		for candidate_value in frontier.keys():
			var candidate: Vector3i = candidate_value
			var score := _motif_score(candidate, dimensions, motif, variation)
			var tie := _cell_tiebreak(candidate, variation * 101 + motif * 37 + dimensions.x * 11 + dimensions.z * 17)
			if not has_best or score < best_score or (is_equal_approx(score, best_score) and tie < best_tie):
				best_cell = candidate
				best_score = score
				best_tie = tie
				has_best = true
		cells.append(best_cell)
		occupied[best_cell] = true

	return cells


static func _motif_score(cell: Vector3i, dimensions: Vector3i, motif: int, variation: int) -> float:
	var q := Vector3(
		float(cell.x) / float(dimensions.x - 1),
		float(cell.y) / float(dimensions.y - 1),
		float(cell.z) / float(dimensions.z - 1)
	)
	if variation % 2 == 1:
		q.x = 1.0 - q.x
	if variation % 4 >= 2:
		q.z = 1.0 - q.z
	if variation % 8 >= 4:
		q.y = 1.0 - q.y

	var dx := absf(q.x - 0.5)
	var dy := absf(q.y - 0.5)
	var dz := absf(q.z - 0.5)
	var center_distance := dx + dy + dz
	match motif:
		0:
			return minf(dx + dy, minf(dx + dz, dy + dz)) * 100.0 + center_distance
		1:
			return (absf(q.x - q.y) + absf(q.y - q.z)) * 100.0 + q.x + q.y + q.z
		2:
			return (dx + dz) * 100.0 + q.y * 10.0 + center_distance
		3:
			return minf(absf(q.y), minf(absf(q.z - 0.5), absf(q.x - 0.5))) * 100.0 + center_distance
		4:
			return maxf(dx, maxf(dy, dz)) * 100.0 + center_distance
		5:
			return minf(absf(q.x - 0.25) + dz, absf(q.x - 0.75) + dz) * 100.0 + q.y * 8.0
		6:
			return minf(absf(q.y - q.x), absf(q.y - q.z)) * 100.0 + center_distance
		7:
			return (0.5 - minf(dx, dz)) * 100.0 + center_distance
		8:
			return absf(q.y - (q.x + q.z) * 0.5) * 100.0 + center_distance
		_:
			return minf(absf(q.x - 0.25), absf(q.x - 0.75)) * 100.0 + dy * 20.0 + center_distance


static func _build_exit_directions(
	cells: Array[Vector3i],
	dimensions: Vector3i,
	signs: Vector3i,
	variation: int
) -> Dictionary:
	var occupied: Dictionary = {}
	for cell in cells:
		occupied[cell] = true

	var exits: Dictionary = {}
	for cell in cells:
		# Each layer gets its own signed X/Z potential. Arrows stay horizontal,
		# so layers cannot depend on each other and each one remains acyclic.
		var layer_signs := LAYER_XZ_SIGNS[posmod(cell.y + variation, LAYER_XZ_SIGNS.size())]
		var decreasing_directions: Array[Directions.Dir] = [
			Directions.Dir.NX if layer_signs.x > 0 else Directions.Dir.PX,
			Directions.Dir.NZ if layer_signs.y > 0 else Directions.Dir.PZ,
		]
		var candidates: Array[Directions.Dir] = []
		for direction in decreasing_directions:
			if _ray_has_blocker(occupied, cell, direction, dimensions):
				candidates.append(direction)
		if candidates.is_empty():
			candidates = decreasing_directions
		var selector := cell.x * 3 + cell.y * 5 + cell.z * 7 + variation
		exits[cell] = candidates[posmod(selector, candidates.size())]
	return exits


static func _ray_has_blocker(
	occupied: Dictionary,
	cell: Vector3i,
	direction: Directions.Dir,
	dimensions: Vector3i
) -> bool:
	var step := Directions.vector(direction)
	var probe := cell + step
	while _inside(probe, dimensions):
		if occupied.has(probe):
			return true
		probe += step
	return false


static func _inside(cell: Vector3i, dimensions: Vector3i) -> bool:
	return (
		cell.x >= 0 and cell.x < dimensions.x
		and cell.y >= 0 and cell.y < dimensions.y
		and cell.z >= 0 and cell.z < dimensions.z
	)


static func _cell_tiebreak(cell: Vector3i, variation: int) -> int:
	return posmod(cell.x * 3 + cell.y * 5 + cell.z * 7 + variation * 11, 17)


static func _cell_less(a: Vector3i, b: Vector3i) -> bool:
	if a.z != b.z:
		return a.z < b.z
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
