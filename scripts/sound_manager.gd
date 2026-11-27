class_name SoundManager
extends Node
## Procedurally generated sounds — no audio files needed.
## Footstep (short noise burst), engine loop (low saw wave), chime (sine notes).

const MIX_RATE := 22050

var engine_stream: AudioStreamWAV
var footstep_stream: AudioStreamWAV
var chime_stream: AudioStreamWAV
var pickup_stream: AudioStreamWAV

var _step_player: AudioStreamPlayer
var _chime_player: AudioStreamPlayer
var _fx_player: AudioStreamPlayer
var _siren_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer # v6 rain ambience
var gunshot_stream: AudioStreamWAV
var siren_stream: AudioStreamWAV
var horn_stream: AudioStreamWAV
var splash_stream: AudioStreamWAV
var wave_stream: AudioStreamWAV
var bird_stream: AudioStreamWAV


func _ready() -> void:
	engine_stream = _make_loop_saw(0.5, 55.0)
	footstep_stream = _make_noise_burst(0.09, 0.5)
	chime_stream = _make_chime()
	pickup_stream = _make_tone(0.25, 880.0)
	_step_player = AudioStreamPlayer.new()
	_step_player.stream = footstep_stream
	_step_player.volume_db = -12.0
	add_child(_step_player)
	_chime_player = AudioStreamPlayer.new()
	_chime_player.stream = chime_stream
	_chime_player.volume_db = -8.0
	add_child(_chime_player)
	gunshot_stream = _make_gunshot()
	horn_stream = _make_tone(0.45, 220.0)
	splash_stream = _make_noise_burst(0.35, 0.6)
	wave_stream = _make_wave_loop()
	bird_stream = _make_bird()
	siren_stream = _make_siren()
	_fx_player = AudioStreamPlayer.new()
	_fx_player.volume_db = -8.0
	add_child(_fx_player)
	_siren_player = AudioStreamPlayer.new()
	_siren_player.stream = siren_stream
	_siren_player.volume_db = -14.0
	add_child(_siren_player)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.stream = wave_stream
	_rain_player.volume_db = -22.0
	add_child(_rain_player)


func play_footstep() -> void:
	_step_player.pitch_scale = randf_range(0.9, 1.15)
	_step_player.play()


## v6: footsteps sound different per surface.
func play_footstep_surface(surface: String) -> void:
	match surface:
		"grass":
			_step_player.pitch_scale = randf_range(0.6, 0.75)
		"sand":
			_step_player.pitch_scale = randf_range(0.45, 0.6)
		"snow":
			_step_player.pitch_scale = randf_range(1.25, 1.45)
		_:
			_step_player.pitch_scale = randf_range(0.9, 1.15)
	_step_player.play()


## v6: spatial (3D, distance-attenuated) one-shot sound at a position.
func play_spatial(stream_name: String, pos: Vector3) -> void:
	var stream: AudioStreamWAV = null
	match stream_name:
		"horn":
			stream = horn_stream
		"gunshot":
			stream = gunshot_stream
		"bird":
			stream = bird_stream
		"splash":
			stream = splash_stream
		_:
			return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.position = pos
	p.unit_size = 12.0
	p.max_distance = 120.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## v6: rain ambience loop (wave noise at low volume).
func set_rain_ambient(on: bool) -> void:
	if on and not _rain_player.playing:
		_rain_player.play()
	elif not on and _rain_player.playing:
		_rain_player.stop()


func play_wind() -> void:
	_fx_player.stream = wave_stream
	_fx_player.pitch_scale = 0.5
	_fx_player.volume_db = -20.0
	_fx_player.play()


func play_chime() -> void:
	_chime_player.play()


func play_gunshot() -> void:
	_fx_player.stream = gunshot_stream
	_fx_player.pitch_scale = randf_range(0.95, 1.05)
	_fx_player.play()


func play_reload() -> void:
	# Two short metallic clicks (procedural noise bursts).
	_fx_player.stream = _make_noise_burst(0.07, 0.5)
	_fx_player.pitch_scale = 1.6
	_fx_player.play()


func play_empty_click() -> void:
	_fx_player.stream = _make_tone(0.05, 1200.0)
	_fx_player.pitch_scale = 1.0
	_fx_player.play()


func play_horn() -> void:
	_fx_player.stream = horn_stream
	_fx_player.play()


func play_splash() -> void:
	_fx_player.stream = splash_stream
	_fx_player.play()


func play_bird() -> void:
	_fx_player.stream = bird_stream
	_fx_player.pitch_scale = randf_range(0.9, 1.2)
	_fx_player.play()


func play_wave() -> void:
	_fx_player.stream = wave_stream
	_fx_player.volume_db = -18.0
	_fx_player.play()


func set_siren(on: bool) -> void:
	if on and not _siren_player.playing:
		_siren_player.play()
	elif not on and _siren_player.playing:
		_siren_player.stop()


func _samples_to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		var s := int(v * 32767.0)
		data.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _make_noise_burst(duration: float, volume: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var env := 1.0 - float(i) / float(n)
		samples[i] = (randf() * 2.0 - 1.0) * env * env * volume
	return _samples_to_wav(samples)


func _make_loop_saw(duration: float, freq: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		phase += freq / MIX_RATE
		var saw := 2.0 * fmod(phase, 1.0) - 1.0
		var s := saw * 0.35 + sin(TAU * phase * 2.0) * 0.2
		# Fade the loop edges so it tiles cleanly.
		var edge := minf(float(i), float(n - i)) / (MIX_RATE * 0.01)
		samples[i] = s * clampf(edge, 0.0, 1.0) * 0.5
	return _samples_to_wav(samples, true)


func _make_chime() -> AudioStreamWAV:
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var note_len := int(MIX_RATE * 0.16)
	var samples := PackedFloat32Array()
	samples.resize(note_len * notes.size())
	for ni in range(notes.size()):
		for i in range(note_len):
			var env := 1.0 - float(i) / float(note_len)
			samples[ni * note_len + i] = sin(TAU * notes[ni] * float(i) / MIX_RATE) * env * 0.5
	return _samples_to_wav(samples)


func _make_gunshot() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.18)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var env := exp(-float(i) / (MIX_RATE * 0.03))
		samples[i] = (randf() * 2.0 - 1.0) * env * 0.9 + sin(TAU * 90.0 * float(i) / MIX_RATE) * env * 0.4
	return _samples_to_wav(samples)


func _make_siren() -> AudioStreamWAV:
	var n := int(MIX_RATE * 1.6)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var ph := float(i) / float(n)
		var freq := 720.0 if fmod(ph * 4.0, 2.0) < 1.0 else 960.0
		var env := minf(float(i), float(n - i)) / (MIX_RATE * 0.05)
		samples[i] = sin(TAU * freq * float(i) / MIX_RATE) * clampf(env, 0.0, 1.0) * 0.35
	return _samples_to_wav(samples, true)


func _make_wave_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * 2.0)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var last := 0.0
	for i in range(n):
		var w := randf() * 2.0 - 1.0
		last = last * 0.92 + w * 0.08
		var swell := 0.6 + 0.4 * sin(TAU * float(i) / float(n))
		samples[i] = last * 2.2 * swell
	return _samples_to_wav(samples, true)


func _make_bird() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.5)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var env := sin(PI * float(i) / float(n))
		var f := 2400.0 + 800.0 * sin(TAU * 6.0 * float(i) / float(n))
		samples[i] = sin(TAU * f * float(i) / MIX_RATE) * env * 0.18
	return _samples_to_wav(samples)


func _make_tone(duration: float, freq: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var env := 1.0 - float(i) / float(n)
		samples[i] = sin(TAU * freq * float(i) / MIX_RATE) * env * 0.5
	return _samples_to_wav(samples)
