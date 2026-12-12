class_name ArrowHuntSweep
extends RefCounted
## Result of tracing an arrow's exit ray across its face (and, for wrap arrows,
## one cell onto the neighbouring face). blocker_id < 0 means the path is clear.

var found := false
var blocker_id := -1
var steps := 0
var exit_cell := Vector2i.ZERO
var direction_2d := Vector2i.ZERO
var exit_region_id := -1
var wrapped := false
var wrap_region_id := -1
var wrap_cell := Vector2i.ZERO
var exit_direction_3d := Vector3.ZERO


static func missing(exit_cell_value: Vector2i = Vector2i.ZERO, direction: Vector2i = Vector2i.ZERO) -> ArrowHuntSweep:
	var sweep := ArrowHuntSweep.new()
	sweep.exit_cell = exit_cell_value
	sweep.direction_2d = direction
	return sweep


static func on_face(blocker: int, step_count: int, cell: Vector2i, direction: Vector2i, region_id: int) -> ArrowHuntSweep:
	var sweep := ArrowHuntSweep.new()
	sweep.found = true
	sweep.blocker_id = blocker
	sweep.steps = step_count
	sweep.exit_cell = cell
	sweep.direction_2d = direction
	sweep.exit_region_id = region_id
	return sweep


func is_clear() -> bool:
	return blocker_id < 0
