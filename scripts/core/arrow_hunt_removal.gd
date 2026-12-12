class_name ArrowHuntRemoval
extends RefCounted
## Outcome of ArrowHuntGrid.try_remove(). `result` is an ArrowHuntGrid.RemovalResult.

var result := 0
var arrow: Variant = null
var line_arrow: Variant = null
var sweep: ArrowHuntSweep = null
## True only on the removal that clears the last arrow, and only once.
var completed := false


static func make(result_value: int, arrow_value: Variant, line_value: Variant, sweep_value: ArrowHuntSweep, completed_value: bool = false) -> ArrowHuntRemoval:
	var removal := ArrowHuntRemoval.new()
	removal.result = result_value
	removal.arrow = arrow_value
	removal.line_arrow = line_value
	removal.sweep = sweep_value
	removal.completed = completed_value
	return removal
