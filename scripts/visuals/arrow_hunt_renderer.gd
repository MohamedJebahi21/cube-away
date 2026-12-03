class_name ArrowHuntRenderer
extends Node3D
## Rendu mat du solide, flèches groupées et collision de surface.

const BODY_COLOR := Color("#EAE6DF")
const ARROW_COLOR := Color("#10285D")
const ACCENT_ARROW_COLOR := Color("#D8322A")
const STAMP_COLOR := Color("#B8A78F")

var level: ArrowHuntLevel
var grid: ArrowHuntGrid
var _body_material: StandardMaterial3D
var _arrow_material: StandardMaterial3D
var _accent_arrow_material: StandardMaterial3D
var _stamp_material: StandardMaterial3D
var _arrow_mesh: ArrayMesh
var _stamp_mesh: ArrayMesh
var _material_cache: Dictionary = {}
var _region_by_id: Dictionary = {}
var _multimesh_by_key: Dictionary = {}
var _multimesh_nodes: Dictionary = {}
var _stamps_root: Node3D
var _stamp_multimesh_by_region: Dictionary = {}
var _stamp_slots_by_arrow: Dictionary = {}
var _instance_ids_by_key: Dictionary = {}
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
	_multimesh_by_key.clear()
	_multimesh_nodes.clear()
	_instance_ids_by_key.clear()
	_stamp_multimesh_by_region.clear()
	_stamp_slots_by_arrow.clear()
	var center := (Vector3(level.shape.bounds_min) + Vector3(level.shape.bounds_max + Vector3i.ONE)) * 0.5
	position = Vector3(-center.x, 5.5 - center.y, -center.z)
	_body_material = _material(BODY_COLOR, false)
	_arrow_material = _material(_skin_color(_skin_index), true)
	_accent_arrow_material = _material(ACCENT_ARROW_COLOR, true)
	_stamp_material = _material(STAMP_COLOR, true)
	_arrow_mesh = _build_arrow_mesh()
	_stamp_mesh = _build_stamp_mesh()
	for region in level.face_regions:
		_region_by_id[region.region_id] = region
	_build_body()
	_build_stamps()
	_build_arrow_groups()
	refresh_arrows()


func set_skin(skin_index: int) -> void:
	_skin_index = clampi(skin_index, 0, 3)
	_arrow_material = _material(_skin_color(_skin_index), true)
	for key in _multimesh_nodes.keys():
		var node := _multimesh_nodes[key] as MultiMeshInstance3D
		if node != null:
			node.material_override = _accent_arrow_material if key.ends_with(":1") else _arrow_material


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


func refresh_arrows() -> void:
	for key in _multimesh_by_key.keys():
		var multimesh := _multimesh_by_key[key] as MultiMesh
		multimesh.visible_instance_count = 0
		_instance_ids_by_key[key] = 0
	for arrow_id in grid.active_ids_sorted():
		var arrow := grid.arrow_for_id(arrow_id)
		var key := _group_key(arrow)
		var multimesh := _multimesh_by_key[key] as MultiMesh
		var instance_index := int(_instance_ids_by_key[key])
		var basis := arrow_world_basis(arrow)
		var transform := Transform3D(basis, arrow_local_position(arrow))
		multimesh.set_instance_transform(instance_index, transform)
		multimesh.set_instance_color(instance_index, Color.WHITE)
		_instance_ids_by_key[key] = instance_index + 1
	for key in _multimesh_by_key.keys():
		var multimesh := _multimesh_by_key[key] as MultiMesh
		multimesh.visible_instance_count = int(_instance_ids_by_key[key])


func make_arrow_instance(parent: Node3D, arrow: SurfaceArrow, tint: Color = ARROW_COLOR) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = _arrow_mesh
	instance.material_override = _material(tint, true)
	instance.transform = Transform3D(arrow_world_basis(arrow), arrow_local_position(arrow))
	parent.add_child(instance)
	return instance


func anchor_world_for_cell(region_id: int, cell: Vector2i) -> Vector3:
	var face_region := region(region_id)
	var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
	return to_global(face_region.local_cell_center(cell) + normal * 0.018)


func arrow_mesh() -> ArrayMesh:
	return _arrow_mesh


func material_for_tint(color: Color) -> StandardMaterial3D:
	return _material(color, true)


func _build_body() -> void:
	# Construit le solide à faces planes uniquement (aucune surface courbée ou arrondie).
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


func _build_stamps() -> void:
	_stamps_root = Node3D.new()
	_stamps_root.name = "RemovedArrowCellStamps"
	add_child(_stamps_root)
	_stamp_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stamp_material.vertex_color_use_as_albedo = true
	var grouped: Dictionary = {}
	for arrow in level.arrows:
		if not grouped.has(arrow.region_id): grouped[arrow.region_id] = []
		grouped[arrow.region_id].append(arrow)
	for region_id_value in grouped.keys():
		var region_id := int(region_id_value)
		var region_arrows: Array = grouped[region_id]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = _stamp_mesh
		multimesh.instance_count = region_arrows.size()
		multimesh.custom_aabb = _instance_bounds()
		for index in region_arrows.size():
			var arrow := region_arrows[index] as SurfaceArrow
			var face_region := region(region_id)
			var normal := face_region.normal_3d if face_region.is_faceted else Vector3(face_region.normal)
			var u_vec := face_region.local_u_3d if face_region.is_faceted else Vector3(face_region.local_u)
			var v_vec := face_region.local_v_3d if face_region.is_faceted else Vector3(face_region.local_v)
			var basis := Basis(u_vec, v_vec, normal)
			var transform := Transform3D(basis, face_region.local_cell_center(arrow.cell_2d) + normal * 0.01)
			multimesh.set_instance_transform(index, transform)
			multimesh.set_instance_color(index, Color(1.0, 1.0, 1.0, 0.0))
			_stamp_slots_by_arrow[arrow.arrow_id] = {"region_id": region_id, "instance_id": index}
		var instance := MultiMeshInstance3D.new()
		instance.name = "CellStampGroup_%d" % region_id
		instance.multimesh = multimesh
		instance.material_override = _stamp_material
		_stamps_root.add_child(instance)
		_stamp_multimesh_by_region[region_id] = multimesh


func show_stamp(arrow_id: int) -> void:
	var slot: Dictionary = _stamp_slots_by_arrow.get(arrow_id, {})
	if slot.is_empty():
		return
	var multimesh := _stamp_multimesh_by_region[int(slot.region_id)] as MultiMesh
	multimesh.set_instance_color(int(slot.instance_id), Color.WHITE)


func _build_arrow_groups() -> void:
	for arrow in level.arrows:
		var key := _group_key(arrow)
		if _multimesh_by_key.has(key):
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = _arrow_mesh
		multimesh.use_colors = true
		multimesh.instance_count = level.arrows.size()
		multimesh.custom_aabb = _instance_bounds()
		var instance := MultiMeshInstance3D.new()
		instance.name = "ArrowGroup_%s" % key
		instance.multimesh = multimesh
		instance.material_override = _accent_arrow_material if _is_accent_arrow(arrow) else _arrow_material
		add_child(instance)
		_multimesh_by_key[key] = multimesh
		_multimesh_nodes[key] = instance
		_instance_ids_by_key[key] = 0
		multimesh.visible_instance_count = 0


func _group_key(arrow: SurfaceArrow) -> String:
	return "%d:%d:%d:%d" % [arrow.region_id, arrow.direction_2d.x, arrow.direction_2d.y, int(_is_accent_arrow(arrow))]


func _build_arrow_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var route: Array[Vector2] = [
		Vector2(-0.47, -0.18), Vector2(-0.22, -0.18), Vector2(-0.22, 0.16),
		Vector2(0.02, 0.16), Vector2(0.02, 0.0), Vector2(0.31, 0.0),
	]
	for index in range(route.size() - 1):
		_append_arrow_stroke(vertices, route[index], route[index + 1], 0.038)
	_append_arrow_stroke(vertices, Vector2(0.28, 0.17), Vector2(0.50, 0.0), 0.038)
	_append_arrow_stroke(vertices, Vector2(0.50, 0.0), Vector2(0.28, -0.17), 0.038)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _append_arrow_stroke(vertices: PackedVector3Array, start: Vector2, end: Vector2, width: float) -> void:
	var direction := (end - start).normalized()
	var side := Vector2(-direction.y, direction.x) * width * 0.5
	var a := Vector3(start.x + side.x, start.y + side.y, 0.0)
	var b := Vector3(end.x + side.x, end.y + side.y, 0.0)
	var c := Vector3(end.x - side.x, end.y - side.y, 0.0)
	var d := Vector3(start.x - side.x, start.y - side.y, 0.0)
	vertices.append_array(PackedVector3Array([a, b, c, a, c, d]))


func _skin_color(skin_index: int) -> Color:
	match skin_index:
		1: return Color("#54C8A8")
		2: return Color("#F07C78")
		3: return Color("#F1C75B")
		_: return ARROW_COLOR


func _is_accent_arrow(arrow: SurfaceArrow) -> bool:
	if level.arrows.size() <= 12:
		return arrow.arrow_id == 2 or arrow.arrow_id == 6
	return arrow.arrow_id % 13 == 2 or arrow.arrow_id % 13 == 8


func _build_stamp_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.27
	var width := 0.025
	_add_stamp_quad(surface, Vector3(-half, -half, 0.0), Vector3(half, -half, 0.0), Vector3(half, -half + width, 0.0), Vector3(-half, -half + width, 0.0))
	_add_stamp_quad(surface, Vector3(-half, half - width, 0.0), Vector3(half, half - width, 0.0), Vector3(half, half, 0.0), Vector3(-half, half, 0.0))
	_add_stamp_quad(surface, Vector3(-half, -half + width, 0.0), Vector3(-half + width, -half + width, 0.0), Vector3(-half + width, half - width, 0.0), Vector3(-half, half - width, 0.0))
	_add_stamp_quad(surface, Vector3(half - width, -half + width, 0.0), Vector3(half, -half + width, 0.0), Vector3(half, half - width, 0.0), Vector3(half - width, half - width, 0.0))
	return surface.commit()


func _add_stamp_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.set_normal(Vector3.FORWARD)
	for vertex in [a, b, c, a, c, d]:
		surface.add_vertex(vertex)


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
	if unshaded:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache[cache_key] = material
	return material
