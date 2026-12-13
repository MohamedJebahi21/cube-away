extends RefCounted
## Three free hints per level; playtest runs record results without touching
## campaign progress or the saved campaign run.

const ARROW_HUNT_SCENE := preload("res://scenes/arrow_hunt.tscn")
const HOME_MENU := preload("res://scripts/ui/home_menu.gd")
const SCORING := preload("res://scripts/core/arrow_hunt_scoring.gd")
const PLAYTEST_LOG := preload("res://scripts/core/playtest_log.gd")
const PACK := preload("res://scripts/core/arrow_hunt_level_pack.gd")


static func run(tree: SceneTree) -> Array[String]:
	var failures: Array[String] = []
	print("[Hints and playtest]")
	SaveManager.clear_arrow_hunt_run()
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_TUTORIAL_COMPLETED, true)
	HOME_MENU.set_assist_remove_arrow_enabled(false)
	PLAYTEST_LOG.reset()

	# Campaign: three hints, then the button is disabled and further requests do nothing.
	var mode := await _launch(tree)
	var hint_button := (mode.get("_hud") as Node).get("_hint_button") as Button
	_check(failures, hint_button != null and not hint_button.disabled, "Hint starts enabled")
	for _press in 4:
		mode.call("_on_hint_requested")
	_check(failures, int(mode.get("_hints_used")) == SCORING.HINTS_PER_LEVEL, "a fourth hint request is ignored (%d used)" % int(mode.get("_hints_used")))
	_check(failures, hint_button.disabled, "Hint is disabled after three hints")
	var caption := (mode.get("_hud") as Node).get("_hint_caption") as Label
	_check(failures, caption != null and caption.text == "HINT · 0", "the Hint caption shows the hints left")
	mode.call("_flush_run_save")
	_check(failures, int(SaveManager.load_arrow_hunt_run().get("hints_used", -1)) == 3, "hints used are saved with the run")
	mode.free()
	await tree.process_frame

	# Resume keeps the used hints; restart refills them.
	mode = await _launch(tree)
	hint_button = (mode.get("_hud") as Node).get("_hint_button") as Button
	_check(failures, int(mode.get("_hints_used")) == 3 and hint_button.disabled, "resuming the run keeps the hints used")
	mode.call("_restart_level")
	await tree.process_frame
	_check(failures, int(mode.get("_hints_used")) == 0 and not hint_button.disabled, "restart gives three hints again")
	mode.call("_on_hint_requested")
	mode.call("_flush_run_save")
	var campaign_run := SaveManager.load_arrow_hunt_run()
	mode.free()
	await tree.process_frame

	# Playtest: plays pack levels, never writes the campaign run or stars.
	var stars_before := int(SaveManager.load_progress().get("arrow_hunt_total_stars", 0))
	var unlocked_before := int(SaveManager.load_progress().get("arrow_hunt_unlocked_level", 0))
	SaveManager.pending_launch_mode = "playtest"
	SaveManager.pending_arrow_hunt_level = 0
	mode = await _launch(tree)
	var level := mode.get("_level") as ArrowHuntLevel
	_check(failures, level != null and level.arrow_count() == int(PACK.entry(0).get("arrow_count", -1)), "playtest launches pack level 1")
	var label := (mode.get("_hud") as Node).get("_level_label") as Label
	_check(failures, label != null and label.text == "Playtest 1 / %d" % PACK.level_count(), "the HUD shows the playtest position")
	mode.call("_on_hint_requested")
	var grid := mode.get("_grid") as ArrowHuntGrid
	var blocked_id := -1
	for arrow_id in grid.active_ids_sorted():
		if not grid.is_free(arrow_id):
			blocked_id = arrow_id
			break
	if blocked_id >= 0:
		grid.try_remove(blocked_id)
		mode.set("_move_count", int(mode.get("_move_count")) + 1)
	while grid.remaining_count() > 0:
		var free_ids := grid.free_arrows_sorted()
		grid.try_remove(free_ids[0])
		mode.set("_move_count", int(mode.get("_move_count")) + 1)
	mode.call("_complete_level")
	var entry := PLAYTEST_LOG.summary(0)
	_check(failures, int(entry.tries) == 1 and int(entry.clears) == 1 and int(entry.best_stars) == (2 if blocked_id >= 0 else 3) and int(entry.hints) == 1, "a cleared playtest level is logged with stars and hints (%s)" % str(entry))
	_check(failures, SaveManager.load_arrow_hunt_run() == campaign_run, "playtest leaves the saved campaign run untouched")
	var progress := SaveManager.load_progress()
	_check(failures, int(progress.get("arrow_hunt_total_stars", 0)) == stars_before and int(progress.get("arrow_hunt_unlocked_level", 0)) == unlocked_before, "playtest awards no campaign stars or unlocks")
	var next_button := (mode.get("_hud") as Node).get("_next_button") as Button
	_check(failures, next_button != null and next_button.visible, "Next is offered after a playtest level")
	mode.call("_next_level")
	await tree.process_frame
	_check(failures, int(mode.get("_level_index")) == 1, "Next opens playtest level 2")
	mode.set("_move_count", 1)
	mode.call("_restart_level")
	_check(failures, int(PLAYTEST_LOG.summary(1).left) == 1, "restarting after a move logs a quit attempt")
	mode.free()
	await tree.process_frame
	await tree.process_frame

	PLAYTEST_LOG.set_rating(0, 4)
	var text := PLAYTEST_LOG.results_text("test")
	_check(failures, text.contains("L1 (w1") and text.contains("cleared") and text.contains("felt 4/5") and text.contains("L10") and text.contains("not played"), "results text lists every level with its outcome and rating")
	var home := (load("res://scenes/home_menu.tscn") as PackedScene).instantiate() as Control
	tree.root.add_child(home)
	await tree.process_frame
	home.call("_open_settings")
	await tree.process_frame
	_check(failures, home.find_child("PlaytestButton", true, false) != null, "Settings shows the Playtest entry while playtest is enabled")
	home.call("_open_playtest")
	await tree.process_frame
	var cards := 0
	for index in PACK.level_count():
		if home.find_child("PlaytestLevel%d" % (index + 1), true, false) != null:
			cards += 1
	_check(failures, cards == PACK.level_count() and home.find_child("CopyPlaytestResults", true, false) != null, "the Playtest page lists every level and a Copy results button")
	home.free()
	await tree.process_frame
	PLAYTEST_LOG.reset()
	_check(failures, int(PLAYTEST_LOG.summary(0).tries) == 0, "reset clears playtest results")
	SaveManager.clear_arrow_hunt_run()
	return failures


static func _launch(tree: SceneTree) -> Node3D:
	var mode := ARROW_HUNT_SCENE.instantiate() as Node3D
	tree.root.add_child(mode)
	await tree.process_frame
	await tree.process_frame
	return mode


static func _check(failures: Array[String], condition: bool, message: String) -> void:
	if condition:
		print("  PASS: ", message)
	else:
		print("  FAIL: ", message)
		failures.append(message)
