extends CanvasLayer
## Game-over overlay. A score good enough for the leaderboard asks for initials
## first; then the results, the best five and Try Again / Main Menu are shown.

const Config := preload("res://scripts/config.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const NameEntry := preload("res://scripts/ui/name_entry.gd")
const Leaderboard := preload("res://scripts/ui/leaderboard_screen.gd")

@onready var _root: Control = $Root
@onready var _title: Label = %Title
@onready var _score_label: Label = %ScoreLabel
@onready var _height_label: Label = %HeightLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _stage_label: Label = %StageLabel
@onready var _best_label: Label = %BestLabel
@onready var _unlocked_label: Label = %UnlockedLabel
@onready var _entry_holder: VBoxContainer = %EntryHolder
@onready var _table_holder: VBoxContainer = %TableHolder
@onready var _buttons: VBoxContainer = %Buttons
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton

## Titles of the achievements unlocked during this run.
var _unlocked: Array[String] = []
## The name entry while a leaderboard place is waiting for initials.
var _entry: NameEntry = null


func _ready() -> void:
	_root.theme = UITheme.make_theme()

	_restart_button.pressed.connect(_on_restart_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	Progress.achievement_unlocked.connect(_on_achievement_unlocked)
	visible = false


## Leaving or closing the app during name entry must not lose the score.
func _exit_tree() -> void:
	_save_entry()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _entry != null:
		_on_name_confirmed(_entry.initials())


## Fills in the results from GameState and shows the overlay.
func show_results() -> void:
	var fish: String = Species.short_name_of(Progress.equipped_fish()).to_lower()
	_title.text = "New record!" if GameState.new_record else "The %s falls back..." % fish
	_score_label.text = str(GameState.score)
	_height_label.text = "Height: %d m" % GameState.height_m
	_scales_label.text = "Golden scales: %d  (+%d)" % [GameState.scales, GameState.scales * Config.SCALE_SCORE]
	_stage_label.text = "Reached: %s" % GameState.stage_name()
	_best_label.text = "Best: %d" % GameState.high_score
	_show_unlocked()
	visible = true

	if GameState.score > 0 and Progress.qualifies(GameState.score):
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


## Adds the waiting score to the leaderboard. Returns its rank, or -1.
func _save_entry() -> int:
	if _entry == null:
		return -1
	var initials: String = _entry.initials()
	_entry = null
	return Progress.add_leaderboard_entry(initials, GameState.score, GameState.height_m, GameState.stage)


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
	# The table already shows the best score.
	_best_label.visible = entries.is_empty()
	_buttons.visible = true
	_restart_button.grab_focus()


func _on_achievement_unlocked(id: StringName) -> void:
	for achievement in Progress.all_achievements():
		if achievement["id"] == id:
			_unlocked.append(str(achievement["title"]))
			break
	if visible:
		_show_unlocked()


func _show_unlocked() -> void:
	_unlocked_label.visible = not _unlocked.is_empty()
	if _unlocked.size() > 2:
		_unlocked_label.text = "%d achievements unlocked!" % _unlocked.size()
	elif not _unlocked.is_empty():
		_unlocked_label.text = "Unlocked: " + ", ".join(_unlocked)


func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_menu()
