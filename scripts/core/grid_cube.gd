class_name GridCube
extends RefCounted
## One cube of the puzzle: its identity, its integer cell and its exit direction.
##
## Data only. The rules live in PuzzleGrid and the presentation lives in CubeView,
## so a cube can be reasoned about in a headless test with no scene tree.

var id: int
var cell: Vector3i
var exit_dir: Directions.Dir
var palette_index: int
var arrow_face: Directions.Dir


func _init(
	p_id: int,
	p_cell: Vector3i,
	p_exit_dir: Directions.Dir,
	p_palette_index: int = 0,
	p_arrow_face: Directions.Dir = Directions.Dir.PY
) -> void:
	id = p_id
	cell = p_cell
	exit_dir = p_exit_dir
	palette_index = p_palette_index
	arrow_face = p_arrow_face


func exit_vector() -> Vector3i:
	return Directions.vector(exit_dir)
