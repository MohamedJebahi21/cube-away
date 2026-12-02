class_name Directions
extends RefCounted
## The six puzzle directions, their integer vectors and their arrow rotations.
##
## This is the only place that maps a direction to a vector or a basis. If a new
## direction is ever added, every consumer keeps working because it asks here.

enum Dir { PX, NX, PY, NY, PZ, NZ }

const ALL: Array[Dir] = [Dir.PX, Dir.NX, Dir.PY, Dir.NY, Dir.PZ, Dir.NZ]

const VECTORS: Array[Vector3i] = [
	Vector3i(1, 0, 0),   # Dir.PX
	Vector3i(-1, 0, 0),  # Dir.NX
	Vector3i(0, 1, 0),   # Dir.PY
	Vector3i(0, -1, 0),  # Dir.NY
	Vector3i(0, 0, 1),   # Dir.PZ
	Vector3i(0, 0, -1),  # Dir.NZ
]

const NAMES: Array[String] = ["+X", "-X", "+Y", "-Y", "+Z", "-Z"]


static func vector(dir: Dir) -> Vector3i:
	return VECTORS[dir]


static func is_valid(dir: int) -> bool:
	return dir >= 0 and dir < VECTORS.size()


static func name_of(dir: Dir) -> String:
	return NAMES[dir]


static func face_name(dir: Dir) -> String:
	match dir:
		Dir.PX: return "right"
		Dir.NX: return "left"
		Dir.PY: return "top"
		Dir.NY: return "bottom"
		Dir.PZ: return "front"
		Dir.NZ: return "back"
	return "unknown"


static func is_vertical(dir: Dir) -> bool:
	return dir == Dir.PY or dir == Dir.NY


## Default-view fallback yaw used when the camera projection is degenerate.
## The normal path uses badge_yaw_for_camera() to follow the actual projection.
static func badge_yaw(dir: Dir) -> float:
	match dir:
		Dir.PX:
			return PI * 0.5
		Dir.NX:
			return -PI * 0.5
		Dir.NZ:
			return PI
	return 0.0


## Yaw for an arrow on the cube's top face whose on-screen direction matches the
## projected world-space exit vector. Solving against the camera's projected X
## and Z axes also keeps vertical exits readable after the player orbits.
static func badge_yaw_for_camera(dir: Dir, camera_basis: Basis) -> float:
	var screen_right := camera_basis.x.normalized()
	var screen_up := camera_basis.y.normalized()
	var exit_vector := Vector3(vector(dir))
	var exit_screen := Vector2(exit_vector.dot(screen_right), exit_vector.dot(screen_up))
	if exit_screen.length_squared() < 0.0001:
		return badge_yaw(dir)

	var x_screen := Vector2(Vector3.RIGHT.dot(screen_right), Vector3.RIGHT.dot(screen_up))
	var z_axis := Vector3(0.0, 0.0, 1.0)
	var z_screen := Vector2(z_axis.dot(screen_right), z_axis.dot(screen_up))
	return badge_yaw_from_projected_vectors(exit_screen, x_screen, z_screen)


## Solve the top-face arrow yaw from the actual projected exit, local X, and
## local Z vectors. Supplying vectors from Camera3D.unproject_position accounts
## for perspective distortion at each cube's position on screen.
static func badge_yaw_from_projected_vectors(
	exit_screen: Vector2,
	x_screen: Vector2,
	z_screen: Vector2
) -> float:
	if exit_screen.length_squared() < 0.0001:
		return 0.0
	var determinant := x_screen.x * z_screen.y - z_screen.x * x_screen.y
	if absf(determinant) < 0.0001:
		return 0.0

	var x_component := (exit_screen.x * z_screen.y - z_screen.x * exit_screen.y) / determinant
	var z_component := (x_screen.x * exit_screen.y - exit_screen.x * x_screen.y) / determinant
	return atan2(x_component, z_component)


## Perspective-correct version used by the 3D cube badge.
static func badge_yaw_at_camera_point(
	dir: Dir,
	camera: Camera3D,
	world_origin: Vector3,
	local_plane_basis: Basis
) -> float:
	var origin_screen := camera.unproject_position(world_origin)
	var exit_world := local_plane_basis * Vector3(vector(dir))
	var x_world := local_plane_basis.x.normalized()
	var z_world := local_plane_basis.z.normalized()
	var exit_screen := camera.unproject_position(world_origin + exit_world) - origin_screen
	var x_screen := camera.unproject_position(world_origin + x_world) - origin_screen
	var z_screen := camera.unproject_position(world_origin + z_world) - origin_screen
	return badge_yaw_from_projected_vectors(exit_screen, x_screen, z_screen)


## Rotation that maps +Y (the axis the arrow meshes are built along) onto `dir`.
##
## Written out per direction on purpose: deriving this from a cross product is
## degenerate for -Y, and a basis built from a collinear cross product silently
## produces a wrong-but-valid orientation instead of failing loudly.
static func arrow_basis(dir: Dir) -> Basis:
	match dir:
		Dir.PY:
			return Basis.IDENTITY
		Dir.NY:
			return Basis(Vector3.RIGHT, PI)
		Dir.PX:
			return Basis(Vector3.BACK, -PI * 0.5)
		Dir.NX:
			return Basis(Vector3.BACK, PI * 0.5)
		Dir.PZ:
			return Basis(Vector3.RIGHT, PI * 0.5)
		Dir.NZ:
			return Basis(Vector3.RIGHT, -PI * 0.5)
	return Basis.IDENTITY


static func arrow_face_basis(face: Dir, exit_dir: Dir) -> Basis:
	if not is_valid(face) or not is_valid(exit_dir):
		return Basis.IDENTITY
	var normal := Vector3(vector(face))
	var forward := Vector3(vector(exit_dir))
	if not is_zero_approx(normal.dot(forward)):
		return Basis.IDENTITY
	var right := normal.cross(forward).normalized()
	return Basis(right, normal, forward)
