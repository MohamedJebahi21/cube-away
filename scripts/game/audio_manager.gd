class_name AudioManager
extends Node
## Lightweight procedural audio & haptic feedback generator.
##
## Generates clean procedural audio cues without external binary assets,
## providing immediate tactile feedback for removals, blocked taps, and completions.
## Silently degrades if sound is disabled or running in headless/mock environments.

signal sound_toggled(enabled: bool)
signal haptics_toggled(enabled: bool)

var sound_enabled := true:
	set(value):
		sound_enabled = value
		if not sound_enabled:
			stop_all()
var haptics_enabled := true

## 0..1, applied to the Master bus. Saved by SaveManager.
var master_volume := 0.8:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		_apply_master_volume()

var _player_remove: AudioStreamPlayer = null
var _player_blocked: AudioStreamPlayer = null
var _player_complete: AudioStreamPlayer = null
var _player_hint: AudioStreamPlayer = null

var _blocked_haptic_active := false


func _ready() -> void:
	_apply_master_volume()
	_player_remove = AudioStreamPlayer.new()
	_player_remove.name = "PlayerRemove"
	_player_remove.max_polyphony = 4
	_player_remove.stream = _audio_stream_for("remove", func() -> AudioStream: return _create_marimba_pcm(659.25, 0.14, 0.28))
	add_child(_player_remove)

	_player_blocked = AudioStreamPlayer.new()
	_player_blocked.name = "PlayerBlocked"
	_player_blocked.max_polyphony = 4
	_player_blocked.stream = _audio_stream_for("blocked", func() -> AudioStream: return _create_thud_pcm(0.09, 0.32))
	add_child(_player_blocked)

	_player_complete = AudioStreamPlayer.new()
	_player_complete.name = "PlayerComplete"
	_player_complete.stream = _audio_stream_for("complete", func() -> AudioStream: return _create_fanfare_pcm())
	add_child(_player_complete)

	_player_hint = AudioStreamPlayer.new()
	_player_hint.name = "PlayerHint"
	_player_hint.stream = _audio_stream_for("hint", func() -> AudioStream: return _create_hint_pcm())
	add_child(_player_hint)


## A backgrounded app must not keep playing cues over a call or another app.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		stop_all()


func _apply_master_volume() -> void:
	if AudioServer.get_bus_count() == 0:
		return
	# -60 dB is effectively silent; linear_to_db(0) would be -inf.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.001)))


func stop_all() -> void:
	if _player_remove != null:
		_player_remove.stop()
	if _player_blocked != null:
		_player_blocked.stop()
	if _player_complete != null:
		_player_complete.stop()
	if _player_hint != null:
		_player_hint.stop()


func play_remove(combo_step: int = 0) -> void:
	if sound_enabled and _player_remove != null:
		_player_remove.pitch_scale = clampf(1.0 + float(maxi(0, combo_step)) * 0.06, 1.0, 1.3)
		_player_remove.play()

	if haptics_enabled and OS.has_feature("mobile"):
		# Crisp, snappy micro-pulse for clean tactile click
		Input.vibrate_handheld(18)


func play_blocked() -> void:
	if sound_enabled and _player_blocked != null:
		_player_blocked.play()
	if haptics_enabled and OS.has_feature("mobile"):
		_vibrate_blocked_pattern()


func play_complete() -> void:
	if sound_enabled and _player_complete != null:
		_player_complete.play()
	if haptics_enabled and OS.has_feature("mobile"):
		_vibrate_complete_pattern()


func play_hint() -> void:
	if sound_enabled and _player_hint != null:
		_player_hint.play()
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(24)


func _vibrate_blocked_pattern() -> void:
	if _blocked_haptic_active:
		return
	_blocked_haptic_active = true
	# Informative double-tap: quick first click, brief gap, second alert pulse
	Input.vibrate_handheld(14)
	var tree := get_tree()
	if tree != null:
		await tree.create_timer(0.045).timeout
		if haptics_enabled and OS.has_feature("mobile"):
			Input.vibrate_handheld(22)
	_blocked_haptic_active = false


func _vibrate_complete_pattern() -> void:
	# Celebratory multi-pulse cadence
	Input.vibrate_handheld(22)
	var tree := get_tree()
	if tree != null:
		await tree.create_timer(0.06).timeout
		if haptics_enabled and OS.has_feature("mobile"):
			Input.vibrate_handheld(25)
			await tree.create_timer(0.06).timeout
			if haptics_enabled and OS.has_feature("mobile"):
				Input.vibrate_handheld(55)


## Streams shared by every AudioManager; synthesis runs at most once per cue.
static var _stream_cache: Dictionary = {}


## Returns the recorded cue when one ships, otherwise synthesizes the fallback.
## The fallback is a Callable so nothing is synthesized when a file exists, and
## the result is cached so scene reloads do not synthesize again.
func _audio_stream_for(cue_name: String, make_fallback: Callable) -> AudioStream:
	if _stream_cache.has(cue_name):
		return _stream_cache[cue_name] as AudioStream
	var stream: AudioStream = null
	for extension in ["ogg", "wav"]:
		var path := "res://assets/audio/%s.%s" % [cue_name, extension]
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			if stream != null:
				break
	if stream == null:
		stream = make_fallback.call() as AudioStream
	_stream_cache[cue_name] = stream
	return stream


## Procedurally synthesizes a warm marimba/chime tone with fundamental + subtle harmonics.
static func _create_marimba_pcm(frequency: float, duration_sec: float, peak_volume: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(duration_sec * float(sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var fade_samples := int(float(sample_rate) * 0.008) # 8ms smooth zero-crossing tail
	for i in sample_count:
		var t := float(i) / float(sample_rate)
		# Fast initial attack with warm exponential decay
		var env := exp(-t * (4.5 / duration_sec)) * peak_volume
		var remaining := sample_count - i
		if remaining < fade_samples:
			env *= float(remaining) / float(fade_samples)

		# Fundamental (76%) + 2nd harmonic (18%) + 3rd harmonic (6%) for organic timbre
		var wave := sin(TAU * frequency * t) * 0.76
		wave += sin(TAU * (frequency * 2.0) * t) * 0.18
		wave += sin(TAU * (frequency * 3.0) * t) * 0.06

		var sample_f := wave * env
		var sample_i := int(clampf(sample_f * 32767.0, -32768.0, 32767.0))
		var u_sample := sample_i if sample_i >= 0 else sample_i + 65536
		data[i * 2] = u_sample & 0xFF
		data[i * 2 + 1] = (u_sample >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


## Procedurally synthesizes a punchy low-frequency downward sweep for physical collision feedback.
static func _create_thud_pcm(duration_sec: float, peak_volume: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(duration_sec * float(sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var fade_samples := int(float(sample_rate) * 0.008)
	for i in sample_count:
		var t := float(i) / float(sample_rate)
		# Downward frequency slide from 220 Hz to 110 Hz for punchy tactile impact
		var current_freq := lerpf(220.0, 110.0, t / duration_sec)
		var env := exp(-t * 26.0) * peak_volume
		var remaining := sample_count - i
		if remaining < fade_samples:
			env *= float(remaining) / float(fade_samples)

		var wave := sin(TAU * current_freq * t) * 0.72 + sin(TAU * (current_freq * 2.0) * t) * 0.28
		var sample_f := wave * env
		var sample_i := int(clampf(sample_f * 32767.0, -32768.0, 32767.0))
		var u_sample := sample_i if sample_i >= 0 else sample_i + 65536
		data[i * 2] = u_sample & 0xFF
		data[i * 2 + 1] = (u_sample >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


## Procedurally synthesizes a 4-note ascending fanfare with harmonic warmth.
static func _create_fanfare_pcm() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration_sec := 0.48
	var sample_count := int(duration_sec * float(sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	# 4 ascending notes: 523.25 Hz (C5), 659.25 Hz (E5), 783.99 Hz (G5), 1046.50 Hz (C6)
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var note_duration := 0.12

	for i in sample_count:
		var t := float(i) / float(sample_rate)
		var note_idx := clampi(int(t / note_duration), 0, notes.size() - 1)
		var freq: float = notes[note_idx]
		var note_t := fmod(t, note_duration)

		var env := exp(-note_t * 7.5) * 0.30
		# Warm harmonics
		var wave := sin(TAU * freq * note_t) * 0.78 + sin(TAU * (freq * 2.0) * note_t) * 0.22

		var sample_f := wave * env
		var sample_i := int(clampf(sample_f * 32767.0, -32768.0, 32767.0))
		var u_sample := sample_i if sample_i >= 0 else sample_i + 65536
		data[i * 2] = u_sample & 0xFF
		data[i * 2 + 1] = (u_sample >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


## Procedurally synthesizes a pleasant 2-note ascending chime for hints.
static func _create_hint_pcm() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration_sec := 0.28
	var sample_count := int(duration_sec * float(sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var notes := [783.99, 1046.50]
	var note_duration := 0.14
	var fade_samples := int(float(sample_rate) * 0.008)

	for i in sample_count:
		var t := float(i) / float(sample_rate)
		var note_idx := clampi(int(t / note_duration), 0, notes.size() - 1)
		var freq: float = notes[note_idx]
		var note_t := fmod(t, note_duration)

		var env := exp(-note_t * 9.0) * 0.26
		var remaining := sample_count - i
		if remaining < fade_samples:
			env *= float(remaining) / float(fade_samples)

		var wave := sin(TAU * freq * note_t) * 0.82 + sin(TAU * (freq * 2.0) * note_t) * 0.18
		var sample_f := wave * env
		var sample_i := int(clampf(sample_f * 32767.0, -32768.0, 32767.0))
		var u_sample := sample_i if sample_i >= 0 else sample_i + 65536
		data[i * 2] = u_sample & 0xFF
		data[i * 2 + 1] = (u_sample >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream
