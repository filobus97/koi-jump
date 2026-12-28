extends Node
## Autoload "Settings": comfort and accessibility options.
##
## Stored as JSON in user://settings.json. Every field is validated on load, so
## a missing or damaged file only falls back to the defaults; keys it does not
## know are written back unchanged. Listen to
## [signal changed] to react at once. It also creates the "Music" and "SFX"
## audio buses. The sound on/off switch stays in GameState.

## Emitted after a value changed. `key` is the property name.
signal changed(key: StringName)

## How the koi is steered. Keyboard and gamepad work in every mode.
## AUTO = keys, then drag, then tilt.
## (Named ControlMode because `Control` is a native class.)
enum ControlMode { AUTO, TILT, DRAG, BUTTONS }

const PATH := "user://settings.json"
const MAX_FILE_BYTES := 65536
const SafeFile := preload("res://scripts/safe_file.gd")

const TEXT_SCALES: Array[float] = [1.0, 1.15, 1.3]
const DEFAULTS := {
	&"control_mode": ControlMode.AUTO,
	&"tilt_sensitivity": 1.0,
	&"invert_tilt": false,
	&"game_speed": 1.0,
	&"music_volume": 1.0,
	&"sfx_volume": 1.0,
	&"vibration": true,
	&"high_contrast": false,
	&"reduced_motion": false,
	&"text_scale": 1.0,
	&"break_reminder": true,
	&"landing_line": false,
	&"color_marks": false,
}
## Allowed range of the number settings.
const RANGES := {
	&"tilt_sensitivity": Vector2(0.5, 2.0),
	&"game_speed": Vector2(0.6, 1.0),
	&"music_volume": Vector2(0.0, 1.0),
	&"sfx_volume": Vector2(0.0, 1.0),
}
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

var control_mode: int = ControlMode.AUTO
var tilt_sensitivity: float = 1.0
var invert_tilt: bool = false
var game_speed: float = 1.0
var music_volume: float = 1.0
var sfx_volume: float = 1.0
var vibration: bool = true
var high_contrast: bool = false
var reduced_motion: bool = false
var text_scale: float = 1.0
var break_reminder: bool = true
var landing_line: bool = false
var color_marks: bool = false

## The loaded file, with the keys of other versions.
var _loaded: Dictionary = {}
## True after a save that failed.
var _unsaved: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	load_data()


func _notification(what: int) -> void:
	if _unsaved and (what == NOTIFICATION_APPLICATION_PAUSED
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT
			or what == NOTIFICATION_WM_CLOSE_REQUEST):
		save_data()


## Validates, stores, saves and announces one setting. Unknown keys and values
## of the wrong type are ignored; numbers are clamped to their range.
func set_value(key: StringName, value: Variant) -> void:
	var clean: Variant = _validate(key, value)
	if clean == null or get(key) == clean:
		return
	set(key, clean)
	_apply_audio()
	save_data()
	changed.emit(key)


func reset_to_defaults() -> void:
	for key: StringName in DEFAULTS:
		set_value(key, DEFAULTS[key])


## Short vibration, only on phones and only when the player allows it.
func vibrate(duration_ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(clampi(duration_ms, 1, 500))


## Reads the file. Anything missing or invalid keeps its default.
func load_data() -> void:
	for key: StringName in DEFAULTS:
		set(key, DEFAULTS[key])
	_loaded = _read_file()
	_unsaved = false
	var data: Dictionary = _loaded
	for key: StringName in DEFAULTS:
		if data.has(String(key)):
			var clean: Variant = _validate(key, data[String(key)])
			if clean != null:
				set(key, clean)
	_apply_audio()


func save_data() -> void:
	var data: Dictionary = _loaded.duplicate()
	for key: StringName in DEFAULTS:
		data[String(key)] = get(key)
	_unsaved = not SafeFile.write(PATH, JSON.stringify(data, "\t"), MAX_FILE_BYTES, _is_valid)


func _read_file() -> Dictionary:
	var text: String = SafeFile.read(PATH, MAX_FILE_BYTES, _is_valid)
	return {} if text.is_empty() else SafeFile.parse_object(text)


func _is_valid(text: String) -> bool:
	return SafeFile.parse_object(text) != null


## Returns the value in the right type and range, or null if it cannot be used.
func _validate(key: StringName, value: Variant) -> Variant:
	if not DEFAULTS.has(key):
		return null
	var type: int = typeof(value)
	if typeof(DEFAULTS[key]) == TYPE_BOOL:
		return value if type == TYPE_BOOL else null
	if type != TYPE_INT and type != TYPE_FLOAT:
		return null
	var number: float = float(value)
	if is_nan(number) or is_inf(number):
		return null
	if key == &"control_mode":
		var mode: int = int(number)
		if float(mode) != number or mode < ControlMode.AUTO or mode > ControlMode.BUTTONS:
			return null
		return mode
	if key == &"text_scale":
		var best: float = TEXT_SCALES[0]
		for option in TEXT_SCALES:
			if absf(option - number) < absf(best - number):
				best = option
		return best
	var limits: Vector2 = RANGES[key]
	# Rounded, so repeated steps do not drift.
	return clampf(snappedf(number, 0.01), limits.x, limits.y)


func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, &"Master")


func _apply_audio() -> void:
	_apply_volume(MUSIC_BUS, music_volume)
	_apply_volume(SFX_BUS, sfx_volume)


func _apply_volume(bus_name: StringName, volume: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))
