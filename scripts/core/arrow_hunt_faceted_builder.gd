class_name ArrowHuntFacetedBuilder
extends RefCounted
## Geometric builder for faceted polyhedra (Phase 2).
## Builds solids with inclined flat faces and their tangent regions.


static func build_faceted_shape(recipe_index: int, size: int = 3) -> ArrowHuntShape:
	var shape: ArrowHuntShape
	match recipe_index:
		9: shape = build_wedge()
		10: shape = build_pyramid()
		11: shape = build_triangular_prism()
		12: shape = build_gem()
		13: shape = build_hexagonal_prism()
		_: shape = build_wedge()
	var subdivision := maxi(1, ceili(float(maxi(3, size)) / 3.0))
	if subdivision > 1:
		for region in shape.faceted_regions:
			var refined_cells: Array[Vector2i] = []
			for cell in region.cells_2d:
				for x in subdivision:
					for y in subdivision:
						refined_cells.append(cell * subdivision + Vector2i(x, y))
			region.cells_2d = refined_cells
			region.cell_spacing /= float(subdivision)
	return shape


static func rebuild_regions_with_cell_spacing(shape: ArrowHuntShape, spacing: float) -> ArrowHuntShape:
	if shape == null or not shape.is_faceted or spacing <= 0.0:
		return shape
	var rebuilt_regions: Array[ArrowFaceRegion] = []
	for previous_region in shape.faceted_regions:
		var region := _build_region_from_polygon(rebuilt_regions.size(), previous_region.polygon_vertices_3d, spacing, false)
		if region != null and not region.cells_2d.is_empty():
			rebuilt_regions.append(region)
	shape.faceted_regions = rebuilt_regions
	return shape


static func build_wedge() -> ArrowHuntShape:
	var w := 3.2
	var h := 3.0
	var d := 3.2
	var p_slope := PackedVector3Array([Vector3(0, 0, d), Vector3(w, 0, d), Vector3(w, h, 0), Vector3(0, h, 0)])
	var p_bottom := PackedVector3Array([Vector3(0, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, d), Vector3(0, 0, d)])
	var p_back := PackedVector3Array([Vector3(w, 0, 0), Vector3(0, 0, 0), Vector3(0, h, 0), Vector3(w, h, 0)])
	var p_left := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, d), Vector3(0, h, 0)])
	var p_right := PackedVector3Array([Vector3(w, 0, 0), Vector3(w, h, 0), Vector3(w, 0, d)])
	return _create_shape_from_faces("wedge", [p_slope, p_bottom, p_back, p_left, p_right], 0.72)


static func build_pyramid() -> ArrowHuntShape:
	var base_w := 3.6
	var h := 2.8
	var hb := base_w * 0.5
	var apex := Vector3(0, h, 0)
	var p_base := PackedVector3Array([Vector3(-hb, 0, -hb), Vector3(hb, 0, -hb), Vector3(hb, 0, hb), Vector3(-hb, 0, hb)])
	var p_south := PackedVector3Array([Vector3(-hb, 0, hb), Vector3(hb, 0, hb), apex])
	var p_east := PackedVector3Array([Vector3(hb, 0, hb), Vector3(hb, 0, -hb), apex])
	var p_north := PackedVector3Array([Vector3(hb, 0, -hb), Vector3(-hb, 0, -hb), apex])
	var p_west := PackedVector3Array([Vector3(-hb, 0, -hb), Vector3(-hb, 0, hb), apex])
	return _create_shape_from_faces("pyramid", [p_base, p_south, p_east, p_north, p_west], 0.65)


static func build_triangular_prism() -> ArrowHuntShape:
	var r := 2.2
	var h := 3.2
	var v0 := Vector3(-r, 0, -r * 0.7)
	var v1 := Vector3(r, 0, -r * 0.7)
	var v2 := Vector3(0, 0, r * 1.2)
	var t0 := Vector3(-r, h, -r * 0.7)
	var t1 := Vector3(r, h, -r * 0.7)
	var t2 := Vector3(0, h, r * 1.2)
	var p_bot := PackedVector3Array([v0, v2, v1])
	var p_top := PackedVector3Array([t0, t1, t2])
	var p_back := PackedVector3Array([v1, v0, t0, t1])
	var p_right := PackedVector3Array([v2, v1, t1, t2])
	var p_left := PackedVector3Array([v0, v2, t2, t0])
	return _create_shape_from_faces("triangular_prism", [p_bot, p_top, p_back, p_right, p_left], 0.68)


static func build_gem() -> ArrowHuntShape:
	var r := 2.4
	var h := 2.4
	var e0 := Vector3(r, 0, 0)
	var e1 := Vector3(0, 0, r)
	var e2 := Vector3(-r, 0, 0)
	var e3 := Vector3(0, 0, -r)
	var top := Vector3(0, h, 0)
	var bot := Vector3(0, -h, 0)
	var f0 := PackedVector3Array([e0, e1, top])
	var f1 := PackedVector3Array([e1, e2, top])
	var f2 := PackedVector3Array([e2, e3, top])
	var f3 := PackedVector3Array([e3, e0, top])
	var f4 := PackedVector3Array([e1, e0, bot])
	var f5 := PackedVector3Array([e2, e1, bot])
	var f6 := PackedVector3Array([e3, e2, bot])
	var f7 := PackedVector3Array([e0, e3, bot])
	return _create_shape_from_faces("gem", [f0, f1, f2, f3, f4, f5, f6, f7], 0.62)


static func build_hexagonal_prism() -> ArrowHuntShape:
	var r := 2.2
	var h := 3.0
	var bot_pts := PackedVector3Array()
	var top_pts := PackedVector3Array()
	for i in 6:
		var angle := float(i) * TAU / 6.0
		var x := cos(angle) * r
		var z := sin(angle) * r
		bot_pts.append(Vector3(x, 0, z))
		top_pts.append(Vector3(x, h, z))
	var faces: Array[PackedVector3Array] = []
	# Reverse the bottom face so its normal points down.
	var rev_bot := bot_pts.duplicate()
	rev_bot.reverse()
	faces.append(rev_bot)
	# Top face.
	faces.append(top_pts)
	# Six rectangular side faces.
	for i in 6:
		var next := (i + 1) % 6
		faces.append(PackedVector3Array([
			bot_pts[next],
			bot_pts[i],
			top_pts[i],
			top_pts[next]
		]))
	return _create_shape_from_faces("hexagonal_prism", faces, 0.66)


static func _create_shape_from_faces(display_name: String, face_polygons: Array[PackedVector3Array], cell_step: float) -> ArrowHuntShape:
	var shape := ArrowHuntShape.new([], display_name)
	shape.is_faceted = true
	var all_vertices := PackedVector3Array()
	for poly in face_polygons:
		all_vertices.append_array(poly)
	var center := Vector3.ZERO
	if not all_vertices.is_empty():
		for v in all_vertices:
			center += v
		center /= float(all_vertices.size())
		var b_min := all_vertices[0]
		var b_max := all_vertices[0]
		for v in all_vertices:
			b_min = Vector3(minf(b_min.x, v.x), minf(b_min.y, v.y), minf(b_min.z, v.z))
			b_max = Vector3(maxf(b_max.x, v.x), maxf(b_max.y, v.y), maxf(b_max.z, v.z))
		shape.bounds_min = Vector3i(floori(b_min.x), floori(b_min.y), floori(b_min.z))
		shape.bounds_max = Vector3i(ceili(b_max.x), ceili(b_max.y), ceili(b_max.z))

	var mesh_triangles := PackedVector3Array()
	var regions: Array[ArrowFaceRegion] = []
	var region_id := 0

	for poly in face_polygons:
		if poly.size() < 3:
			continue
		var fixed_poly := _orient_polygon_outward(poly, center)
		# Simple fan triangulation for the mesh.
		for i in range(1, fixed_poly.size() - 1):
			mesh_triangles.append(fixed_poly[0])
			mesh_triangles.append(fixed_poly[i])
			mesh_triangles.append(fixed_poly[i + 1])

		# Build the matching planar region.
		var region := _build_region_from_polygon(region_id, fixed_poly, cell_step)
		if region != null and not region.cells_2d.is_empty():
			regions.append(region)
			region_id += 1

	shape.mesh_triangles = mesh_triangles
	shape.faceted_regions = regions
	return shape


static func _orient_polygon_outward(poly: PackedVector3Array, center: Vector3) -> PackedVector3Array:
	var p0 := poly[0]
	var p1 := poly[1]
	var p2 := poly[2]
	var n := (p1 - p0).cross(p2 - p0).normalized()
	var centroid := Vector3.ZERO
	for v in poly:
		centroid += v
	centroid /= float(poly.size())
	if (centroid - center).dot(n) < 0.0:
		var reversed := poly.duplicate()
		reversed.reverse()
		return reversed
	return poly


static func _build_region_from_polygon(region_id: int, poly: PackedVector3Array, cell_step: float, fallback_if_empty: bool = true) -> ArrowFaceRegion:
	var p0 := poly[0]
	var p1 := poly[1]
	var p2 := poly[2]
	var u := (p1 - p0).normalized()
	var n := (p1 - p0).cross(p2 - p0).normalized()
	var v := n.cross(u).normalized()

	# Project the vertices into the (u, v) plane.
	var poly_2d: Array[Vector2] = []
	for p in poly:
		var rel := p - p0
		poly_2d.append(Vector2(rel.dot(u), rel.dot(v)))

	var u_min := INF
	var u_max := -INF
	var v_min := INF
	var v_max := -INF
	for pt in poly_2d:
		u_min = minf(u_min, pt.x)
		u_max = maxf(u_max, pt.x)
		v_min = minf(v_min, pt.y)
		v_max = maxf(v_max, pt.y)

	var origin_3d := p0 + u * u_min + v * v_min
	var step := cell_step
	var margin := step * 0.16
	var cells: Array[Vector2i] = []
	var nx := int(ceilf((u_max - u_min) / step)) + 1
	var ny := int(ceilf((v_max - v_min) / step)) + 1

	for x in nx:
		for y in ny:
			var pt := Vector2(u_min + (float(x) + 0.5) * step, v_min + (float(y) + 0.5) * step)
			if _point_in_polygon_2d(pt, poly_2d) \
				and _point_in_polygon_2d(Vector2(pt.x + margin, pt.y), poly_2d) \
				and _point_in_polygon_2d(Vector2(pt.x - margin, pt.y), poly_2d) \
				and _point_in_polygon_2d(Vector2(pt.x, pt.y + margin), poly_2d) \
				and _point_in_polygon_2d(Vector2(pt.x, pt.y - margin), poly_2d):
				cells.append(Vector2i(x, y))

	# If a face is too small for a cell, retry with a smaller margin.
	if cells.is_empty() and fallback_if_empty:
		for x in nx:
			for y in ny:
				var pt := Vector2(u_min + (float(x) + 0.5) * step, v_min + (float(y) + 0.5) * step)
				if _point_in_polygon_2d(pt, poly_2d):
					cells.append(Vector2i(x, y))

	var region := ArrowFaceRegion.new()
	region.region_id = region_id
	region.is_faceted = true
	region.normal_3d = n
	region.local_u_3d = u
	region.local_v_3d = v
	region.origin_3d = origin_3d
	region.cell_spacing = step
	region.cells_2d = cells
	region.polygon_vertices_3d = poly
	return region


static func _point_in_polygon_2d(pt: Vector2, poly: Array[Vector2]) -> bool:
	var inside := false
	var n := poly.size()
	for i in n:
		var p1 := poly[i]
		var p2 := poly[(i + 1) % n]
		if (p1.y < pt.y and p2.y >= pt.y) or (p2.y < pt.y and p1.y >= pt.y):
			var inters_x := (pt.y - p1.y) * (p2.x - p1.x) / (p2.y - p1.y) + p1.x
			if inters_x > pt.x:
				inside = not inside
	return inside
