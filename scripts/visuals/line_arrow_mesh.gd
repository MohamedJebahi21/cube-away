extends RefCounted
## Builds one flat, rounded line arrow in face-local cell coordinates.

const STROKE_WIDTH := 0.30
const HEAD_WIDTH := 0.90
const HEAD_LENGTH := 0.55
const HEAD_TIP_INSET := 0.10
const HEAD_TIP_OFFSET := 0.5 - HEAD_TIP_INSET
const CORNER_RADIUS := 0.12
const ROUND_SEGMENTS := 10
const FACE_EDGE_INSET := 0.12


static func build(cells: Array[Vector2i]) -> ArrayMesh:
	if cells.size() < 2:
		return ArrayMesh.new()
	var centers: Array[Vector2] = []
	for cell in cells:
		centers.append(Vector2(cell) + Vector2.ONE * 0.5)
	var exit_direction := (centers[centers.size() - 1] - centers[centers.size() - 2]).normalized()
	return build_from_centers(centers, exit_direction)


## Constrains the finished static line geometry to an inset rectangle derived
## from the face's cells. The moving snake mesh deliberately uses build() so it
## can travel beyond the face edge during its exit animation.
static func build_inset(cells: Array[Vector2i], face_cells: Array[Vector2i], margin: float = FACE_EDGE_INSET) -> ArrayMesh:
	var mesh := build(cells)
	if mesh.get_surface_count() == 0 or face_cells.is_empty():
		return mesh
	var minimum := face_cells[0]
	var maximum := face_cells[0]
	for cell in face_cells:
		minimum = Vector2i(mini(minimum.x, cell.x), mini(minimum.y, cell.y))
		maximum = Vector2i(maxi(maximum.x, cell.x), maxi(maximum.y, cell.y))
	var safe_rect := Rect2(
		Vector2(minimum) + Vector2.ONE * margin,
		Vector2(maximum - minimum + Vector2i.ONE) - Vector2.ONE * (margin * 2.0)
	)
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index in vertices.size():
		var vertex := vertices[index]
		vertex.x = clampf(vertex.x, safe_rect.position.x, safe_rect.end.x)
		vertex.y = clampf(vertex.y, safe_rect.position.y, safe_rect.end.y)
		vertices[index] = vertex
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var inset_mesh := ArrayMesh.new()
	inset_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return inset_mesh


static func build_from_centers(centers: Array[Vector2], exit_direction: Vector2) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	fill_from_centers(mesh, centers, exit_direction)
	return mesh


## Rewrites `mesh` in place with the line geometry. The fly-out animation calls
## this every frame on one reused mesh instead of allocating a new resource.
## Vertices are written straight into packed arrays (no SurfaceTool), with the
## same triangle order and winding as before.
static func fill_from_centers(mesh: ArrayMesh, centers: Array[Vector2], exit_direction: Vector2) -> void:
	mesh.clear_surfaces()
	if centers.size() < 2 or exit_direction.is_zero_approx():
		return
	var segment_count := centers.size() - 1
	var join_count := maxi(0, centers.size() - 2)
	var vertex_capacity := segment_count * 6 + join_count * ROUND_SEGMENTS * 3 + 3
	var vertices := PackedVector3Array()
	vertices.resize(vertex_capacity)
	var cursor := 0
	var normalized_exit := exit_direction.normalized()
	for index in range(segment_count):
		var start := centers[index]
		var finish := centers[index + 1]
		if index == 0:
			start -= (finish - start).normalized() * 0.5
		if index == segment_count - 1:
			finish = centers[centers.size() - 1] + normalized_exit * (HEAD_TIP_OFFSET - HEAD_LENGTH)
		cursor = _add_strip(vertices, cursor, start, finish, STROKE_WIDTH)
	var circle := _unit_circle()
	for index in range(1, centers.size() - 1):
		cursor = _add_round_join(vertices, cursor, centers[index], CORNER_RADIUS, circle)
	cursor = _add_head(vertices, cursor, centers[centers.size() - 1], normalized_exit)
	if cursor < vertex_capacity:
		vertices.resize(cursor)
	var normals := PackedVector3Array()
	normals.resize(cursor)
	normals.fill(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static var _circle_cache := PackedVector2Array()


static func _unit_circle() -> PackedVector2Array:
	if _circle_cache.is_empty():
		for segment in ROUND_SEGMENTS + 1:
			var angle := TAU * float(segment) / float(ROUND_SEGMENTS)
			_circle_cache.append(Vector2(cos(angle), sin(angle)))
	return _circle_cache


static func _add_strip(vertices: PackedVector3Array, cursor: int, start: Vector2, finish: Vector2, width: float) -> int:
	var direction := (finish - start).normalized()
	if direction.is_zero_approx():
		return cursor
	var side := Vector2(-direction.y, direction.x) * (width * 0.5)
	cursor = _add_triangle(vertices, cursor, start - side, finish - side, finish + side)
	return _add_triangle(vertices, cursor, start - side, finish + side, start + side)


static func _add_round_join(vertices: PackedVector3Array, cursor: int, center: Vector2, radius: float, circle: PackedVector2Array) -> int:
	for segment in ROUND_SEGMENTS:
		cursor = _add_triangle(vertices, cursor, center, center + circle[segment] * radius, center + circle[segment + 1] * radius)
	return cursor


static func _add_head(vertices: PackedVector3Array, cursor: int, center: Vector2, direction: Vector2) -> int:
	var side := Vector2(-direction.y, direction.x) * (HEAD_WIDTH * 0.5)
	var point := center + direction * HEAD_TIP_OFFSET
	var base := center + direction * (HEAD_TIP_OFFSET - HEAD_LENGTH)
	return _add_triangle(vertices, cursor, point, base + side, base - side)


static func _add_triangle(vertices: PackedVector3Array, cursor: int, a: Vector2, b: Vector2, c: Vector2) -> int:
	vertices[cursor] = Vector3(a.x, a.y, 0.0)
	vertices[cursor + 1] = Vector3(b.x, b.y, 0.0)
	vertices[cursor + 2] = Vector3(c.x, c.y, 0.0)
	return cursor + 3
