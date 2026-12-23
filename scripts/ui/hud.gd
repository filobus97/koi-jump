extends CanvasLayer
## In-game heads-up display: height, golden scales, the evolution meter, the
## pause button and one quiet line of news (new place, evolution, a hint) under
## the stats panel. Achievements are only listed on the results screen.
##
## Every label/container ignores the mouse so touches reach the game for
## steering; only the pause button handles input. Everything stays in the upper
## part of the screen: the koi never climbs there for long, and the bottom is
## left to the touch buttons.

signal pause_requested

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const Meter := preload("res://scripts/ui/evolution_meter.gd")

## Base outer margin in pixels (top margin grows on notched phones).
const BASE_MARGIN := 24.0
## Seconds the line stays on screen.
const TIME_LINE := 1.5
const TIME_HINT := 2.5
const FADE_IN := 0.15
const FADE_OUT := 0.25
## Width of the paper outline that keeps the line readable on any scenery.
const LINE_OUTLINE := 12

@onready var _margin: MarginContainer = %Margin
@onready var _height_label: Label = %HeightLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _meter: Meter = %Meter
@onready var _pause_button: Button = %PauseButton
@onready var _line: Label = %Line

## The message on screen: {id, text, time, hint}, or empty.
var _current: Dictionary = {}
## The one message waiting for a hint to finish, or empty.
var _next: Dictionary = {}
var _tween: Tween = null


func _ready() -> void:
	var root: Control = $Root
	root.theme = UITheme.make_theme()

	_style_line()
	_line.visible = false

	_pause_button.pressed.connect(_on_pause_pressed)
	_pause_button.gui_input.connect(_on_pause_button_input)

	GameState.height_changed.connect(_on_height_changed)
	GameState.scales_changed.connect(_on_scales_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	Settings.changed.connect(_on_setting_changed)
	Progress.fish_changed.connect(_meter.set_fish)

	_meter.set_fish(Progress.equipped_fish())
	_meter.set_height(GameState.height_m, false)
	_refresh()

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)


# --- News line ------------------------------------------------------------------

## Shows a short help message. It is never cut short by other news.
func show_hint(id: StringName, text: String) -> void:
	if _current.get("id", &"") != id:
		_say({"id": id, "text": text, "time": TIME_HINT, "hint": true})


## Announces the biome the koi has just entered.
func show_biome(biome_name: String) -> void:
	_say({"id": StringName("biome " + biome_name), "text": biome_name, "time": TIME_LINE,
			"hint": false})


## The newest message replaces the one on screen. While a hint is up, only the
## newest other message waits for it.
func _say(message: Dictionary) -> void:
	if not _current.is_empty() and bool(_current["hint"]) and not bool(message["hint"]):
		_next = message
		return
	_show(message)


func _show(message: Dictionary) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_current = message
	_line.visible = not message.is_empty()
	if message.is_empty():
		return
	_line.text = message["text"]
	var fade: bool = not UITheme.reduced_motion()
	_line.modulate.a = 0.0 if fade else 1.0
	_tween = create_tween()
	if fade:
		var hold: float = float(message["time"]) - FADE_IN - FADE_OUT
		_tween.tween_property(_line, "modulate:a", 1.0, FADE_IN)
		_tween.tween_interval(hold)
		_tween.tween_property(_line, "modulate:a", 0.0, FADE_OUT)
	else:
		_tween.tween_interval(float(message["time"]))
	_tween.tween_callback(_on_line_finished)


func _on_line_finished() -> void:
	var waiting: Dictionary = _next
	_next = {}
	_show(waiting)


# --- Stats ----------------------------------------------------------------------

## Re-reads all values from GameState.
func _refresh() -> void:
	_height_label.text = "%d m" % GameState.height_m
	_scales_label.text = str(GameState.scales)


func _on_height_changed(height_m: int) -> void:
	_meter.set_height(height_m)
	_refresh()


func _on_scales_changed(_scales: int) -> void:
	_refresh()


func _on_stage_changed(stage: int) -> void:
	_refresh()
	if stage <= 0:
		return
	var became: String = GameState.stage_name(stage)
	_say({"id": &"evolution", "text": "Now %s %s!" % [Species.article_for(became), became],
			"time": TIME_LINE, "hint": false})


func _on_setting_changed(_key: StringName) -> void:
	UITheme.make_theme()
	_style_line()


func _style_line() -> void:
	UITheme.outline_label(_line, LINE_OUTLINE)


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


# --- Layout ---------------------------------------------------------------------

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
