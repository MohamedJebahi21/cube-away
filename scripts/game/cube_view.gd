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

const SIZE := 0.98
const BEVEL := 0.04
const BLOCKED_SLIDE_DURATION := 0.22
const BLOCKED_HOLD_DURATION := 0.22
const BLOCKED_RETURN_DURATION := 0.24
const HOVER_SCALE := 1.055
const HOVER_LIFT := 0.022
const INTRO_DURATION := 0.30
const MAX_INTRO_STAGGER := 0.85
const MIN_TOP_ARROW_PIXELS := 16.0
const MIN_VISIBLE_SAMPLE_COUNT := 2
const DIRECTION_LABEL_FONT_SIZE := 18
const DIRECTION_LABEL_RECT_SIZE := Vector2(44.0, 32.0)
const VISIBLE_SAMPLE_OFFSETS: Array[Vector2] = [
	Vector2(0.5, 0.5),
	Vector2(0.5, 0.2), Vector2(0.2, 0.5), Vector2(0.8, 0.5), Vector2(0.5, 0.8),
	Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8),
]

const PALETTE: Array[Color] = [
	Color("#00C9A7"),  # vivid jade
	Color("#FF5F56"),  # coral
	Color("#FFC247"),  # amber
	Color("#9B7BFF"),  # violet
	Color("#35B9E8"),  # sky blue
	Color("#A3D944"),  # lime
]
const HIGH_CONTRAST_PALETTE: Array[Color] = [
	Color("#0072B2"), Color("#E69F00"), Color("#009E73"),
	Color("#D55E00"), Color("#CC79A7"), Color("#F0E442"),
]

## Badge materials are identical on every cube, so they are built once for the
## whole session instead of three times per cube.
static var _badge_disc_material: StandardMaterial3D = null
static var _badge_arrow_material: StandardMaterial3D = null
static var _disc_mesh: CylinderMesh = null
static var _arrow_mesh: ArrayMesh = null

var _cube: GridCube = null
var _exposed_side_faces: Array[Vector3i] = []
var _has_higher_cube := false
var _body_material: StandardMaterial3D = null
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
var _hybrid_indicators_enabled := false
var _side_indicators: Dictionary = {}
var _fallback_indicator: Label3D = null
var _top_cue_readable := false
var _direction_cue_readable := false
var _visually_identifiable := false
var _center_ray_selectable := false
var _fallback_visible := false
var _visible_screen_samples := 0
var _rest_position: Vector3 = Vector3.ZERO



func setup(
	cube: GridCube,
	exposed_side_faces: Array[Vector3i] = [],
	has_higher_cube: bool = false
) -> void:
	_cube = cube
	_exposed_side_faces = exposed_side_faces.duplicate()
	_has_higher_cube = has_higher_cube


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
	_build_exit_badge(color)


func set_high_contrast_palette_enabled(enabled: bool) -> void:
	_high_contrast_palette_enabled = enabled
	if _body_material == null or _cube == null:
		return
	_body_color = _palette_color()
	if not _blocked_active and not _hint_active:
		_body_material.albedo_color = _body_color.lightened(0.14) if _hovered else _body_color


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
	_body_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_body_material.roughness = 1.0
	_body_material.metallic = 0.0
	_body_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_body_material.emission_enabled = false
	_body_material.rim_enabled = false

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
		_badge_disc_material.albedo_color = Color("#F2E9D5")
		_badge_disc_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_badge_disc_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_badge_disc_material.roughness = 1.0
		_badge_disc_material.metallic = 0.0
		_badge_disc_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_badge_disc_material.emission_enabled = true
		_badge_disc_material.emission = Color("#E7D5AD")
		_badge_disc_material.emission_energy_multiplier = 0.12
		_badge_arrow_material = StandardMaterial3D.new()
		_badge_arrow_material.albedo_color = Color("#172322")
		_badge_arrow_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_badge_arrow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_badge_arrow_material.roughness = 1.0
		_badge_arrow_material.metallic = 0.0
		_badge_arrow_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var badge := Node3D.new()
	badge.name = "ExitBadge"
	var face_normal := Vector3(Directions.vector(_cube.arrow_face))
	badge.position = face_normal * (face_half + 0.008)
	badge.basis = Directions.arrow_face_basis(_cube.arrow_face, _cube.exit_dir)
	_visual.add_child(badge)
	_badge = badge

	if _disc_mesh == null:
		_disc_mesh = CylinderMesh.new()
		_disc_mesh.top_radius = 0.30
		_disc_mesh.bottom_radius = 0.30
		_disc_mesh.height = 0.004
		_disc_mesh.radial_segments = 28
	var disc := MeshInstance3D.new()
	disc.name = "BadgeDisc"
	disc.mesh = _disc_mesh
	disc.material_override = _badge_disc_material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	badge.add_child(disc)

	_build_flat_arrow(badge)
	# La face et la direction sont fixées dans le niveau, jamais dérivées de la caméra.


func _create_side_indicator(face_direction: Vector3i) -> void:
	if _side_indicators.has(face_direction) or _visual == null:
		return
	var label := _create_direction_label("SideDirection", DIRECTION_LABEL_FONT_SIZE, 0.001)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.position = Vector3(face_direction) * (SIZE * 0.5 + 0.012)
	label.visible = false
	_visual.add_child(label)
	_side_indicators[face_direction] = label


func _create_direction_label(label_name: String, text_size: int, pixel_size_value: float) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = Directions.name_of(_cube.exit_dir)
	label.font_size = text_size
	label.pixel_size = pixel_size_value
	label.modulate = Color("#172322")
	label.outline_modulate = Color("#F2E9D5")
	label.outline_size = 4
	label.no_depth_test = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## Updates only presentation. Labels are Label3D nodes without colliders; the
## fallback is anchored to a ray-confirmed visible point on this cube.
func configure_hybrid_indicators(
	enabled: bool,
	exposed_side_faces: Array[Vector3i],
	has_higher_cube: bool
) -> void:
	_exposed_side_faces = exposed_side_faces.duplicate()
	_has_higher_cube = has_higher_cube
	_hybrid_indicators_enabled = enabled
	_hide_side_indicators()
	if enabled and _visual != null:
		for face_direction in _exposed_side_faces:
			_create_side_indicator(face_direction)
		for face_direction in _side_indicators:
			var side_label := _side_indicators[face_direction] as Label3D
			if side_label != null:
				side_label.visible = false
		_ensure_fallback_indicator()
	if _fallback_indicator != null:
		_fallback_indicator.visible = false
	_fallback_visible = false
	_top_cue_readable = false
	_direction_cue_readable = false
	_visually_identifiable = false
	_center_ray_selectable = false
	_visible_screen_samples = 0


func _ensure_fallback_indicator() -> void:
	if _fallback_indicator != null or _cube == null:
		return
	_fallback_indicator = _create_direction_label("FallbackDirection", DIRECTION_LABEL_FONT_SIZE, 0.001)
	_fallback_indicator.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_fallback_indicator.fixed_size = true
	_fallback_indicator.visible = false
	add_child(_fallback_indicator)


func refresh_hybrid_indicators(camera: Camera3D, space_state: PhysicsDirectSpaceState3D) -> void:
	if not _hybrid_indicators_enabled or camera == null or space_state == null or _removing:
		return
	_hide_side_indicators()
	_top_cue_readable = _is_top_cue_readable(camera, space_state)
	_fallback_visible = false
	_direction_cue_readable = false
	_visually_identifiable = false
	_center_ray_selectable = false
	_visible_screen_samples = 0
	if _fallback_indicator != null:
		_fallback_indicator.visible = false
	var screen_rect := _projected_cube_rect(camera)
	if screen_rect.size.x <= 0.0 or screen_rect.size.y <= 0.0:
		return
	var samples := _sample_visible_cube_points(camera, space_state, screen_rect)
	_visible_screen_samples = samples.get("count", 0)
	_center_ray_selectable = bool(samples.get("center_selectable", false))
	_visually_identifiable = (
		screen_rect.size.x >= MIN_TOP_ARROW_PIXELS
		and screen_rect.size.y >= MIN_TOP_ARROW_PIXELS
		and _visible_screen_samples >= MIN_VISIBLE_SAMPLE_COUNT
	)
	if _top_cue_readable:
		_direction_cue_readable = true
		return
	if _has_visible_side_cue(camera, space_state):
		_direction_cue_readable = true
		return
	# Keep the floating cue attached only to cubes whose screen centre is both
	# visually identifiable and selectable by the existing tap ray. This avoids
	# placing a label over a neighboring cube when only a thin edge is exposed.
	if not _visually_identifiable or not _center_ray_selectable or _fallback_indicator == null:
		return
	var hit_position: Vector3 = samples.get("anchor_position", global_position)
	var hit_normal: Vector3 = samples.get("anchor_normal", Vector3.UP)
	var anchor_world := hit_position + hit_normal * 0.002
	var anchor_screen := camera.unproject_position(anchor_world)
	var anchor_hit := _ray_hit_at_screen(camera, space_state, anchor_screen)
	if anchor_hit.is_empty() or not _hit_belongs_to_this_cube(anchor_hit):
		return
	_fallback_indicator.position = to_local(anchor_world)
	_fallback_indicator.visible = true
	_fallback_visible = true
	_direction_cue_readable = true


func _is_top_cue_readable(camera: Camera3D, space_state: PhysicsDirectSpaceState3D) -> bool:
	if _has_higher_cube or _badge == null:
		return false
	if camera.is_position_behind(_badge.global_position):
		return false
	var to_camera := (camera.global_position - _badge.global_position).normalized()
	if to_camera.dot(Vector3.UP) < 0.22:
		return false
	var arrow_world := global_basis * Vector3(Directions.vector(_cube.exit_dir))
	var screen_origin := camera.unproject_position(_badge.global_position)
	var screen_tip := camera.unproject_position(_badge.global_position + arrow_world * 0.29)
	if screen_origin.distance_to(screen_tip) < MIN_TOP_ARROW_PIXELS:
		return false
	# The badge sits a fraction above the collider. Cast through its projected
	# screen point so the ray reaches the cube instead of ending just before it.
	var hit := _ray_hit_at_screen(camera, space_state, screen_origin)
	return not hit.is_empty() and _hit_belongs_to_this_cube(hit)


func _has_visible_side_cue(camera: Camera3D, space_state: PhysicsDirectSpaceState3D) -> bool:
	var best_label: Label3D = null
	var best_facing := 0.18
	for face_direction in _exposed_side_faces:
		var label := _side_indicators.get(face_direction) as Label3D
		if label == null:
			continue
		if camera.is_position_behind(label.global_position):
			continue
		var outward := Vector3(face_direction)
		var to_camera := (camera.global_position - label.global_position).normalized()
		var facing := to_camera.dot(outward)
		if facing <= best_facing:
			continue
		var hit := _ray_hit_at_screen(
			camera,
			space_state,
			camera.unproject_position(label.global_position)
		)
		if not hit.is_empty() and _hit_belongs_to_this_cube(hit):
			best_facing = facing
			best_label = label
	if best_label == null:
		return false
	best_label.visible = true
	return true


func _hide_side_indicators() -> void:
	for label_value in _side_indicators.values():
		var label := label_value as Label3D
		if label != null:
			label.visible = false


func _projected_cube_rect(camera: Camera3D) -> Rect2:
	var half := SIZE * 0.49
	var points: Array[Vector2] = []
	for x_sign in [-1.0, 1.0]:
		for y_sign in [-1.0, 1.0]:
			for z_sign in [-1.0, 1.0]:
				var corner := global_position + Vector3(x_sign, y_sign, z_sign) * half
				if not camera.is_position_behind(corner):
					points.append(camera.unproject_position(corner))
	if points.is_empty():
		return Rect2()
	var minimum := points[0]
	var maximum := points[0]
	for point in points:
		minimum = minimum.min(point)
		maximum = maximum.max(point)
	var viewport_rect := camera.get_viewport().get_visible_rect()
	return Rect2(minimum, maximum - minimum).intersection(viewport_rect)


func _sample_visible_cube_points(
	camera: Camera3D,
	space_state: PhysicsDirectSpaceState3D,
	screen_rect: Rect2
) -> Dictionary:
	var visible_count := 0
	var center_selectable := false
	var anchor_position := global_position
	var anchor_normal := Vector3.UP
	var preferred_anchor_index := 1 + posmod(_cube.cell.x * 3 + _cube.cell.y * 5 + _cube.cell.z * 7, VISIBLE_SAMPLE_OFFSETS.size() - 1)
	var best_anchor_tie_break := VISIBLE_SAMPLE_OFFSETS.size()
	for index in VISIBLE_SAMPLE_OFFSETS.size():
		var sample := screen_rect.position + screen_rect.size * VISIBLE_SAMPLE_OFFSETS[index]
		var hit := _ray_hit_at_screen(camera, space_state, sample)
		var belongs := not hit.is_empty() and _hit_belongs_to_this_cube(hit)
		if index == 0:
			center_selectable = belongs
		if belongs:
			visible_count += 1
			var tie_break := posmod(index - preferred_anchor_index, VISIBLE_SAMPLE_OFFSETS.size())
			if tie_break < best_anchor_tie_break:
				best_anchor_tie_break = tie_break
				anchor_position = hit.get("position", global_position)
				anchor_normal = hit.get("normal", Vector3.UP)
	return {
		"count": visible_count,
		"center_selectable": center_selectable,
		"anchor_position": anchor_position,
		"anchor_normal": anchor_normal,
	}


func _ray_hit(camera: Camera3D, space_state: PhysicsDirectSpaceState3D, point: Vector3) -> Dictionary:
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, point, 1)
	query.collide_with_areas = false
	return space_state.intersect_ray(query)


func _ray_hit_at_screen(
	camera: Camera3D,
	space_state: PhysicsDirectSpaceState3D,
	screen_point: Vector2
) -> Dictionary:
	var origin := camera.project_ray_origin(screen_point)
	var target := origin + camera.project_ray_normal(screen_point) * 500.0
	var query := PhysicsRayQueryParameters3D.create(origin, target, 1)
	query.collide_with_areas = false
	return space_state.intersect_ray(query)


func _hit_belongs_to_this_cube(hit: Dictionary) -> bool:
	var collider := hit.get("collider") as Node
	return collider != null and collider.get_parent() == self


## Flat arrow lying on the badge, pointing along +Z of the badge (rotated to the
## exit direction by badge_yaw).
##
## Built from thin boxes and a prism rather than cylinders: a cylinder shaft has
## a radius, so it stood 4 cm proud of the top face and poked through the bottom
## of the cube stacked on it, which showed up as dark specks on that cube's front
## face. Everything here stays within 1 cm of the face.
func _build_flat_arrow(badge: Node3D) -> void:
	if _arrow_mesh == null:
		_arrow_mesh = _create_flat_arrow_mesh()
	var arrow := MeshInstance3D.new()
	arrow.name = "Arrow"
	arrow.mesh = _arrow_mesh
	arrow.material_override = _badge_arrow_material
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	badge.add_child(arrow)


static func _create_flat_arrow_mesh() -> ArrayMesh:
	const THICKNESS := 0.006
	const LIFT := 0.005
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.075, THICKNESS, 0.20)
	builder.append_from(
		shaft,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, LIFT, 0.06))
	)

	var head := PrismMesh.new()
	head.size = Vector3(0.19, 0.13, THICKNESS)
	builder.append_from(
		head,
		0,
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, LIFT, 0.185))
	)
	builder.generate_normals()
	return builder.commit() as ArrayMesh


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
	if _body_material == null:
		return
	_body_material.albedo_color = Color(0.95, 0.20, 0.18)
	_body_material.emission_enabled = true
	_body_material.emission = Color(0.9, 0.035, 0.025)
	_body_material.emission_energy_multiplier = 0.32


func _restore_blocked_material() -> void:
	if _body_material == null:
		return
	_body_material.albedo_color = _body_color.lightened(0.14) if _hovered else _body_color
	_body_material.emission_enabled = false
	_body_material.emission = Color.BLACK
	_body_material.emission_energy_multiplier = 1.0


func _finish_blocked_feedback() -> void:
	position = _rest_position
	_blocked_active = false
	_blocked_tween = null


## Called only after PuzzleGrid already removed the cube: pure presentation.
func fly_out(direction: Vector3i, travel_distance: float) -> void:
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

	var exit_direction := Vector3(direction)
	var safe_distance := maxf(0.0, travel_distance)
	var slide_duration := clampf(safe_distance / 22.0, 0.28, 0.42)
	var anticipation_offset := -exit_direction * 0.055
	var target := exit_direction * safe_distance
	var tween := create_tween()
	tween.tween_property(_visual, "position", anticipation_offset, 0.055) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(_visual, "position", target, slide_duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_visual, "scale", Vector3.ONE, slide_duration) \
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
	if _body_material == null:
		return
	_body_material.albedo_color = Color(1.0, 0.85, 0.28)
	_body_material.emission_enabled = true
	_body_material.emission = Color(0.95, 0.70, 0.15)
	_body_material.emission_energy_multiplier = 0.55


func _restore_hint_material() -> void:
	if _body_material == null:
		return
	_body_material.albedo_color = _body_color.lightened(0.14) if _hovered else _body_color
	_body_material.emission_enabled = false
	_body_material.emission = Color.BLACK
	_body_material.emission_energy_multiplier = 1.0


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
