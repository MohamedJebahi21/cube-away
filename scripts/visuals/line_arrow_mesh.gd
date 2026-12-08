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
	if centers.size() < 2 or exit_direction.is_zero_approx():
		return mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normalized_exit := exit_direction.normalized()
	for index in range(centers.size() - 1):
		var start := centers[index]
		var finish := centers[index + 1]
		if index == 0:
			start -= (finish - start).normalized() * 0.5
		if index == centers.size() - 2:
			finish = centers.back() + normalized_exit * (HEAD_TIP_OFFSET - HEAD_LENGTH)
		_add_strip(surface, start, finish, STROKE_WIDTH)
	for index in range(1, centers.size() - 1):
		_add_round_join(surface, centers[index], CORNER_RADIUS)
	_add_head(surface, centers.back(), normalized_exit)
	return surface.commit(mesh)


static func _add_strip(surface: SurfaceTool, start: Vector2, finish: Vector2, width: float) -> void:
	var direction := (finish - start).normalized()
	if direction.is_zero_approx():
		return
	var side := Vector2(-direction.y, direction.x) * (width * 0.5)
	_add_quad(surface, start - side, finish - side, finish + side, start + side)


static func _add_round_join(surface: SurfaceTool, center: Vector2, radius: float) -> void:
	for segment in ROUND_SEGMENTS:
		var angle_a := TAU * float(segment) / float(ROUND_SEGMENTS)
		var angle_b := TAU * float(segment + 1) / float(ROUND_SEGMENTS)
		_add_triangle(
			surface,
			center,
			center + Vector2(cos(angle_a), sin(angle_a)) * radius,
			center + Vector2(cos(angle_b), sin(angle_b)) * radius
		)


static func _add_head(surface: SurfaceTool, center: Vector2, direction: Vector2) -> void:
	var side := Vector2(-direction.y, direction.x) * (HEAD_WIDTH * 0.5)
	var point := center + direction * HEAD_TIP_OFFSET
	var base := center + direction * (HEAD_TIP_OFFSET - HEAD_LENGTH)
	_add_triangle(surface, point, base + side, base - side)


static func _add_quad(surface: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	_add_triangle(surface, a, b, c)
	_add_triangle(surface, a, c, d)


static func _add_triangle(surface: SurfaceTool, a: Vector2, b: Vector2, c: Vector2) -> void:
	surface.set_normal(Vector3.BACK)
	surface.add_vertex(Vector3(a.x, a.y, 0.0))
	surface.set_normal(Vector3.BACK)
	surface.add_vertex(Vector3(b.x, b.y, 0.0))
	surface.set_normal(Vector3.BACK)
	surface.add_vertex(Vector3(c.x, c.y, 0.0))
