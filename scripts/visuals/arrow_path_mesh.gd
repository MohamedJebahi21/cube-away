extends RefCounted
## Builds a bold, angular arrow path shared by both game modes.

const SURFACE_ARROW := preload("res://scripts/core/surface_arrow.gd")

static func build_mesh(arrow_type: int = SURFACE_ARROW.ArrowType.STANDARD) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var route: Array[Vector2] = [
		Vector2(-0.48, -0.22), Vector2(-0.29, -0.22), Vector2(-0.29, 0.20),
		Vector2(-0.08, 0.20), Vector2(-0.08, -0.12), Vector2(0.13, -0.12),
		Vector2(0.13, 0.08), Vector2(0.50, 0.08),
	]
	for index in range(route.size() - 1):
		_append_stroke(vertices, route[index], route[index + 1], 0.076)
		if index > 0:
			_append_joint(vertices, route[index], 0.076)
	_append_stroke(vertices, Vector2(0.29, 0.25), Vector2(0.50, 0.08), 0.076)
	_append_stroke(vertices, Vector2(0.50, 0.08), Vector2(0.29, -0.09), 0.076)
	if arrow_type == SURFACE_ARROW.ArrowType.WRAP:
		var center := Vector2(-0.38, -0.22)
		var previous := center + Vector2(-0.10, 0.0)
		for segment in range(1, 9):
			var angle := PI + float(segment) * TAU / 8.0
			var point := center + Vector2(cos(angle), sin(angle)) * 0.10
			_append_stroke(vertices, previous, point, 0.064)
			previous = point
	elif arrow_type == SURFACE_ARROW.ArrowType.DOUBLE_ENDED:
		_append_stroke(vertices, Vector2(-0.29, -0.39), Vector2(-0.49, -0.22), 0.076)
		_append_stroke(vertices, Vector2(-0.49, -0.22), Vector2(-0.29, -0.05), 0.076)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _append_stroke(vertices: PackedVector3Array, start: Vector2, end: Vector2, width: float) -> void:
	var direction := (end - start).normalized()
	var side := Vector2(-direction.y, direction.x) * width * 0.5
	var a := Vector3(start.x + side.x, start.y + side.y, 0.0)
	var b := Vector3(end.x + side.x, end.y + side.y, 0.0)
	var c := Vector3(end.x - side.x, end.y - side.y, 0.0)
	var d := Vector3(start.x - side.x, start.y - side.y, 0.0)
	vertices.append_array(PackedVector3Array([a, b, c, a, c, d]))


static func _append_joint(vertices: PackedVector3Array, point: Vector2, width: float) -> void:
	var half := width * 0.5
	var a := Vector3(point.x - half, point.y - half, 0.0)
	var b := Vector3(point.x + half, point.y - half, 0.0)
	var c := Vector3(point.x + half, point.y + half, 0.0)
	var d := Vector3(point.x - half, point.y + half, 0.0)
	vertices.append_array(PackedVector3Array([a, b, c, a, c, d]))
