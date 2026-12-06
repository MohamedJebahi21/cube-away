extends RefCounted
## Straight, readable arrow marks with small type cues for wrap/double arrows.

const SURFACE_ARROW := preload("res://scripts/core/surface_arrow.gd")

static func build(arrow_type: int = SURFACE_ARROW.ArrowType.STANDARD) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Shaft and head form a single direction cue. The white glyph is raised above
	# the colored rounded block and stays readable from the first camera angle.
	_add_polygon(surface, PackedVector2Array([
		Vector2(-0.30, -0.065), Vector2(0.075, -0.065), Vector2(0.075, -0.18),
		Vector2(0.39, 0.0), Vector2(0.075, 0.18), Vector2(0.075, 0.065), Vector2(-0.30, 0.065),
	]), 0.0)
	if arrow_type == SURFACE_ARROW.ArrowType.DOUBLE_ENDED:
		_add_polygon(surface, PackedVector2Array([
			Vector2(-0.30, 0.0), Vector2(-0.075, 0.16), Vector2(-0.075, 0.065),
			Vector2(0.075, 0.065), Vector2(0.075, -0.065), Vector2(-0.075, -0.065), Vector2(-0.075, -0.16),
		]), 0.001)
	elif arrow_type == SURFACE_ARROW.ArrowType.WRAP:
		_add_stroke(surface, Vector2(-0.30, -0.16), Vector2(-0.39, -0.08), 0.035)
		_add_stroke(surface, Vector2(-0.39, -0.08), Vector2(-0.39, 0.015), 0.035)
		_add_stroke(surface, Vector2(-0.39, 0.015), Vector2(-0.31, 0.085), 0.035)
	return surface.commit()


static func _add_polygon(surface: SurfaceTool, points: PackedVector2Array, z: float) -> void:
	var center := Vector3.ZERO
	center.z = z
	for index in points.size():
		var next := (index + 1) % points.size()
		_add_triangle(surface, center, Vector3(points[index].x, points[index].y, z), Vector3(points[next].x, points[next].y, z))


static func _add_stroke(surface: SurfaceTool, start: Vector2, end: Vector2, width: float) -> void:
	var direction := (end - start).normalized()
	var side := Vector2(-direction.y, direction.x) * width * 0.5
	_add_polygon(surface, PackedVector2Array([start + side, end + side, end - side, start - side]), 0.002)


static func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
