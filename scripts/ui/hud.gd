extends CanvasLayer
## In-game heads-up display: score, height, golden scales, evolution stage with
## a line towards the next one, pause button and short messages (evolution,
## hints, new biome, achievements).
##
## Every label/container ignores the mouse so touches reach the game for
## steering; only the pause button handles input. Everything stays in the upper
## part of the screen: the koi never climbs there for long, and the bottom is
## left to the touch buttons.

signal pause_requested

const Config := preload("res://scripts/config.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const Medal := preload("res://scripts/ui/medal.gd")

## Base outer margin in pixels (top margin grows on notched phones).
const BASE_MARGIN := 24.0
## Highest position of the message area.
const MESSAGE_TOP := 270.0

## Messages with a higher priority are shown first.
const PRIORITY_EVOLUTION := 3
const PRIORITY_HINT := 2
const PRIORITY_NEWS := 1

## Seconds a message stays on screen.
const TIME_EVOLUTION := 1.8
const TIME_HINT := 2.6
const TIME_BIOME := 1.6
const TIME_ACHIEVEMENT := 2.2
const FADE_IN := 0.25
const FADE_OUT := 0.4

@onready var _margin: MarginContainer = %Margin
@onready var _stats: PanelContainer = %Stats
@onready var _score_label: Label = %ScoreLabel
@onready var _info_label: Label = %InfoLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _stage_label: Label = %StageLabel
@onready var _next_bar: ProgressBar = %NextBar
@onready var _pause_button: Button = %PauseButton
@onready var _banner_holder: VBoxContainer = %BannerHolder
@onready var _banner: Label = %Banner
@onready var _message: PanelContainer = %Message
@onready var _message_medal: Medal = %MessageMedal
@onready var _message_label: Label = %MessageLabel

## Waiting messages: {priority, text, time, id, icon}.
var _queue: Array[Dictionary] = []
## The message on screen, or empty.
var _current: Dictionary = {}
var _tween: Tween = null


func _ready() -> void:
	var root: Control = $Root
	root.theme = UITheme.make_theme()

	_style_banner()
	_banner.visible = false
	_message.visible = false

	_pause_button.pressed.connect(_on_pause_pressed)
	_pause_button.gui_input.connect(_on_pause_button_input)

	GameState.score_changed.connect(_on_score_changed)
	GameState.scales_changed.connect(_on_scales_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	Progress.achievement_unlocked.connect(_on_achievement_unlocked)
	Settings.changed.connect(_on_setting_changed)

	_refresh()

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_stats.resized.connect(_place_messages)
	_place_messages()


# --- Messages -------------------------------------------------------------------

## Shows a short help message. The same id is never queued twice.
func show_hint(id: StringName, text: String) -> void:
	if _current.get("id", &"") == id:
		return
	for item in _queue:
		if item["id"] == id:
			return
	_push(PRIORITY_HINT, text, TIME_HINT, id)


## Announces the biome the koi has just entered.
func show_biome(biome_name: String) -> void:
	_push(PRIORITY_NEWS, biome_name, TIME_BIOME, StringName("biome " + biome_name))


func _push(priority: int, text: String, time: float, id: StringName, icon: StringName = &"") -> void:
	var item: Dictionary = {"priority": priority, "text": text, "time": time, "id": id, "icon": icon}
	var at: int = 0
	while at < _queue.size() and int(_queue[at]["priority"]) >= priority:
		at += 1
	_queue.insert(at, item)
	if _current.is_empty():
		_show_next()
	elif priority >= PRIORITY_HINT and priority > int(_current["priority"]):
		# Urgent: cut the current one short and show it again right after,
		# ahead of waiting messages that matter no more than it does.
		var back: int = 0
		while back < _queue.size() and int(_queue[back]["priority"]) > int(_current["priority"]):
			back += 1
		_queue.insert(back, _current)
		_show_next()


func _show_next() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_banner.visible = false
	_message.visible = false
	_current = {}
	if _queue.is_empty():
		return
	_current = _queue.pop_front()

	var target: Control
	if int(_current["priority"]) == PRIORITY_EVOLUTION:
		_banner.text = _current["text"]
		target = _banner
	else:
		_message_label.text = _current["text"]
		var icon: StringName = _current["icon"]
		_message_medal.visible = icon != &""
		if _message_medal.visible:
			_message_medal.show_medal(icon, false)
		target = _message
	target.visible = true

	var fade: bool = not UITheme.reduced_motion()
	target.modulate.a = 0.0 if fade else 1.0
	_tween = create_tween()
	if fade:
		_tween.tween_property(target, "modulate:a", 1.0, FADE_IN)
	_tween.tween_interval(float(_current["time"]))
	if fade:
		_tween.tween_property(target, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(_show_next)


func _on_achievement_unlocked(id: StringName) -> void:
	for achievement in Progress.all_achievements():
		if achievement["id"] == id:
			_push(PRIORITY_NEWS, "Achievement!\n%s" % achievement["title"], TIME_ACHIEVEMENT,
					id, achievement["icon"])
			return


# --- Stats ----------------------------------------------------------------------

## Re-reads all values from GameState.
func _refresh() -> void:
	_score_label.text = str(GameState.score)
	_info_label.text = "%d m" % GameState.height_m
	_scales_label.text = str(GameState.scales)
	_stage_label.text = GameState.stage_name()

	var next: int = GameState.stage + 1
	_next_bar.visible = next < Config.EVOLUTION_HEIGHTS.size()
	if _next_bar.visible:
		var from: float = Config.EVOLUTION_HEIGHTS[GameState.stage]
		var to: float = Config.EVOLUTION_HEIGHTS[next]
		_next_bar.value = clampf((GameState.height_m - from) / (to - from), 0.0, 1.0)


func _on_score_changed(_score: int) -> void:
	# Score changes whenever the height does, so refresh everything.
	_refresh()


func _on_scales_changed(_scales: int) -> void:
	_refresh()


func _on_stage_changed(stage: int) -> void:
	_refresh()
	if stage <= 0:
		return
	var became: String = GameState.stage_name(stage)
	var fish: String = Species.short_name_of(Progress.equipped_fish()).to_lower()
	_push(PRIORITY_EVOLUTION, "The %s becomes %s\n%s!" % [fish, Species.article_for(became), became],
			TIME_EVOLUTION, &"evolution")


func _on_setting_changed(_key: StringName) -> void:
	UITheme.make_theme()
	_style_banner()


## The evolution banner sits on the same paper as the other messages.
func _style_banner() -> void:
	var root: Control = $Root
	_banner.add_theme_stylebox_override("normal", root.theme.get_stylebox("panel", &"Plaque"))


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
	_place_messages.call_deferred()


## Keeps the messages below the stats, also with large text and a notch.
func _place_messages() -> void:
	var below: float = float(_margin.get_theme_constant("margin_top")) + _stats.size.y + 20.0
	_banner_holder.offset_top = maxf(MESSAGE_TOP, below)
	_banner_holder.offset_bottom = _banner_holder.offset_top + 160.0
