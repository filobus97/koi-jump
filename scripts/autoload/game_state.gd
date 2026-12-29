extends Node
## Autoload "GameState": run statistics, evolution stage, save file, settings,
## input-action registration and scene changes.
##
## The current run is described by `height_m`, `scales`, `stage` and
## `new_record`. Height is the result of a run; golden scales are currency.
## Lifetime values (`best_height_m`, `total_scales`, `sound_on`) are stored with
## ConfigFile at `Config.SAVE_PATH`. It also counts the time played, for the
## break reminder (break_clock.gd).

const Config := preload("res://scripts/config.gd")
const Species := preload("res://scripts/species.gd")
const BreakClock := preload("res://scripts/ui/break_clock.gd")
const SafeFile := preload("res://scripts/safe_file.gd")
const Transfer := preload("res://scripts/transfer.gd")

## Scenes used by go_to_game() / go_to_menu().
const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const LOADING_SCREEN := "res://scripts/ui/loading_screen.gd"

## A real save file is far smaller than this.
const MAX_SAVE_LENGTH := 65536

signal height_changed(height_m: int)
signal scales_changed(scales: int)
signal stage_changed(stage: int)  # evolution stage went up
signal sound_changed(sound_on: bool)
## The whole progress was replaced by an import or its undo.
signal progress_replaced

# --- Current run ---------------------------------------------------------------
var height_m: int = 0
var scales: int = 0
var stage: int = 0
var new_record: bool = false

# --- Persistent ----------------------------------------------------------------
var best_height_m: int = 0
var total_scales: int = 0
var sound_on: bool = true

var _loading: CanvasLayer = null

## Play time of this sitting.
var break_clock: BreakClock = BreakClock.new()

## True while the file on disk differs from the values here.
var _unsaved: bool = false
## True while a run is being played.
var _run_live: bool = false
## The loaded file: sections and keys of a newer version are written back.
var _cfg := ConfigFile.new()
## The sitting on disk: seconds played, next reminder, time of saving.
var _sitting: Array[float] = [0.0, 0.0, 0.0]


func _ready() -> void:
	# UI (pause menu, clicks) must keep working while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_input_actions()
	# Finishes an import that was cut off.
	Transfer.recover()
	load_data()
	break_clock.restore(_sitting[0], _sitting[1], _sitting[2], Time.get_unix_time_from_system())
	_apply_sound()


func _process(_delta: float) -> void:
	break_clock.tick(Time.get_ticks_msec())


## Time that is not play, such as cat mode, stays out of the break reminder.
func pause_break_clock() -> void:
	break_clock.pause(Time.get_ticks_msec())


func resume_break_clock() -> void:
	break_clock.resume(Time.get_ticks_msec())


## Android may kill a background app: keep the scales and the height reached.
## The run goes on, so best_height_m and new_record are left for end_run().
## (save_data() writes the height of a running run.)
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			break_clock.leave(Time.get_ticks_msec(), Time.get_unix_time_from_system())
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			break_clock.come_back(Time.get_ticks_msec(), Time.get_unix_time_from_system())
	# The sitting is saved too, so that closing the app briefly does not end it.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _unsaved or break_clock.played >= 1.0 or _height_to_save() > best_height_m:
			save_data()


# --- Input ----------------------------------------------------------------------

## Registers move_left, move_right and pause in code (not in project.godot).
func _register_input_actions() -> void:
	_add_action("move_left", [KEY_LEFT, KEY_A], JOY_BUTTON_DPAD_LEFT, -1.0)
	_add_action("move_right", [KEY_RIGHT, KEY_D], JOY_BUTTON_DPAD_RIGHT, 1.0)
	_add_action("pause", [KEY_ESCAPE, KEY_P], JOY_BUTTON_START, 0.0)
	# Gamepad A confirms and B goes back in menus.
	_add_joy_button("ui_accept", JOY_BUTTON_A)
	_add_joy_button("ui_cancel", JOY_BUTTON_B)


## Adds a joypad button to an existing action unless it is already there.
func _add_joy_button(action: String, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	var event := InputEventJoypadButton.new()
	event.device = -1  # any controller
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


## Adds one action with keyboard keys, a joypad button and (if axis_sign != 0)
## a left-stick direction. Skipped when the action already exists.
func _add_action(action: String, keys: Array, button: JoyButton, axis_sign: float) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for key in keys:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)
	var button_event := InputEventJoypadButton.new()
	button_event.button_index = button
	InputMap.action_add_event(action, button_event)
	if axis_sign != 0.0:
		var motion_event := InputEventJoypadMotion.new()
		motion_event.axis = JOY_AXIS_LEFT_X
		motion_event.axis_value = axis_sign
		InputMap.action_add_event(action, motion_event)


# --- Run state ------------------------------------------------------------------

## Zeroes the run statistics. Does not emit stage_changed (that means "evolved").
func start_run() -> void:
	height_m = 0
	scales = 0
	stage = 0
	new_record = false
	_run_live = true
	height_changed.emit(height_m)
	scales_changed.emit(scales)


## Reports the koi's height in metres. Only ever increases height_m.
func set_height(meters: float) -> void:
	var m: int = int(floor(meters))
	if m <= height_m:
		return
	height_m = m
	height_changed.emit(height_m)
	# Highest stage whose height threshold has been reached.
	var new_stage: int = 0
	for i in Config.EVOLUTION_HEIGHTS.size():
		if height_m >= Config.EVOLUTION_HEIGHTS[i]:
			new_stage = i
	if new_stage > stage:
		stage = new_stage
		stage_changed.emit(stage)


func add_scales(amount: int = 1) -> void:
	scales += amount
	total_scales += amount
	_unsaved = true
	scales_changed.emit(scales)


## Finishes the run: updates records and saves. Safe to call twice.
func end_run() -> void:
	_run_live = false
	new_record = height_m > best_height_m
	best_height_m = maxi(best_height_m, height_m)
	save_data()


## 0..1, how golden the koi is (full gold at Config.FULL_GOLD_HEIGHT).
func gold_amount() -> float:
	return clampf(float(height_m) / Config.FULL_GOLD_HEIGHT, 0.0, 1.0)


## Name of a stage for a fish ("Golden Salmon"). -1 means the current stage,
## an empty `fish` the equipped one.
func stage_name(for_stage: int = -1, fish: StringName = &"") -> String:
	var idx: int = stage if for_stage < 0 else for_stage
	return Species.stage_name(Progress.equipped_fish() if fish == &"" else fish, idx)


# --- Persistence ----------------------------------------------------------------

## Loads the save file. A missing or corrupt file keeps the defaults.
func load_data() -> void:
	_cfg = ConfigFile.new()
	var text: String = SafeFile.read(Config.SAVE_PATH, MAX_SAVE_LENGTH, _is_valid_save)
	if text.is_empty() or _cfg.parse(text) != OK:
		return
	best_height_m = _read_count(_cfg, "best_height_m")
	total_scales = _read_count(_cfg, "total_scales")
	var sound: Variant = _cfg.get_value("settings", "sound_on", true)
	sound_on = sound if sound is bool else true
	var keys: Array[String] = ["played", "next_due", "saved_at"]
	for i in keys.size():
		var value: Variant = _cfg.get_value("sitting", keys[i], 0.0)
		_sitting[i] = float(value) if (value is float or value is int) and is_finite(value) else 0.0


## A complete save file. ConfigFile can create objects while parsing, so a
## tampered file must not reach it: objects need "(", which our numbers and
## booleans never contain. A file cut short lacks a key or the last line end.
func _is_valid_save(text: String) -> bool:
	if text.contains("(") or not text.ends_with("\n"):
		return false
	var cfg := ConfigFile.new()
	return cfg.parse(text) == OK and cfg.has_section_key("progress", "total_scales") \
			and cfg.has_section_key("progress", "best_height_m")


## A saved statistic as a non-negative int; anything else is 0.
func _read_count(cfg: ConfigFile, key: String) -> int:
	var value: Variant = cfg.get_value("progress", key, 0)
	if value is int:
		return maxi(value, 0)
	if value is float and is_finite(value):
		return int(clampf(value, 0.0, 1.0e9))
	return 0


## Save only if scales were collected since the last save.
func save_if_unsaved() -> void:
	if _unsaved:
		save_data()


## False if the file could not be written.
func save_data() -> bool:
	_cfg.set_value("progress", "best_height_m", _height_to_save())
	_cfg.set_value("progress", "total_scales", total_scales)
	_cfg.set_value("settings", "sound_on", sound_on)
	_cfg.set_value("sitting", "played", break_clock.played)
	_cfg.set_value("sitting", "next_due", break_clock.next_due)
	_cfg.set_value("sitting", "saved_at", Time.get_unix_time_from_system())
	var saved: bool = SafeFile.write(Config.SAVE_PATH, _cfg.encode_to_text(),
			MAX_SAVE_LENGTH, _is_valid_save)
	_unsaved = not saved
	return saved


## The best height, or the height of a running run if that is already higher:
## the app may be killed before the run ends.
func _height_to_save() -> int:
	return maxi(best_height_m, height_m) if _run_live else best_height_m


## Zeroes the persistent statistics (keeps the sound setting), hides the secret
## swimmers again and saves.
func reset_progress() -> void:
	best_height_m = 0
	total_scales = 0
	save_data()
	Progress.lock_secrets()


# --- Export and import ----------------------------------------------------------

## The progress as the text of an export file (see transfer.gd).
func export_text() -> String:
	return Transfer.make_export(_height_to_save(), total_scales, Progress.export_data())


## Replaces the progress with what Transfer.parse_export() returned, keeping the
## old one for undo_import(). False, with nothing changed, if it cannot be done.
func import_progress(found: Dictionary) -> bool:
	return _replace(found["best_height_m"], found["total_scales"],
			JSON.stringify(found["progress"]), true)


func can_undo_import() -> bool:
	return not Transfer.read_undo().is_empty()


func undo_import() -> bool:
	var undo: Dictionary = Transfer.read_undo()
	if undo.is_empty() or not _replace(int(undo["best_height_m"]), int(undo["total_scales"]),
			undo["progress_text"], false):
		return false
	Transfer.clear_undo()
	return true


func _replace(best: int, total: int, progress_text: String, keep_undo: bool) -> bool:
	# Both files are made current first: that is what undo gives back.
	if Progress.is_run_active() or not save_data() or not Progress.save_data():
		return false
	# A copy of the cfg, so that sound and sitting stay as they are.
	var cfg := ConfigFile.new()
	cfg.parse(_cfg.encode_to_text())
	cfg.set_value("progress", "best_height_m", best)
	cfg.set_value("progress", "total_scales", total)
	var files: Dictionary = {
		Progress.SAVE_PATH: progress_text,
		Config.SAVE_PATH: cfg.encode_to_text(),
	}
	if keep_undo:
		files[Transfer.UNDO_PATH] = Transfer.make_undo(best_height_m, total_scales,
				FileAccess.get_file_as_string(Progress.SAVE_PATH))
	if not Transfer.swap(files):
		return false
	# A finished run's height must not count on top of the new progress.
	_run_live = false
	load_data()
	_unsaved = false
	Progress.reload()
	progress_replaced.emit()
	return true


# --- Sound setting --------------------------------------------------------------

func set_sound_on(on: bool) -> void:
	sound_on = on
	_apply_sound()
	save_data()
	sound_changed.emit(sound_on)


func toggle_sound() -> void:
	set_sound_on(not sound_on)


## Mutes or unmutes the Master bus according to `sound_on`.
func _apply_sound() -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, not sound_on)


# --- Scene changes --------------------------------------------------------------

## Shows the loading screen, which changes the scene (see loading_screen.gd).
func go_to_game() -> void:
	if is_loading():
		return
	get_tree().paused = true
	# Not a constant: the screen needs the autoloads that come after this one.
	_loading = (load(LOADING_SCREEN) as GDScript).new(GAME_SCENE)
	add_child(_loading)


## True from go_to_game() until the run may begin.
func is_loading() -> bool:
	return is_instance_valid(_loading) and not _loading.is_queued_for_deletion()


func go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
