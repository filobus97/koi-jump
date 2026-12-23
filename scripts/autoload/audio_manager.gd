extends Node
## Autoload "AudioManager": sound-effect pool and looping music.
##
## Streams are loaded at run time only if the file exists, so a missing sound
## just means silence. Muting is done by GameState through the Master bus;
## the "Music" and "SFX" bus volumes come from Settings, which is loaded first.
## Some effects also give a short vibration (if the player allows it).

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_PATH := "res://assets/audio/music/waterfall_theme.wav"
const SFX_NAMES: Array[StringName] = [
	&"bounce", &"spring", &"charm", &"scale", &"crumble",
	&"slip", &"evolve", &"game_over", &"click",
]
const POOL_SIZE := 8
const MUSIC_VOLUME_DB := -9.0
## Effect name -> vibration length in milliseconds.
const VIBRATIONS := {&"spring": 30, &"crumble": 30, &"evolve": 60, &"game_over": 120}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _music: AudioStreamPlayer
var _music_wanted: bool = false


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
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_VOLUME_DB
	_music.bus = Settings.MUSIC_BUS
	add_child(_music)
	# Restart the track when it ends (the wav itself is a seamless loop).
	_music.finished.connect(_on_music_finished)


## Plays a named effect. Unknown or missing sounds are ignored.
func play_sfx(sfx_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	# Before the stream check: vibration must work even if a sound is missing.
	if VIBRATIONS.has(sfx_name):
		Settings.vibrate(VIBRATIONS[sfx_name])
	var stream: AudioStream = _streams.get(sfx_name)
	if stream == null:
		return
	var player := _pick_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(pitch, 0.01)
	player.play()


## Starts the music; does nothing if it is already playing.
func play_music() -> void:
	_music_wanted = true
	if _music.playing:
		return
	if _music.stream == null and ResourceLoader.exists(MUSIC_PATH):
		_music.stream = load(MUSIC_PATH)
	if _music.stream != null:
		_music.play()


func stop_music() -> void:
	_music_wanted = false
	_music.stop()


func _on_music_finished() -> void:
	if _music_wanted:
		_music.play()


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
