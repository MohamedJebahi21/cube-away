extends SceneTree
## The old baseline/hybrid capture compared a removed visual prototype. Keep
## this entry point so old QA commands fail clearly instead of using stale APIs.

func _initialize() -> void:
	push_warning("The hybrid-cue visual capture is retired; use test_indicator_prototype.gd for current debug-overlay checks.")
	quit(0)
