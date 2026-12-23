extends Node
## Autoload "Settings": comfort and accessibility options.
##
## Stored as JSON in user://settings.json. Every field is validated on load, so
## a missing or damaged file only falls back to the defaults. Listen to
## [signal changed] to react at once. It also creates the "Music" and "SFX"
## audio buses. The sound on/off switch stays in GameState.

## Emitted after a value changed. `key` is the property name.
signal changed(key: StringName)

## How the koi is steered. Keyboard and gamepad work in every mode.
## AUTO = keys, then drag, then tilt.
## (Named ControlMode because `Control` is a native class.)
enum ControlMode { AUTO, TILT, DRAG, BUTTONS }

const PATH := "user://settings.json"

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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	load_data()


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
	var data: Dictionary = _read_file()
	for key: StringName in DEFAULTS:
		if data.has(String(key)):
			var clean: Variant = _validate(key, data[String(key)])
			if clean != null:
				set(key, clean)
	_apply_audio()


## Writes to a temporary file first, so a crash cannot leave half a file.
func save_data() -> void:
	var data := {}
	for key: StringName in DEFAULTS:
		data[String(key)] = get(key)
	var tmp_path: String = PATH + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("Koi Jump: could not save settings (error %d)" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var err: int = DirAccess.rename_absolute(tmp_path, PATH)
	if err != OK:
		push_warning("Koi Jump: could not save settings (error %d)" % err)


func _read_file() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	# A real settings file is tiny; skip anything strange.
	if file == null or file.get_length() > 65536:
		return {}
	# JSON.parse() reports bad data without printing an engine error.
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data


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
