extends CanvasLayer
## Pause overlay: Resume / Restart / Sound / Main Menu.
##
## Runs with process_mode ALWAYS so it keeps working while the tree is paused.

const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

@onready var _title: Label = %Title
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _sound_button: Button = %SoundButton
@onready var _menu_button: Button = %MenuButton


func _ready() -> void:
	var root: Control = $Root
	root.theme = UITheme.make_theme()
	_title.add_theme_font_size_override("font_size", 64)
	_title.add_theme_color_override("font_color", Palette.RED_DEEP)

	_resume_button.pressed.connect(_on_resume_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_sound_button.pressed.connect(_on_sound_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	GameState.sound_changed.connect(_refresh_sound_text)

	_refresh_sound_text(GameState.sound_on)
	visible = false


## Shows the menu and pauses the game.
func open() -> void:
	if is_open():
		return
	visible = true
	get_tree().paused = true
	_refresh_sound_text(GameState.sound_on)
	_resume_button.grab_focus()


## Hides the menu and resumes the game.
func close() -> void:
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	# _input runs before game.gd's _unhandled_input, so one key press cannot
	# both close and re-open the menu.
	if is_open() and InputMap.has_action("pause") and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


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


func _on_menu_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_menu()
