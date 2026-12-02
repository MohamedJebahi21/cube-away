class_name ArrowHuntPicking
extends RefCounted
## Fonctions de sélection testables sans caméra ni scène.


static func nearest_screen_candidate(candidates: Array[Dictionary], region_id: int, pointer: Vector2, radius: float) -> int:
	var selected_id := -1
	var best_distance := radius
	for candidate in candidates:
		if int(candidate.get("region_id", -1)) != region_id:
			continue
		var screen_point: Vector2 = candidate.get("screen_point", Vector2.ZERO)
		var distance := pointer.distance_to(screen_point)
		var arrow_id := int(candidate.get("arrow_id", -1))
		if distance < best_distance or (is_equal_approx(distance, best_distance) and (selected_id < 0 or arrow_id < selected_id)):
			best_distance = distance
			selected_id = arrow_id
	return selected_id


static func nearest_face_uv_candidate(candidates: Array[Dictionary], region_id: int, hit_cell: Vector2i, radius_cells: float) -> int:
	var selected_id := -1
	var best_distance := radius_cells
	for candidate in candidates:
		if int(candidate.get("region_id", -1)) != region_id:
			continue
		var cell: Vector2i = candidate.get("cell", Vector2i.ZERO)
		var distance := Vector2(cell - hit_cell).length()
		var arrow_id := int(candidate.get("arrow_id", -1))
		if distance < best_distance or (is_equal_approx(distance, best_distance) and (selected_id < 0 or arrow_id < selected_id)):
			best_distance = distance
			selected_id = arrow_id
	return selected_id
