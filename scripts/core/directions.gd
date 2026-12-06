class_name Directions
extends RefCounted
## The six puzzle directions, their integer vectors and their face-arrow bases.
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
