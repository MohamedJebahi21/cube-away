class_name ArrowHuntGrid
extends RefCounted
## État logique mutable d'une partie Arrow Hunt.

enum RemovalResult { REMOVED, BLOCKED, MISSING }

var level: ArrowHuntLevel
var _arrows_by_id: Dictionary = {}
var _arrows_by_region_cell: Dictionary = {}
var _active_ids: Dictionary = {}
var _completion_emitted := false


func _init(p_level: ArrowHuntLevel = null) -> void:
	level = p_level
	if level == null:
		return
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


func arrow_for_id(arrow_id: int) -> SurfaceArrow:
	return _arrows_by_id.get(arrow_id, null) as SurfaceArrow


func sweep(arrow_id: int, active_override: Dictionary = {}) -> Dictionary:
	var arrow := arrow_for_id(arrow_id)
	if arrow == null:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": Vector2i.ZERO}
	var region := _region_for_id(arrow.region_id)
	if region == null:
		return {"found": false, "blocker_id": -1, "steps": 0, "exit_cell": arrow.cell_2d}
	var active := _active_ids if active_override.is_empty() else active_override
	var cursor := arrow.cell_2d + arrow.direction_2d
	var steps := 0
	while region.contains_cell(cursor):
		steps += 1
		var blocker_id := int(_arrows_by_region_cell.get(_cell_key(arrow.region_id, cursor), -1))
		if blocker_id >= 0 and active.has(blocker_id) and blocker_id != arrow_id:
			return {"found": true, "blocker_id": blocker_id, "steps": steps, "exit_cell": cursor}
		cursor += arrow.direction_2d
	return {"found": true, "blocker_id": -1, "steps": steps, "exit_cell": cursor}


func is_free(arrow_id: int) -> bool:
	return is_active(arrow_id) and int(sweep(arrow_id).blocker_id) < 0


## Valide le couloir et retire l'identifiant avant tout effet visuel.
func try_remove(arrow_id: int) -> Dictionary:
	if not is_active(arrow_id):
		return {"result": RemovalResult.MISSING, "arrow": null, "sweep": {}}
	var path := sweep(arrow_id)
	if int(path.blocker_id) >= 0:
		return {"result": RemovalResult.BLOCKED, "arrow": arrow_for_id(arrow_id), "sweep": path, "completed": false}
	var removed_arrow := arrow_for_id(arrow_id)
	_active_ids.erase(arrow_id)
	var completed := _active_ids.is_empty() and not _completion_emitted
	if completed:
		_completion_emitted = true
	return {"result": RemovalResult.REMOVED, "arrow": removed_arrow, "sweep": path, "completed": completed}


func free_arrows_sorted() -> Array[int]:
	var result: Array[int] = []
	for arrow_id in active_ids_sorted():
		if is_free(arrow_id):
			result.append(arrow_id)
	return result


func _region_for_id(region_id: int) -> ArrowFaceRegion:
	for region in level.face_regions:
		if region.region_id == region_id:
			return region
	return null


static func _cell_key(region_id: int, cell: Vector2i) -> String:
	return "%d:%d:%d" % [region_id, cell.x, cell.y]
