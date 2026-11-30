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
## Everything that changes size or glows does so on the "Visual" child, never on
## this node: the collider and the cell position stay exact while the cube is
## hovering, animating in or flying out.
##
## This node is presentation only. It never decides whether a cube may leave; it
## is told to fly out after the grid already removed it.

const SIZE := 0.96
const BEVEL := 0.055
const TRAVEL_CELLS := 3.0
const REMOVE_DURATION := 0.26
const HOVER_SCALE := 1.055
const HOVER_LIFT := 0.022
const HOVER_EMISSION := 0.55
const IDLE_EMISSION := 0.12
const INTRO_DURATION := 0.30

const PALETTE: Array[Color] = [
	Color(0.18, 0.77, 0.71),  # teal
	Color(1.0, 0.42, 0.42),   # coral
	Color(1.0, 0.76, 0.27),   # amber
	Color(0.61, 0.42, 1.0),   # violet
	Color(0.30, 0.79, 0.94),  # sky
	Color(0.55, 0.83, 0.31),  # lime
]

## Badge materials are identical on every cube, so they are built once for the
## whole session instead of three times per cube.
static var _badge_disc_material: StandardMaterial3D = null
static var _badge_arrow_material: StandardMaterial3D = null
static var _disc_mesh: CylinderMesh = null
static var _shaft_mesh: BoxMesh = null
static var _head_mesh: PrismMesh = null

var _cube: GridCube = null
var _body_material: StandardMaterial3D = null
var _visual: Node3D = null
var _collision: StaticBody3D = null
var _hovered := false
var _removing := false
var _built := false
var _intro_tween: Tween = null
var _rest_position: Vector3 = Vector3.ZERO
var _blocked_tween: Tween = null


func setup(cube: GridCube) -> void:
	_cube = cube


func set_rest_position(pos: Vector3) -> void:
	_rest_position = pos
	position = pos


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

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var color := PALETTE[_cube.palette_index % PALETTE.size()]
	_build_body(color)
	_build_exit_badge(color)


func _build_body(color: Color) -> void:
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = color
	_body_material.roughness = 0.34
	_body_material.metallic = 0.06
	_body_material.emission_enabled = true
	_body_material.emission = color.darkened(0.45)
	_body_material.emission_energy_multiplier = IDLE_EMISSION
	# A soft fresnel rim keeps adjacent cubes of the same colour distinguishable
	# when the light falls off across the board.
	_body_material.rim_enabled = true
	_body_material.rim = 0.18
	_body_material.rim_tint = 0.35

	var body := MeshInstance3D.new()
	body.name = "BodyMesh"
	body.mesh = CubeMesh.beveled(SIZE, BEVEL)
	body.material_override = _body_material
	_visual.add_child(body)


func _build_exit_badge(color: Color) -> void:
	var face_half := SIZE * 0.5

	# White badge with a dark arrow: readable on all six palette colours and from
	# a steep camera angle.
	if _badge_disc_material == null:
		_badge_disc_material = StandardMaterial3D.new()
		_badge_disc_material.albedo_color = Color(0.97, 0.98, 1.0)
		_badge_disc_material.roughness = 0.28
		_badge_disc_material.emission_enabled = true
		_badge_disc_material.emission = Color(0.85, 0.9, 1.0)
		_badge_disc_material.emission_energy_multiplier = 0.32
		_badge_arrow_material = StandardMaterial3D.new()
		_badge_arrow_material.albedo_color = Color(0.07, 0.08, 0.13)
		_badge_arrow_material.roughness = 0.5
		_badge_arrow_material.metallic = 0.1

	var badge := Node3D.new()
	badge.name = "ExitBadge"
	badge.position = Vector3(0.0, face_half + 0.005, 0.0)
	badge.basis = Basis(Vector3.UP, Directions.badge_yaw(_cube.exit_dir))
	_visual.add_child(badge)

	if _disc_mesh == null:
		_disc_mesh = CylinderMesh.new()
		_disc_mesh.top_radius = 0.30
		_disc_mesh.bottom_radius = 0.30
		_disc_mesh.height = 0.008
		_disc_mesh.radial_segments = 28
	var disc := MeshInstance3D.new()
	disc.name = "BadgeDisc"
	disc.mesh = _disc_mesh
	disc.material_override = _badge_disc_material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	badge.add_child(disc)

	if Directions.is_vertical(_cube.exit_dir):
		# Vertical exits are distinguished from horizontal Z-exits (+Z, -Z)
		# by a base bar beneath the arrow head (pointing up for +Y, down for -Y).
		if _cube.exit_dir == Directions.Dir.PY:
			badge.basis = badge.basis * Basis(Vector3.UP, PI)
		_build_vertical_arrow(badge)
	else:
		_build_flat_arrow(badge)


## Flat arrow lying on the badge, pointing along +Z of the badge (rotated to the
## exit direction by badge_yaw).
##
## Built from thin boxes and a prism rather than cylinders: a cylinder shaft has
## a radius, so it stood 4 cm proud of the top face and poked through the bottom
## of the cube stacked on it, which showed up as dark specks on that cube's front
## face. Everything here stays within 1 cm of the face.
static var _bar_mesh: BoxMesh = null

func _build_vertical_arrow(badge: Node3D) -> void:
	const THICKNESS := 0.012
	const LIFT := 0.010

	_build_flat_arrow(badge)

	# Distinctive cross-bar at the arrow base to unambiguously signal vertical (Y-axis) escape
	if _bar_mesh == null:
		_bar_mesh = BoxMesh.new()
		_bar_mesh.size = Vector3(0.24, THICKNESS, 0.045)
	var bar := MeshInstance3D.new()
	bar.name = "VerticalBaseBar"
	bar.mesh = _bar_mesh
	bar.material_override = _badge_arrow_material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = Vector3(0.0, LIFT, -0.055)
	badge.add_child(bar)

func _build_flat_arrow(badge: Node3D) -> void:
	const THICKNESS := 0.012
	const LIFT := 0.010

	if _shaft_mesh == null:
		_shaft_mesh = BoxMesh.new()
		_shaft_mesh.size = Vector3(0.075, THICKNESS, 0.20)
	var shaft := MeshInstance3D.new()
	shaft.name = "ArrowShaft"
	shaft.mesh = _shaft_mesh
	shaft.material_override = _badge_arrow_material
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = Vector3(0.0, LIFT, 0.06)
	badge.add_child(shaft)

	# PrismMesh builds its triangle in XY and extrudes along Z; rotating +90 deg
	# about X lays the triangle flat on the badge pointing along +Z and turns the
	# extrusion into the arrow's thickness.
	if _head_mesh == null:
		_head_mesh = PrismMesh.new()
		_head_mesh.size = Vector3(0.19, 0.13, THICKNESS)
	var head := MeshInstance3D.new()
	head.name = "ArrowHead"
	head.mesh = _head_mesh
	head.material_override = _badge_arrow_material
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.basis = Basis(Vector3.RIGHT, PI * 0.5)
	head.position = Vector3(0.0, LIFT, 0.185)
	badge.add_child(head)


## Drops the cube into place. Purely cosmetic: colliders are never scaled, so a
## tap during the drop is handled exactly like a tap after it.
func play_intro(delay: float) -> void:
	if _visual == null or _removing:
		return
	_visual.scale = Vector3(0.02, 0.02, 0.02)
	_intro_tween = create_tween()
	_intro_tween.tween_interval(delay)
	_intro_tween.tween_property(_visual, "scale", Vector3.ONE, INTRO_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_hovered(value: bool) -> void:
	if _removing or _hovered == value:
		return
	_hovered = value
	_stop_intro()
	if _body_material != null:
		_body_material.emission_energy_multiplier = HOVER_EMISSION if value else IDLE_EMISSION
	var tween := create_tween().set_parallel(true)
	var target := Vector3.ONE * (HOVER_SCALE if value else 1.0)
	tween.tween_property(_visual, "scale", target, 0.09).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(
		_visual,
		"position",
		Vector3(0.0, HOVER_LIFT if value else 0.0, 0.0),
		0.09
	).set_trans(Tween.TRANS_QUAD)


## Shake + red flash: "you cannot leave yet".
func play_blocked() -> void:
	if _removing:
		return

	# Stop any in-flight shake and reset exactly to rest position to prevent drift
	if _blocked_tween != null and _blocked_tween.is_valid():
		_blocked_tween.kill()
	position = _rest_position

	if _body_material != null:
		_body_material.emission = Color(1.0, 0.35, 0.25)
		_body_material.emission_energy_multiplier = 1.4

	_blocked_tween = create_tween()
	_blocked_tween.tween_property(self, "position", _rest_position + Vector3(0.07, 0.0, 0.0), 0.05)
	_blocked_tween.tween_property(self, "position", _rest_position + Vector3(-0.11, 0.0, 0.0), 0.06)
	_blocked_tween.tween_property(self, "position", _rest_position + Vector3(0.06, 0.0, 0.0), 0.05)
	_blocked_tween.tween_property(self, "position", _rest_position, 0.05)
	_blocked_tween.tween_callback(_restore_idle_look)


## Called only after PuzzleGrid already removed the cube: pure presentation.
func fly_out(direction: Vector3i) -> void:
	if _removing:
		return
	_removing = true
	_stop_intro()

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
	# Brief pop before the cube shrinks away: the removal reads as an action
	# rather than the cube simply vanishing.
	if _visual != null:
		var pop := create_tween()
		pop.tween_property(_visual, "scale", Vector3.ONE * 1.12, 0.07) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(queue_free)


func _stop_intro() -> void:
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	_intro_tween = null
	if _visual != null:
		_visual.scale = Vector3.ONE


func _restore_idle_look() -> void:
	if _body_material == null:
		return
	var color := PALETTE[_cube.palette_index % PALETTE.size()]
	_body_material.emission = color.darkened(0.45)
	_body_material.emission_energy_multiplier = HOVER_EMISSION if _hovered else IDLE_EMISSION
