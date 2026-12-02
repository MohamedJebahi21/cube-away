extends Node3D
## A quiet, non-interactive room diorama that frames the floating puzzle board.
## It is built from uncollidable meshes so it can never block cube taps.

const FLOOR_Y := -3.65
const ROOM_EDGE := 32.0

const WALL := Color("#D9D0C2")
const WALL_TRIM := Color("#A99B87")
const WOOD := Color("#735744")
const WOOD_LIGHT := Color("#A9825D")
const UPHOLSTERY := Color("#60766D")
const UPHOLSTERY_LIGHT := Color("#809188")
const RUG := Color("#B5A58E")
const DARK := Color("#392F29")

var _material_cache: Dictionary = {}
var _floor_surfaces: Array[MeshInstance3D] = []
var _arrow_hunt_geometry: Array[GeometryInstance3D] = []
var _arrow_hunt_lights: Array[Light3D] = []
var _arrow_hunt_light_energies: Dictionary = {}
var _arrow_hunt_visibility_tween: Tween
var _arrow_hunt_hidden := false


func _ready() -> void:
	_build_room_shell()
	_build_sofa_wall()
	_build_window_wall()
	_build_bookcase_wall()
	_build_fireplace_wall()
	_build_accents()
	_collect_arrow_hunt_visuals(self)


func set_multi_face_view_enabled(enabled: bool) -> void:
	for surface in _floor_surfaces:
		if is_instance_valid(surface):
			surface.visible = not enabled


func set_arrow_hunt_hidden(hidden: bool, fade_seconds: float = 0.12) -> void:
	if hidden == _arrow_hunt_hidden:
		return
	_arrow_hunt_hidden = hidden
	if _arrow_hunt_visibility_tween != null and _arrow_hunt_visibility_tween.is_valid():
		_arrow_hunt_visibility_tween.kill()
	_arrow_hunt_visibility_tween = create_tween().set_parallel(true)
	for geometry in _arrow_hunt_geometry:
		if not is_instance_valid(geometry):
			continue
		if hidden:
			geometry.visible = true
		_arrow_hunt_visibility_tween.tween_property(geometry, "transparency", 1.0 if hidden else 0.0, maxf(0.01, fade_seconds))
	for light in _arrow_hunt_lights:
		if not is_instance_valid(light):
			continue
		if not _arrow_hunt_light_energies.has(light.get_instance_id()):
			_arrow_hunt_light_energies[light.get_instance_id()] = light.light_energy
		light.light_energy = 0.0 if hidden else float(_arrow_hunt_light_energies[light.get_instance_id()])
	if hidden:
		_arrow_hunt_visibility_tween.chain().tween_callback(func() -> void:
			for geometry in _arrow_hunt_geometry:
				if is_instance_valid(geometry): geometry.visible = false
		)
	else:
		for geometry in _arrow_hunt_geometry:
			if is_instance_valid(geometry):
				geometry.visible = true
				geometry.transparency = 1.0


func _collect_arrow_hunt_visuals(node: Node) -> void:
	if node is GeometryInstance3D:
		_arrow_hunt_geometry.append(node as GeometryInstance3D)
	if node is Light3D:
		_arrow_hunt_lights.append(node as Light3D)
	for child in node.get_children():
		_collect_arrow_hunt_visuals(child)


func _build_room_shell() -> void:
	_add_floor_box("Warm oak floor", Vector3(64.0, 0.35, 64.0), Vector3(0.0, FLOOR_Y - 0.18, 0.0), Color("#85684E"))
	_add_box("Back wall", Vector3(64.0, 12.0, 0.4), Vector3(0.0, 2.25, -ROOM_EDGE), WALL)
	_add_box("Front wall", Vector3(64.0, 12.0, 0.4), Vector3(0.0, 2.25, ROOM_EDGE), WALL)
	_add_box("Left wall", Vector3(0.4, 12.0, 64.0), Vector3(-ROOM_EDGE, 2.25, 0.0), WALL)
	_add_box("Right wall", Vector3(0.4, 12.0, 64.0), Vector3(ROOM_EDGE, 2.25, 0.0), WALL)
	_add_box("Rear skirting", Vector3(62.0, 0.24, 0.18), Vector3(0.0, FLOOR_Y + 0.08, -31.72), WALL_TRIM)
	_add_box("Front skirting", Vector3(62.0, 0.24, 0.18), Vector3(0.0, FLOOR_Y + 0.08, 31.72), WALL_TRIM)
	_add_box("Left skirting", Vector3(0.18, 0.24, 62.0), Vector3(-31.72, FLOOR_Y + 0.08, 0.0), WALL_TRIM)
	_add_box("Right skirting", Vector3(0.18, 0.24, 62.0), Vector3(31.72, FLOOR_Y + 0.08, 0.0), WALL_TRIM)
	_add_floor_box("Living room rug", Vector3(15.0, 0.055, 12.0), Vector3(0.0, FLOOR_Y + 0.025, 0.0), RUG)
	_add_floor_box("Rug border front", Vector3(14.2, 0.018, 0.08), Vector3(0.0, FLOOR_Y + 0.058, 5.75), Color("#8D7D69"))
	_add_floor_box("Rug border back", Vector3(14.2, 0.018, 0.08), Vector3(0.0, FLOOR_Y + 0.058, -5.75), Color("#8D7D69"))
	_add_floor_box("Rug border left", Vector3(0.08, 0.018, 11.5), Vector3(-7.1, FLOOR_Y + 0.058, 0.0), Color("#8D7D69"))
	_add_floor_box("Rug border right", Vector3(0.08, 0.018, 11.5), Vector3(7.1, FLOOR_Y + 0.058, 0.0), Color("#8D7D69"))


func _build_sofa_wall() -> void:
	# Low, muted upholstery keeps the room recognizable without competing with
	# the brighter cube colors.
	_add_box("Sofa plinth", Vector3(8.4, 0.68, 2.0), Vector3(0.0, -2.55, -11.9), DARK)
	_add_box("Sofa back", Vector3(8.4, 2.05, 0.62), Vector3(0.0, -1.68, -12.72), UPHOLSTERY)
	_add_box("Sofa left arm", Vector3(0.8, 1.45, 2.25), Vector3(-3.8, -2.12, -11.8), UPHOLSTERY)
	_add_box("Sofa right arm", Vector3(0.8, 1.45, 2.25), Vector3(3.8, -2.12, -11.8), UPHOLSTERY)
	for index in range(4):
		var x := -2.65 + float(index) * 1.77
		_add_box("Sofa seat cushion", Vector3(1.68, 0.36, 1.45), Vector3(x, -2.13, -11.42), UPHOLSTERY_LIGHT)
	_add_box("Cushion accent", Vector3(1.05, 0.95, 0.24), Vector3(-2.65, -1.58, -12.16), Color("#C69C72"))
	_add_box("Cushion accent", Vector3(1.05, 0.95, 0.24), Vector3(2.65, -1.58, -12.16), Color("#D2C6AE"))
	_add_framed_art("Sofa artwork", Vector3(0.0, 1.85, -15.2), Vector2(6.0, 2.7), Color("#B97858"), Color("#6F8B80"))


func _build_window_wall() -> void:
	# A large, soft blue window acts as a cool counterpoint to the warm room.
	_add_box("Window glass", Vector3(0.12, 5.1, 7.6), Vector3(-31.68, 1.05, -4.8), Color("#8FAEB0"))
	_add_box("Window frame top", Vector3(0.3, 0.28, 8.0), Vector3(-31.48, 3.7, -4.8), Color("#F0E8DA"))
	_add_box("Window frame bottom", Vector3(0.3, 0.28, 8.0), Vector3(-31.48, -1.6, -4.8), Color("#F0E8DA"))
	_add_box("Window frame front", Vector3(0.3, 5.5, 0.28), Vector3(-31.48, 1.05, -8.65), Color("#F0E8DA"))
	_add_box("Window frame back", Vector3(0.3, 5.5, 0.28), Vector3(-31.48, 1.05, -0.95), Color("#F0E8DA"))
	_add_box("Window mullion", Vector3(0.34, 5.2, 0.13), Vector3(-31.4, 1.05, -4.8), Color("#F0E8DA"))
	_add_box("Window crossbar", Vector3(0.34, 0.14, 7.7), Vector3(-31.4, 1.05, -4.8), Color("#F0E8DA"))
	_add_box("Window sill", Vector3(0.8, 0.24, 8.4), Vector3(-31.2, -1.85, -4.8), WOOD_LIGHT)


func _build_bookcase_wall() -> void:
	_add_box("Bookcase body", Vector3(0.72, 7.4, 6.8), Vector3(14.92, 0.15, -4.5), WOOD)
	for y in [-3.05, -1.25, 0.55, 2.35, 4.0]:
		_add_box("Bookcase shelf", Vector3(0.95, 0.2, 7.0), Vector3(14.45, y, -4.5), WOOD_LIGHT)
	for shelf in range(4):
		var y := -2.2 + float(shelf) * 1.8
		for book in range(7):
			var z := -7.35 + float(book) * 0.92
			var h := 0.95 + float((book + shelf) % 3) * 0.18
			var palette := [Color("#9B6856"), Color("#596D69"), Color("#C3A77C"), Color("#667D8A")]
			_add_box("Book spine", Vector3(0.32, h, 0.68), Vector3(13.95, y + h * 0.5, z), palette[(book + shelf) % palette.size()])


func _build_fireplace_wall() -> void:
	_add_box("Fireplace surround", Vector3(8.0, 5.5, 0.75), Vector3(0.0, -0.05, 14.95), Color("#B8AA97"))
	_add_box("Fireplace inner", Vector3(4.7, 2.7, 0.18), Vector3(0.0, -1.05, 14.52), DARK)
	_add_box("Fireplace hearth", Vector3(9.2, 0.42, 1.15), Vector3(0.0, -2.65, 14.35), Color("#8C7863"))
	_add_box("Fireplace mantel", Vector3(9.2, 0.4, 1.0), Vector3(0.0, 2.85, 14.65), WOOD_LIGHT)
	_add_framed_art("Mantel artwork", Vector3(0.0, 5.1, 15.2), Vector2(4.6, 2.3), Color("#7C998E"), Color("#D4AD77"))


func _build_accents() -> void:
	_add_plant(Vector3(-12.5, FLOOR_Y, -12.0))
	_add_plant(Vector3(12.5, FLOOR_Y, 11.5))
	_add_box("Floor lamp stand", Vector3(0.16, 5.0, 0.16), Vector3(-11.5, -1.15, 11.5), DARK)
	_add_box("Floor lamp shade", Vector3(1.25, 0.9, 1.25), Vector3(-11.5, 1.65, 11.5), Color("#E4D2AF"))
	var lamp := OmniLight3D.new()
	lamp.name = "Warm floor lamp glow"
	lamp.position = Vector3(-11.5, 1.4, 11.5)
	lamp.light_color = Color("#FFD9A4")
	lamp.light_energy = 0.65
	lamp.omni_range = 12.0
	add_child(lamp)


func _add_framed_art(name: String, center: Vector3, size: Vector2, accent_a: Color, accent_b: Color) -> void:
	_add_box(name + " frame", Vector3(size.x + 0.34, size.y + 0.34, 0.18), center, DARK)
	_add_box(name + " canvas", Vector3(size.x, size.y, 0.08), center + Vector3(0.0, 0.0, 0.13), Color("#EEE7DA"))
	_add_box(name + " color block", Vector3(size.x * 0.35, size.y * 0.64, 0.06), center + Vector3(-size.x * 0.2, -0.05, 0.2), accent_a)
	_add_box(name + " color line", Vector3(size.x * 0.5, 0.18, 0.06), center + Vector3(size.x * 0.17, 0.0, 0.2), accent_b)


func _add_plant(base: Vector3) -> void:
	_add_box("Planter", Vector3(1.5, 1.3, 1.5), base + Vector3(0.0, 0.65, 0.0), Color("#B87958"))
	for offset in [Vector3(0.0, 2.0, 0.0), Vector3(0.7, 2.4, 0.2), Vector3(-0.7, 2.5, -0.15), Vector3(0.2, 3.0, -0.45)]:
		_add_sphere("Plant leaf", Vector3(0.95, 1.45, 0.48), base + offset, Color("#70866B"))


func _add_box(node_name: String, dimensions: Vector3, center: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	mesh_instance.material_override = _material(color)
	mesh_instance.position = center
	add_child(mesh_instance)
	return mesh_instance


func _add_floor_box(node_name: String, dimensions: Vector3, center: Vector3, color: Color) -> MeshInstance3D:
	var surface := _add_box(node_name, dimensions, center, color)
	_floor_surfaces.append(surface)
	return surface


func _add_sphere(node_name: String, dimensions: Vector3, center: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	mesh_instance.mesh = sphere
	mesh_instance.scale = dimensions
	mesh_instance.material_override = _material(color)
	mesh_instance.position = center
	add_child(mesh_instance)
	return mesh_instance


func _material(color: Color) -> StandardMaterial3D:
	if _material_cache.has(color):
		return _material_cache[color] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	_material_cache[color] = material
	return material
