class_name SurfaceArrow
extends RefCounted
## Flèche définie dans les coordonnées locales d'une région plane.

var arrow_id := 0
var region_id := 0
var cell_2d := Vector2i.ZERO
var direction_2d := Vector2i.RIGHT


func _init(
	p_arrow_id: int = 0,
	p_region_id: int = 0,
	p_cell_2d: Vector2i = Vector2i.ZERO,
	p_direction_2d: Vector2i = Vector2i.RIGHT
) -> void:
	arrow_id = p_arrow_id
	region_id = p_region_id
	cell_2d = p_cell_2d
	direction_2d = p_direction_2d


func has_cardinal_direction() -> bool:
	return absi(direction_2d.x) + absi(direction_2d.y) == 1
