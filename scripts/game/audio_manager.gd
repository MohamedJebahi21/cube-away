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

var _player_remove: AudioStreamPlayer = null
var _player_blocked: AudioStreamPlayer = null
var _player_complete: AudioStreamPlayer = null


func _ready() -> void:
	_player_remove = AudioStreamPlayer.new()
	_player_remove.name = "PlayerRemove"
	_player_remove.max_polyphony = 4
	_player_remove.stream = _create_sine_pcm(880.0, 0.12, 0.25)
	add_child(_player_remove)

	_player_blocked = AudioStreamPlayer.new()
	_player_blocked.name = "PlayerBlocked"
	_player_blocked.max_polyphony = 4
	_player_blocked.stream = _create_sine_pcm(150.0, 0.10, 0.3)
	add_child(_player_blocked)

	_player_complete = AudioStreamPlayer.new()
	_player_complete.name = "PlayerComplete"
	_player_complete.stream = _create_fanfare_pcm()
	add_child(_player_complete)


func stop_all() -> void:
	if _player_remove != null:
		_player_remove.stop()
	if _player_blocked != null:
		_player_blocked.stop()
	if _player_complete != null:
		_player_complete.stop()


func play_remove() -> void:
	if sound_enabled and _player_remove != null:
		_player_remove.play()
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(25)


func play_blocked() -> void:
	if sound_enabled and _player_blocked != null:
		_player_blocked.play()
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(45)


func play_complete() -> void:
	if sound_enabled and _player_complete != null:
		_player_complete.play()
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(80)


## Procedurally synthesizes a 16-bit mono PCM sine wave with exponential decay.
static func _create_sine_pcm(frequency: float, duration_sec: float, peak_volume: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(duration_sec * float(sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var fade_samples := int(float(sample_rate) * 0.008) # 8ms smooth zero-crossing tail
	for i in sample_count:
		var t := float(i) / float(sample_rate)
		var env := exp(-t * (4.0 / duration_sec)) * peak_volume
		var remaining := sample_count - i
		if remaining < fade_samples:
			env *= float(remaining) / float(fade_samples)
		var sample_f := sin(TAU * frequency * t) * env
		var sample_i := int(clampf(sample_f * 32767.0, -32768.0, 32767.0))
		# 16-bit signed little-endian
		var u_sample := sample_i if sample_i >= 0 else sample_i + 65536
		data[i * 2] = u_sample & 0xFF
		data[i * 2 + 1] = (u_sample >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


static func _create_fanfare_pcm() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration_sec := 0.45
	var sample_count := int(duration_sec * float(sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	# 3 quick ascending tones: 523 Hz (C5), 659 Hz (E5), 784 Hz (G5)
	for i in sample_count:
		var t := float(i) / float(sample_rate)
		var note_idx := int(t / 0.15)
		var freq := 523.25
		if note_idx == 1:
			freq = 659.25
		elif note_idx >= 2:
			freq = 783.99
		var note_t := fmod(t, 0.15)
		var env := exp(-note_t * 8.0) * 0.28
		var sample_f := sin(TAU * freq * note_t) * env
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
