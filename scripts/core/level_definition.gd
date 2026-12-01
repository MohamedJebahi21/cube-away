class_name LevelDefinition
extends RefCounted
## A complete, deterministic puzzle description.
##
## Bounds are part of the level data and are inclusive integer cells. They are
## deliberately *not* derived from occupancy: a ray must always be traced to the
## level boundary, even after the outermost cubes are gone.

var level_name: String = "Untitled"
var level_number := 1
var chapter_index := 0
var chapter_name := "Getting Started"
var difficulty_name := "Very Easy"
var difficulty_score := 0.0
var structural_metrics: Dictionary = {}
var design_note := ""
var bounds_min: Vector3i = Vector3i.ZERO
var bounds_max: Vector3i = Vector3i.ZERO
var cubes: Array[GridCube] = []


func is_in_bounds(cell: Vector3i) -> bool:
	return (
		cell.x >= bounds_min.x and cell.x <= bounds_max.x
		and cell.y >= bounds_min.y and cell.y <= bounds_max.y
		and cell.z >= bounds_min.z and cell.z <= bounds_max.z
	)


## Returns a list of human-readable problems. Empty means the level is usable.
func validate() -> Array[String]:
	var problems: Array[String] = []

	if bounds_min.x > bounds_max.x or bounds_min.y > bounds_max.y or bounds_min.z > bounds_max.z:
		problems.append("bounds_min %s is not <= bounds_max %s" % [str(bounds_min), str(bounds_max)])

	if cubes.is_empty():
		problems.append("level contains no cubes")

	var seen_ids := {}
	var seen_cells := {}
	for cube in cubes:
		if cube == null:
			problems.append("level contains a null cube entry")
			continue
		if not is_in_bounds(cube.cell):
			problems.append("cube #%d at %s is outside bounds" % [cube.id, str(cube.cell)])
		if not Directions.is_valid(cube.exit_dir):
			problems.append("cube #%d has invalid exit direction %s" % [cube.id, str(cube.exit_dir)])
		elif Directions.is_vertical(cube.exit_dir):
			problems.append("cube #%d uses unsupported vertical exit %s" % [cube.id, Directions.name_of(cube.exit_dir)])
		if seen_ids.has(cube.id):
			problems.append("duplicate cube id %d" % cube.id)
		seen_ids[cube.id] = true
		if seen_cells.has(cube.cell):
			problems.append("two cubes occupy cell %s" % str(cube.cell))
		seen_cells[cube.cell] = true

	return problems
