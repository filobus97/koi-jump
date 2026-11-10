extends CanvasLayer
## Game-over overlay: shows the run results and Try Again / Main Menu buttons.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

@onready var _root: Control = $Root
@onready var _title: Label = %Title
@onready var _score_label: Label = %ScoreLabel
@onready var _height_label: Label = %HeightLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _stage_label: Label = %StageLabel
@onready var _best_label: Label = %BestLabel
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton


func _ready() -> void:
	_root.theme = UITheme.make_theme()
	_score_label.add_theme_font_size_override("font_size", 88)
	_title.add_theme_font_size_override("font_size", 52)

	_restart_button.pressed.connect(_on_restart_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	visible = false


## Fills in the labels from GameState and fades the overlay in.
func show_results() -> void:
	if GameState.new_record:
		_title.text = "New record!"
		_title.add_theme_color_override("font_color", Palette.RED)
	else:
		_title.text = "The koi falls back..."
		_title.add_theme_color_override("font_color", Palette.INK)

	_score_label.text = str(GameState.score)
	_height_label.text = "Height: %d m" % GameState.height_m
	_scales_label.text = "Golden scales: %d  (+%d)" % [GameState.scales, GameState.scales * Config.SCALE_SCORE]
	_stage_label.text = "Reached: %s" % GameState.stage_name()
	_best_label.text = "Best: %d" % GameState.high_score

	# CanvasLayer has no modulate, so fade the top Control instead.
	_root.modulate.a = 0.0
	visible = true
	var tween: Tween = create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.35)
	_restart_button.grab_focus()


func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_menu()
