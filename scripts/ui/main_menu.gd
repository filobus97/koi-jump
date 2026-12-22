extends Control
## Main menu: title, best score, Play / Sound / Quit buttons and a small
## decorative koi drawn in code.

const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _best_label: Label = %BestLabel
@onready var _hint: Label = %Hint
@onready var _play_button: Button = %PlayButton
@onready var _sound_button: Button = %SoundButton
@onready var _quit_button: Button = %QuitButton
@onready var _koi: Control = %KoiArt

var _time: float = 0.0


func _ready() -> void:
	theme = UITheme.make_theme()

	_title.add_theme_font_size_override("font_size", 96)
	_title.add_theme_color_override("font_color", Palette.RED_DEEP)
	_subtitle.add_theme_font_size_override("font_size", 30)
	_subtitle.add_theme_color_override("font_color", Palette.INK_SOFT)
	_best_label.add_theme_font_size_override("font_size", 32)
	_hint.add_theme_font_size_override("font_size", 24)
	_hint.add_theme_color_override("font_color", Palette.INK)
	UITheme.outline_label(_title, 14)
	UITheme.outline_label(_subtitle, 8)
	UITheme.outline_label(_best_label, 8)
	UITheme.outline_label(_hint, 8)

	var is_mobile: bool = OS.has_feature("mobile")
	if is_mobile:
		_hint.text = "Tilt or drag to steer"
	else:
		_hint.text = "Arrow keys or A / D to steer  -  Esc to pause  -  drag with the mouse also works"

	# Quitting makes no sense in a browser or on a phone.
	_quit_button.visible = not (OS.has_feature("web") or is_mobile)

	# Best score line.
	if GameState.high_score <= 0:
		_best_label.text = "No climbs yet"
	else:
		_best_label.text = "Best: %d   Highest climb: %d m" % [GameState.high_score, GameState.best_height_m]

	_refresh_sound_text(GameState.sound_on)
	GameState.sound_changed.connect(_refresh_sound_text)

	_play_button.pressed.connect(_on_play_pressed)
	_sound_button.pressed.connect(_on_sound_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)

	_koi.draw.connect(_draw_koi)

	_play_button.grab_focus()
	AudioManager.play_music()


func _process(delta: float) -> void:
	_time += delta
	_koi.queue_redraw()


func _notification(what: int) -> void:
	# Android back button.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _refresh_sound_text(sound_on: bool) -> void:
	_sound_button.text = "Sound: On" if sound_on else "Sound: Off"


func _on_play_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_sound_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.toggle_sound()


func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"click")
	get_tree().quit()


## Draws a simple swimming koi (ellipse body, tail, fins, eye) centred in the
## KoiArt control, swaying gently.
func _draw_koi() -> void:
	var c: Vector2 = _koi.size * 0.5
	var sway: float = sin(_time * 2.0) * 0.12
	var tail_wave: float = sin(_time * 4.0) * 14.0

	# Tail (triangle behind the body).
	var tail := PackedVector2Array([
		c + Vector2(-40, 0),
		c + Vector2(-100, -26 + tail_wave),
		c + Vector2(-86, 0 + tail_wave * 0.5),
		c + Vector2(-100, 26 + tail_wave),
	])
	_koi.draw_colored_polygon(tail, Palette.RED)

	# Body: an ellipse approximated by a polygon, rotated by the sway angle.
	var body := PackedVector2Array()
	for i in range(28):
		var a: float = TAU * float(i) / 28.0
		var p := Vector2(cos(a) * 62.0, sin(a) * 30.0).rotated(sway)
		body.append(c + p)
	_koi.draw_colored_polygon(body, Palette.KOI_WHITE)
	_koi.draw_polyline(body + PackedVector2Array([body[0]]), Palette.INK, 3.0)

	# Red patch on the back.
	_koi.draw_circle(c + Vector2(-8, -8).rotated(sway), 16.0, Palette.RED)

	# Pectoral fin.
	var fin := PackedVector2Array([
		c + Vector2(10, 18),
		c + Vector2(-14, 44 + tail_wave * 0.4),
		c + Vector2(-2, 14),
	])
	_koi.draw_colored_polygon(fin, Palette.GOLD)

	# Eye.
	_koi.draw_circle(c + Vector2(40, -6).rotated(sway), 5.0, Palette.INK)
