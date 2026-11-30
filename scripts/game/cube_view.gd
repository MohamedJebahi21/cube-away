class_name CubeView
extends Node3D
## Visual representation of one GridCube: body, exit badge and feedback.
##
## Meshes are built in code on purpose - Phase 1 ships no external assets, and a
## procedural cube keeps the .tscn file small enough to review by eye.
##
## The exit badge sits on the TOP face, not on the exit face. An arrow drawn on
## the exit face is hidden exactly when a neighbour stands against that face,
## which is the state a player most needs to see. From the camera, the top face
## of almost every cube is visible.
##
## This node is presentation only. It never decides whether a cube may leave; it
## is told to fly out after the grid already removed it.

const SIZE := 0.86
const TRAVEL_CELLS := 3.0
const REMOVE_DURATION := 0.24
const HOVER_SCALE := 1.05
const HOVER_EMISSION := 0.55
const IDLE_EMISSION := 0.12

const PALETTE: Array[Color] = [
	Color(0.18, 0.77, 0.71),  # teal
	Color(1.0, 0.42, 0.42),   # coral
	Color(1.0, 0.76, 0.27),   # amber
	Color(0.61, 0.42, 1.0),   # violet
	Color(0.30, 0.79, 0.94),  # sky
	Color(0.55, 0.83, 0.31),  # lime
]

var _cube: GridCube = null
var _body_material: StandardMaterial3D = null
var _collision: StaticBody3D = null
var _hovered := false
var _removing := false
var _built := false


func setup(cube: GridCube) -> void:
	_cube = cube


func cell() -> Vector3i:
	return _cube.cell if _cube != null else Vector3i.ZERO


func is_removing() -> bool:
	return _removing


func _ready() -> void:
	_collision = $Body as StaticBody3D
	_build_meshes()


func _build_meshes() -> void:
	if _built or _cube == null:
		return
	_built = true

	var color := PALETTE[_cube.palette_index % PALETTE.size()]
	_build_body(color)
	_build_exit_badge(color)


func _build_body(color: Color) -> void:
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = color
	_body_material.roughness = 0.38
	_body_material.metallic = 0.05
	_body_material.emission_enabled = true
	_body_material.emission = color.darkened(0.45)
	_body_material.emission_energy_multiplier = IDLE_EMISSION

	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(SIZE, SIZE, SIZE)
	var body := MeshInstance3D.new()
	body.name = "BodyMesh"
	body.mesh = body_mesh
	body.material_override = _body_material
	add_child(body)


func _build_exit_badge(color: Color) -> void:
	var face_half := SIZE * 0.5

	# White badge with a dark arrow: readable on all six palette colours and from
	# a steep camera angle.
	var disc_material := StandardMaterial3D.new()
	disc_material.albedo_color = Color(0.97, 0.98, 1.0)
	disc_material.roughness = 0.25
	disc_material.emission_enabled = true
	disc_material.emission = Color(0.85, 0.9, 1.0)
	disc_material.emission_energy_multiplier = 0.3

	var arrow_material := StandardMaterial3D.new()
	arrow_material.albedo_color = Color(0.07, 0.08, 0.13)
	arrow_material.roughness = 0.55

	var badge := Node3D.new()
	badge.name = "ExitBadge"
	badge.position = Vector3(0.0, face_half + 0.006, 0.0)
	badge.basis = Basis(Vector3.UP, Directions.badge_yaw(_cube.exit_dir))
	add_child(badge)

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.30
	disc_mesh.bottom_radius = 0.30
	disc_mesh.height = 0.012
	disc_mesh.radial_segments = 28
	var disc := MeshInstance3D.new()
	disc.name = "BadgeDisc"
	disc.mesh = disc_mesh
	disc.material_override = disc_material
	badge.add_child(disc)

	if Directions.is_vertical(_cube.exit_dir):
		_build_vertical_arrow(badge, arrow_material)
	else:
		_build_flat_arrow(badge, arrow_material)


## +Y is a cone standing up; -Y is the same cone inverted, which reads as the
## downward triangle seen in the flat badge.
func _build_vertical_arrow(badge: Node3D, material: StandardMaterial3D) -> void:
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.0
	cone_mesh.bottom_radius = 0.115
	cone_mesh.height = 0.075
	cone_mesh.radial_segments = 20

	var cone := MeshInstance3D.new()
	cone.name = "VerticalArrow"
	cone.mesh = cone_mesh
	cone.material_override = material
	if _cube.exit_dir == Directions.Dir.NY:
		cone.basis = Basis(Vector3.RIGHT, PI)
		cone.position = Vector3(0.0, 0.045, 0.0)
	else:
		cone.position = Vector3(0.0, 0.045, 0.0)
	badge.add_child(cone)


## Flat arrow lying on the badge, pointing along +Z of the badge (rotated to the
## exit direction by badge_yaw).
func _build_flat_arrow(badge: Node3D, material: StandardMaterial3D) -> void:
	var along_face := Basis(Vector3.RIGHT, PI * 0.5)

	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.042
	shaft_mesh.bottom_radius = 0.042
	shaft_mesh.height = 0.20
	shaft_mesh.radial_segments = 12
	var shaft := MeshInstance3D.new()
	shaft.name = "ArrowShaft"
	shaft.mesh = shaft_mesh
	shaft.material_override = material
	shaft.basis = along_face
	shaft.position = Vector3(0.0, 0.012, 0.06)
	badge.add_child(shaft)

	var head_mesh := CylinderMesh.new()
	head_mesh.top_radius = 0.0
	head_mesh.bottom_radius = 0.115
	head_mesh.height = 0.11
	head_mesh.radial_segments = 18
	var head := MeshInstance3D.new()
	head.name = "ArrowHead"
	head.mesh = head_mesh
	head.material_override = material
	head.basis = along_face
	head.position = Vector3(0.0, 0.012, 0.195)
	badge.add_child(head)


func set_hovered(value: bool) -> void:
	if _removing or _hovered == value:
		return
	_hovered = value
	if _body_material != null:
		_body_material.emission_energy_multiplier = HOVER_EMISSION if value else IDLE_EMISSION
	var tween := create_tween()
	var target := Vector3.ONE * (HOVER_SCALE if value else 1.0)
	tween.tween_property(self, "scale", target, 0.09).set_trans(Tween.TRANS_QUAD)


## Shake + red flash: "you cannot leave yet".
func play_blocked() -> void:
	if _removing:
		return

	var rest := position
	if _body_material != null:
		_body_material.emission = Color(1.0, 0.35, 0.25)
		_body_material.emission_energy_multiplier = 1.4

	var tween := create_tween()
	tween.tween_property(self, "position", rest + Vector3(0.07, 0.0, 0.0), 0.05)
	tween.tween_property(self, "position", rest + Vector3(-0.11, 0.0, 0.0), 0.06)
	tween.tween_property(self, "position", rest + Vector3(0.06, 0.0, 0.0), 0.05)
	tween.tween_property(self, "position", rest, 0.05)
	tween.tween_callback(_restore_idle_look)


## Called only after PuzzleGrid already removed the cube: pure presentation.
func fly_out(direction: Vector3i) -> void:
	if _removing:
		return
	_removing = true

	# A flying cube must never be selectable again.
	if _collision != null:
		_collision.collision_layer = 0

	var target := position + Vector3(direction) * TRAVEL_CELLS
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position", target, REMOVE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), REMOVE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "rotation_degrees", Vector3(0.0, 40.0, 12.0), REMOVE_DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _restore_idle_look() -> void:
	if _body_material == null:
		return
	var color := PALETTE[_cube.palette_index % PALETTE.size()]
	_body_material.emission = color.darkened(0.45)
	_body_material.emission_energy_multiplier = HOVER_EMISSION if _hovered else IDLE_EMISSION
