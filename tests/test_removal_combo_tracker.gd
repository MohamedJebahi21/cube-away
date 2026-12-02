class_name TestRemovalComboTracker
extends RefCounted
## Vérifie le comptage du combo sans dépendre de l'horloge réelle.

const REMOVAL_COMBO_TRACKER_SCRIPT: Script = preload("res://scripts/game/removal_combo_tracker.gd")

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[removal combo]")
	var tracker = REMOVAL_COMBO_TRACKER_SCRIPT.new()
	_check(failures, tracker.register_removal(1000) == 0, "le premier retrait commence au niveau de base")
	_check(failures, tracker.register_removal(1800) == 1, "un retrait à 800 ms prolonge le combo")
	_check(failures, tracker.register_removal(2601) == 0, "une pause supérieure à 800 ms réinitialise le combo")
	var step := 0
	for index in 10:
		step = tracker.register_removal(2700 + index)
	_check(failures, step == 5, "le combo reste plafonné")
	_check(failures, tracker.register_removal(2000) == 0, "une horloge reculée réinitialise le combo")
	tracker.reset()
	_check(failures, tracker.register_removal(3000) == 0, "la réinitialisation manuelle repart au niveau de base")
	return failures


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
