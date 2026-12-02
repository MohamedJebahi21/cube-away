class_name RemovalComboTracker
extends RefCounted
## Suit les retraits rapprochés sans intervenir dans les règles du puzzle.

const COMBO_WINDOW_MSEC := 800
const MAX_COMBO_STEP := 5

var _last_removal_msec := -1
var _combo_step := 0


func register_removal(now_msec: int) -> int:
	if _last_removal_msec >= 0:
		var elapsed := now_msec - _last_removal_msec
		if elapsed >= 0 and elapsed <= COMBO_WINDOW_MSEC:
			_combo_step = mini(_combo_step + 1, MAX_COMBO_STEP)
		else:
			_combo_step = 0
	else:
		_combo_step = 0
	_last_removal_msec = now_msec
	return _combo_step


func reset() -> void:
	_last_removal_msec = -1
	_combo_step = 0
