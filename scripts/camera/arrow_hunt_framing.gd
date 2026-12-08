extends RefCounted
## Canonical portrait camera fit and projected arrow-tile sizing.

const FOV_DEGREES := 42.0
const FIT_FRACTION := 0.88
const GENERATION_FIT_FRACTION := 0.85
const SAFE_WIDTH_FRACTION := 0.93
const PLAY_AREA_TOP_FRACTION := 0.17
const PLAY_AREA_BOTTOM_FRACTION := 0.855
const TILE_WIDTH_FRACTION := 1.10
const TILE_MIN_PIXELS := 96.0


static func default_orientation() -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(-34.0), deg_to_rad(-32.0), 0.0)).get_rotation_quaternion()


static func minimum_cell_spacing(shape: ArrowHuntShape) -> float:
	var spacing := INF
	if shape == null:
		return 0.0
	for region in shape.faceted_regions:
		if region.is_faceted:
			spacing = minf(spacing, region.cell_spacing)
	return 1.0 if is_inf(spacing) else spacing


static func shape_bounds_size(shape: ArrowHuntShape) -> Vector3:
	if shape == null:
		return Vector3.ZERO
	if not shape.is_faceted or shape.mesh_triangles.is_empty():
		return Vector3(shape.dimensions())
	var minimum := shape.mesh_triangles[0]
	var maximum := minimum
	for vertex in shape.mesh_triangles:
		minimum = Vector3(minf(minimum.x, vertex.x), minf(minimum.y, vertex.y), minf(minimum.z, vertex.z))
		maximum = Vector3(maxf(maximum.x, vertex.x), maxf(maximum.y, vertex.y), maxf(maximum.z, vertex.z))
	return maximum - minimum


static func shape_bounds_center(shape: ArrowHuntShape) -> Vector3:
	if shape == null:
		return Vector3.ZERO
	if not shape.is_faceted or shape.mesh_triangles.is_empty():
		return (Vector3(shape.bounds_min) + Vector3(shape.bounds_max + Vector3i.ONE)) * 0.5
	var minimum := shape.mesh_triangles[0]
	var maximum := minimum
	for vertex in shape.mesh_triangles:
		minimum = Vector3(minf(minimum.x, vertex.x), minf(minimum.y, vertex.y), minf(minimum.z, vertex.z))
		maximum = Vector3(maxf(maximum.x, vertex.x), maxf(maximum.y, vertex.y), maxf(maximum.z, vertex.z))
	return (minimum + maximum) * 0.5


static func fit_distance(
	level: ArrowHuntLevel,
	viewport_size: Vector2,
	orientation: Quaternion = Quaternion.IDENTITY,
	fov_degrees: float = FOV_DEGREES,
	keep_width: bool = true,
	fit_fraction: float = GENERATION_FIT_FRACTION
) -> float:
	if level == null or level.shape == null:
		return 7.0
	var fit := clampf(fit_fraction, 0.1, 1.0)
	var target_width := maxf(1.0, viewport_size.x * SAFE_WIDTH_FRACTION * fit)
	var target_height := maxf(1.0, viewport_size.y * (PLAY_AREA_BOTTOM_FRACTION - PLAY_AREA_TOP_FRACTION) * fit)
	var high := 1.0
	while not _silhouette_fits(level.shape, viewport_size, orientation, high, fov_degrees, keep_width, target_width, target_height):
		high *= 2.0
	var low := high * 0.5
	for _iteration in 28:
		var candidate := (low + high) * 0.5
		if _silhouette_fits(level.shape, viewport_size, orientation, candidate, fov_degrees, keep_width, target_width, target_height):
			high = candidate
		else:
			low = candidate
	return high


static func camera_center_offset_y(
	shape: ArrowHuntShape,
	viewport_size: Vector2,
	orientation: Quaternion,
	distance: float,
	fov_degrees: float = FOV_DEGREES,
	keep_width: bool = true,
	center_fraction: float = -1.0
) -> float:
	if shape == null:
		return 0.0
	var target_fraction := play_area_center_fraction() if center_fraction < 0.0 else center_fraction
	var tan_vertical := _tan_vertical(viewport_size, fov_degrees, keep_width)
	var offset_y := (target_fraction - 0.5) * 2.0 * distance * tan_vertical
	for _iteration in 5:
		var silhouette := _projected_silhouette_rect(shape, viewport_size, orientation, distance, fov_degrees, keep_width, offset_y)
		if silhouette.size == Vector2.ZERO:
			break
		var current_fraction := silhouette.get_center().y / maxf(1.0, viewport_size.y)
		offset_y += (target_fraction - current_fraction) * 2.0 * distance * tan_vertical
	return offset_y


static func projected_silhouette_metrics(
	level: ArrowHuntLevel,
	viewport_size: Vector2,
	orientation: Quaternion = Quaternion.IDENTITY,
	fov_degrees: float = FOV_DEGREES,
	keep_width: bool = true,
	fit_fraction: float = FIT_FRACTION
) -> Dictionary:
	if level == null or level.shape == null:
		return {}
	var distance := fit_distance(level, viewport_size, orientation, fov_degrees, keep_width, fit_fraction)
	var offset_y := camera_center_offset_y(level.shape, viewport_size, orientation, distance, fov_degrees, keep_width)
	var silhouette := _projected_silhouette_rect(level.shape, viewport_size, orientation, distance, fov_degrees, keep_width, offset_y)
	var play_area_width := maxf(1.0, viewport_size.x * SAFE_WIDTH_FRACTION)
	return {
		"distance": distance,
		"width_px": silhouette.size.x,
		"height_px": silhouette.size.y,
		"width_fraction_of_play_area": silhouette.size.x / play_area_width,
		"center_y_fraction": silhouette.get_center().y / maxf(1.0, viewport_size.y),
	}


static func _silhouette_fits(
	shape: ArrowHuntShape,
	viewport_size: Vector2,
	orientation: Quaternion,
	distance: float,
	fov_degrees: float,
	keep_width: bool,
	target_width: float,
	target_height: float
) -> bool:
	var offset_y := camera_center_offset_y(shape, viewport_size, orientation, distance, fov_degrees, keep_width)
	var silhouette := _projected_silhouette_rect(shape, viewport_size, orientation, distance, fov_degrees, keep_width, offset_y)
	return silhouette.size != Vector2.ZERO and silhouette.size.x <= target_width and silhouette.size.y <= target_height


static func _projected_silhouette_rect(
	shape: ArrowHuntShape,
	viewport_size: Vector2,
	orientation: Quaternion,
	distance: float,
	fov_degrees: float,
	keep_width: bool,
	offset_y: float
) -> Rect2:
	if shape == null or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return Rect2()
	var half_bounds := shape_bounds_size(shape) * 0.5
	var inverse_basis := Basis(orientation).inverse()
	var tan_horizontal := _tan_horizontal(viewport_size, fov_degrees, keep_width)
	var tan_vertical := _tan_vertical(viewport_size, fov_degrees, keep_width)
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for x_sign in [-1.0, 1.0]:
		for y_sign in [-1.0, 1.0]:
			for z_sign in [-1.0, 1.0]:
				var corner := Vector3(half_bounds.x * x_sign, half_bounds.y * y_sign, half_bounds.z * z_sign)
				var camera_point := inverse_basis * corner - Vector3(0.0, offset_y, distance)
				var depth := -camera_point.z
				if depth <= 0.01:
					return Rect2()
				var screen_point := Vector2(
					viewport_size.x * (0.5 + camera_point.x / (2.0 * depth * tan_horizontal)),
					viewport_size.y * (0.5 - camera_point.y / (2.0 * depth * tan_vertical))
				)
				minimum = Vector2(minf(minimum.x, screen_point.x), minf(minimum.y, screen_point.y))
				maximum = Vector2(maxf(maximum.x, screen_point.x), maxf(maximum.y, screen_point.y))
	return Rect2(minimum, maximum - minimum)


static func _tan_horizontal(viewport_size: Vector2, fov_degrees: float, keep_width: bool) -> float:
	var tan_fov := tan(deg_to_rad(fov_degrees * 0.5))
	return tan_fov if keep_width else tan_fov * maxf(0.01, viewport_size.x / maxf(1.0, viewport_size.y))


static func _tan_vertical(viewport_size: Vector2, fov_degrees: float, keep_width: bool) -> float:
	var tan_fov := tan(deg_to_rad(fov_degrees * 0.5))
	return tan_fov / maxf(0.01, viewport_size.x / maxf(1.0, viewport_size.y)) if keep_width else tan_fov


static func preview_fit_distance(
	level: ArrowHuntLevel,
	viewport_size: Vector2,
	orientation: Quaternion = Quaternion.IDENTITY,
	fov_degrees: float = 38.0,
	keep_width: bool = true,
	fill_fraction: float = 0.85
) -> float:
	if level == null or level.shape == null:
		return 7.0
	var aspect := maxf(0.01, viewport_size.x / maxf(1.0, viewport_size.y))
	var tan_horizontal := tan(deg_to_rad(fov_degrees * 0.5))
	var tan_vertical := tan_horizontal / aspect if keep_width else tan_horizontal
	if not keep_width:
		tan_horizontal *= aspect
	var fill := clampf(fill_fraction, 0.1, 1.0)
	var inverse_basis := Basis(orientation).inverse()
	var required_distance := 1.0
	for vertex in preview_fit_vertices(level.shape):
		var point := inverse_basis * vertex
		required_distance = maxf(required_distance, point.z + absf(point.x) / (tan_horizontal * fill))
		required_distance = maxf(required_distance, point.z + absf(point.y) / (tan_vertical * fill))
	return required_distance


static func preview_fit_vertices(shape: ArrowHuntShape) -> Array[Vector3]:
	var vertices: Array[Vector3] = []
	if shape == null:
		return vertices
	var center := shape_bounds_center(shape)
	if shape.is_faceted:
		for vertex in shape.mesh_triangles:
			vertices.append(vertex - center)
		return vertices
	for cell in shape.cells:
		for x in [0.0, 1.0]:
			for y in [0.0, 1.0]:
				for z in [0.0, 1.0]:
					vertices.append(Vector3(cell) + Vector3(x, y, z) - center)
	return vertices


static func play_area_center_fraction() -> float:
	return (PLAY_AREA_TOP_FRACTION + PLAY_AREA_BOTTOM_FRACTION) * 0.5


static func projected_tile_size_px(
	level: ArrowHuntLevel,
	viewport_size: Vector2,
	orientation: Quaternion = Quaternion.IDENTITY,
	fov_degrees: float = FOV_DEGREES,
	keep_width: bool = true,
	fit_fraction: float = GENERATION_FIT_FRACTION
) -> float:
	if level == null or level.face_regions.is_empty():
		return 0.0
	var distance := fit_distance(level, viewport_size, orientation, fov_degrees, keep_width, fit_fraction)
	var basis := Basis(orientation)
	var inverse_basis := basis.inverse()
	var bounds_center := shape_bounds_center(level.shape)
	var aspect := maxf(0.01, viewport_size.x / maxf(1.0, viewport_size.y))
	var tan_horizontal := tan(deg_to_rad(fov_degrees * 0.5))
	var tan_vertical := tan_horizontal / aspect if keep_width else tan_horizontal
	if not keep_width:
		tan_horizontal *= aspect
	var smallest_visible := INF
	for region in level.face_regions:
		var normal := region.normal_3d if region.is_faceted else Vector3(region.normal)
		if normal.dot(basis.z) <= 0.02:
			continue
		var local_u := region.local_u_3d if region.is_faceted else Vector3(region.local_u)
		var direction := local_u.normalized()
		var tile_up := normal.cross(direction).normalized()
		var spacing := region.cell_spacing if region.is_faceted else 1.0
		for cell in region.cells_2d:
			var center := region.local_cell_center(cell) - bounds_center
			var min_x := INF
			var max_x := -INF
			var min_y := INF
			var max_y := -INF
			var valid := true
			for along in [-1.0, 1.0]:
				for across in [-1.0, 1.0]:
					var point: Vector3 = center + direction * (along * spacing * TILE_WIDTH_FRACTION * 0.5) + tile_up * (across * spacing * 0.46)
					var camera_point: Vector3 = inverse_basis * point - Vector3(0.0, 0.0, distance)
					var depth: float = -camera_point.z
					if depth <= 0.01:
						valid = false
						break
					var screen_x: float = viewport_size.x * (0.5 + camera_point.x / (2.0 * depth * tan_horizontal))
					var screen_y: float = viewport_size.y * (0.5 - camera_point.y / (2.0 * depth * tan_vertical))
					min_x = minf(min_x, screen_x)
					max_x = maxf(max_x, screen_x)
					min_y = minf(min_y, screen_y)
					max_y = maxf(max_y, screen_y)
				if not valid:
					break
			if valid:
				smallest_visible = minf(smallest_visible, maxf(max_x - min_x, max_y - min_y))
	return 0.0 if is_inf(smallest_visible) else smallest_visible
