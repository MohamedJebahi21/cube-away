class_name TestPlayerRecords
extends RefCounted
## Offline date and milestone rules for the optional retention features.

static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[player records]")
	var day_a := PlayerRecords.day_number("2026-12-01")
	var day_b := PlayerRecords.day_number("2026-12-02")
	_check(failures, day_a >= 0 and day_b == day_a + 1, "daily date keys advance by one across month/day boundaries")
	_check(failures, PlayerRecords.day_number("not-a-date") == -1, "invalid date keys are rejected")
	var daily_index := PlayerRecords.daily_level_index("2026-12-01", 19)
	_check(failures, daily_index == PlayerRecords.daily_level_index("2026-12-01", 19), "daily puzzle selection is deterministic for a date")
	_check(failures, daily_index >= 0 and daily_index <= 19, "daily puzzle selection stays within unlocked campaign levels")
	_check(failures, PlayerRecords.daily_level_index("bad", 10) == 0, "invalid daily dates fall back safely")
	var fresh := PlayerRecords.unlocked_achievements({})
	_check(failures, fresh.is_empty(), "new player has no unlocked milestones")
	var ten := PlayerRecords.unlocked_achievements({"unique_campaign_clears": 10})
	_check(failures, ten.has("first_clear") and ten.has("ten_clears") and not ten.has("twenty_five"), "campaign milestones unlock at unique clear thresholds")
	var daily := PlayerRecords.unlocked_achievements({"daily_clears": 1})
	_check(failures, daily.has("daily_first"), "daily milestone unlocks from a completed optional puzzle")
	return failures


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
