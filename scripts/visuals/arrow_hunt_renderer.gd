class_name ArrowHuntRenderer
extends Node3D
## Builds the beveled cube, face-aligned line meshes, and body-wide pick areas.

const PALETTE := preload("res://ui/theme/palette.gd")
const BLOCK_MESH_BUILDER := preload("res://scripts/visuals/rounded_arrow_block_mesh.gd")
const GLYPH_MESH_BUILDER := preload("res://scripts/visuals/arrow_glyph_mesh.gd")
const LINE_ARROW_MESH_BUILDER := preload("res://scripts/visuals/line_arrow_mesh.gd")
const ARROW_HUNT_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const BODY_COLOR := Color.WHITE
const CUBE_SIDE_COLOR := Color("#E9EDF2")
const LINE_COLOR := Color("#1F1F24")
const ARROW_COLOR := PALETTE.CORAL
const REMOVED_TRACE_COLOR := PALETTE.SKY
const ARROW_PICK_LAYER := 2
const ARROW_TILE_SIZE_SCALE := 1.12
const LINE_SURFACE_OFFSET := 0.01
const CUBE_BEVEL_RADIUS := 0.055

var level: ArrowHuntLevel
var grid: ArrowHuntGrid
var _body_material: StandardMaterial3D
var _glyph_material: StandardMaterial3D
var _block_mesh: ArrayMesh
var _arrow_mesh: ArrayMesh
var _arrow_meshes: Dictionary = {}
var _material_cache: Dictionary = {}
var _region_by_id: Dictionary = {}
var _arrow_pick_areas: Dictionary = {}
var _line_views_by_id: Dictionary = {}
var _blocked_arrow_ids: Dictionary = {}
var _animation_hidden_arrow_ids: Dictionary = {}
var _skin_index := 0


func setup(p_level: ArrowHuntLevel, p_grid: ArrowHuntGrid) -> void:
	level = p_level
	grid = p_grid
	for child in get_children():
		if child.name.begins_with("FlyingArrowView"):
			continue
		remove_child(child)
		child.queue_free()
	_region_by_id.clear()
	_arrow_pick_areas.clear()
	_line_views_by_id.clear()
	_blocked_arrow_ids.clear()
	_animation_hidden_arrow_ids.clear()
	var center: Vector3 = ARROW_HUNT_FRAMING.shape_bounds_center(level.shape)
	position = Vector3(-center.x, 5.5 - center.y, -center.z)
	_body_material = _cube_material()
	_glyph_material = _material(Color.WHITE, true)
	_block_mesh = BLOCK_MESH_BUILDER.build()
	_arrow_mesh = _build_arrow_mesh()
	_arrow_meshes = {
		SurfaceArrow.ArrowType.STANDARD: _arrow_mesh,
		SurfaceArrow.ArrowType.WRAP: GLYPH_MESH_BUILDER.build(SurfaceArrow.ArrowType.WRAP),
		SurfaceArrow.ArrowType.DOUBLE_ENDED: GLYPH_MESH_BUILDER.build(SurfaceArrow.ArrowType.DOUBLE_ENDED),
	}
	for region in level.face_regions:
		_region_by_id[region.region_id] = region
	_build_body()
	_build_line_views()
	_build_pick_areas()
	refresh_arrows()


func set_skin(skin_index: int) -> void:
	_skin_index = clampi(skin_index, 0, 3)
	refresh_arrows()


func set_arrow_blocked(arrow_id: int, blocked: bool = true) -> void:
	if blocked:
		_blocked_arrow_ids[arrow_id] = true
	else:
		_blocked_arrow_ids.erase(arrow_id)
	refresh_arrow(arrow_id)


func set_arrow_hidden_for_animation(arrow_id: int, hidden: bool) -> void:
	if hidden:
		_animation_hidden_arrow_ids[arrow_id] = true
	else:
		_animation_hidden_arrow_ids.erase(arrow_id)
	refresh_arrow(arrow_id)


func arrow_color(arrow_id: int) -> Color:
	if _blocked_arrow_ids.has(arrow_id):
		return Color("#E5484D")
	if _skin_index == 0:
		return LINE_COLOR
	return _skin_color(_skin_index)


func region(region_id: int) -> ArrowFaceRegion:
	return _region_by_id.get(region_id, null) as ArrowFaceRegion


func arrow_local_position(arrow: SurfaceArrow) -> Vector3:
	var face_region := region(arrow.region_id)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	return face_region.local_cell_center(arrow.cell_2d) + normal * 0.018


func arrow_world_position(arrow: SurfaceArrow) -> Vector3:
	return to_global(arrow_local_position(arrow))


func arrow_world_basis(arrow: SurfaceArrow) -> Basis:
	var face_region := region(arrow.region_id)
	var u_vec := face_region.local_u_3d if face_region.is_faceted else Vector3(face_region.local_u)
	var v_vec := face_region.local_v_3d if face_region.is_faceted else Vector3(face_region.local_v)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	var direction := (u_vec * float(arrow.direction_2d.x) + v_vec * float(arrow.direction_2d.y)).normalized()
	return Basis(direction, normal.cross(direction).normalized(), normal)


func arrow_local_transform(arrow: SurfaceArrow) -> Transform3D:
	var face_region := region(arrow.region_id)
	var spacing := face_region.cell_spacing if face_region.is_faceted else 1.0
	var basis := arrow_world_basis(arrow)
	basis.x *= spacing * ARROW_TILE_SIZE_SCALE
	basis.y *= spacing * ARROW_TILE_SIZE_SCALE
	return Transform3D(basis, arrow_local_position(arrow))


func line_arrow_local_transform(arrow: LineArrow) -> Transform3D:
	var face_region := region(arrow.region_id)
	var u := face_region.local_u_3d if face_region.is_faceted else Vector3(face_region.local_u)
	var v := face_region.local_v_3d if face_region.is_faceted else Vector3(face_region.local_v)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	var spacing := face_region.cell_spacing if face_region.is_faceted else 1.0
	var origin := face_region.origin_3d if face_region.is_faceted else face_region._plane_origin()
	var basis := Basis(u * spacing, v * spacing, normal)
	return Transform3D(basis, origin + normal * LINE_SURFACE_OFFSET)


func make_line_arrow_instance(parent: Node3D, arrow: LineArrow, tint: Color = LINE_COLOR) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	configure_line_arrow_instance(instance, arrow, tint)
	parent.add_child(instance)
	return instance


func make_line_arrow_hint_instance(arrow: LineArrow) -> MeshInstance3D:
	var source := _line_views_by_id.get(arrow.arrow_id, null) as MeshInstance3D
	if source == null:
		return null
	var hint := MeshInstance3D.new()
	hint.name = "HintLineArrow_%d" % arrow.arrow_id
	hint.mesh = source.mesh
	hint.material_override = _material(Color("#F2B93B"), true)
	hint.transform = source.transform
	var face_region := region(arrow.region_id)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	hint.position += normal * 0.004
	hint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hint)
	return hint


func configure_line_arrow_instance(instance: MeshInstance3D, arrow: LineArrow, tint: Color = LINE_COLOR) -> void:
	var face_region := region(arrow.region_id)
	instance.mesh = LINE_ARROW_MESH_BUILDER.build_inset(arrow.cells, face_region.cells_2d)
	instance.material_override = _material(tint, true)
	instance.transform = line_arrow_local_transform(arrow)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.transparency = 0.0


func update_line_arrow_instance(instance: MeshInstance3D, arrow: LineArrow, traveled_distance: float) -> void:
	var centers := arrow.snake_positions_at(traveled_distance)
	for index in centers.size():
		centers[index] += Vector2.ONE * 0.5
	# Reuse one mesh per moving instance; it is rewritten every frame.
	var moving_mesh: ArrayMesh = instance.get_meta(&"moving_mesh") if instance.has_meta(&"moving_mesh") else null
	if moving_mesh == null:
		moving_mesh = ArrayMesh.new()
		instance.set_meta(&"moving_mesh", moving_mesh)
	LINE_ARROW_MESH_BUILDER.fill_from_centers(moving_mesh, centers, Vector2(arrow.exit_direction()))
	if instance.mesh != moving_mesh:
		instance.mesh = moving_mesh


## Refreshes every arrow. Used after setup and skin changes; single-arrow
## changes (tap, blocked flash) go through refresh_arrow().
func refresh_arrows() -> void:
	var ids: Dictionary = {}
	for arrow_id in _line_views_by_id:
		ids[arrow_id] = true
	for arrow_id in _arrow_pick_areas:
		ids[arrow_id] = true
	for arrow_id in ids:
		refresh_arrow(int(arrow_id))


func refresh_arrow(arrow_id: int) -> void:
	var shown := grid != null and grid.is_active(arrow_id) and not _animation_hidden_arrow_ids.has(arrow_id)
	var line_view := _line_views_by_id.get(arrow_id, null) as MeshInstance3D
	if line_view != null:
		line_view.visible = shown
		line_view.material_override = _material(arrow_color(arrow_id), true)
	var area := _arrow_pick_areas.get(arrow_id, null) as Area3D
	if area != null:
		area.collision_layer = ARROW_PICK_LAYER if shown else 0


func _build_pick_areas() -> void:
	if not level.line_arrows.is_empty():
		_build_line_pick_areas()
	else:
		_build_surface_arrow_pick_areas()


func _build_line_pick_areas() -> void:
	for line_value in level.line_arrows:
		var line_arrow := line_value as LineArrow
		if line_arrow == null:
			continue
		var area := Area3D.new()
		area.name = "LineArrowPickArea_%d" % line_arrow.arrow_id
		area.set_meta("arrow_id", line_arrow.arrow_id)
		area.collision_layer = ARROW_PICK_LAYER
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.input_ray_pickable = false
		area.transform = line_arrow_local_transform(line_arrow)
		for cell_index in line_arrow.cells.size():
			var cell := line_arrow.cells[cell_index]
			var hit_shape := BoxShape3D.new()
			hit_shape.size = Vector3(0.90, 0.90, 0.10)
			var collision := CollisionShape3D.new()
			collision.name = "PickCell_%d" % cell_index
			collision.shape = hit_shape
			collision.position = Vector3(float(cell.x) + 0.5, float(cell.y) + 0.5, 0.05)
			area.add_child(collision)
		add_child(area)
		_arrow_pick_areas[line_arrow.arrow_id] = area


func _build_surface_arrow_pick_areas() -> void:
	for arrow in level.arrows:
		var region_data := region(arrow.region_id)
		var spacing := region_data.cell_spacing if region_data.is_faceted else 1.0
		var area := Area3D.new()
		area.name = "ArrowPickArea_%d" % arrow.arrow_id
		area.set_meta("arrow_id", arrow.arrow_id)
		area.collision_layer = ARROW_PICK_LAYER
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.input_ray_pickable = false
		area.transform = Transform3D(arrow_world_basis(arrow), arrow_local_position(arrow))
		var hit_shape := BoxShape3D.new()
		hit_shape.size = Vector3(spacing * 1.12, spacing * 0.90, spacing * 0.16)
		var collision := CollisionShape3D.new()
		collision.name = "PickCollision"
		collision.shape = hit_shape
		area.add_child(collision)
		add_child(area)
		_arrow_pick_areas[arrow.arrow_id] = area


func make_arrow_instance(parent: Node3D, arrow: SurfaceArrow, tint: Color = ARROW_COLOR) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	configure_arrow_instance(instance, arrow, tint)
	parent.add_child(instance)
	var glyph := MeshInstance3D.new()
	glyph.name = "SurfaceArrowGlyph"
	glyph.mesh = arrow_mesh(arrow.arrow_type)
	glyph.material_override = _glyph_material
	glyph.position = Vector3(0.0, 0.0, 0.095)
	instance.add_child(glyph)
	return instance


func configure_arrow_instance(instance: MeshInstance3D, arrow: SurfaceArrow, tint: Color) -> void:
	instance.mesh = _block_mesh
	instance.material_override = _material(tint, false)
	instance.transform = arrow_local_transform(arrow)
	var glyph := instance.get_node_or_null("SurfaceArrowGlyph") as MeshInstance3D
	if glyph != null:
		glyph.mesh = arrow_mesh(arrow.arrow_type)
		glyph.material_override = _glyph_material
		glyph.position = Vector3(0.0, 0.0, 0.095)


func anchor_world_for_cell(region_id: int, cell: Vector2i) -> Vector3:
	var face_region := region(region_id)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	return to_global(face_region.local_cell_center(cell) + normal * 0.018)


func arrow_mesh(arrow_type: int = SurfaceArrow.ArrowType.STANDARD) -> ArrayMesh:
	return _arrow_meshes.get(arrow_type, _arrow_mesh) as ArrayMesh


func material_for_tint(color: Color) -> StandardMaterial3D:
	return _material(color, false)


func show_removed_trace(arrow: SurfaceArrow) -> void:
	var trace := MeshInstance3D.new()
	trace.name = "RemovedArrowTrace_%d" % arrow.arrow_id
	trace.mesh = arrow_mesh(arrow.arrow_type)
	trace.material_override = _material(REMOVED_TRACE_COLOR, true)
	trace.transparency = 0.18
	var face_region := region(arrow.region_id)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	var trace_transform := arrow_local_transform(arrow)
	trace_transform.origin -= normal * 0.006
	trace.transform = trace_transform
	add_child(trace)


func _build_body() -> void:
	if _is_full_cube():
		_build_rounded_cube_body()
		return
	# Keep the old exterior-face builder for compatibility fixtures outside the
	# current cube-only Arrow Hunt catalog.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collision_faces := PackedVector3Array()

	if level.shape.is_faceted:
		for i in range(0, level.shape.mesh_triangles.size(), 3):
			var a := level.shape.mesh_triangles[i]
			var b := level.shape.mesh_triangles[i + 1]
			var c := level.shape.mesh_triangles[i + 2]
			var n := (b - a).cross(c - a).normalized()
			surface.set_normal(n)
			surface.add_vertex(a)
			surface.add_vertex(b)
			surface.add_vertex(c)
			collision_faces.append(a)
			collision_faces.append(b)
			collision_faces.append(c)
	else:
		var occupied: Dictionary = {}
		for cell in level.shape.cells:
			occupied[cell] = true
		for cell in level.shape.cells:
			for normal in ArrowHuntSurfaceBuilder.FACE_NORMALS:
				if occupied.has(cell + normal):
					continue
				var axes := ArrowHuntSurfaceBuilder.tangent_axes(normal)
				var u := Vector3(axes.u)
				var v := Vector3(axes.v)
				var n := Vector3(normal)
				var center := Vector3(cell) + Vector3.ONE * 0.5 + n * 0.5
				var a := center - u * 0.5 - v * 0.5
				var b := center + u * 0.5 - v * 0.5
				var c := center + u * 0.5 + v * 0.5
				var d := center - u * 0.5 + v * 0.5
				for vertex in [a, b, c, a, c, d]:
					surface.set_normal(n)
					surface.add_vertex(vertex)
					collision_faces.append(vertex)

	var body_mesh := surface.commit()
	var body := MeshInstance3D.new()
	body.name = "SolidArrowHuntShape"
	body.mesh = body_mesh
	body.material_override = _body_material
	add_child(body)
	var collision_shape := ConcavePolygonShape3D.new()
	collision_shape.set_faces(collision_faces)
	var collider := CollisionShape3D.new()
	collider.name = "VisibleSurfacePicker"
	collider.shape = collision_shape
	var static_body := StaticBody3D.new()
	static_body.name = "ArrowHuntSurface"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	static_body.add_child(collider)
	add_child(static_body)


func _build_line_views() -> void:
	for line_value in level.line_arrows:
		var line_arrow := line_value as LineArrow
		if line_arrow == null:
			continue
		var line_view := MeshInstance3D.new()
		line_view.name = "LineArrow_%d" % line_arrow.arrow_id
		configure_line_arrow_instance(line_view, line_arrow)
		add_child(line_view)
		_line_views_by_id[line_arrow.arrow_id] = line_view


func _is_full_cube() -> bool:
	if level.shape.is_faceted:
		return false
	var dimensions := level.shape.dimensions()
	if dimensions.x <= 0 or dimensions.x != dimensions.y or dimensions.y != dimensions.z:
		return false
	if level.shape.cells.size() != dimensions.x * dimensions.y * dimensions.z:
		return false
	var occupied: Dictionary = {}
	for cell in level.shape.cells:
		occupied[cell] = true
	for x in range(level.shape.bounds_min.x, level.shape.bounds_max.x + 1):
		for y in range(level.shape.bounds_min.y, level.shape.bounds_max.y + 1):
			for z in range(level.shape.bounds_min.z, level.shape.bounds_max.z + 1):
				if not occupied.has(Vector3i(x, y, z)):
					return false
	return true


func _build_rounded_cube_body() -> void:
	var geometry := _rounded_cube_geometry()
	var body := MeshInstance3D.new()
	body.name = "SolidArrowHuntCube"
	body.mesh = geometry.mesh as ArrayMesh
	body.material_override = _body_material
	body.transparency = 0.0
	add_child(body)
	var collision_shape := ConcavePolygonShape3D.new()
	collision_shape.set_faces(geometry.collision_faces as PackedVector3Array)
	var collider := CollisionShape3D.new()
	collider.name = "VisibleSurfacePicker"
	collider.shape = collision_shape
	var static_body := StaticBody3D.new()
	static_body.name = "ArrowHuntSurface"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	static_body.add_child(collider)
	add_child(static_body)


func _rounded_cube_geometry() -> Dictionary:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collision_faces := PackedVector3Array()
	var bounds_center := Vector3(level.shape.bounds_min) + Vector3(level.shape.dimensions()) * 0.5
	var half_size := Vector3(level.shape.dimensions()) * 0.5
	var bevel_radius := minf(CUBE_BEVEL_RADIUS, minf(half_size.x, minf(half_size.y, half_size.z)) * 0.2)
	for normal_i in ArrowHuntSurfaceBuilder.FACE_NORMALS:
		var axes := ArrowHuntSurfaceBuilder.tangent_axes(normal_i)
		var normal := Vector3(normal_i)
		var u := Vector3(axes.u)
		var v := Vector3(axes.v)
		var plane_extent := half_size.dot(normal.abs())
		var u_extent := half_size.dot(u.abs())
		var v_extent := half_size.dot(v.abs())
		var u_samples := _bevel_axis_samples(u_extent, bevel_radius)
		var v_samples := _bevel_axis_samples(v_extent, bevel_radius)
		for u_index in range(u_samples.size() - 1):
			for v_index in range(v_samples.size() - 1):
				var a := normal * plane_extent + u * u_samples[u_index] + v * v_samples[v_index]
				var b := normal * plane_extent + u * u_samples[u_index + 1] + v * v_samples[v_index]
				var c := normal * plane_extent + u * u_samples[u_index + 1] + v * v_samples[v_index + 1]
				var d := normal * plane_extent + u * u_samples[u_index] + v * v_samples[v_index + 1]
				for point in [a, b, c, a, c, d]:
					var rounded := _rounded_cube_point(point, half_size, bevel_radius)
					var vertex: Vector3 = rounded.position + bounds_center
					surface.set_normal(rounded.normal)
					surface.set_color(_cube_vertex_color(rounded.normal))
					surface.add_vertex(vertex)
					collision_faces.append(vertex)
	var mesh := surface.commit()
	return {"mesh": mesh, "collision_faces": collision_faces}


func _bevel_axis_samples(half_extent: float, radius: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	for step in range(5):
		samples.append(-half_extent + radius * float(step) / 4.0)
	samples.append(half_extent - radius)
	for step in range(1, 5):
		samples.append(half_extent - radius * float(step) / 4.0)
	samples.sort()
	var unique := PackedFloat32Array()
	for value in samples:
		if unique.is_empty() or not is_equal_approx(unique[unique.size() - 1], value):
			unique.append(value)
	return unique


func _rounded_cube_point(point: Vector3, half_size: Vector3, radius: float) -> Dictionary:
	var inner := Vector3(
		clampf(point.x, -half_size.x + radius, half_size.x - radius),
		clampf(point.y, -half_size.y + radius, half_size.y - radius),
		clampf(point.z, -half_size.z + radius, half_size.z - radius)
	)
	var normal := (point - inner).normalized()
	return {"position": inner + normal * radius, "normal": normal}


func _cube_vertex_color(normal: Vector3) -> Color:
	# Keep the face separation readable against the pale-blue sky on mobile GPUs,
	# where ambient light can otherwise make a white face match the background.
	var top_weight := clampf(normal.y, 0.0, 1.0)
	top_weight = top_weight * top_weight * (3.0 - 2.0 * top_weight)
	return CUBE_SIDE_COLOR.lerp(Color.WHITE, top_weight)


func _cube_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = BODY_COLOR
	material.roughness = 0.90
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	return material


func _build_arrow_mesh(arrow_type: int = SurfaceArrow.ArrowType.STANDARD) -> ArrayMesh:
	return GLYPH_MESH_BUILDER.build(arrow_type)


func _skin_color(skin_index: int) -> Color:
	match skin_index:
		1: return PALETTE.MINT
		2: return PALETTE.CORAL
		3: return PALETTE.BUTTER
		_: return PALETTE.INK


func _material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	if not _material_cache.has(unshaded):
		_material_cache[unshaded] = {}
	var by_color: Dictionary = _material_cache[unshaded]
	if by_color.has(color):
		return by_color[color] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.90 if not unshaded else 1.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if not unshaded else BaseMaterial3D.SPECULAR_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.vertex_color_use_as_albedo = true
	if unshaded:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	by_color[color] = material
	return material
