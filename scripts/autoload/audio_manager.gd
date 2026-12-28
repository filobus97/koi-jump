extends Node
## Autoload "AudioManager": sound-effect pool and looping music.
##
## Streams are loaded at run time only if the file exists, so a missing sound
## just means silence. Muting is done by GameState through the Master bus;
## the "Music" and "SFX" bus volumes come from Settings, which is loaded first.
## Some effects also give a short vibration (if the player allows it).
##
## The sound follows the place the koi is in (see set_place). Quiet music layers
## play along with the theme, all the time and in step with it; only their
## loudness changes. Some effects get a slightly different pitch, and the SFX
## bus gets a light reverb (not on the web, where bus effects do not work).

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_PATH := "res://assets/audio/music/waterfall_theme.wav"
const SFX_NAMES: Array[StringName] = [
	&"bounce", &"spring", &"charm", &"scale", &"crumble",
	&"slip", &"evolve", &"game_over", &"click",
	# Pond and cat mode.
	&"plop", &"swish", &"bubbles", &"splash",
]
const POOL_SIZE := 8
const MUSIC_VOLUME_DB := -9.0

const LAYER_PATHS: Array[String] = [
	"res://assets/audio/music/layer_water.wav",
	"res://assets/audio/music/layer_air.wav",
	"res://assets/audio/music/layer_space.wav",
	"res://assets/audio/music/layer_deep.wav",
]
## Level of each layer file compared with the theme's player, in dB.
const LAYER_TRIM_DB: Array[float] = [-17.0, -11.0, -15.0, -19.0]
## Loudness (0..1) of each layer per place, indexed like Biomes.Id.
## Keep at most two above zero.
const PLACE_LAYERS: Array = [
	[1.0, 0.0, 0.0, 0.0], # Quiet Pond
	[1.0, 0.0, 0.0, 0.0], # Salmon River
	[1.0, 0.35, 0.0, 0.0], # Waterfall Gorge
	[0.4, 0.8, 0.0, 0.0], # Misty Summit
	[0.0, 1.0, 0.0, 0.0], # Open Sky
	[0.0, 0.5, 0.8, 0.0], # Edge of Space
	[0.0, 0.0, 1.0, 0.0], # Solar System
	[0.0, 0.0, 1.0, 0.0], # Galaxy
	[0.0, 0.0, 0.6, 1.0], # Deep Space
]
const MAX_AUDIBLE_LAYERS := 2
const FADE_SECONDS := 4.0

## Effect group per place: 0 water, 1 air, 2 space, 3 deep space.
const PLACE_GROUP: Array[int] = [0, 0, 0, 1, 1, 2, 2, 2, 3]
## Only these unpitched effects shift; chimes and jingles stay in the music's key.
const PITCHED_SFX: Array[StringName] = [&"bounce", &"crumble", &"slip"]
const GROUP_PITCH: Array[float] = [1.0, 1.035, 0.97, 0.945]
## Reverb added on top of the unchanged (dry) effect. 0 = reverb off.
const GROUP_REVERB_WET: Array[float] = [0.0, 0.05, 0.09, 0.11]
## Low-pass cutoff of the SFX bus in Hz. 0 = filter off.
const GROUP_LOWPASS_HZ: Array[float] = [0.0, 0.0, 0.0, 9000.0]
## Effect name -> vibration length in milliseconds.
const VIBRATIONS := {&"spring": 30, &"crumble": 30, &"evolve": 60, &"game_over": 120}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _music: AudioStreamPlayer
var _music_wanted: bool = false
var _layers: Array[AudioStreamPlayer] = []
var _layer_gains: Array[float] = []
var _place: int = 0
var _reverb: AudioEffectReverb
var _lowpass: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sfx_name in SFX_NAMES:
		var path: String = SFX_DIR + String(sfx_name) + ".wav"
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = Settings.SFX_BUS
		add_child(p)
		_players.append(p)
	# Music is loaded now, so nothing big is read during play.
	_music = _add_music_player(MUSIC_PATH)
	for path in LAYER_PATHS:
		_layers.append(_add_music_player(path))
		_layer_gains.append(0.0)
	# Only needed if a replaced track does not loop by itself.
	_music.finished.connect(_on_music_finished)
	_add_sfx_effects()
	_apply_sfx_effects()
	set_process(false)


## Moves the running layers towards the loudness of the current place.
func _process(delta: float) -> void:
	# Fade in real seconds, also when the game speed setting slows time.
	var step: float = delta / maxf(Engine.time_scale, 0.01) / FADE_SECONDS
	var audible: int = 0
	for gain in _layer_gains:
		if gain > 0.0:
			audible += 1
	var done: bool = true
	for i in _layers.size():
		var target: float = _layer_target(i)
		var gain: float = _layer_gains[i]
		# Exact on purpose: a rounding rest above zero would keep its slot for ever
		# and block the next layer. move_toward ends exactly on the target.
		if gain == target:
			continue
		done = false
		# A new layer waits until one of the old ones has faded out.
		if gain <= 0.0:
			if audible >= MAX_AUDIBLE_LAYERS:
				continue
			audible += 1
		_set_layer_gain(i, move_toward(gain, target, step))
	if done:
		set_process(false)


## Adapts music and effects to a place (index of Biomes). Safe to call often.
func set_place(biome: int) -> void:
	var place: int = clampi(biome, 0, PLACE_LAYERS.size() - 1)
	if place == _place:
		return
	_place = place
	_apply_sfx_effects()
	if _music.playing:
		set_process(true)
	else:
		_jump_layers()


func get_place() -> int:
	return _place


## Current loudness (0..1) of one music layer.
func get_layer_gain(index: int) -> float:
	return _layer_gains[index] if index >= 0 and index < _layer_gains.size() else 0.0


## Plays a named effect. Unknown or missing sounds are ignored.
func play_sfx(sfx_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	# Before the stream check: vibration must work even if a sound is missing.
	if VIBRATIONS.has(sfx_name):
		Settings.vibrate(VIBRATIONS[sfx_name])
	var stream: AudioStream = _streams.get(sfx_name)
	if stream == null:
		return
	if PITCHED_SFX.has(sfx_name):
		pitch *= GROUP_PITCH[PLACE_GROUP[_place]]
	var player := _pick_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(pitch, 0.01)
	player.play()


## Starts the music; does nothing if it is already playing.
func play_music() -> void:
	_music_wanted = true
	if not _music.playing:
		_start_music()


func stop_music() -> void:
	_music_wanted = false
	_music.stop()
	for layer in _layers:
		layer.stop()


func _on_music_finished() -> void:
	if _music_wanted:
		_start_music()


## Starts the theme and every layer in the same mix step, so they stay in step.
## Silent layers play too: that is what keeps them aligned.
func _start_music() -> void:
	if _music.stream == null:
		return
	_jump_layers()
	AudioServer.lock()
	_music.play()
	for layer in _layers:
		if layer.stream != null:
			layer.play()
	AudioServer.unlock()


func _jump_layers() -> void:
	for i in _layers.size():
		_set_layer_gain(i, _layer_target(i))
	set_process(false)


func _layer_target(index: int) -> float:
	return PLACE_LAYERS[_place][index]


func _set_layer_gain(index: int, gain: float) -> void:
	_layer_gains[index] = gain
	var db: float = MUSIC_VOLUME_DB + LAYER_TRIM_DB[index]
	_layers[index].volume_db = db + linear_to_db(maxf(gain, 0.0001))


## A player on the music bus with its looping track (silent if the file is missing).
func _add_music_player(path: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.volume_db = MUSIC_VOLUME_DB
	player.bus = Settings.MUSIC_BUS
	if ResourceLoader.exists(path):
		var stream: AudioStream = load(path)
		var wav := stream as AudioStreamWAV
		if wav != null and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		player.stream = stream
	add_child(player)
	return player


func _add_sfx_effects() -> void:
	if OS.has_feature("web"):
		return
	var bus: int = AudioServer.get_bus_index(Settings.SFX_BUS)
	if bus < 0:
		return
	_reverb = AudioEffectReverb.new()
	_reverb.dry = 1.0
	_reverb.room_size = 0.55
	_reverb.damping = 0.6
	_reverb.hipass = 0.2
	AudioServer.add_bus_effect(bus, _reverb)
	_lowpass = AudioEffectLowPassFilter.new()
	AudioServer.add_bus_effect(bus, _lowpass)


func _apply_sfx_effects() -> void:
	var bus: int = AudioServer.get_bus_index(Settings.SFX_BUS)
	if bus < 0 or _reverb == null:
		return
	var group: int = PLACE_GROUP[_place]
	var wet: float = GROUP_REVERB_WET[group]
	var cutoff: float = GROUP_LOWPASS_HZ[group]
	if wet > 0.0:
		_reverb.wet = wet
	if cutoff > 0.0:
		_lowpass.cutoff_hz = cutoff
	for i in AudioServer.get_bus_effect_count(bus):
		var effect: AudioEffect = AudioServer.get_bus_effect(bus, i)
		if effect == _reverb:
			AudioServer.set_bus_effect_enabled(bus, i, wet > 0.0)
		elif effect == _lowpass:
			AudioServer.set_bus_effect_enabled(bus, i, cutoff > 0.0)


## Round-robin pick that prefers a player that is not currently playing.
func _pick_player() -> AudioStreamPlayer:
	for i in _players.size():
		var idx: int = (_next_player + i) % _players.size()
		if not _players[idx].playing:
			_next_player = (idx + 1) % _players.size()
			return _players[idx]
	# All busy: steal the next one in round-robin order.
	var stolen: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	return stolen
