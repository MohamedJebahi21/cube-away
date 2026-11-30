class_name CubeMesh
extends RefCounted
## Procedural chamfered-cube mesh, generated once and shared by every cube.
##
## A plain BoxMesh reads as a dead silhouette under a key light: with no bevel
## there is no highlight line along the edges, which is what makes procedural
## boxes look unfinished. Chamfering the 12 edges and 8 corners adds those
## highlights for 26 flat-shaded polygons.
##
## The mesh is cached per size, so a ten-cube level builds it exactly once and
## every cube instance shares the same ArrayMesh.
##
## Geometry: the shape is a cube of half-extent `outer` with every edge and
## corner cut back by `bevel`, i.e. the intersection of
##   |x| <= outer                  (six faces)
##   |a| + |b| <= 2*outer - bevel  (twelve edge planes)
##   x + y + z <= 3*outer - 2*bevel (eight corner planes, signed)
## which gives a watertight shell of 6 quads + 12 quads + 8 triangles.

static var _cache: Dictionary = {}


static func beveled(size: float, bevel: float) -> ArrayMesh:
	var key := "%.4f/%.4f" % [size, bevel]
	var cached := _cache.get(key) as ArrayMesh
	if cached != null:
		return cached

	var outer := size * 0.5
	var inner := outer - clampf(bevel, 0.001, outer * 0.45)
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Six flat faces.
	for axis in 3:
		var right: Vector3 = axes[(axis + 1) % 3]
		var up: Vector3 = axes[(axis + 2) % 3]
		for sign_value: float in [-1.0, 1.0]:
			var center: Vector3 = axes[axis] * outer * sign_value
			_add_quad(
				st,
				center + right * inner + up * inner,
				center + right * inner - up * inner,
				center - right * inner - up * inner,
				center - right * inner + up * inner
			)

	# Twelve chamfer strips, one per cube edge.
	for axis_a in 3:
		for axis_b in range(axis_a + 1, 3):
			var axis_c := 3 - axis_a - axis_b
			var a: Vector3 = axes[axis_a]
			var b: Vector3 = axes[axis_b]
			var c: Vector3 = axes[axis_c]
			for sign_a: float in [-1.0, 1.0]:
				for sign_b: float in [-1.0, 1.0]:
					_add_quad(
						st,
						a * outer * sign_a + b * inner * sign_b + c * inner,
						a * outer * sign_a + b * inner * sign_b - c * inner,
						a * inner * sign_a + b * outer * sign_b - c * inner,
						a * inner * sign_a + b * outer * sign_b + c * inner
					)

	# Eight corner triangles.
	for sign_x: float in [-1.0, 1.0]:
		for sign_y: float in [-1.0, 1.0]:
			for sign_z: float in [-1.0, 1.0]:
				_add_triangle(
					st,
					Vector3(outer * sign_x, inner * sign_y, inner * sign_z),
					Vector3(inner * sign_x, outer * sign_y, inner * sign_z),
					Vector3(inner * sign_x, inner * sign_y, outer * sign_z)
				)

	st.generate_normals()
	var mesh := st.commit() as ArrayMesh
	_cache[key] = mesh
	return mesh


static func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	_add_polygon(st, [p0, p1, p2, p3])


static func _add_triangle(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3) -> void:
	_add_polygon(st, [p0, p1, p2])


## Adds one flat polygon with outward-facing winding. The shell is convex and
## centred on the origin, so a left-handed winding is detected by comparing the
## face normal against the face centroid.
static func _add_polygon(st: SurfaceTool, points: Array) -> void:
	var centroid := Vector3.ZERO
	for point: Vector3 in points:
		centroid += point
	centroid /= float(points.size())

	var ordered := points
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
	if normal.dot(centroid) < 0.0:
		ordered = points.duplicate()
		ordered.reverse()

	for index in range(1, ordered.size() - 1):
		st.add_vertex(ordered[0])
		st.add_vertex(ordered[index])
		st.add_vertex(ordered[index + 1])
