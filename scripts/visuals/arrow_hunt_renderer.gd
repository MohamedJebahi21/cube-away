class_name ArrowHuntRenderer
extends Node3D
## Builds the single-material shape, arrow batches, and per-arrow pick areas.

const PALETTE := preload("res://ui/theme/palette.gd")
const BLOCK_MESH_BUILDER := preload("res://scripts/visuals/rounded_arrow_block_mesh.gd")
const GLYPH_MESH_BUILDER := preload("res://scripts/visuals/arrow_glyph_mesh.gd")
const ARROW_HUNT_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")
const BODY_COLOR := PALETTE.SURFACE
const ARROW_COLOR := PALETTE.CORAL
const REMOVED_TRACE_COLOR := PALETTE.SKY
const ARROW_PICK_LAYER := 2
const ARROW_TILE_SIZE_SCALE := 1.12

var level: ArrowHuntLevel
var grid: ArrowHuntGrid
var _body_material: StandardMaterial3D
var _arrow_material: StandardMaterial3D
var _glyph_material: StandardMaterial3D
var _block_mesh: ArrayMesh
var _arrow_mesh: ArrayMesh
var _arrow_meshes: Dictionary = {}
var _material_cache: Dictionary = {}
var _region_by_id: Dictionary = {}
var _arrow_pick_areas: Dictionary = {}
var _blocked_arrow_ids: Dictionary = {}
var _animation_hidden_arrow_ids: Dictionary = {}
var _multimesh_by_key: Dictionary = {}
var _instance_ids_by_key: Dictionary = {}
var _glyph_multimesh_by_key: Dictionary = {}
var _glyph_instance_ids_by_key: Dictionary = {}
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
	_blocked_arrow_ids.clear()
	_animation_hidden_arrow_ids.clear()
	_multimesh_by_key.clear()
	_instance_ids_by_key.clear()
	_glyph_multimesh_by_key.clear()
	_glyph_instance_ids_by_key.clear()
	var center: Vector3 = ARROW_HUNT_FRAMING.shape_bounds_center(level.shape)
	position = Vector3(-center.x, 5.5 - center.y, -center.z)
	_body_material = _material(BODY_COLOR, false)
	_arrow_material = _material(Color.WHITE, false)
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
	_build_arrow_groups()
	_build_arrow_pick_areas()
	refresh_arrows()


func set_skin(skin_index: int) -> void:
	_skin_index = clampi(skin_index, 0, 3)
	refresh_arrows()


func set_arrow_blocked(arrow_id: int, blocked: bool = true) -> void:
	if blocked:
		_blocked_arrow_ids[arrow_id] = true
	else:
		_blocked_arrow_ids.erase(arrow_id)
	refresh_arrows()


func set_arrow_hidden_for_animation(arrow_id: int, hidden: bool) -> void:
	if hidden:
		_animation_hidden_arrow_ids[arrow_id] = true
	else:
		_animation_hidden_arrow_ids.erase(arrow_id)
	refresh_arrows()


func arrow_color(arrow_id: int) -> Color:
	if _blocked_arrow_ids.has(arrow_id):
		return PALETTE.CORAL_EDGE
	if _skin_index == 0:
		var arrow := grid.arrow_for_id(arrow_id) if grid != null else null
		return PALETTE.PALETTE[arrow.region_id % PALETTE.PALETTE.size()] if arrow != null else PALETTE.CORAL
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


func refresh_arrows() -> void:
	for key in _multimesh_by_key.keys():
		var multimesh := _multimesh_by_key[key] as MultiMesh
		multimesh.visible_instance_count = 0
		_instance_ids_by_key[key] = 0
	for key in _glyph_multimesh_by_key.keys():
		var glyph_multimesh := _glyph_multimesh_by_key[key] as MultiMesh
		glyph_multimesh.visible_instance_count = 0
		_glyph_instance_ids_by_key[key] = 0
	for arrow_id in grid.active_ids_sorted():
		var arrow := grid.arrow_for_id(arrow_id)
		if _animation_hidden_arrow_ids.has(arrow_id):
			continue
		var key := _group_key(arrow)
		var multimesh := _multimesh_by_key[key] as MultiMesh
		var instance_index := int(_instance_ids_by_key[key])
		multimesh.set_instance_transform(instance_index, arrow_local_transform(arrow))
		multimesh.set_instance_color(instance_index, arrow_color(arrow_id))
		_instance_ids_by_key[key] = instance_index + 1
		var glyph_multimesh := _glyph_multimesh_by_key[key] as MultiMesh
		var glyph_index := int(_glyph_instance_ids_by_key[key])
		var glyph_transform := arrow_local_transform(arrow)
		var face_region := region(arrow.region_id)
		glyph_transform.origin += (face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)) * 0.095
		glyph_multimesh.set_instance_transform(glyph_index, glyph_transform)
		glyph_multimesh.set_instance_color(glyph_index, Color.WHITE)
		_glyph_instance_ids_by_key[key] = glyph_index + 1
	for key in _multimesh_by_key.keys():
		var multimesh := _multimesh_by_key[key] as MultiMesh
		multimesh.visible_instance_count = int(_instance_ids_by_key[key])
		var glyph_multimesh := _glyph_multimesh_by_key[key] as MultiMesh
		glyph_multimesh.visible_instance_count = int(_glyph_instance_ids_by_key[key])
	for arrow_id in _arrow_pick_areas.keys():
		var area := _arrow_pick_areas[arrow_id] as Area3D
		area.collision_layer = ARROW_PICK_LAYER if grid.is_active(int(arrow_id)) and not _animation_hidden_arrow_ids.has(arrow_id) else 0


func _build_arrow_pick_areas() -> void:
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
	# Build the shape from flat exterior faces only.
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


func _build_arrow_groups() -> void:
	for arrow in level.arrows:
		var key := _group_key(arrow)
		if _multimesh_by_key.has(key):
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = _block_mesh
		multimesh.use_colors = true
		multimesh.instance_count = level.arrows.size()
		multimesh.custom_aabb = _instance_bounds()
		var instance := MultiMeshInstance3D.new()
		instance.name = "ArrowGroup_%s" % key
		instance.multimesh = multimesh
		instance.material_override = _arrow_material
		add_child(instance)
		_multimesh_by_key[key] = multimesh
		_instance_ids_by_key[key] = 0
		multimesh.visible_instance_count = 0
		var glyph_multimesh := MultiMesh.new()
		glyph_multimesh.transform_format = MultiMesh.TRANSFORM_3D
		glyph_multimesh.mesh = arrow_mesh(arrow.arrow_type)
		glyph_multimesh.use_colors = true
		glyph_multimesh.instance_count = level.arrows.size()
		glyph_multimesh.custom_aabb = _instance_bounds()
		var glyph_instance := MultiMeshInstance3D.new()
		glyph_instance.name = "ArrowGlyphGroup_%s" % key
		glyph_instance.multimesh = glyph_multimesh
		glyph_instance.material_override = _glyph_material
		add_child(glyph_instance)
		_glyph_multimesh_by_key[key] = glyph_multimesh
		_glyph_instance_ids_by_key[key] = 0
		glyph_multimesh.visible_instance_count = 0


func _group_key(arrow: SurfaceArrow) -> String:
	return "%d:%d:%d:%d" % [arrow.region_id, arrow.direction_2d.x, arrow.direction_2d.y, arrow.arrow_type]


func _build_arrow_mesh(arrow_type: int = SurfaceArrow.ArrowType.STANDARD) -> ArrayMesh:
	return GLYPH_MESH_BUILDER.build(arrow_type)


func _skin_color(skin_index: int) -> Color:
	match skin_index:
		1: return PALETTE.MINT
		2: return PALETTE.CORAL
		3: return PALETTE.BUTTER
		_: return PALETTE.INK


func _instance_bounds() -> AABB:
	var dimensions := Vector3(level.shape.dimensions())
	return AABB(Vector3.ONE * -1.0, dimensions + Vector3.ONE * 2.0)


func _material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var cache_key := "%s:%s" % [str(color), str(unshaded)]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85 if not unshaded else 1.0
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if not unshaded else BaseMaterial3D.SPECULAR_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.vertex_color_use_as_albedo = true
	if unshaded:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_material_cache[cache_key] = material
	return material
