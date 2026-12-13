extends Node3D
## Session coordinator: loads the level, turns taps into cube requests, updates HUD.
##
## Deliberately thin. Rules are in PuzzleGrid, visuals in Board/CubeView,
## gestures in TapOrbitInput, camera in OrbitCamera. This script connects them
## and coordinates campaign progression, audio, and persistence.

const CUBE_COLLISION_LAYER := 1
const RAY_LENGTH := 500.0
const REMOVAL_COMBO_TRACKER_SCRIPT: Script = preload("res://scripts/game/removal_combo_tracker.gd")
const MASTERY_RATING_SCRIPT: Script = preload("res://scripts/game/mastery_rating.gd")
const SCORING_SCRIPT := preload("res://scripts/core/arrow_hunt_scoring.gd")
## Hints used this level attempt; restart or a new level gives three again.
var _hints_used := 0
## Cycled by the accessibility volume control. The last value is full volume.
const VOLUME_STEPS: Array[float] = [0.35, 0.65, 0.85, 1.0]

@onready var _board: Board = $Board
@onready var _camera_rig: OrbitCamera = $CameraRig
@onready var _pointer: TapOrbitInput = $InputController
@onready var _hud: HUD = $HUD
@onready var _world_environment: WorldEnvironment = $WorldEnvironment

var _audio: AudioManager = null
var _removal_combo = REMOVAL_COMBO_TRACKER_SCRIPT.new()
var _blocked_cube_taps := 0

var _current_level_index := 0
var _highest_unlocked := 0
var _hovered_cell := Vector3i.ZERO
var _has_hover := false
var _background_tween: Tween = null
var _is_daily_challenge := false
var _daily_level_index := 0
var _daily_date := ""
var _performance_debug_enabled := false
var _performance_metrics_elapsed := 0.0
var _is_multiface_demo := false
var _active_demo_index := 0
var _multiface_tutorial_seen := false


func _ready() -> void:
	_setup_subsystems()

	_pointer.setup(_camera_rig)
	_pointer.set_ui_hit_test(Callable(_hud, "blocks_gameplay_input_at"))
	_pointer.tap_requested.connect(_on_tap_requested)
	_pointer.hover_requested.connect(_on_hover_requested)
	_board.cube_removed.connect(_on_cube_removed)
	_board.cleared.connect(_on_board_cleared)

	_hud.restart_pressed.connect(_restart_level)
	_hud.next_level_pressed.connect(_on_next_level)
	_hud.reset_camera_pressed.connect(_on_reset_camera)
	_hud.sound_toggle_pressed.connect(_on_sound_toggled)
	_hud.haptics_toggle_pressed.connect(_on_haptics_toggled)
	_hud.reduced_motion_toggle_pressed.connect(_on_reduced_motion_toggled)
	_hud.accessibility_pressed.connect(_on_accessibility_pressed)
	_hud.volume_pressed.connect(_on_volume_pressed)
	_hud.leave_confirmed.connect(_on_leave_confirmed)
	_hud.leave_cancelled.connect(_hud.hide_leave_confirm)
	_hud.accessible_clear_move_pressed.connect(_on_accessible_clear_move_pressed)
	_hud.high_contrast_palette_toggled.connect(_on_high_contrast_palette_toggled)
	_hud.large_text_toggled.connect(_on_large_text_toggled)
	_hud.tutorial_completed.connect(_on_tutorial_completed)
	_hud.tutorial_replay_pressed.connect(_on_tutorial_replay_pressed)
	_hud.level_select_pressed.connect(_on_level_select_pressed)
	_hud.level_selected.connect(_on_level_selected)
	_hud.journal_pressed.connect(_on_journal_pressed)
	_hud.daily_play_pressed.connect(_on_daily_play_pressed)
	_hud.campaign_return_pressed.connect(_exit_daily_challenge)
	_hud.performance_debug_toggled.connect(_on_performance_debug_toggled)
	_hud.hint_pressed.connect(_on_hint_pressed)
	_hud.daily_share_pressed.connect(_on_daily_share_pressed)
	_hud.multi_face_demo_selected.connect(_on_multi_face_demo_selected)
	_hud.multi_face_tutorial_completed.connect(_on_multi_face_tutorial_completed)
	_hud.arrow_hunt_pressed.connect(_on_arrow_hunt_pressed)
	_hud.home_menu_pressed.connect(_on_home_menu_pressed)

	_load_saved_progression()
	if SaveManager.pending_launch_mode == "daily":
		SaveManager.pending_launch_mode = ""
		_on_daily_play_pressed()
	else:
		_start_level()
		if not bool(SaveManager.load_progress().get("tutorial_completed", false)):
			_hud.show_tutorial()
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back_request()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			if _is_multiface_demo:
				return
			if _hud != null and _hud.is_complete_visible() and not _is_daily_challenge and LevelCatalog.has_next_level(_current_level_index):
				SaveManager.save_progress(_current_level_index + 1, _highest_unlocked)
			else:
				SaveManager.save_progress(_current_level_index, _highest_unlocked)


func _handle_back_request() -> void:
	if _hud != null:
		if _hud.is_multi_face_picker_visible():
			_hud.close_multi_face_picker()
			return
		if _hud.is_level_select_visible():
			_hud.close_level_select()
			return
		if _hud.is_journal_visible():
			_hud.hide_journal()
			return
		if _hud.is_accessibility_visible():
			_hud.hide_accessibility()
			return
		if _hud.is_tutorial_visible():
			_hud.complete_tutorial()
			return
		if _hud.is_pause_visible():
			_hud.hide_pause()
			return
		if _hud.is_leave_confirm_visible():
			_hud.hide_leave_confirm()
			return
		if _hud.is_complete_visible():
			if _is_multiface_demo:
				if _active_demo_index + 1 < MultiFaceDemoCatalog.get_demo_count():
					_on_next_level()
				else:
					_return_to_campaign()
				return
			if LevelCatalog.has_next_level(_current_level_index):
				_on_next_level()
			else:
				_restart_level()
			return
		if _is_daily_challenge or _is_multiface_demo:
			_on_home_menu_pressed()
			return
		# A mid-level back press used to discard the board with no warning.
		_hud.show_leave_confirm()


func _process(delta: float) -> void:
	if not OS.is_debug_build() or not _performance_debug_enabled:
		return
	_performance_metrics_elapsed += delta
	if _performance_metrics_elapsed < 0.5:
		return
	_performance_metrics_elapsed = 0.0
	_hud.set_performance_debug_metrics({
		"fps": Engine.get_frames_per_second(),
		"frame_ms": float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0,
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"memory_mb": int(float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)),
	})


func _setup_subsystems() -> void:
	_audio = AudioManager.new()
	_audio.name = "AudioManager"
	add_child(_audio)


func _load_saved_progression() -> void:
	var progress := SaveManager.load_progress()
	_current_level_index = progress.get("current_level", 0)
	_highest_unlocked = progress.get("highest_unlocked", 0)
	if SaveManager.pending_campaign_level >= 0:
		_current_level_index = clampi(SaveManager.pending_campaign_level, 0, _highest_unlocked)
		SaveManager.pending_campaign_level = -1
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
	var sound_on: bool = progress.get("sound_enabled", true)
	var haptics_on: bool = progress.get("haptics_enabled", true)
	var reduced_motion_on: bool = progress.get("reduced_motion_enabled", false)
	var high_contrast_on: bool = progress.get("high_contrast_palette_enabled", false)
	var large_text_on: bool = progress.get("large_text_enabled", false)
	if _audio != null:
		_audio.sound_enabled = sound_on
		_audio.haptics_enabled = haptics_on
	_board.reduced_motion_enabled = reduced_motion_on
	_board.set_high_contrast_palette_enabled(high_contrast_on)
	_camera_rig.reduced_motion_enabled = reduced_motion_on
	_hud.update_sound_label(sound_on)
	_hud.update_haptics_label(haptics_on)
	_hud.update_reduced_motion_label(reduced_motion_on)
	_hud.set_large_text_enabled(large_text_on)
	var volume := float(progress.get("master_volume", SaveManager.DEFAULT_MASTER_VOLUME))
	if _audio != null:
		_audio.master_volume = volume
	_hud.set_volume_percent(int(round(volume * 100.0)))


func _start_level() -> void:
	_removal_combo.reset()
	_blocked_cube_taps = 0
	_hints_used = 0
	if _hud != null:
		_hud.set_hints_left(SCORING_SCRIPT.hints_left(_hints_used))
	var active_level_index := _daily_level_index if _is_daily_challenge else _current_level_index
	var level: LevelDefinition
	if _is_multiface_demo:
		level = MultiFaceDemoCatalog.get_level(_active_demo_index)
	else:
		level = LevelCatalog.get_level(active_level_index)
	if level == null:
		level = Level01.build()
		_current_level_index = 0

	var problems := level.validate()
	if not problems.is_empty():
		for problem in problems:
			push_error("%s: %s" % [level.level_name, problem])
		level = Level01.build()
		_current_level_index = 0

	_board.build(level)
	_camera_rig.frame_bounds(level.bounds_min, level.bounds_max)
	_apply_level_background()
	_hud.set_multi_face_mode_active(_is_multiface_demo)
	if _is_multiface_demo:
		_hud.set_multi_face_demo_title(_active_demo_index, MultiFaceDemoCatalog.DEMO_NAMES[_active_demo_index])
	elif _is_daily_challenge:
		_hud.set_daily_challenge_name(_daily_date, level.level_name.trim_prefix("Level %d - " % level.level_number), active_level_index)
	else:
		_hud.set_level_name(level.level_name)
	_hud.set_counts(_board.remaining_count(), _board.total_count(), _blocked_cube_taps)
	_hud.show_complete(false)
	_pointer.reset_gesture()
	_clear_hover()


func _apply_level_background() -> void:
	var top_color := Color("#BED7FF")
	var horizon_color := Color("#E8F5FF")
	var ground_color := Color("#D1E8F8")
	var arc_color := Color("#E7F3FF")

	if _world_environment == null or _world_environment.environment == null:
		return
	var sky := _world_environment.environment.sky
	var sky_material := sky.sky_material as ShaderMaterial if sky != null else null
	if sky_material == null:
		return
	if _background_tween != null and _background_tween.is_valid():
		_background_tween.kill()
	if _board.reduced_motion_enabled:
		# Reduced motion means no colour drift between levels either.
		sky_material.set_shader_parameter("zenith_color", top_color)
		sky_material.set_shader_parameter("horizon_color", horizon_color)
		sky_material.set_shader_parameter("nadir_color", ground_color)
		sky_material.set_shader_parameter("arc_color", arc_color)
		return
	_background_tween = create_tween().set_parallel(true)
	_background_tween.tween_property(sky_material, "shader_parameter/zenith_color", top_color, 0.48) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_background_tween.tween_property(sky_material, "shader_parameter/horizon_color", horizon_color, 0.48) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_background_tween.tween_property(sky_material, "shader_parameter/nadir_color", ground_color, 0.48) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_background_tween.tween_property(sky_material, "shader_parameter/arc_color", arc_color, 0.48) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _restart_level() -> void:
	# If restarting after beating the final campaign level, loop back to Level 1
	if not _is_multiface_demo and _hud.is_complete_visible() and not LevelCatalog.has_next_level(_current_level_index):
		_current_level_index = 0
	if not _is_multiface_demo:
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
	_start_level()
	_camera_rig.reset_view()


func _on_next_level() -> void:
	if _is_multiface_demo:
		if _active_demo_index + 1 < MultiFaceDemoCatalog.get_demo_count():
			_active_demo_index += 1
			_start_level()
			_camera_rig.reset_view()
		return
	if _is_daily_challenge:
		_exit_daily_challenge()
		return
	if LevelCatalog.has_next_level(_current_level_index):
		_current_level_index += 1
		_highest_unlocked = maxi(_highest_unlocked, _current_level_index)
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
		_start_level()
		_camera_rig.reset_view()
	else:
		_current_level_index = 0
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
		_start_level()
		_camera_rig.reset_view()


func _on_reset_camera() -> void:
	_camera_rig.reset_view()


func _on_performance_debug_toggled(enabled: bool) -> void:
	if not OS.is_debug_build():
		return
	_performance_debug_enabled = enabled


func _on_hint_pressed() -> void:
	if _hud != null and _hud.is_complete_visible():
		return
	if SCORING_SCRIPT.hints_left(_hints_used) <= 0:
		return
	# The tutorial's automatic first hint calls _show_hint() directly and is free.
	if _show_hint():
		_hints_used += 1
		_hud.set_hints_left(SCORING_SCRIPT.hints_left(_hints_used))


## Returns true when a cube was highlighted.
func _show_hint() -> bool:
	var cell := _board.show_hint()
	if cell != PuzzleGrid.NO_BLOCKER:
		if _hud != null:
			_hud.show_hint_feedback(
				_board.direction_name_for_cell(cell),
				_board.arrow_face_name_for_cell(cell) if _is_multiface_demo else ""
			)
		if _audio != null:
			_audio.play_hint()
		return true
	if _hud != null:
		_hud.show_no_hint_feedback()
	return false


func _on_level_select_pressed() -> void:
	_hud.show_level_select(_highest_unlocked, _current_level_index)


func _on_level_selected(level_index: int) -> void:
	_is_daily_challenge = false
	_is_multiface_demo = false
	if level_index < 0 or level_index > _highest_unlocked:
		return
	_current_level_index = level_index
	SaveManager.save_progress(_current_level_index, _highest_unlocked)
	_start_level()
	_camera_rig.reset_view()


func _on_sound_toggled() -> void:
	if _audio != null:
		_audio.sound_enabled = not _audio.sound_enabled
		SaveManager.save_setting(SaveManager.KEY_SOUND, _audio.sound_enabled)
		_hud.update_sound_label(_audio.sound_enabled)


func _on_haptics_toggled() -> void:
	if _audio != null:
		_audio.haptics_enabled = not _audio.haptics_enabled
		SaveManager.save_setting(SaveManager.KEY_HAPTICS, _audio.haptics_enabled)
		_hud.update_haptics_label(_audio.haptics_enabled)


func _on_reduced_motion_toggled() -> void:
	_board.reduced_motion_enabled = not _board.reduced_motion_enabled
	_camera_rig.reduced_motion_enabled = _board.reduced_motion_enabled
	SaveManager.save_setting(SaveManager.KEY_REDUCED_MOTION, _board.reduced_motion_enabled)
	_hud.update_reduced_motion_label(_board.reduced_motion_enabled)


func _on_volume_pressed() -> void:
	if _audio == null:
		return
	var next: float = VOLUME_STEPS[0]
	for step in VOLUME_STEPS:
		if step > _audio.master_volume + 0.001:
			next = step
			break
	_audio.master_volume = next
	SaveManager.save_master_volume(next)
	_hud.update_volume_label(int(round(next * 100.0)))


func _on_leave_confirmed() -> void:
	_hud.hide_leave_confirm()
	_on_home_menu_pressed()


func _on_accessibility_pressed() -> void:
	var progress := SaveManager.load_progress()
	_hud.show_accessibility(
		bool(progress.get("high_contrast_palette_enabled", false)),
		bool(progress.get("large_text_enabled", false))
	)


func _on_high_contrast_palette_toggled(enabled: bool) -> void:
	_board.set_high_contrast_palette_enabled(enabled)
	SaveManager.save_setting(SaveManager.KEY_HIGH_CONTRAST_PALETTE, enabled)


func _on_large_text_toggled(enabled: bool) -> void:
	_hud.set_large_text_enabled(enabled)
	SaveManager.save_setting(SaveManager.KEY_LARGE_TEXT, enabled)


func _on_tutorial_completed() -> void:
	SaveManager.save_setting(SaveManager.KEY_TUTORIAL_COMPLETED, true)
	# Teach by doing: the first campaign move after the tutorial highlights a
	# cube that can actually leave instead of leaving the player to guess.
	if not _is_daily_challenge and not _is_multiface_demo and _current_level_index == 0:
		_show_hint()


func _on_tutorial_replay_pressed() -> void:
	_hud.show_tutorial(_is_multiface_demo)


func _on_multi_face_tutorial_completed() -> void:
	_multiface_tutorial_seen = true


func _on_multi_face_mode_pressed() -> void:
	if _is_multiface_demo:
		_return_to_campaign()
		return
	_hud.show_multi_face_picker()


func _on_arrow_hunt_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/arrow_hunt.tscn")


func _on_home_menu_pressed() -> void:
	if not _is_daily_challenge and not _is_multiface_demo:
		SaveManager.save_progress(_current_level_index, _highest_unlocked)
	get_tree().change_scene_to_file("res://scenes/home_menu.tscn")


func _return_to_campaign() -> void:
	_is_multiface_demo = false
	_is_daily_challenge = false
	_start_level()
	_camera_rig.reset_view()


func _on_multi_face_demo_selected(demo_index: int) -> void:
	if demo_index < 0 or demo_index >= MultiFaceDemoCatalog.get_demo_count():
		return
	_is_daily_challenge = false
	_is_multiface_demo = true
	_active_demo_index = demo_index
	_start_level()
	_camera_rig.reset_view()
	if not _multiface_tutorial_seen:
		_hud.show_tutorial(true)


func _on_daily_share_pressed() -> void:
	if not SaveManager.is_daily_complete_today():
		_hud.show_share_feedback(false)
		return
	var date_key := PlayerRecords.current_date_key()
	var daily_index := SaveManager.daily_challenge_level(_highest_unlocked)
	var streak := int(SaveManager.load_progress().get("daily_streak", 0))
	var share_text := PlayerRecords.daily_share_text(date_key, daily_index + 1, streak)
	DisplayServer.clipboard_set(share_text)
	_hud.show_share_feedback(true)


func _on_tap_requested(screen_position: Vector2) -> void:
	var cell: Variant = _cell_at_screen(screen_position)
	if cell == null:
		_hud.show_missed_tap_feedback()
		return
	_attempt_cell(cell)


func _attempt_cell(cell: Vector3i) -> void:
	_clear_hover()
	var result := _board.request_remove(cell)
	if result == PuzzleGrid.RemovalResult.BLOCKED:
		_blocked_cube_taps += 1
		_hud.set_counts(_board.remaining_count(), _board.total_count(), _blocked_cube_taps)
		_hud.show_blocked_feedback(_board.direction_name_for_cell(cell))
		if _audio != null:
			_audio.play_blocked()


func _on_accessible_clear_move_pressed() -> void:
	var free_cubes := _board.get_free_cubes()
	if free_cubes.is_empty():
		_hud.show_no_hint_feedback()
		return
	_attempt_cell(free_cubes[0].cell)


func _on_hover_requested(screen_position: Vector2) -> void:
	var cell: Variant = _cell_at_screen(screen_position)

	if cell == null:
		_clear_hover()
		return
	if _has_hover and _hovered_cell == cell:
		return

	_clear_hover()
	_hovered_cell = cell
	_has_hover = true
	var view := _board.view_at(cell)
	if view != null:
		view.set_hovered(true)


func _on_cube_removed(cell: Vector3i, remaining: int) -> void:
	if _audio != null:
		_audio.play_remove(_removal_combo.register_removal(Time.get_ticks_msec()))
	_hud.set_counts(remaining, _board.total_count(), _blocked_cube_taps)
	if _has_hover and _hovered_cell == cell:
		_clear_hover()


func _on_journal_pressed() -> void:
	var daily_index := SaveManager.daily_challenge_level(_highest_unlocked)
	var stats := SaveManager.player_stats()
	var completed_today := SaveManager.is_daily_complete_today()
	_hud.show_journal(daily_index, stats, completed_today)


func _on_daily_play_pressed() -> void:
	_daily_date = PlayerRecords.current_date_key()
	_daily_level_index = SaveManager.daily_challenge_level(_highest_unlocked)
	_is_daily_challenge = true
	_is_multiface_demo = false
	_start_level()
	_camera_rig.reset_view()


func _exit_daily_challenge() -> void:
	_is_daily_challenge = false
	_start_level()
	_camera_rig.reset_view()


func _on_board_cleared() -> void:
	_camera_rig.play_completion_nudge()
	if _is_multiface_demo:
		if _audio != null:
			_audio.play_complete()
		_hud.show_complete(
			true,
			_active_demo_index + 1 < MultiFaceDemoCatalog.get_demo_count(),
			false,
			false,
			[],
			-1,
			_blocked_cube_taps,
			true
		)
		return
	var newly_unlocked: Array[String] = []
	var has_next := false
	var chapter_complete := false
	var cleared_level := _current_level_index
	if _is_daily_challenge:
		newly_unlocked = SaveManager.record_completion(_daily_level_index, _board.total_count(), true, _daily_date)
	else:
		has_next = LevelCatalog.has_next_level(_current_level_index)
		if has_next:
			_highest_unlocked = maxi(_highest_unlocked, _current_level_index + 1)
			SaveManager.save_progress(_current_level_index + 1, _highest_unlocked)
		else:
			SaveManager.save_progress(_current_level_index, _highest_unlocked)
		newly_unlocked = SaveManager.record_completion(cleared_level, _board.total_count())
		chapter_complete = (_current_level_index + 1) % LevelCatalog.LEVELS_PER_CHAPTER == 0

	if _audio != null:
		_audio.play_complete()

	var mastery_stars: int = MASTERY_RATING_SCRIPT.stars(_blocked_cube_taps)
	_hud.show_complete(
		true,
		has_next,
		chapter_complete,
		_is_daily_challenge,
		newly_unlocked,
		mastery_stars,
		_blocked_cube_taps
	)


func _clear_hover() -> void:
	if _has_hover:
		var view := _board.view_at(_hovered_cell)
		if view != null:
			view.set_hovered(false)
	_has_hover = false


## Grid cell under a screen position, or null. Raycast is against cube colliders
## only; the rule decision is still made by PuzzleGrid afterwards.
func _cell_at_screen(screen_position: Vector2) -> Variant:
	var camera := _camera_rig.get_camera()
	if camera == null:
		return null

	var origin := camera.project_ray_origin(screen_position)
	var target := origin + camera.project_ray_normal(screen_position) * RAY_LENGTH
	var query := PhysicsRayQueryParameters3D.create(origin, target, CUBE_COLLISION_LAYER)
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null

	var collider := hit.get("collider") as Node
	if collider == null:
		return null
	var owner_view := collider.get_parent()
	if not (owner_view is CubeView):
		return null
	return (owner_view as CubeView).cell()
