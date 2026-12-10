class_name ArrowHuntGrid
extends RefCounted
## Mutable logical state for an Arrow Hunt run.

enum RemovalResult { REMOVED, BLOCKED, MISSING }

var level: ArrowHuntLevel
var _arrows_by_id: Dictionary = {}
var _surface_views_by_id: Dictionary = {}
var _arrows_by_region_cell: Dictionary = {}
var _active_ids: Dictionary = {}
var _regions_by_id: Dictionary = {}
var _completion_emitted := false
var _uses_line_arrows := false


func _init(p_level: ArrowHuntLevel = null) -> void:
	level = p_level
	if level == null:
		return
	_uses_line_arrows = not level.line_arrows.is_empty()
	for region in level.face_regions:
		_regions_by_id[region.region_id] = region
	if _uses_line_arrows:
		var views_by_id: Dictionary = {}
		for candidate in level.arrows:
			views_by_id[candidate.arrow_id] = candidate
		for arrow_value in level.line_arrows:
			var arrow: Variant = arrow_value
			_arrows_by_id[arrow.arrow_id] = arrow
			var view_arrow := views_by_id.get(arrow.arrow_id, null) as SurfaceArrow
			if view_arrow == null:
				view_arrow = SurfaceArrow.new(arrow.arrow_id, arrow.region_id, arrow.head_cell(), arrow.exit_direction())
			_surface_views_by_id[arrow.arrow_id] = view_arrow
			for cell in arrow.cells:
				_arrows_by_region_cell[_cell_key(arrow.region_id, cell)] = arrow.arrow_id
			_active_ids[arrow.arrow_id] = true
	else:
		for arrow in level.arrows:
			_arrows_by_id[arrow.arrow_id] = arrow
			_arrows_by_region_cell[_cell_key(arrow.region_id, arrow.cell_2d)] = arrow.arrow_id
			_active_ids[arrow.arrow_id] = true


func remaining_count() -> int:
	return _active_ids.size()


func is_active(arrow_id: int) -> bool:
	return _active_ids.has(arrow_id)


func active_ids_sorted() -> Array[int]:
	var result: Array[int] = []
	for key in _active_ids.keys():
		result.append(int(key))
	result.sort()
	return result


func removed_ids_sorted() -> Array[int]:
	var result: Array[int] = []
	for arrow_id in _arrows_by_id:
		if not _active_ids.has(arrow_id):
			result.append(int(arrow_id))
	result.sort()
	return result


## Restores a snapshot only when every removed ID belongs to this level.
func restore_removed_ids(removed_ids: Array) -> bool:
	var seen: Dictionary = {}
	for value in removed_ids:
		if typeof(value) != TYPE_INT or not _arrows_by_id.has(value) or seen.has(value):
			return false
		seen[value] = true
	_active_ids.clear()
	for arrow_id in _arrows_by_id:
		if not seen.has(arrow_id):
			_active_ids[arrow_id] = true
	_completion_emitted = false
	return true


func arrow_for_id(arrow_id: int) -> SurfaceArrow:
	if _uses_line_arrows:
		return _surface_views_by_id.get(arrow_id, null)
	return _arrows_by_id.get(arrow_id, null)


func line_arrow_for_id(arrow_id: int):
	return _arrows_by_id.get(arrow_id, null) if _uses_line_arrows else null


func sweep(arrow_id: int, active_override: Dictionary = {}) -> Dictionary:
	if _uses_line_arrows:
		return _sweep_line(arrow_id, _active_ids if active_override.is_empty() else active_override)
	var arrow: Variant = arrow_for_id(arrow_id)
	if arrow == null:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": Vector2i.ZERO}
	var region := _region_for_id(arrow.region_id)
	if region == null:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": arrow.cell_2d}
	var active := _active_ids if active_override.is_empty() else active_override
	if arrow.arrow_type == SurfaceArrow.ArrowType.DOUBLE_ENDED:
		var primary := _sweep_straight(arrow, arrow.direction_2d, active)
		if int(primary.blocker_id) < 0:
			return primary
		var secondary := _sweep_straight(arrow, arrow.secondary_direction_2d, active)
		if int(secondary.blocker_id) < 0:
			return secondary
		return primary
	if arrow.arrow_type == SurfaceArrow.ArrowType.WRAP:
		return _sweep_wrap(arrow, region, active)
	return _sweep_straight(arrow, arrow.direction_2d, active)


func _sweep_line(arrow_id: int, active: Dictionary) -> Dictionary:
	var arrow: Variant = _arrows_by_id.get(arrow_id, null)
	if arrow == null:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": Vector2i.ZERO}
	var head: Vector2i = arrow.head_cell()
	var direction: Vector2i = arrow.exit_direction()
	var region := _region_for_id(arrow.region_id)
	if region == null or absi(direction.x) + absi(direction.y) != 1:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": head, "direction_2d": direction}
	var cursor := head + direction
	var steps := 0
	while region.contains_cell(cursor):
		steps += 1
		var blocker_id := int(_arrows_by_region_cell.get(_cell_key(arrow.region_id, cursor), -1))
		if blocker_id >= 0 and blocker_id != arrow_id and active.has(blocker_id):
			return {
				"found": true, "blocker_id": blocker_id, "steps": steps,
				"exit_cell": cursor, "direction_2d": direction,
				"exit_region_id": arrow.region_id, "wrapped": false,
			}
		cursor += direction
	return {
		"found": true, "blocker_id": -1, "steps": steps,
		"exit_cell": cursor, "direction_2d": direction,
		"exit_region_id": arrow.region_id, "wrapped": false,
	}


func _sweep_straight(arrow: SurfaceArrow, direction: Vector2i, active: Dictionary) -> Dictionary:
	var region := _region_for_id(arrow.region_id)
	if region == null:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": arrow.cell_2d, "direction_2d": direction}
	var cursor := arrow.cell_2d + direction
	var steps := 0
	while region.contains_cell(cursor):
		steps += 1
		var blocker_id := int(_arrows_by_region_cell.get(_cell_key(arrow.region_id, cursor), -1))
		if blocker_id >= 0 and active.has(blocker_id) and blocker_id != arrow.arrow_id:
			return {"found": true, "blocker_id": blocker_id, "steps": steps, "exit_cell": cursor, "direction_2d": direction, "exit_region_id": arrow.region_id, "wrapped": false}
		cursor += direction
	return {"found": true, "blocker_id": -1, "steps": steps, "exit_cell": cursor, "direction_2d": direction, "exit_region_id": arrow.region_id, "wrapped": false}


func _sweep_wrap(arrow: SurfaceArrow, region: ArrowFaceRegion, active: Dictionary) -> Dictionary:
	var path := _sweep_straight(arrow, arrow.direction_2d, active)
	if int(path.blocker_id) >= 0:
		return path
	var last_cell: Vector2i = path.exit_cell - arrow.direction_2d
	var neighbor := _wrap_neighbor(region, last_cell, arrow.direction_2d)
	if neighbor.is_empty():
		return path
	var next_region := neighbor.region as ArrowFaceRegion
	var next_cell: Vector2i = neighbor.cell
	var blocker_id := int(_arrows_by_region_cell.get(_cell_key(next_region.region_id, next_cell), -1))
	if blocker_id >= 0 and active.has(blocker_id) and blocker_id != arrow.arrow_id:
		return {
			"found": true, "blocker_id": blocker_id, "steps": int(path.steps) + 1,
			"exit_cell": next_cell, "direction_2d": path.direction_2d,
			"exit_region_id": next_region.region_id, "wrapped": true,
			"wrap_region_id": next_region.region_id, "wrap_cell": next_cell,
		}
	return {
		"found": true, "blocker_id": -1, "steps": int(path.steps) + 1,
		"exit_cell": next_cell, "direction_2d": path.direction_2d,
		"exit_region_id": next_region.region_id, "wrapped": true,
		"wrap_region_id": next_region.region_id, "wrap_cell": next_cell,
		"exit_direction_3d": _region_normal(next_region),
	}


func is_free(arrow_id: int) -> bool:
	return is_active(arrow_id) and int(sweep(arrow_id).blocker_id) < 0


func _wrap_neighbor(region: ArrowFaceRegion, cell: Vector2i, direction: Vector2i) -> Dictionary:
	var travel := _region_u(region) * float(direction.x) + _region_v(region) * float(direction.y)
	var old_normal := _region_normal(region)
	if not region.is_faceted:
		var next_normal := Vector3i(roundi(travel.x), roundi(travel.y), roundi(travel.z))
		var voxel_center := region.local_cell_center(cell) - old_normal * 0.5
		var voxel := Vector3i(floori(voxel_center.x), floori(voxel_center.y), floori(voxel_center.z))
		if not level.shape.contains(voxel) or level.shape.contains(voxel + next_normal):
			return {}
		for candidate in level.face_regions:
			if candidate.is_faceted or candidate.normal != next_normal:
				continue
			var candidate_cell := _face_cell_for_voxel(candidate, voxel)
			if candidate.contains_cell(candidate_cell):
				return {"region": candidate, "cell": candidate_cell}
		return {}

	var spacing := region.cell_spacing
	var face_center := region.local_cell_center(cell)
	var edge_point := face_center + travel * spacing * 0.5
	var expected_center := edge_point - old_normal * spacing * 0.5
	var best_region: ArrowFaceRegion = null
	var best_cell := Vector2i.ZERO
	var best_distance := INF
	for candidate in level.face_regions:
		if candidate.region_id == region.region_id:
			continue
		var next_normal := _region_normal(candidate)
		if next_normal.dot(travel) < 0.5 or absf(next_normal.dot(old_normal)) > 0.35:
			continue
		if _direction_for_world(candidate, -old_normal) == Vector2i.ZERO:
			continue
		for candidate_cell in candidate.cells_2d:
			var distance := candidate.local_cell_center(candidate_cell).distance_to(expected_center)
			if distance < best_distance:
				best_distance = distance
				best_region = candidate
				best_cell = candidate_cell
	if best_region != null and best_distance <= spacing * 1.25:
		return {"region": best_region, "cell": best_cell}
	return {}


func _face_cell_for_voxel(region: ArrowFaceRegion, voxel: Vector3i) -> Vector2i:
	var center := Vector3(voxel) + Vector3.ONE * 0.5
	return Vector2i(
		floori(center.dot(Vector3(region.local_u)) - 0.5 + 0.0001),
		floori(center.dot(Vector3(region.local_v)) - 0.5 + 0.0001)
	)


func _direction_for_world(region: ArrowFaceRegion, direction: Vector3) -> Vector2i:
	var choices: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
	var best := Vector2i.ZERO
	var best_dot := 0.75
	for choice in choices:
		var world := _region_u(region) * float(choice.x) + _region_v(region) * float(choice.y)
		var dot := world.normalized().dot(direction.normalized())
		if dot > best_dot:
			best_dot = dot
			best = choice
	return best


func _region_u(region: ArrowFaceRegion) -> Vector3:
	return region.local_u_3d if region.is_faceted else Vector3(region.local_u)


func _region_v(region: ArrowFaceRegion) -> Vector3:
	return region.local_v_3d if region.is_faceted else Vector3(region.local_v)


func _region_normal(region: ArrowFaceRegion) -> Vector3:
	return region.normal_3d if region.is_faceted else Vector3(region.normal)


## Checks the path and removes the arrow ID before any visual effect.
func try_remove(arrow_id: int) -> Dictionary:
	if not is_active(arrow_id):
		return {"result": RemovalResult.MISSING, "arrow": null, "sweep": {}}
	var path := sweep(arrow_id)
	if int(path.blocker_id) >= 0:
		return {
			"result": RemovalResult.BLOCKED,
			"arrow": arrow_for_id(arrow_id),
			"line_arrow": line_arrow_for_id(arrow_id),
			"sweep": path,
			"completed": false,
		}
	var removed_arrow: Variant = arrow_for_id(arrow_id)
	var removed_line: Variant = line_arrow_for_id(arrow_id)
	_active_ids.erase(arrow_id)
	var completed := _active_ids.is_empty() and not _completion_emitted
	if completed:
		_completion_emitted = true
	return {"result": RemovalResult.REMOVED, "arrow": removed_arrow, "line_arrow": removed_line, "sweep": path, "completed": completed}


func free_arrows_sorted() -> Array[int]:
	var result: Array[int] = []
	for arrow_id in active_ids_sorted():
		if is_free(arrow_id):
			result.append(arrow_id)
	return result


func _region_for_id(region_id: int) -> ArrowFaceRegion:
	return _regions_by_id.get(region_id, null) as ArrowFaceRegion


## Integer key for (region, cell) lookups; avoids building a string per step.
static func _cell_key(region_id: int, cell: Vector2i) -> Vector3i:
	return Vector3i(region_id, cell.x, cell.y)
