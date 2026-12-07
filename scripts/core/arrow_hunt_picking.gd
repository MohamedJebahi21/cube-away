class_name ArrowHuntPicking
extends RefCounted
## Picking helpers that can be tested without a camera or scene.


static func nearest_ray_candidate(candidates: Array[Dictionary]) -> int:
	var selected_id := -1
	var best_distance := INF
	for candidate in candidates:
		var arrow_id := int(candidate.get("arrow_id", -1))
		var distance := float(candidate.get("distance", INF))
		if arrow_id < 0 or distance < 0.0 or is_nan(distance) or distance == INF:
			continue
		if distance < best_distance or (is_equal_approx(distance, best_distance) and (selected_id < 0 or arrow_id < selected_id)):
			best_distance = distance
			selected_id = arrow_id
	return selected_id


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


static func find_hit_region(regions: Array[ArrowFaceRegion], normal: Vector3i, plane: int, local_point: Vector3) -> ArrowFaceRegion:
	for region in regions:
		if region.normal == normal and region.plane_coordinate == plane:
			var cell := region.world_point_to_cell(local_point)
			if region.contains_cell(cell):
				return region

	var fallback: ArrowFaceRegion = null
	var best_dist := INF
	for region in regions:
		if region.normal == normal and region.plane_coordinate == plane:
			for cell in region.cells_2d:
				var dist := local_point.distance_to(region.local_cell_center(cell))
				if dist < best_dist:
					best_dist = dist
					fallback = region
	return fallback


static func find_hit_region_3d(regions: Array[ArrowFaceRegion], local_normal: Vector3, local_point: Vector3) -> ArrowFaceRegion:
	var best_region: ArrowFaceRegion = null
	var best_score := -INF
	for region in regions:
		var reg_normal := region.normal_3d if region.is_faceted else Vector3(region.normal)
		var dot := reg_normal.dot(local_normal)
		if dot < 0.5:
			continue
		var reg_origin := region.origin_3d if region.is_faceted else region._plane_origin()
		var plane_dist := absf((local_point - reg_origin).dot(reg_normal))
		var score := dot * 10.0 - plane_dist * 2.0
		if score > best_score:
			best_score = score
			best_region = region
	return best_region
