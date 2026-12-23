extends CanvasLayer
## In-game heads-up display: height, golden scales, the evolution meter, the
## pause button and short messages (evolution, hints, new biome, achievements).
##
## Every label/container ignores the mouse so touches reach the game for
## steering; only the pause button handles input. Everything stays in the upper
## part of the screen: the koi never climbs there for long, and the bottom is
## left to the touch buttons.

signal pause_requested

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const Medal := preload("res://scripts/ui/medal.gd")
const Meter := preload("res://scripts/ui/evolution_meter.gd")
const Prize := preload("res://scripts/ui/prize.gd")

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
## Achievement messages shown one by one; more are summed up in a single one,
## so that they never queue up for long.
const SINGLE_ACHIEVEMENTS := 2
const MORE_ID := &"more achievements"

@onready var _margin: MarginContainer = %Margin
@onready var _stats: PanelContainer = %Stats
@onready var _height_label: Label = %HeightLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _meter: Meter = %Meter
@onready var _message_text: VBoxContainer = %MessageText
@onready var _pause_button: Button = %PauseButton
@onready var _banner_holder: VBoxContainer = %BannerHolder
@onready var _banner: Label = %Banner
@onready var _message: PanelContainer = %Message
@onready var _message_medal: Medal = %MessageMedal
@onready var _message_label: Label = %MessageLabel

## Waiting messages: {priority, text, time, id, icon, prize, count}.
var _queue: Array[Dictionary] = []
## The message on screen, or empty.
var _current: Dictionary = {}
var _tween: Tween = null
## The prize line of the message on screen, or null.
var _prize: Control = null


func _ready() -> void:
	var root: Control = $Root
	root.theme = UITheme.make_theme()

	_style_banner()
	_banner.visible = false
	_message.visible = false

	_pause_button.pressed.connect(_on_pause_pressed)
	_pause_button.gui_input.connect(_on_pause_button_input)

	GameState.height_changed.connect(_on_height_changed)
	GameState.scales_changed.connect(_on_scales_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	Progress.achievement_unlocked.connect(_on_achievement_unlocked)
	Settings.changed.connect(_on_setting_changed)
	Progress.fish_changed.connect(_meter.set_fish)

	_meter.set_fish(Progress.equipped_fish())
	_meter.set_height(GameState.height_m, false)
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


func _push(priority: int, text: String, time: float, id: StringName, icon: StringName = &"",
		prize: int = 0) -> Dictionary:
	var item: Dictionary = {"priority": priority, "text": text, "time": time, "id": id,
			"icon": icon, "prize": prize, "count": 1}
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
	return item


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
		_show_prize(int(_current["prize"]))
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


## "+20" and the scale icon under an achievement message.
func _show_prize(amount: int) -> void:
	if _prize != null:
		_message_text.remove_child(_prize)
		_prize.queue_free()
		_prize = null
	if amount <= 0:
		return
	_prize = Prize.line("+%d" % amount, &"Label")
	_prize.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_message_text.add_child(_prize)


func _on_achievement_unlocked(id: StringName) -> void:
	for achievement in Progress.all_achievements():
		if achievement["id"] != id:
			continue
		var reward: int = int(achievement["reward"])
		if _message_of(MORE_ID).is_empty() and _single_achievements() < SINGLE_ACHIEVEMENTS:
			_push(PRIORITY_NEWS, "Achievement!\n%s" % achievement["title"], TIME_ACHIEVEMENT,
					StringName("achievement " + String(id)), achievement["icon"], reward)
		else:
			_add_to_summary(reward)
		return


## Achievement messages on screen or waiting.
func _single_achievements() -> int:
	var count: int = 0
	for item: Dictionary in [_current] + _queue:
		if String(item.get("id", "")).begins_with("achievement "):
			count += 1
	return count


## The message with this id, on screen or waiting; empty if there is none.
func _message_of(id: StringName) -> Dictionary:
	for item: Dictionary in [_current] + _queue:
		if item.get("id", &"") == id:
			return item
	return {}


func _add_to_summary(reward: int) -> void:
	var item: Dictionary = _message_of(MORE_ID)
	if item.is_empty():
		_push(PRIORITY_NEWS, "1 more achievement!", TIME_ACHIEVEMENT, MORE_ID, &"trophy", reward)
		return
	item["count"] = int(item["count"]) + 1
	item["prize"] = int(item["prize"]) + reward
	item["text"] = "%d more achievements!" % item["count"]
	if is_same(item, _current):
		_message_label.text = item["text"]
		_show_prize(int(item["prize"]))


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
