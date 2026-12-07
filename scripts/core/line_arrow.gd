class_name LineArrow
extends RefCounted
## Ordered, self-avoiding path painted on one planar face grid.

const MIN_LENGTH := 2
const MAX_LENGTH := 10

var arrow_id := 0
var region_id := 0
var cells: Array[Vector2i] = []

# Compatibility views for shared presentation code while Arrow Hunt migrates to
# drawing and moving the full path. The path itself remains tail-to-head.
var cell_2d: Vector2i:
	get:
		return head_cell()
var direction_2d: Vector2i:
	get:
		return exit_direction()


func _init(p_arrow_id: int = 0, p_region_id: int = 0, p_cells: Array[Vector2i] = []) -> void:
	arrow_id = p_arrow_id
	region_id = p_region_id
	cells = p_cells.duplicate()


func tail_cell() -> Vector2i:
	return cells[0] if not cells.is_empty() else Vector2i.ZERO


func head_cell() -> Vector2i:
	return cells[cells.size() - 1] if not cells.is_empty() else Vector2i.ZERO


func exit_direction() -> Vector2i:
	if cells.size() < 2:
		return Vector2i.ZERO
	return cells[cells.size() - 1] - cells[cells.size() - 2]


func has_valid_exit_direction() -> bool:
	var direction := exit_direction()
	return absi(direction.x) + absi(direction.y) == 1


## Returns tail-to-head positions while the head advances along its exit ray.
## Distance is measured in face-cell units and may be fractional for animation.
func snake_positions_at(distance: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if cells.is_empty():
		return result
	var polyline: Array[Vector2] = []
	for cell in cells:
		polyline.append(Vector2(cell))
	var head := head_cell()
	var exit := exit_direction()
	var safe_distance := maxf(0.0, distance)
	polyline.append(Vector2(head + exit * (ceili(safe_distance) + cells.size() + 1)))
	var head_distance := float(cells.size() - 1) + safe_distance
	for tail_offset in range(cells.size() - 1, -1, -1):
		result.append(_sample_polyline(polyline, head_distance - float(tail_offset)))
	return result


func _sample_polyline(polyline: Array[Vector2], distance: float) -> Vector2:
	var remaining := maxf(0.0, distance)
	for index in range(1, polyline.size()):
		var start := polyline[index - 1]
		var segment := polyline[index] - start
		var segment_length := segment.length()
		if remaining <= segment_length:
			return start + segment.normalized() * remaining
		remaining -= segment_length
	return polyline.back()


func validation_problems(region: ArrowFaceRegion = null) -> Array[String]:
	var problems: Array[String] = []
	if cells.size() < MIN_LENGTH or cells.size() > MAX_LENGTH:
		problems.append("line arrow %d length must be between %d and %d cells" % [arrow_id, MIN_LENGTH, MAX_LENGTH])
	var visited: Dictionary = {}
	for index in cells.size():
		var cell := cells[index]
		if visited.has(cell):
			problems.append("line arrow %d crosses or repeats cell %s" % [arrow_id, str(cell)])
		visited[cell] = true
		if region != null and not region.contains_cell(cell):
			problems.append("line arrow %d is outside its face region" % arrow_id)
		if index == 0:
			continue
		var step := cell - cells[index - 1]
		if absi(step.x) + absi(step.y) != 1:
			problems.append("line arrow %d has a non-orthogonal step" % arrow_id)
	return problems
