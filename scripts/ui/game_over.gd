extends CanvasLayer
## Game-over overlay. A height good enough for the leaderboard asks for initials
## first; then the results, the best five and Try Again / Main Menu are shown.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const NameEntry := preload("res://scripts/ui/name_entry.gd")
const Leaderboard := preload("res://scripts/ui/leaderboard_screen.gd")
const BreakReminder := preload("res://scripts/ui/break_reminder.gd")
const Prize := preload("res://scripts/ui/prize.gd")

## With more unlocked achievements, only the best prizes are named.
const LISTED_UNLOCKS := 2

@onready var _root: Control = $Root
@onready var _panel: Control = $Root/Center/Panel
@onready var _title: Label = %Title
@onready var _height_label: Label = %HeightLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _stage_label: Label = %StageLabel
@onready var _best_label: Label = %BestLabel
@onready var _unlocked_box: VBoxContainer = %Unlocked
@onready var _entry_holder: VBoxContainer = %EntryHolder
@onready var _table_holder: VBoxContainer = %TableHolder
@onready var _buttons: VBoxContainer = %Buttons
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton

## Achievements unlocked during this run: {title, reward}.
var _unlocked: Array[Dictionary] = []
## The name entry while a leaderboard place is waiting for initials.
var _entry: NameEntry = null
var _reminder: BreakReminder = null


func _ready() -> void:
	_root.theme = UITheme.make_theme()

	_restart_button.pressed.connect(_on_restart_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	_panel.resized.connect(_fit_panel, CONNECT_DEFERRED)
	Progress.achievement_unlocked.connect(_on_achievement_unlocked)
	visible = false
	_reminder = BreakReminder.new()
	_reminder.name = "BreakReminder"
	add_child(_reminder)
	# Never over the initials entry.
	_reminder.can_show = func() -> bool: return visible and _entry == null
	_reminder.break_chosen.connect(GameState.go_to_menu)
	_reminder.closed.connect(_on_reminder_closed)


## Leaving or closing the app during name entry must not lose the result.
func _exit_tree() -> void:
	_save_entry()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _entry != null:
		_on_name_confirmed(_entry.initials())


## Fills in the results from GameState and shows the overlay.
func show_results() -> void:
	var fish: String = Species.short_name_of(Progress.equipped_fish()).to_lower()
	_title.text = "New record!" if GameState.new_record else "The %s falls back..." % fish
	_height_label.text = "%d m" % GameState.height_m
	_scales_label.text = "Golden scales: %d" % GameState.scales
	_stage_label.text = "Reached: %s" % GameState.stage_name()
	_best_label.text = "Best: %d m" % GameState.best_height_m
	_show_unlocked()
	visible = true

	if Progress.qualifies(GameState.height_m):
		_ask_name()
	else:
		_show_table(-1)

	# CanvasLayer has no modulate, so fade the top Control instead.
	if not UITheme.reduced_motion():
		_root.modulate.a = 0.0
		create_tween().tween_property(_root, "modulate:a", 1.0, 0.35)


func _ask_name() -> void:
	if not GameState.new_record:
		_title.text = "A top five climb!"
	_scales_label.visible = false
	_stage_label.visible = false
	_best_label.visible = false
	_table_holder.visible = false
	_buttons.visible = false
	_entry_holder.visible = true
	_entry = NameEntry.new()
	_entry.name = "NameEntry"
	_entry_holder.add_child(_entry)
	_entry.confirmed.connect(_on_name_confirmed)
	_entry.setup(Progress.last_name)


## Adds the waiting result to the leaderboard. Returns its rank, or -1.
func _save_entry() -> int:
	if _entry == null:
		return -1
	var initials: String = _entry.initials()
	_entry = null
	return Progress.add_leaderboard_entry(initials, GameState.height_m, GameState.stage)


func _on_name_confirmed(_initials: String) -> void:
	var rank: int = _save_entry()
	for child in _entry_holder.get_children():
		child.queue_free()
	_show_table(rank)


func _show_table(rank: int) -> void:
	_entry_holder.visible = false
	_scales_label.visible = true
	_stage_label.visible = true
	for child in _table_holder.get_children():
		_table_holder.remove_child(child)
		child.queue_free()
	var entries: Array[Dictionary] = Progress.leaderboard()
	_table_holder.visible = not entries.is_empty()
	if not entries.is_empty():
		_table_holder.add_child(Leaderboard.build_table(entries, rank, false))
	# The table already shows the best height.
	_best_label.visible = entries.is_empty()
	_buttons.visible = true
	_fit_panel.call_deferred()
	_restart_button.grab_focus()
	_reminder.offer()


func _on_reminder_closed() -> void:
	if _buttons.visible:
		_restart_button.grab_focus()


func _on_achievement_unlocked(id: StringName) -> void:
	for achievement in Progress.all_achievements():
		if achievement["id"] == id:
			_unlocked.append({"title": achievement["title"], "reward": achievement["reward"]})
			break
	if visible:
		_show_unlocked()


## One line per achievement with its prize. With many, the best prizes and one
## line for the rest.
func _show_unlocked() -> void:
	for child in _unlocked_box.get_children():
		_unlocked_box.remove_child(child)
		child.queue_free()
	_unlocked_box.visible = not _unlocked.is_empty()
	var best: Array[Dictionary] = _unlocked.duplicate()
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["reward"] > b["reward"])
	for item in best.slice(0, LISTED_UNLOCKS):
		_add_unlock_line(str(item["title"]), int(item["reward"]))
	var more: int = best.size() - LISTED_UNLOCKS
	if more <= 0:
		return
	var total: int = 0
	for item in best:
		total += int(item["reward"])
	var line: HBoxContainer = Prize.line("and %d more, +%d in total" % [more, total])
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_unlocked_box.add_child(line)


func _add_unlock_line(title: String, reward: int) -> void:
	var row: HBoxContainer
	if reward > 0:
		row = Prize.line("+%d" % reward)
	else:
		row = HBoxContainer.new()
	var label := Label.new()
	label.name = "Title"
	label.theme_type_variation = &"SmallLabel"
	label.text = title
	# A long title is cut short rather than widening the panel.
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.move_child(label, 0)
	_unlocked_box.add_child(row)


## With large text on a short screen, the least needed lines give way so that
## the buttons stay in view.
func _fit_panel() -> void:
	for label: Label in [_stage_label, _scales_label]:
		if _panel.get_combined_minimum_size().y <= _root.size.y:
			return
		label.visible = false


func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_menu()
