class_name TestMasteryRating
extends RefCounted

const MASTERY_RATING_SCRIPT: Script = preload("res://scripts/game/mastery_rating.gd")


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[mastery rating]")
	_check(failures, MASTERY_RATING_SCRIPT.stars(0) == 3, "a clear run earns three stars")
	_check(failures, MASTERY_RATING_SCRIPT.stars(-1) == 3, "negative mistake counts are clamped safely")
	_check(failures, MASTERY_RATING_SCRIPT.stars(1) == 2, "one blocked tap earns two stars")
	_check(failures, MASTERY_RATING_SCRIPT.stars(2) == 2, "two blocked taps earn two stars")
	_check(failures, MASTERY_RATING_SCRIPT.stars(3) == 1, "three blocked taps earn one star")
	_check(failures, MASTERY_RATING_SCRIPT.stars(100) == 1, "many blocked taps never prevent completion")
	return failures


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
