class_name ArrowHuntSurfaceBuilder
extends RefCounted
## Extrait et regroupe les faces voxels sans dépendance à la scène.

const FACE_NORMALS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
	Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]


static func tangent_axes(normal: Vector3i) -> Dictionary:
	if normal == Vector3i(1, 0, 0): return {"u": Vector3i(0, 0, -1), "v": Vector3i(0, 1, 0)}
	if normal == Vector3i(-1, 0, 0): return {"u": Vector3i(0, 0, 1), "v": Vector3i(0, 1, 0)}
	if normal == Vector3i(0, 1, 0): return {"u": Vector3i(1, 0, 0), "v": Vector3i(0, 0, -1)}
	if normal == Vector3i(0, -1, 0): return {"u": Vector3i(1, 0, 0), "v": Vector3i(0, 0, 1)}
	if normal == Vector3i(0, 0, 1): return {"u": Vector3i(1, 0, 0), "v": Vector3i(0, 1, 0)}
	if normal == Vector3i(0, 0, -1): return {"u": Vector3i(-1, 0, 0), "v": Vector3i(0, 1, 0)}
	return {}


static func extract_regions(shape: ArrowHuntShape) -> Array[ArrowFaceRegion]:
	var regions: Array[ArrowFaceRegion] = []
	if shape == null:
		return regions
	if shape.is_faceted:
		return shape.faceted_regions.duplicate()
	if shape.cells.is_empty():
		return regions
	var occupied: Dictionary = {}
	for cell in shape.cells:
		occupied[cell] = true

	var grouped_cells: Dictionary = {}
	var descriptors: Dictionary = {}
	for cell in shape.cells:
		for normal in FACE_NORMALS:
			if occupied.has(cell + normal):
				continue
			var axes := tangent_axes(normal)
			var u := axes["u"] as Vector3i
			var v := axes["v"] as Vector3i
			var plane := _face_plane(cell, normal)
			var center := Vector3(cell) + Vector3.ONE * 0.5 + Vector3(normal) * 0.5
			var local_cell := Vector2i(
				floori(center.dot(Vector3(u)) - 0.5 + 0.0001),
				floori(center.dot(Vector3(v)) - 0.5 + 0.0001)
			)
			var key := _region_key(normal, plane)
			if not grouped_cells.has(key):
				grouped_cells[key] = []
				descriptors[key] = {"normal": normal, "plane": plane, "u": u, "v": v}
			grouped_cells[key].append(local_cell)

	var ordered_keys: Array[String] = []
	for key in grouped_cells.keys():
		ordered_keys.append(str(key))
	ordered_keys.sort_custom(func(a: String, b: String) -> bool:
		var left: Dictionary = descriptors[a]
		var right: Dictionary = descriptors[b]
		if left.normal != right.normal:
			return FACE_NORMALS.find(left.normal) < FACE_NORMALS.find(right.normal)
		return int(left.plane) < int(right.plane)
	)

	for key in ordered_keys:
		var face_cells: Array[Vector2i] = []
		for face_cell in grouped_cells[key]:
			face_cells.append(face_cell)
		face_cells.sort_custom(_cell_2d_less)
		var remaining: Dictionary = {}
		for face_cell in face_cells:
			remaining[face_cell] = true
		while not remaining.is_empty():
			var component_start := _first_sorted_cell(remaining)
			var component := _connected_component(component_start, remaining)
			component.sort_custom(_cell_2d_less)
			for component_cell in component:
				remaining.erase(component_cell)
			var descriptor: Dictionary = descriptors[key]
			regions.append(ArrowFaceRegion.new(
				regions.size(),
				descriptor.normal,
				descriptor.plane,
				descriptor.u,
				descriptor.v,
				component
			))
	return regions


static func is_exposed_face_cell(
	shape: ArrowHuntShape,
	normal: Vector3i,
	plane: int,
	cell_2d: Vector2i
) -> bool:
	if shape == null:
		return false
	var axes := tangent_axes(normal)
	if axes.is_empty():
		return false
	var u := axes["u"] as Vector3i
	var v := axes["v"] as Vector3i
	var face_center := (
		Vector3(
			float(absi(normal.x) * plane),
			float(absi(normal.y) * plane),
			float(absi(normal.z) * plane)
		)
		+ Vector3(u) * (float(cell_2d.x) + 0.5)
		+ Vector3(v) * (float(cell_2d.y) + 0.5)
	)
	var voxel_center := face_center - Vector3(normal) * 0.5
	var voxel := Vector3i(floori(voxel_center.x), floori(voxel_center.y), floori(voxel_center.z))
	if not shape.contains(voxel) or shape.contains(voxel + normal):
		return false
	return _face_plane(voxel, normal) == plane and _local_face_cell(voxel, u, v) == cell_2d


static func _face_plane(cell: Vector3i, normal: Vector3i) -> int:
	if normal.x > 0: return cell.x + 1
	if normal.x < 0: return cell.x
	if normal.y > 0: return cell.y + 1
	if normal.y < 0: return cell.y
	if normal.z > 0: return cell.z + 1
	return cell.z


static func _local_face_cell(cell: Vector3i, u: Vector3i, v: Vector3i) -> Vector2i:
	var center := Vector3(cell) + Vector3.ONE * 0.5
	return Vector2i(
		floori(center.dot(Vector3(u)) - 0.5 + 0.0001),
		floori(center.dot(Vector3(v)) - 0.5 + 0.0001)
	)


static func _region_key(normal: Vector3i, plane: int) -> String:
	return "%d:%d:%d:%d" % [normal.x, normal.y, normal.z, plane]


static func _connected_component(start: Vector2i, remaining: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var visited: Dictionary = {start: true}
	var pending: Array[Vector2i] = [start]
	var tangent_steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
	while not pending.is_empty():
		var current: Vector2i = pending.pop_back()
		result.append(current)
		for step in tangent_steps:
			var neighbor := current + step
			if remaining.has(neighbor) and not visited.has(neighbor):
				visited[neighbor] = true
				pending.append(neighbor)
	return result


static func _first_sorted_cell(cells: Dictionary) -> Vector2i:
	var sorted_cells: Array[Vector2i] = []
	for cell in cells.keys():
		sorted_cells.append(cell)
	sorted_cells.sort_custom(_cell_2d_less)
	return sorted_cells[0]


static func _cell_2d_less(a: Vector2i, b: Vector2i) -> bool:
	if a.x != b.x:
		return a.x < b.x
	return a.y < b.y
