extends RefCounted
## Rounded, shallow tile geometry used as the raised body beneath arrow glyphs.

static func build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := _rounded_rect(0.49, 0.41, 0.14, 5)
	var inset := _rounded_rect(0.425, 0.345, 0.105, 5)
	_add_polygon(surface, inset, 0.085, Color.WHITE)
	for index in outer.size():
		var next := (index + 1) % outer.size()
		_add_quad(surface, Vector3(outer[index].x, outer[index].y, 0.025), Vector3(outer[next].x, outer[next].y, 0.025), Vector3(inset[next].x, inset[next].y, 0.085), Vector3(inset[index].x, inset[index].y, 0.085), Color(0.92, 0.92, 0.92))
		_add_quad(surface, Vector3(outer[index].x, outer[index].y, -0.045), Vector3(outer[next].x, outer[next].y, -0.045), Vector3(outer[next].x, outer[next].y, 0.025), Vector3(outer[index].x, outer[index].y, 0.025), Color(0.72, 0.72, 0.72))
	_add_polygon(surface, outer, -0.045, Color(0.68, 0.68, 0.68))
	return surface.commit()


static func _rounded_rect(half_width: float, half_height: float, radius: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centers: Array[Vector2] = [
		Vector2(half_width - radius, half_height - radius),
		Vector2(-half_width + radius, half_height - radius),
		Vector2(-half_width + radius, -half_height + radius),
		Vector2(half_width - radius, -half_height + radius),
	]
	for corner in centers.size():
		var start_angle := float(corner) * PI * 0.5
		for step in segments + 1:
			var angle := start_angle + float(step) / float(segments) * PI * 0.5
			points.append(centers[corner] + Vector2(cos(angle), sin(angle)) * radius)
	return points


static func _add_polygon(surface: SurfaceTool, points: PackedVector2Array, z: float, color: Color) -> void:
	var center := Vector3.ZERO
	center.z = z
	for index in points.size():
		var next := (index + 1) % points.size()
		_add_triangle(surface, center, Vector3(points[index].x, points[index].y, z), Vector3(points[next].x, points[next].y, z), color)


static func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_add_triangle(surface, a, b, c, color)
	_add_triangle(surface, a, c, d, color)


static func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	surface.set_normal(normal)
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
