extends CanvasLayer
## In-game heads-up display: score, height, golden scales, evolution stage,
## pause button and the "the koi becomes a ..." banner.
##
## Every label/container ignores the mouse so touches reach the game for
## steering; only the pause button handles input.

signal pause_requested

const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

## Base outer margin in pixels (top margin grows on notched phones).
const BASE_MARGIN := 24.0

@onready var _margin: MarginContainer = %Margin
@onready var _score_label: Label = %ScoreLabel
@onready var _info_label: Label = %InfoLabel
@onready var _stage_label: Label = %StageLabel
@onready var _pause_button: Button = %PauseButton
@onready var _banner: Label = %Banner

var _banner_tween: Tween = null


func _ready() -> void:
	var root: Control = $Root
	root.theme = UITheme.make_theme()

	_score_label.add_theme_font_size_override("font_size", 72)
	_info_label.add_theme_font_size_override("font_size", 30)
	_stage_label.add_theme_font_size_override("font_size", 30)
	_stage_label.add_theme_color_override("font_color", Palette.RED_DEEP)
	_banner.add_theme_font_size_override("font_size", 52)
	_banner.add_theme_color_override("font_color", Palette.RED_DEEP)
	UITheme.outline_label(_banner, 10)
	UITheme.outline_label(_score_label, 12)
	UITheme.outline_label(_info_label, 8)
	UITheme.outline_label(_stage_label, 8)
	_banner.modulate.a = 0.0
	_banner.visible = false

	_pause_button.pressed.connect(_on_pause_pressed)
	_pause_button.gui_input.connect(_on_pause_button_input)

	GameState.score_changed.connect(_on_score_changed)
	GameState.scales_changed.connect(_on_scales_changed)
	GameState.stage_changed.connect(_on_stage_changed)

	_refresh()

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)


## Re-reads all values from GameState.
func _refresh() -> void:
	_score_label.text = str(GameState.score)
	_info_label.text = "%d m   scales: %d" % [GameState.height_m, GameState.scales]
	_stage_label.text = GameState.stage_name()


func _on_score_changed(_score: int) -> void:
	# Score changes whenever the height does, so refresh everything.
	_refresh()


func _on_scales_changed(_scales: int) -> void:
	_refresh()


func _on_stage_changed(stage: int) -> void:
	_refresh()
	if stage <= 0:
		return
	_banner.text = "The koi becomes a\n%s!" % GameState.stage_name(stage)
	_banner.visible = true
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.4)
	_banner_tween.tween_interval(1.8)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


func _on_pause_pressed() -> void:
	AudioManager.play_sfx(&"click")
	pause_requested.emit()


## Godot emulates the mouse from the first finger only, so a Button never sees a
## second finger. Handle that one here: it lets you pause while steering.
func _on_pause_button_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.index > 0:
			_on_pause_pressed()


## Adds extra top margin below phone notches / status bars (mobile only).
func _apply_safe_area() -> void:
	var extra_top: float = 0.0
	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win: Vector2i = DisplayServer.window_get_size()
		if win.y > 0:
			extra_top = float(safe.position.y) * get_viewport().get_visible_rect().size.y / float(win.y)
			extra_top = clampf(extra_top, 0.0, 200.0)
	_margin.add_theme_constant_override("margin_top", int(BASE_MARGIN + extra_top))
