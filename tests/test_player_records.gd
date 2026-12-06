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
	var share_text := PlayerRecords.daily_share_text("2026-12-01", 12)
	_check(failures, share_text.contains("2026-12-01") and share_text.contains("Level 12") and not share_text.contains("exit"), "daily share text includes the date and level without spoiling its solution")
	_check(failures, PlayerRecords.daily_level_index("bad", 10) == 0, "invalid daily dates fall back safely")
	var fresh := PlayerRecords.unlocked_achievements({})
	_check(failures, fresh.is_empty(), "new player has no unlocked milestones")
	var ten := PlayerRecords.unlocked_achievements({"unique_campaign_clears": 10})
	_check(failures, ten.has("first_clear") and ten.has("ten_clears") and not ten.has("twenty_five"), "campaign milestones unlock at unique clear thresholds")
	var daily := PlayerRecords.unlocked_achievements({"daily_clears": 1})
	_check(failures, daily.has("daily_first"), "daily milestone unlocks from a completed optional puzzle")
	_check(failures, PlayerRecords.streak_after(0, "", "2026-12-01") == 1, "the first daily clear starts a one-day streak")
	_check(failures, PlayerRecords.streak_after(3, "2026-12-01", "2026-12-02") == 4, "a consecutive daily clear extends the streak")
	_check(failures, PlayerRecords.streak_after(3, "2026-12-01", "2026-12-01") == 3, "replaying the same daily keeps the streak")
	_check(failures, PlayerRecords.streak_after(4, "2026-12-01", "2026-12-03") == 1, "a missed day restarts the streak")
	var streak_week := PlayerRecords.unlocked_achievements({"daily_clears": 8, "daily_streak": 7})
	_check(failures, streak_week.has("daily_streak_7"), "the seven-day daily streak milestone unlocks")
	var streak_share := PlayerRecords.daily_share_text("2026-12-01", 4, 6)
	_check(failures, streak_share.contains("6-day daily streak"), "the daily share text can mention the streak")
	var fresh_settings := SaveManager.load_progress()
	_check(failures, not fresh_settings.get("reduced_motion_enabled", true), "reduced motion disabled by default when missing")
	_check(failures, not fresh_settings.get("high_contrast_palette_enabled", true), "accessible palette defaults off when absent")
	_check(failures, not fresh_settings.get("large_text_enabled", true), "larger text defaults off when absent")
	SaveManager.save_setting(SaveManager.KEY_REDUCED_MOTION, true)
	_check(failures, SaveManager.load_progress().get("reduced_motion_enabled", false), "reduced motion saved and reloaded")
	SaveManager.save_setting(SaveManager.KEY_HIGH_CONTRAST_PALETTE, true)
	SaveManager.save_setting(SaveManager.KEY_LARGE_TEXT, true)
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, true)
	_check(failures, bool(SaveManager.load_progress().get("arrow_hunt_tutorial_completed", false)), "Arrow Hunt tutorial completion persists separately")
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, false)
	_check(failures, SaveManager.load_progress().get("high_contrast_palette_enabled", false), "accessible palette preference persists")
	_check(failures, SaveManager.load_progress().get("large_text_enabled", false), "larger text preference persists")
	_check(failures, is_equal_approx(float(SaveManager.load_progress().get("master_volume", -1.0)), SaveManager.DEFAULT_MASTER_VOLUME), "master volume defaults to the documented level")
	SaveManager.save_master_volume(0.35)
	_check(failures, is_equal_approx(float(SaveManager.load_progress().get("master_volume", -1.0)), 0.35), "master volume saves and reloads")
	SaveManager.save_master_volume(2.0)
	_check(failures, is_equal_approx(float(SaveManager.load_progress().get("master_volume", -1.0)), 1.0), "master volume is clamped on save")
	return failures


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)
