extends RefCounted
## Builds the simple, solid exit arrow shown on Classic campaign cubes.


static func build_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	# The rectangular shaft and triangular head overlap slightly so the glyph
	# reads as one clean shape from the phone's normal play distance.
	_append_quad(vertices, Vector2(-0.43, -0.075), Vector2(0.13, 0.075))
	_append_triangle(vertices, Vector2(0.08, -0.25), Vector2(0.48, 0.0), Vector2(0.08, 0.25))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _append_quad(vertices: PackedVector3Array, minimum: Vector2, maximum: Vector2) -> void:
	var a := Vector3(minimum.x, minimum.y, 0.0)
	var b := Vector3(maximum.x, minimum.y, 0.0)
	var c := Vector3(maximum.x, maximum.y, 0.0)
	var d := Vector3(minimum.x, maximum.y, 0.0)
	vertices.append_array(PackedVector3Array([a, b, c, a, c, d]))


static func _append_triangle(vertices: PackedVector3Array, a: Vector2, b: Vector2, c: Vector2) -> void:
	vertices.append_array(PackedVector3Array([
		Vector3(a.x, a.y, 0.0),
		Vector3(b.x, b.y, 0.0),
		Vector3(c.x, c.y, 0.0),
	]))
