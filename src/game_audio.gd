extends Node

const BUSES := {"player_steps": "PlayerSteps", "zombie_steps": "ZombieSteps", "hits": "Impacts", "music": "Music"}
# Each stroke pair in handsaw_loop.wav changes direction at 54% of its duration.
const SAW_STROKE_BOUNDARIES := [0.0, 0.82, 1.58, 2.37, 3.22, 4.02, 4.85]
const SAW_TURN_PHASE := 0.54
var SAMPLE_RATE := GameData.integer("audio.sample_rate")
var UI_SOUNDS: Dictionary = GameData.read("audio.ui_sounds")
var EFFECTS: Dictionary = GameData.read("audio.effects")
var PLAYLIST: Array = GameData.read("audio.playlist")
var FADE_SECONDS := GameData.number("audio.crossfade")
var MUSIC_GAIN := GameData.number("audio.music_gain")
var audible_distance := GameData.number("audio.distance")
var attenuation := GameData.number("audio.attenuation")

var _players := {}
var _streams := {}
var _voices: Array[AudioStreamPlayer2D] = []
var _vocal_voices: Array[AudioStreamPlayer2D] = []
var _moan_gain := GameData.number("audio.zombie_moan_gain")
var _growl_gain := GameData.number("audio.zombie_growl_gain")
var _local_steps: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _tracks: Array[AudioStream] = []
var _cloth_tear := AudioStreamPlayer.new()
var _hand_work := AudioStreamPlayer.new()
var _current_work := ""
var _tree_chop := AudioStreamPlayer.new()
var _cooking := AudioStreamPlayer.new()
var _saw := AudioStreamPlayer.new()
var _rain := AudioStreamPlayer.new()
var _thunder := AudioStreamPlayer.new()
var _last_thunder := -1
var _saw_output_latency := 0.0
var _listener: AudioListener2D
var _music_slot := 0
var _track_index := -1
var _fade: Tween
var _headless := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_rng.randomize()
	for bus in BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for sound in UI_SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = _make_sound(UI_SOUNDS[sound])
		add_child(player)
		_players[sound] = player
	for sound in EFFECTS:
		var samples: Array[AudioStream] = []
		for filename in EFFECTS[sound]:
			var sample := _load_clip(filename)
			if sample != null:
				samples.append(sample)
		_streams[sound] = samples
	for filename in PLAYLIST:
		var track := _load_clip(filename)
		if track != null:
			_tracks.append(track)
	_listener = AudioListener2D.new()
	add_child(_listener)
	_listener.make_current()
	_cloth_tear.volume_db = -6.0
	add_child(_cloth_tear)
	_hand_work.volume_db = -11.0
	add_child(_hand_work)
	_tree_chop.volume_db = -5.0
	add_child(_tree_chop)
	_saw.volume_db = -7.0
	add_child(_saw)
	add_child(_cooking)
	add_child(_rain)
	add_child(_thunder)
	_voices = _make_spatial_voices(GameData.integer("audio.spatial_voices"))
	_vocal_voices = _make_spatial_voices(GameData.integer("audio.zombie_voices"))
	for i in range(GameData.integer("audio.player_voices")):
		var step := AudioStreamPlayer.new()
		step.bus = BUSES.player_steps
		add_child(step)
		_local_steps.append(step)
	for i in range(2):
		var music := AudioStreamPlayer.new()
		music.bus = BUSES.music
		add_child(music)
		_music.append(music)
	set_process(not _headless and not _tracks.is_empty())


func _make_spatial_voices(count: int) -> Array[AudioStreamPlayer2D]:
	var voices: Array[AudioStreamPlayer2D] = []
	for i in range(count):
		var voice := AudioStreamPlayer2D.new()
		voice.max_distance = audible_distance
		voice.attenuation = attenuation
		add_child(voice)
		voices.append(voice)
	return voices


func _load_clip(filename: String) -> AudioStream:
	if filename != filename.get_file() or filename.get_extension().to_lower() not in ["ogg", "mp3", "wav"]:
		push_warning("Invalid audio filename: %s" % filename)
		return null
	if not OS.has_feature("external_audio"):
		return load("res://audio/" + filename) as AudioStream

	var directory := OS.get_executable_path().get_base_dir().path_join("audio")
	var path := directory.path_join(filename)
	var stream: AudioStream
	if FileAccess.file_exists(path):
		match filename.get_extension().to_lower():
			"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
			"mp3": stream = AudioStreamMP3.load_from_file(path)
			"wav": stream = AudioStreamWAV.load_from_file(path)
	if stream == null:
		push_warning("Could not load audio: %s" % path)
	return stream


func set_mix(settings: Dictionary) -> void:
	_set_bus_volume("Master", settings.volume)
	for key in BUSES:
		_set_bus_volume(BUSES[key], settings[key])


func _set_bus_volume(name: String, value: int) -> void:
	var bus := AudioServer.get_bus_index(name)
	AudioServer.set_bus_mute(bus, value == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, value / 100.0)))


func set_listener(position: Vector2) -> void:
	_listener.global_position = position


func set_weather(rain: float, sheltered: bool, lightning: int) -> void:
	if _headless:
		return
	if rain <= 0.01:
		if _rain.playing:
			_rain.stop()
	else:
		_rain.volume_db = linear_to_db(rain) - (23.0 if sheltered else 12.0)
		if not _rain.playing:
			_play_loop(_rain, "weather_rain")
	if lightning == -1 or lightning == _last_thunder:
		return
	_last_thunder = lightning
	var clip := _sample("weather_thunder")
	if clip != null:
		_thunder.stream = clip
		_thunder.volume_db = -18.0 if sheltered else -9.0
		_thunder.play()


func stop_weather() -> void:
	_rain.stop()
	_thunder.stop()


func play(sound: String) -> void:
	if not _headless:
		_players[sound].play()


func play_step(zombie: bool, position: Vector2, running := false) -> void:
	if _headless:
		return
	if zombie:
		play_at("zombie_step", position, BUSES.zombie_steps, _rng.randf_range(0.74, 0.89), -5.0)
		return
	var clip := _sample("player_step")
	if clip == null:
		return
	for step in _local_steps:
		if not step.playing:
			step.stream = clip
			step.pitch_scale = _rng.randf_range(0.92, 1.08)
			step.volume_db = -3.0 if running else -7.0
			step.play()
			return


func play_at(sound: String, position: Vector2, bus := "Impacts", pitch := 1.0, gain := -4.0) -> void:
	_play_spatial(_voices, sound, position, bus, pitch, gain)


func hand_work(sound: String) -> void:
	if sound == _current_work:
		return
	_current_work = sound
	_hand_work.stop()
	_hand_work.stream = null
	if not sound.is_empty():
		_play_loop(_hand_work, sound)


func start_cloth_tear() -> void:
	_play_loop(_cloth_tear, "cloth_tear")


func _play_loop(player: AudioStreamPlayer, sound: String) -> void:
	if _headless:
		return
	var clip := _sample(sound)
	if clip == null:
		return
	# Keep the source sample unchanged for any other use of the effect.
	var loop := clip.duplicate() as AudioStream
	if loop is AudioStreamWAV:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	elif loop is AudioStreamMP3 or loop is AudioStreamOggVorbis:
		loop.loop = true
	player.stream = loop
	player.play()


func stop_cloth_tear() -> void:
	_cloth_tear.stop()
	_cloth_tear.stream = null


func play_tree_chop() -> void:
	if _headless:
		return
	var clip := _sample("wood_hit")
	if clip != null:
		_tree_chop.stream = clip
		_tree_chop.play()


func stop_tree_chop() -> void:
	_tree_chop.stop()
	_tree_chop.stream = null


func set_cooking_sound(sound: String) -> void:
	_cooking.stop()
	_cooking.stream = null
	if not sound.is_empty():
		_cooking.volume_db = -3.0 if sound == "cook_knife" else -1.0
		_play_loop(_cooking, sound)


func knife_stroke(elapsed: float) -> float:
	# The trimmed recording has seven cuts, centred in half-second intervals.
	if _cooking.playing:
		elapsed = maxf(0.0, _cooking.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())
	return pow(0.5 - 0.5 * cos(elapsed * TAU * 2.0), 2.0)


func start_saw() -> void:
	_play_loop(_saw, "handsaw")
	if _saw.playing:
		_saw_output_latency = AudioServer.get_output_latency()


func stop_saw() -> void:
	_saw.stop()
	_saw.stream = null


func saw_stroke_position(elapsed: float) -> float:
	var loop_length: float = SAW_STROKE_BOUNDARIES.back()
	if _saw.playing and _saw.stream.get_length() > 0.0:
		var audible_position := _saw.get_playback_position() + AudioServer.get_time_since_last_mix() - _saw_output_latency
		if audible_position < 0.0 and elapsed < _saw_output_latency:
			return 0.0
		elapsed = audible_position * loop_length / _saw.stream.get_length()
	var position := fposmod(elapsed, loop_length)
	for i in range(1, SAW_STROKE_BOUNDARIES.size()):
		if position < SAW_STROKE_BOUNDARIES[i]:
			var phase := inverse_lerp(SAW_STROKE_BOUNDARIES[i - 1], SAW_STROKE_BOUNDARIES[i], position)
			return smoothstep(0.0, SAW_TURN_PHASE, phase) - smoothstep(SAW_TURN_PHASE, 1.0, phase)
	return 0.0


func play_zombie_voice(position: Vector2, pursuing: bool) -> void:
	var sound := "zombie_growl" if pursuing else "zombie_moan"
	var gain := _growl_gain if pursuing else _moan_gain
	_play_spatial(_vocal_voices, sound, position, "Master", _rng.randf_range(0.93, 1.07), gain)


func _play_spatial(voices: Array[AudioStreamPlayer2D], sound: String, position: Vector2, bus: String, pitch: float, gain: float) -> void:
	if _headless or position.distance_squared_to(_listener.global_position) > audible_distance * audible_distance:
		return
	var clip := _sample(sound)
	if clip == null:
		return
	for voice in voices:
		if not voice.playing:
			voice.global_position = position
			voice.bus = bus
			voice.pitch_scale = pitch
			voice.volume_db = gain
			voice.stream = clip
			voice.play()
			return


func _sample(sound: String) -> AudioStream:
	var choices: Array = _streams[sound]
	return null if choices.is_empty() else choices[_rng.randi_range(0, choices.size() - 1)]


func _process(_delta: float) -> void:
	var current := _music[_music_slot]
	if _fade != null:
		return
	if not current.playing:
		_next_track(false)
	elif current.stream.get_length() - current.get_playback_position() <= FADE_SECONDS:
		_next_track(true)


func _next_track(crossfade: bool) -> void:
	var outgoing := _music[_music_slot]
	if crossfade:
		_music_slot = 1 - _music_slot
	_track_index = (_track_index + 1) % _tracks.size()
	var incoming := _music[_music_slot]
	incoming.stream = _tracks[_track_index]
	incoming.volume_db = -40.0 if crossfade else MUSIC_GAIN
	incoming.play()
	if crossfade:
		_fade = create_tween().set_parallel(true)
		_fade.tween_property(outgoing, "volume_db", -40.0, FADE_SECONDS)
		_fade.tween_property(incoming, "volume_db", MUSIC_GAIN, FADE_SECONDS)
		_fade.finished.connect(func():
			outgoing.stop()
			_fade = null
		)


func _exit_tree() -> void:
	if _fade != null:
		_fade.kill()
	for player in _players.values():
		player.stop()
	for player in _voices:
		player.stop()
	for player in _vocal_voices:
		player.stop()
	for player in _local_steps:
		player.stop()
	for player in _music:
		player.stop()


func _make_sound(recipe: Array) -> AudioStreamWAV:
	var samples := ceili(clampf(float(recipe[2]), 0.02, 8.0) * SAMPLE_RATE)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 3472
	var phase := 0.0
	for i in range(samples):
		var progress := float(i) / samples
		phase += TAU * lerpf(recipe[0], recipe[1], progress) / SAMPLE_RATE
		var signal_value := lerpf(sin(phase), noise.randf_range(-1.0, 1.0), recipe[4])
		var envelope := minf(1.0, i / 38.0) * pow(1.0 - progress, 2.0)
		bytes.encode_s16(i * 2, roundi(signal_value * envelope * recipe[3] * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = bytes
	return stream
