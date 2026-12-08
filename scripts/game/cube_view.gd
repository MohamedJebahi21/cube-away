class_name CubeView
extends Node3D
## Visual representation of one GridCube: body, exit badge and feedback.
##
## Meshes are built in code on purpose - Phase 1 ships no external assets, and a
## procedural cube keeps the .tscn file small enough to review by eye.
##
## Legacy campaign arrows sit on the TOP face so a neighbour cannot hide them.
## MultiFace demos use the configured exposed face, with the same simple arrow
## glyph aligned to the authored world-space exit direction.
##
## Everything that changes size or glows does so on the "Visual" child, never on
## this node: the collider and the cell position stay exact while the cube is
## hovering, animating in or flying out.
##
## This node is presentation only. It never decides whether a cube may leave; it
## is told to fly out after the grid already removed it.

const ARROW_PATH_BUILDER := preload("res://scripts/visuals/arrow_path_mesh.gd")
const P := preload("res://ui/theme/palette.gd")
const SIZE := 0.99
const BEVEL := 0.055
const BLOCKED_SLIDE_DURATION := 0.22
const BLOCKED_HOLD_DURATION := 0.22
const BLOCKED_RETURN_DURATION := 0.24
const HOVER_SCALE := 1.055
const HOVER_LIFT := 0.022
const INTRO_DURATION := 0.30
const MAX_INTRO_STAGGER := 0.85
const MOVE_ARROW_COLOR := P.CORAL

const PALETTE: Array[Color] = [
	P.CORAL, P.MINT, P.BUTTER, P.SKY,
]
const HIGH_CONTRAST_PALETTE: Array[Color] = [
	Color("#0072B2"), Color("#E69F00"), Color("#009E73"),
	Color("#D55E00"), Color("#CC79A7"), Color("#F0E442"),
]

## Palette-appropriate idle arrows and animation colors are shared by the
## session; body colors remain per cube.
static var _badge_arrow_materials: Dictionary = {}
static var _moving_arrow_material: StandardMaterial3D = null
static var _blocked_arrow_material: StandardMaterial3D = null
static var _hint_arrow_material: StandardMaterial3D = null
static var _arrow_mesh: ArrayMesh = null

var _cube: GridCube = null
var _body_material: StandardMaterial3D = null
var _badge_arrow_material: StandardMaterial3D = null
var _body_instance: MeshInstance3D = null
var _arrow_visual: MeshInstance3D = null
var _body_color := Color.WHITE
var _high_contrast_palette_enabled := false
var _visual: Node3D = null
var _badge: Node3D = null
var _collision: StaticBody3D = null
var _hovered := false
var _removing := false
var _built := false
var _intro_tween: Tween = null
var _blocked_tween: Tween = null
var _blocked_active := false
var _hint_active := false
var _hint_tween: Tween = null
var _rest_position: Vector3 = Vector3.ZERO



func setup(cube: GridCube) -> void:
	_cube = cube


func set_rest_position(pos: Vector3) -> void:
	_rest_position = pos
	position = pos


func cell() -> Vector3i:
	return _cube.cell if _cube != null else Vector3i.ZERO


func is_removing() -> bool:
	return _removing


func removal_color() -> Color:
	return _body_color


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

	var color := _palette_color()
	_body_color = color
	_build_body(color)
	_build_exit_badge()


func set_high_contrast_palette_enabled(enabled: bool) -> void:
	_high_contrast_palette_enabled = enabled
	if _body_material == null or _cube == null:
		return
	_body_color = _palette_color()
	_badge_arrow_material = _badge_material_for_body_color()
	if not _blocked_active and not _hint_active:
		_body_material.albedo_color = _body_color.lightened(0.14) if _hovered else _body_color
		if _arrow_visual != null:
			_arrow_visual.material_override = _badge_arrow_material


func _palette_color() -> Color:
	var palette: Array[Color] = HIGH_CONTRAST_PALETTE if _high_contrast_palette_enabled else PALETTE
	return palette[posmod(_cube.palette_index, palette.size())] if _cube != null else Color.WHITE


func _build_body(color: Color) -> void:
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = color
	_body_material.albedo_color.a = 1.0
	_body_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_body_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	_body_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_body_material.roughness = 0.9
	_body_material.metallic = 0.0
	_body_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_body_material.emission_enabled = false
	_body_material.rim_enabled = false

	var body := MeshInstance3D.new()
	body.name = "BodyMesh"
	body.mesh = CubeMesh.beveled(SIZE, BEVEL)
	body.material_override = _body_material
	_visual.add_child(body)
	_body_instance = body


func _build_exit_badge() -> void:
	var face_half := SIZE * 0.5
	_badge_arrow_material = _badge_material_for_body_color()
	if _moving_arrow_material == null:
		_moving_arrow_material = _create_arrow_material(MOVE_ARROW_COLOR)
	if _blocked_arrow_material == null:
		_blocked_arrow_material = _create_arrow_material(P.CORAL_EDGE)
	if _hint_arrow_material == null:
		_hint_arrow_material = _create_arrow_material(P.BUTTER_EDGE)

	var badge := Node3D.new()
	badge.name = "ExitBadge"
	var face_normal := Vector3(Directions.vector(_cube.arrow_face))
	var forward := Vector3(Directions.vector(_cube.exit_dir))
	badge.position = face_normal * (face_half + 0.012)
	badge.basis = Directions.arrow_face_basis(_cube.arrow_face, _cube.exit_dir)
	_visual.add_child(badge)
	_badge = badge
	_build_flat_arrow(badge)
	# The face and direction come from level data, never from camera state.


func _badge_material_for_body_color() -> StandardMaterial3D:
	var arrow_color := P.INK
	if _high_contrast_palette_enabled and _body_color.get_luminance() < 0.36:
		arrow_color = Color.WHITE
	var key := arrow_color.to_html()
	if not _badge_arrow_materials.has(key):
		_badge_arrow_materials[key] = _create_arrow_material(arrow_color)
	return _badge_arrow_materials[key] as StandardMaterial3D


static func _create_arrow_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## Flat arrow fitted to the cube face and oriented toward its exit.
func _build_flat_arrow(badge: Node3D) -> void:
	if _arrow_mesh == null:
		_arrow_mesh = _create_flat_arrow_mesh()
	var arrow := MeshInstance3D.new()
	arrow.name = "Arrow"
	arrow.mesh = _arrow_mesh
	arrow.material_override = _badge_arrow_material
	arrow.basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	badge.add_child(arrow)
	_arrow_visual = arrow


static func _create_flat_arrow_mesh() -> ArrayMesh:
	return ARROW_PATH_BUILDER.build_mesh()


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
	if _body_material != null and not _blocked_active:
		_body_material.albedo_color = _body_color.lightened(0.14) if value else _body_color
	var tween := create_tween().set_parallel(true)
	var target := Vector3.ONE * (HOVER_SCALE if value else 1.0)
	tween.tween_property(_visual, "scale", target, 0.09).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(
		_visual,
		"position",
		Vector3(0.0, HOVER_LIFT if value else 0.0, 0.0),
		0.09
	).set_trans(Tween.TRANS_QUAD)


## Slides toward the grid's first blocker, highlights red on contact, and returns
## exactly to the original grid position. The caller supplies the authoritative
## blocker cell and movement vector from PuzzleGrid; visuals do not infer rules.
func play_blocked(blocker_position: Vector3, direction: Vector3) -> void:
	if _removing or _blocked_active or _body_material == null:
		return
	_stop_hint()
	_blocked_active = true
	_stop_intro()
	if _blocked_tween != null and _blocked_tween.is_valid():
		_blocked_tween.kill()
	position = _rest_position

	var rest := _rest_position
	var safe_travel := maxf(0.0, absf((blocker_position - rest).dot(direction)) - SIZE)
	var contact_position := rest + direction * safe_travel
	_blocked_tween = create_tween()
	_blocked_tween.tween_property(self, "position", contact_position, BLOCKED_SLIDE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_blocked_tween.tween_callback(_set_blocked_red)
	_blocked_tween.tween_interval(BLOCKED_HOLD_DURATION)
	_blocked_tween.tween_property(self, "position", rest, BLOCKED_RETURN_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_blocked_tween.tween_callback(_restore_blocked_material)
	_blocked_tween.tween_callback(_finish_blocked_feedback)


func _set_blocked_red() -> void:
	if _arrow_visual == null:
		return
	_arrow_visual.material_override = _blocked_arrow_material


func _restore_blocked_material() -> void:
	if _arrow_visual != null:
		_arrow_visual.material_override = _badge_arrow_material
	_restore_idle_look()


func _finish_blocked_feedback() -> void:
	position = _rest_position
	_blocked_active = false
	_blocked_tween = null


## Called only after PuzzleGrid already removed the cube: pure presentation.
func fly_out(direction: Vector3i, travel_distance: float, reduced_motion: bool = false) -> void:
	if _removing:
		return
	_removing = true
	_stop_intro()
	_stop_hint()

	# A flying cube must never be selectable again.
	if _collision != null:
		_collision.collision_layer = 0

	if _visual == null:
		queue_free()
		return
	if _arrow_visual != null:
		_arrow_visual.material_override = _moving_arrow_material

	var exit_direction := Vector3(direction)
	var safe_distance := maxf(0.0, travel_distance)
	var slide_duration := clampf(safe_distance / 18.0, 0.34, 0.54)
	var anticipation_offset := -exit_direction * 0.055
	var target := exit_direction * safe_distance
	var tween := create_tween()
	if reduced_motion:
		tween.tween_property(_visual, "position", target, 0.28).set_trans(Tween.TRANS_LINEAR)
		tween.chain().tween_property(_body_instance, "transparency", 1.0, 0.06)
		if _arrow_visual != null:
			tween.parallel().tween_property(_arrow_visual, "transparency", 1.0, 0.06)
	else:
		tween.tween_property(_visual, "position", anticipation_offset, 0.055) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.chain().tween_property(_visual, "position", target, slide_duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_visual, "scale", Vector3.ONE * 0.92, slide_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.chain().tween_property(_body_instance, "transparency", 1.0, 0.10)
		if _arrow_visual != null:
			tween.parallel().tween_property(_arrow_visual, "transparency", 1.0, 0.10)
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
	_body_material.albedo_color = _body_color.lightened(0.14) if _hovered else _body_color


func is_hint_active() -> bool:
	return _hint_active


func play_hint() -> void:
	if _removing or _blocked_active or _hint_active or _body_material == null:
		return
	_stop_intro()
	_stop_hint()
	_hint_active = true

	_hint_tween = create_tween()
	_hint_tween.tween_callback(_set_hint_gold)
	_hint_tween.tween_property(_visual, "scale", Vector3.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hint_tween.parallel().tween_property(_visual, "position", Vector3(0.0, 0.14, 0.0), 0.16)
	_hint_tween.tween_property(_visual, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.parallel().tween_property(_visual, "position", Vector3.ZERO, 0.16)
	_hint_tween.tween_property(_visual, "scale", Vector3.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hint_tween.parallel().tween_property(_visual, "position", Vector3(0.0, 0.14, 0.0), 0.16)
	_hint_tween.tween_property(_visual, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.parallel().tween_property(_visual, "position", Vector3.ZERO, 0.16)
	_hint_tween.tween_callback(_restore_hint_material)
	_hint_tween.tween_callback(_finish_hint_feedback)


func _set_hint_gold() -> void:
	if _arrow_visual == null:
		return
	_arrow_visual.material_override = _hint_arrow_material


func _restore_hint_material() -> void:
	if _arrow_visual != null and not _blocked_active and not _removing:
		_arrow_visual.material_override = _badge_arrow_material


func _finish_hint_feedback() -> void:
	_hint_active = false
	_hint_tween = null
	if _visual != null:
		_visual.scale = Vector3.ONE
		_visual.position = Vector3.ZERO


func _stop_hint() -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
		_hint_tween = null
	_restore_hint_material()
	_hint_active = false
	if _visual != null:
		_visual.scale = Vector3.ONE
		_visual.position = Vector3.ZERO
