extends Node

const SAMPLE_RATE: int = 22050
const MUSIC_SECONDS: float = 4.0
const SETTINGS_PATH: String = "user://find_the_space_audio.cfg"

var music_volume: float = 0.35
var effects_volume: float = 0.75
var voice_enabled := true
var _last_music_volume: float = 0.35
var _last_effects_volume: float = 0.75
var _music_player: AudioStreamPlayer
var _effects_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _success_stream: AudioStreamWAV
var _miss_stream: AudioStreamWAV
var _tap_stream: AudioStreamWAV
var _ball_stream: AudioStreamWAV
var _goal_stream: AudioStreamWAV
var _whistle_stream: AudioStreamWAV
var _call_stream: AudioStreamWAV
var _hub_music_stream: AudioStreamWAV
var _match_music_stream: AudioStreamWAV
var _is_match_music := false
var _technique_player: AudioStreamPlayer
var _technique_streams: Dictionary = {}

func _ready() -> void:
	_load_settings()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	_hub_music_stream = _make_music(false)
	_match_music_stream = _make_music(true)
	_music_player.stream = _hub_music_stream
	add_child(_music_player)
	_effects_player = AudioStreamPlayer.new()
	_effects_player.bus = "Master"
	add_child(_effects_player)
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Master"
	_ambience_player.stream = _make_ambience()
	_ambience_player.volume_db = linear_to_db(maxf(effects_volume * 0.14, 0.0001))
	add_child(_ambience_player)
	_success_stream = _make_tone([659.25, 783.99, 987.77], 0.24, 0.18)
	_miss_stream = _make_tone([293.66, 246.94], 0.24, 0.13)
	_tap_stream = _make_tone([880.0], 0.055, 0.10)
	_ball_stream = _make_tone([130.81, 164.81], 0.12, 0.24)
	_goal_stream = _make_tone([523.25, 659.25, 783.99], 0.48, 0.17)
	_whistle_stream = _make_tone([1760.0, 2093.0], 0.28, 0.10)
	_call_stream = _make_tone([523.25, 659.25, 783.99], 0.18, 0.10)
	_apply_music_volume()
	_music_player.play()
	_ambience_player.play()
	_prepare_in_background()

## Synthesise every technique cue on a worker thread at startup, so the first
## technique of a match does not stall a frame (40-60 ms each on a PC, several
## times that on a phone), and ask the system for its voices once.
func _prepare_in_background() -> void:
	var wanted: Array[Dictionary] = []
	for technique: TechniqueData in GameCatalog.load_default().techniques:
		var cue := String(technique.sfx.get("cue", ""))
		if not cue.is_empty():
			wanted.append({"key": _cue_key(cue, float(technique.sfx.get("pitch", 1.0))), "cue": cue, "pitch": float(technique.sfx.get("pitch", 1.0))})
	WorkerThreadPool.add_task(func() -> void:
		for item: Dictionary in wanted:
			var stream := make_technique_cue(String(item["cue"]), float(item["pitch"]))
			_store_cue.call_deferred(String(item["key"]), stream))
	_voice_for.call_deferred("fr")
	_voice_for.call_deferred("nl")

func _store_cue(key: String, stream: AudioStreamWAV) -> void:
	if not _technique_streams.has(key):
		_technique_streams[key] = stream

static func _cue_key(cue: String, pitch: float) -> String:
	return "%s@%.2f" % [cue, pitch]

func _exit_tree() -> void:
	DisplayServer.tts_stop()
	stop_all()

func stop_all() -> void:
	for player in [_music_player, _effects_player, _ambience_player]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	if music_volume > 0.0:
		_last_music_volume = music_volume
	_apply_music_volume()
	_save_settings()
	if music_volume > 0.0 and not _music_player.playing:
		_music_player.play()

func set_effects_volume(value: float) -> void:
	effects_volume = clampf(value, 0.0, 1.0)
	if _ambience_player != null:
		_ambience_player.volume_db = linear_to_db(maxf(effects_volume * 0.14, 0.0001))
		_ambience_player.stream_paused = effects_volume <= 0.0
	if effects_volume > 0.0:
		_last_effects_volume = effects_volume
	_save_settings()

func create_quick_controls() -> HBoxContainer:
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 4)
	controls.add_child(_quick_toggle("♪", "Musique / Muziek", music_volume > 0.0, toggle_music))
	controls.add_child(_quick_toggle("SFX", "Effets sonores / Geluidseffecten", effects_volume > 0.0, toggle_effects))
	controls.add_child(_quick_toggle("VOX", "Voix / Stem", voice_enabled, toggle_voice))
	return controls

## Asked by the ✕ button of every match header; the main screen confirms,
## then goes back to the menu.
signal quit_requested

func create_match_header(title_text: String, player_text: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = "MatchHeader"
	section.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	section.add_child(row)
	var quit := _quick_toggle("✕", "Quitter / Verlaten", true, func() -> void: quit_requested.emit())
	quit.name = "QuitMatch"
	# Not a toggle: keep its cross (the shared toggle adds/removes a "×").
	quit.pressed.connect(func() -> void: quit.text = "✕")
	quit.add_theme_font_size_override("font_size", 20)
	var quit_style := MangaUi.panel_style(Color("#b03a2e"), 10, 2)
	quit_style.shadow_offset = Vector2(2.0, 3.0)
	quit.add_theme_stylebox_override("normal", quit_style)
	row.add_child(quit)
	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MangaUi.style_title(title, 24)
	row.add_child(title)
	row.add_child(create_quick_controls())
	var player := Label.new()
	player.text = player_text
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player.add_theme_font_size_override("font_size", 15)
	section.add_child(player)
	return section

## True when `point` lies on the match header of `screen` (title, ✕ and
## sound buttons): a tap there is for those buttons, never for the pitch.
func is_over_header(screen: Node, point: Vector2) -> bool:
	var header := screen.find_child("MatchHeader", true, false) as Control
	return header != null and header.is_visible_in_tree() and header.get_global_rect().grow(6.0).has_point(point)

func toggle_music() -> void:
	set_music_volume(_last_music_volume if music_volume <= 0.0 else 0.0)

func toggle_effects() -> void:
	set_effects_volume(_last_effects_volume if effects_volume <= 0.0 else 0.0)

func toggle_voice() -> void:
	voice_enabled = not voice_enabled
	if not voice_enabled:
		DisplayServer.tts_stop()
	_save_settings()

## System voice id per language ("" when the device has none).
var _voice_by_language: Dictionary = {}

func speak(text: String, language: String) -> void:
	if not voice_enabled or text.strip_edges().is_empty():
		return
	var voice := _voice_for("fr" if language == "fr" else "nl")
	if voice.is_empty():
		return
	# A new line replaces the one being read. On Windows, interrupting blocks
	# the game for about 300 ms, so there (development only) lines queue up.
	DisplayServer.tts_speak(text, voice, 100, 1.04, 0.94, 0, OS.has_feature("mobile"))

## System voice for "fr" or "nl" ("" when the device has none). Asking the
## system for its voices is slow, so it is done once per language.
func _voice_for(language_code: String) -> String:
	if not _voice_by_language.has(language_code):
		var regional_code := "fr_BE" if language_code == "fr" else "nl_BE"
		var voices := DisplayServer.tts_get_voices_for_language(regional_code)
		if voices.is_empty():
			voices = DisplayServer.tts_get_voices_for_language(language_code)
		_voice_by_language[language_code] = voices[0] if not voices.is_empty() else ""
	return String(_voice_by_language[language_code])

func _quick_toggle(caption: String, hint: String, enabled: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption if enabled else caption + " ×"
	button.tooltip_text = hint
	button.custom_minimum_size = Vector2(48.0, 48.0)
	button.add_theme_font_size_override("font_size", 14)
	var normal := MangaUi.panel_style(Color("#17334b"), 10, 2)
	normal.shadow_offset = Vector2(2.0, 3.0)
	normal.content_margin_left = 4.0
	normal.content_margin_right = 4.0
	normal.content_margin_top = 3.0
	normal.content_margin_bottom = 3.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#24506b")
	button.add_theme_stylebox_override("hover", hover)
	button.pressed.connect(func() -> void:
		action.call()
		button.text = caption if button.text.ends_with(" ×") else caption + " ×"
	)
	return button

func play_correct() -> void:
	_play_effect(_success_stream)

func play_miss() -> void:
	_play_effect(_miss_stream)

func play_tap() -> void:
	_play_effect(_tap_stream)

func play_ball() -> void:
	_play_effect(_ball_stream)

func play_goal() -> void:
	_play_effect(_goal_stream)

func play_whistle() -> void:
	_play_effect(_whistle_stream)

func play_call() -> void:
	_play_effect(_call_stream)

## Technique sound from techniques.json: {"cue": id, "pitch": factor}.
## Cues are synthesised once per (cue, pitch) and cached.
func play_technique(sfx: Dictionary) -> void:
	var cue := String(sfx.get("cue", ""))
	if cue.is_empty() or effects_volume <= 0.0:
		return
	var pitch := float(sfx.get("pitch", 1.0))
	var key := _cue_key(cue, pitch)
	if not _technique_streams.has(key):
		_technique_streams[key] = make_technique_cue(cue, pitch)
	if _technique_player == null:
		_technique_player = AudioStreamPlayer.new()
		_technique_player.bus = "Master"
		add_child(_technique_player)
	_technique_player.stream = _technique_streams[key]
	_technique_player.volume_db = linear_to_db(effects_volume)
	_technique_player.play()

## Technique cue ids the synthesiser knows (techniques.json "sfx.cue").
const TECHNIQUE_CUES: Array[String] = ["boom", "whoosh", "spin", "zap", "snap", "wall", "catch"]

## Synthesise one technique cue: a charge, then the impact. Original sounds
## made from sines and noise, so the game ships no third-party audio.
func make_technique_cue(cue: String, pitch: float = 1.0) -> AudioStreamWAV:
	var seconds := {"boom": 1.4, "whoosh": 0.9, "spin": 1.0, "zap": 0.8, "snap": 0.6, "wall": 0.9, "catch": 0.7}.get(cue, 0.8) as float
	var frames := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var random := RandomNumberGenerator.new()
	random.seed = hash(cue)
	var noise := 0.0
	var bright := 0.0
	# The impact lands after a short charge, like the strike of the animation.
	var hit := 0.35 * seconds
	for frame in range(frames):
		var time := float(frame) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		noise = lerpf(noise, white, 0.08)
		bright = lerpf(bright, white, 0.5)
		var charge := smoothstep(0.0, hit, time) * (1.0 - _step(hit, time))
		var after := maxf(time - hit, 0.0)
		var impact := _step(hit, time) * exp(-after * 5.0)
		var sample := 0.0
		match cue:
			"boom":
				var sweep := 140.0 * pitch * exp(-after * 3.0) + 38.0 * pitch
				sample = sin(TAU * sweep * after) * impact * 0.9 + bright * exp(-after * 40.0) * _step(hit, time) * 0.6
				sample += noise * charge * 0.5 + sin(TAU * (220.0 + 600.0 * time / hit) * pitch * time) * charge * 0.12
			"whoosh":
				var swell := sin(PI * clampf(time / seconds, 0.0, 1.0))
				sample = lerpf(noise, bright, swell) * swell * 0.7
			"spin":
				var swell := sin(PI * clampf(time / seconds, 0.0, 1.0))
				sample = noise * swell * (0.6 + 0.4 * sin(TAU * 14.0 * time)) * 0.8 + sin(TAU * 330.0 * pitch * time) * impact * 0.15
			"zap":
				var frequency := lerpf(1800.0, 300.0, clampf(after / 0.4, 0.0, 1.0)) * pitch
				sample = signf(sin(TAU * frequency * after)) * impact * 0.25 + bright * charge * 0.2
			"snap":
				sample = bright * exp(-after * 60.0) * _step(hit, time) * 0.8 + sin(TAU * 180.0 * pitch * after) * impact * 0.5 + noise * charge * 0.25
			"wall":
				sample = sin(TAU * 70.0 * pitch * after) * impact * 0.9 + bright * exp(-after * 25.0) * _step(hit, time) * 0.5 + noise * charge * 0.3
			"catch":
				sample = sin(TAU * 110.0 * pitch * after) * exp(-after * 14.0) * _step(hit, time) * 0.8 + bright * exp(-after * 50.0) * _step(hit, time) * 0.6 + noise * charge * 0.2
		var fade_out := 1.0 - smoothstep(seconds - 0.08, seconds, time)
		_write_sample(bytes, frame, clampf(sample * fade_out, -1.0, 1.0) * 0.8)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = bytes
	return stream

static func _step(edge: float, value: float) -> float:
	return 1.0 if value >= edge else 0.0

func set_match_mode(enabled: bool) -> void:
	if _is_match_music == enabled:
		return
	_is_match_music = enabled
	_music_player.stream = _match_music_stream if enabled else _hub_music_stream
	if music_volume > 0.0:
		_music_player.play()

func _apply_music_volume() -> void:
	if _music_player != null:
		_music_player.volume_db = linear_to_db(maxf(music_volume, 0.0001))
		_music_player.stream_paused = music_volume <= 0.0

func _load_settings() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) != OK:
		return
	music_volume = clampf(float(settings.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	effects_volume = clampf(float(settings.get_value("audio", "effects_volume", effects_volume)), 0.0, 1.0)
	voice_enabled = bool(settings.get_value("audio", "voice_enabled", voice_enabled))
	if music_volume > 0.0:
		_last_music_volume = music_volume
	if effects_volume > 0.0:
		_last_effects_volume = effects_volume

func _save_settings() -> void:
	var settings := ConfigFile.new()
	settings.set_value("audio", "music_volume", music_volume)
	settings.set_value("audio", "effects_volume", effects_volume)
	settings.set_value("audio", "voice_enabled", voice_enabled)
	settings.save(SETTINGS_PATH)

func _play_effect(stream: AudioStreamWAV) -> void:
	if effects_volume <= 0.0 or _effects_player == null:
		return
	_effects_player.stream = stream
	_effects_player.volume_db = linear_to_db(effects_volume)
	_effects_player.play()

func _make_music(match_mode: bool) -> AudioStreamWAV:
	var notes: Array[float] = [523.25, 659.25, 783.99, 659.25, 587.33, 783.99, 987.77, 783.99, 523.25, 659.25, 880.0, 783.99, 659.25, 587.33, 523.25, 392.0]
	var roots: Array[float] = [130.81, 110.0, 174.61, 98.0]
	var beat_seconds := 0.25
	if match_mode:
		notes = [392.0, 392.0, 493.88, 587.33, 523.25, 493.88, 392.0, 329.63, 392.0, 440.0, 523.25, 659.25, 587.33, 523.25, 440.0, 392.0]
		roots = [98.0, 130.81, 87.31, 110.0]
	var frames := int(SAMPLE_RATE * MUSIC_SECONDS)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 9421 if match_mode else 1847
	for frame in range(frames):
		var time := float(frame) / float(SAMPLE_RATE)
		var note_index := int(time / beat_seconds) % notes.size()
		var note_time := fmod(time, beat_seconds)
		var fade := minf(note_time / 0.018, 1.0) * (1.0 - smoothstep(beat_seconds * 0.72, beat_seconds, note_time))
		var fundamental := sin(TAU * notes[note_index] * time)
		var overtone := sin(TAU * notes[note_index] * 2.0 * time) * 0.12
		var chord_root := roots[int(time / 1.0) % roots.size()]
		var pad := sin(TAU * chord_root * time) * 0.38 + sin(TAU * chord_root * 1.25 * time) * 0.24 + sin(TAU * chord_root * 1.5 * time) * 0.19
		var quarter_time := fposmod(time, 0.5)
		var quarter_index := int(time / 0.5)
		var kick := sin(TAU * (88.0 - quarter_time * 38.0) * quarter_time) * exp(-quarter_time * 19.0) * 0.14
		var snare := 0.0
		if quarter_index % 4 in [1, 3] and quarter_time < 0.12:
			snare = random.randf_range(-1.0, 1.0) * exp(-quarter_time * 35.0) * 0.035
		var hat := random.randf_range(-1.0, 1.0) * exp(-note_time * 155.0) * 0.012
		var sample := ((fundamental + overtone) * fade * 0.16 + pad * 0.055 + kick + snare + hat) * 0.66
		_write_sample(bytes, frame, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	stream.data = bytes
	return stream

func _make_ambience() -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * 4.0)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 41723
	var low_noise := 0.0
	for frame in range(frames):
		var time := float(frame) / float(SAMPLE_RATE)
		low_noise = lerpf(low_noise, random.randf_range(-1.0, 1.0), 0.025)
		var crowd_tone := sin(TAU * 82.4 * time) * 0.42 + sin(TAU * 110.0 * time + 0.8) * 0.32 + sin(TAU * 164.8 * time + 1.9) * 0.26
		var swell := 0.38 + sin(TAU * 0.35 * time) * 0.12
		var sample := (low_noise * 0.07 + crowd_tone * 0.025) * swell
		_write_sample(bytes, frame, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	stream.data = bytes
	return stream

func _make_tone(frequencies: Array[float], seconds: float, amplitude: float) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for frame in range(frames):
		var time := float(frame) / float(SAMPLE_RATE)
		var fade := (1.0 - float(frame) / float(frames)) ** 2
		var sample := 0.0
		for frequency in frequencies:
			sample += sin(TAU * frequency * time) / float(frequencies.size())
		_write_sample(bytes, frame, sample * fade * amplitude)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = bytes
	return stream

func _write_sample(bytes: PackedByteArray, frame: int, value: float) -> void:
	var sample := clampi(int(value * 32767.0), -32768, 32767)
	bytes[frame * 2] = sample & 0xff
	bytes[frame * 2 + 1] = (sample >> 8) & 0xff
