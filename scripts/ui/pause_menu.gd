extends CanvasLayer
## Pause overlay: Resume / Restart / Sound / Settings / Main Menu.
##
## Runs with process_mode ALWAYS so it keeps working while the tree is paused.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Power := preload("res://scripts/ui/power.gd")
const SETTINGS_PATH := "res://scenes/ui/settings_screen.tscn"

@onready var _root: Control = $Root
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _sound_button: Button = %SoundButton
@onready var _settings_button: Button = %SettingsButton
@onready var _menu_button: Button = %MenuButton

## The settings overlay, created the first time it is asked for.
var _settings: Node = null


func _ready() -> void:
	_root.theme = UITheme.make_theme()

	_resume_button.pressed.connect(_on_resume_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_sound_button.pressed.connect(_on_sound_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	GameState.sound_changed.connect(_refresh_sound_text)
	_settings_button.visible = ResourceLoader.exists(SETTINGS_PATH)

	_refresh_sound_text(GameState.sound_on)
	visible = false


## Shows the menu and pauses the game.
func open() -> void:
	if is_open():
		return
	visible = true
	_root.visible = true
	get_tree().paused = true
	Power.set_running(false)
	_refresh_sound_text(GameState.sound_on)
	_resume_button.grab_focus()


## Hides the menu and resumes the game. With the settings open (the Android
## back button ends up here) only the settings are closed.
func close() -> void:
	if _settings_open():
		_settings.call("close")
		return
	visible = false
	get_tree().paused = false
	Power.set_running(true)


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	# The settings screen handles pause and ui_cancel itself.
	if _settings_open():
		return
	# _input runs before game.gd's _unhandled_input, so one key press cannot
	# both close and re-open the menu.
	# ui_cancel is Esc and the gamepad's B.
	if is_open() and (event.is_action_pressed("ui_cancel")
			or (InputMap.has_action("pause") and event.is_action_pressed("pause"))):
		close()
		get_viewport().set_input_as_handled()


func _settings_open() -> bool:
	return _settings != null and bool(_settings.call("is_open"))


func _refresh_sound_text(sound_on: bool) -> void:
	_sound_button.text = "Sound: On" if sound_on else "Sound: Off"


func _on_resume_pressed() -> void:
	AudioManager.play_sfx(&"click")
	close()


func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_sound_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.toggle_sound()
	_refresh_sound_text(GameState.sound_on)


func _on_settings_pressed() -> void:
	AudioManager.play_sfx(&"click")
	if _settings == null:
		var packed: PackedScene = load(SETTINGS_PATH)
		if packed == null:
			return
		_settings = packed.instantiate()
		add_child(_settings)
		_settings.connect(&"closed", _on_settings_closed)
	# Hidden so that focus cannot wander behind the settings.
	_root.visible = false
	_settings.call("open")


func _on_settings_closed() -> void:
	_root.visible = true
	_refresh_sound_text(GameState.sound_on)
	if is_open():
		_settings_button.grab_focus()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_menu()
