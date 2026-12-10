class_name ArrowFaceRegion
extends RefCounted
## Planar face region expressed in an integer or continuous tangent frame.

var region_id := 0
var normal := Vector3i.UP
var plane_coordinate := 0
var local_u := Vector3i.RIGHT
var local_v := Vector3i.FORWARD
var cells_2d: Array[Vector2i] = []:
	set(value):
		cells_2d = value
		_cell_set.clear()
# Lazy lookup for contains_cell(). Cleared whenever cells_2d is replaced and
# rebuilt if the array was appended to in place.
var _cell_set: Dictionary = {}

# Phase 2: support for inclined planar faces on arbitrary polyhedra.
var is_faceted := false
var normal_3d := Vector3.UP
var local_u_3d := Vector3.RIGHT
var local_v_3d := Vector3.FORWARD
var origin_3d := Vector3.ZERO
var cell_spacing := 1.0
var polygon_vertices_3d := PackedVector3Array()


func _init(
	p_region_id: int = 0,
	p_normal: Vector3i = Vector3i.UP,
	p_plane_coordinate: int = 0,
	p_local_u: Vector3i = Vector3i.RIGHT,
	p_local_v: Vector3i = Vector3i.FORWARD,
	p_cells_2d: Array[Vector2i] = []
) -> void:
	region_id = p_region_id
	normal = p_normal
	plane_coordinate = p_plane_coordinate
	local_u = p_local_u
	local_v = p_local_v
	cells_2d = p_cells_2d.duplicate()


func contains_cell(cell: Vector2i) -> bool:
	if _cell_set.size() != cells_2d.size():
		_cell_set.clear()
		for value in cells_2d:
			_cell_set[value] = true
	return _cell_set.has(cell)


func local_cell_center(cell: Vector2i) -> Vector3:
	if is_faceted:
		return (
			origin_3d
			+ local_u_3d * ((float(cell.x) + 0.5) * cell_spacing)
			+ local_v_3d * ((float(cell.y) + 0.5) * cell_spacing)
		)
	return (
		_plane_origin()
		+ Vector3(local_u) * (float(cell.x) + 0.5)
		+ Vector3(local_v) * (float(cell.y) + 0.5)
	)


func world_point_to_cell(point: Vector3) -> Vector2i:
	if is_faceted:
		var rel := point - origin_3d
		return Vector2i(
			floori((rel.dot(local_u_3d) / cell_spacing) + 0.0001),
			floori((rel.dot(local_v_3d) / cell_spacing) + 0.0001)
		)
	return Vector2i(
		floori(point.dot(Vector3(local_u)) + 0.0001),
		floori(point.dot(Vector3(local_v)) + 0.0001)
	)


func tangent_basis_is_valid() -> bool:
	if is_faceted:
		return (
			is_equal_approx(local_u_3d.length(), 1.0)
			and is_equal_approx(local_v_3d.length(), 1.0)
			and is_equal_approx(normal_3d.length(), 1.0)
			and is_zero_approx(local_u_3d.dot(local_v_3d))
			and is_zero_approx(local_u_3d.dot(normal_3d))
			and is_zero_approx(local_v_3d.dot(normal_3d))
			and local_u_3d.cross(local_v_3d).is_equal_approx(normal_3d)
		)
	var u := Vector3(local_u)
	var v := Vector3(local_v)
	var n := Vector3(normal)
	return (
		is_equal_approx(u.length(), 1.0)
		and is_equal_approx(v.length(), 1.0)
		and is_equal_approx(n.length(), 1.0)
		and is_zero_approx(u.dot(v))
		and is_zero_approx(u.dot(n))
		and is_zero_approx(v.dot(n))
		and u.cross(v).is_equal_approx(n)
	)


func _plane_origin() -> Vector3:
	return Vector3(
		float(absi(normal.x) * plane_coordinate),
		float(absi(normal.y) * plane_coordinate),
		float(absi(normal.z) * plane_coordinate)
	)
