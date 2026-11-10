extends Node
## Autoload "GameState": run statistics, evolution stage, save file, settings,
## input-action registration and scene changes.
##
## The current run is described by `score`, `height_m`, `scales`, `stage` and
## `new_record`. Lifetime values (`high_score`, `best_height_m`, `total_scales`,
## `sound_on`) are stored with ConfigFile at `Config.SAVE_PATH`.

const Config := preload("res://scripts/config.gd")

## Scenes used by go_to_game() / go_to_menu().
const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

signal score_changed(score: int)
signal scales_changed(scales: int)
signal stage_changed(stage: int)  # evolution stage went up
signal sound_changed(sound_on: bool)

# --- Current run ---------------------------------------------------------------
var score: int = 0
var height_m: int = 0
var scales: int = 0
var stage: int = 0
var new_record: bool = false

# --- Persistent ----------------------------------------------------------------
var high_score: int = 0
var best_height_m: int = 0
var total_scales: int = 0
var sound_on: bool = true


func _ready() -> void:
	# UI (pause menu, clicks) must keep working while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_input_actions()
	load_data()
	_apply_sound()


# --- Input ----------------------------------------------------------------------

## Registers move_left, move_right and pause in code (not in project.godot).
func _register_input_actions() -> void:
	_add_action("move_left", [KEY_LEFT, KEY_A], JOY_BUTTON_DPAD_LEFT, -1.0)
	_add_action("move_right", [KEY_RIGHT, KEY_D], JOY_BUTTON_DPAD_RIGHT, 1.0)
	_add_action("pause", [KEY_ESCAPE, KEY_P], JOY_BUTTON_START, 0.0)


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
	score = 0
	height_m = 0
	scales = 0
	stage = 0
	new_record = false
	score_changed.emit(score)
	scales_changed.emit(scales)


## Reports the koi's height in metres. Only ever increases height_m.
func set_height(meters: float) -> void:
	var m: int = int(floor(meters))
	if m <= height_m:
		return
	height_m = m
	_recompute_score()
	score_changed.emit(score)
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
	_recompute_score()
	scales_changed.emit(scales)
	score_changed.emit(score)


## Finishes the run: updates records and saves. Safe to call twice.
func end_run() -> void:
	new_record = score > high_score
	high_score = maxi(high_score, score)
	best_height_m = maxi(best_height_m, height_m)
	save_data()


## 0..1, how golden the koi is (full gold at Config.FULL_GOLD_HEIGHT).
func gold_amount() -> float:
	return clampf(float(height_m) / Config.FULL_GOLD_HEIGHT, 0.0, 1.0)


## Name of a stage; -1 means the current stage.
func stage_name(for_stage: int = -1) -> String:
	var idx: int = stage if for_stage < 0 else for_stage
	idx = clampi(idx, 0, Config.EVOLUTION_NAMES.size() - 1)
	return Config.EVOLUTION_NAMES[idx]


func _recompute_score() -> void:
	score = height_m + scales * Config.SCALE_SCORE


# --- Persistence ----------------------------------------------------------------

## Loads the save file. A missing or corrupt file keeps the defaults.
func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(Config.SAVE_PATH) != OK:
		return
	high_score = int(cfg.get_value("progress", "high_score", 0))
	best_height_m = int(cfg.get_value("progress", "best_height_m", 0))
	total_scales = int(cfg.get_value("progress", "total_scales", 0))
	sound_on = bool(cfg.get_value("settings", "sound_on", true))


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "high_score", high_score)
	cfg.set_value("progress", "best_height_m", best_height_m)
	cfg.set_value("progress", "total_scales", total_scales)
	cfg.set_value("settings", "sound_on", sound_on)
	var err: int = cfg.save(Config.SAVE_PATH)
	if err != OK:
		push_warning("Koi Jump: could not save progress (error %d)" % err)


## Zeroes the persistent statistics (keeps the sound setting) and saves.
func reset_progress() -> void:
	high_score = 0
	best_height_m = 0
	total_scales = 0
	save_data()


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

func go_to_game() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(GAME_SCENE)


func go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
