extends CanvasLayer
## Game-over overlay. A height good enough for the leaderboard asks for initials
## first; then the results, the achievements of the run, the best five and
## Try Again / Main Menu are shown.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const NameEntry := preload("res://scripts/ui/name_entry.gd")
const Leaderboard := preload("res://scripts/ui/leaderboard_screen.gd")
const BreakReminder := preload("res://scripts/ui/break_reminder.gd")
const Prize := preload("res://scripts/ui/prize.gd")
const Medal := preload("res://scripts/ui/medal.gd")
const SecretReveal := preload("res://scripts/ui/secret_reveal.gd")

## Initials that bring someone silly along.
const SILLY_NAME := "LOL"
## Achievement rows in view before the list scrolls.
const ROWS_IN_VIEW := 3
## Size of the small medal of a row, before the text size setting.
const MEDAL_SIZE := Vector2(44.0, 50.0)
## The gamepad's B cannot leave sooner than this after the results appear.
const RESULTS_ARM_MSEC := 700

@onready var _root: Control = $Root
@onready var _panel: Control = $Root/Center/Panel
@onready var _title: Label = %Title
@onready var _height_label: Label = %HeightLabel
@onready var _scales_label: Label = %ScalesLabel
@onready var _stage_label: Label = %StageLabel
@onready var _best_label: Label = %BestLabel
@onready var _achievements: VBoxContainer = %Achievements
@onready var _header: HBoxContainer = %AchievementsHeader
@onready var _scroll: ScrollContainer = %AchievementsScroll
@onready var _unlocked_box: VBoxContainer = %Unlocked
@onready var _entry_holder: VBoxContainer = %EntryHolder
@onready var _table_holder: VBoxContainer = %TableHolder
@onready var _buttons: VBoxContainer = %Buttons
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton

## Achievements unlocked during this run: {title, reward, icon}.
var _unlocked: Array[Dictionary] = []
## The "+N" of all of them, or null.
var _total: Control = null
## The name entry while a leaderboard place is waiting for initials.
var _entry: NameEntry = null
var _reminder: BreakReminder = null
var _reveal: SecretReveal = null
var _results_at := 0


func _ready() -> void:
	_root.theme = UITheme.make_theme()

	_restart_button.pressed.connect(_on_restart_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	_panel.resized.connect(_fit_panel, CONNECT_DEFERRED)
	# Wrapped titles only know their height once they have a width.
	_unlocked_box.resized.connect(_fit_panel, CONNECT_DEFERRED)
	Progress.achievement_unlocked.connect(_on_achievement_unlocked)
	visible = false
	_reminder = BreakReminder.new()
	_reminder.name = "BreakReminder"
	add_child(_reminder)
	# Never over the initials entry or the reveal.
	_reminder.can_show = func() -> bool: return visible and _entry == null and _reveal == null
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
	_achievements.visible = false
	_table_holder.visible = false
	_buttons.visible = false
	_entry_holder.visible = true
	_entry = NameEntry.new()
	_entry.name = "NameEntry"
	_entry_holder.add_child(_entry)
	_entry.confirmed.connect(_on_player_confirmed)
	_entry.setup(Progress.last_name)


## Adds the waiting result to the leaderboard. Returns its rank, or -1.
func _save_entry() -> int:
	if _entry == null:
		return -1
	var initials: String = _entry.initials()
	_entry = null
	return Progress.add_leaderboard_entry(initials, GameState.height_m, GameState.stage)


## The Android back button with the initials showing: confirms them and stays.
func back_confirms_entry() -> bool:
	if _entry == null:
		return false
	# Deferred, so a reveal that opens does not get this same press.
	_confirm_on_back.call_deferred()
	return true


## It is the player's own OK only if the entry was ready for one.
func _confirm_on_back() -> void:
	if _entry == null:
		return
	if _entry.is_armed():
		AudioManager.play_sfx(&"click")
		_on_player_confirmed(_entry.initials())
	else:
		_on_name_confirmed(_entry.initials())


## True when B (or Esc) may leave the results for the main menu.
func can_cancel() -> bool:
	return visible and _buttons.visible and _entry == null and _reveal == null \
			and not _reminder.is_open() \
			and Time.get_ticks_msec() - _results_at >= RESULTS_ARM_MSEC


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and can_cancel():
		get_viewport().set_input_as_handled()
		_on_menu_pressed()


## Only the player's own OK counts, not a name saved while the app is left.
func _on_player_confirmed(initials: String) -> void:
	var found: bool = initials == SILLY_NAME and Progress.unlock_secret(&"sole")
	_on_name_confirmed(initials)
	if found:
		_show_reveal()


## Over the results, which are complete underneath; nothing of the sole is
## loaded before this.
func _show_reveal() -> void:
	_reveal = SecretReveal.new()
	_reveal.name = "SecretReveal"
	_reveal.setup(&"sole", "Someone silly is on the board!",
			"You signed as %s, and a sole came to see who is so silly." % SILLY_NAME)
	add_child(_reveal)
	_reveal.closed.connect(_on_reveal_closed)
	_reveal.open()
	AudioManager.play_sfx(&"evolve")


func _on_reveal_closed() -> void:
	_reveal.queue_free()
	_reveal = null
	_restart_button.grab_focus()
	_reminder.offer()


func _on_name_confirmed(_initials: String) -> void:
	var rank: int = _save_entry()
	for child in _entry_holder.get_children():
		child.queue_free()
	_show_table(rank)


func _show_table(rank: int) -> void:
	_entry_holder.visible = false
	_scales_label.visible = true
	_stage_label.visible = true
	_achievements.visible = not _unlocked.is_empty()
	_scroll.scroll_vertical = 0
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
	_results_at = Time.get_ticks_msec()
	_fit_panel.call_deferred()
	_restart_button.grab_focus()
	_reminder.offer()


func _on_reminder_closed() -> void:
	if _buttons.visible:
		_restart_button.grab_focus()


func _on_achievement_unlocked(id: StringName) -> void:
	for achievement in Progress.all_achievements():
		if achievement["id"] == id:
			_unlocked.append({"title": achievement["title"], "reward": achievement["reward"],
					"icon": achievement["icon"]})
			break
	if visible:
		_show_unlocked()
		if _entry == null:
			_achievements.visible = true
			_fit_panel.call_deferred()


## Every achievement of the run, the best prizes first, and their total.
func _show_unlocked() -> void:
	for child in _unlocked_box.get_children():
		_unlocked_box.remove_child(child)
		child.queue_free()
	if _total != null:
		_header.remove_child(_total)
		_total.queue_free()
		_total = null
	_achievements.visible = not _unlocked.is_empty()
	var sorted: Array[Dictionary] = _unlocked.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["reward"] > b["reward"])
	var total: int = 0
	for item in sorted:
		_add_unlock_row(item)
		total += int(item["reward"])
	if sorted.size() > 1:
		_total = Prize.line("+%d" % total)
		_total.name = "Total"
		_header.add_child(_total)


## Small medal, name, prize. The row lets a finger drag scroll the list.
func _add_unlock_row(item: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 10)
	var medal := Medal.new()
	medal.custom_minimum_size = MEDAL_SIZE * UITheme.text_scale()
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.show_medal(item["icon"], false)
	row.add_child(medal)
	var label := Label.new()
	label.name = "Title"
	label.theme_type_variation = &"SmallLabel"
	label.text = str(item["title"])
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 340.0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var prize: HBoxContainer = Prize.line("+%d" % int(item["reward"]))
	prize.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prize)
	_unlocked_box.add_child(row)


## Height of the first `count` rows; a fraction shows a part of the next one.
func _rows_height(count: float) -> float:
	var height: float = 0.0
	var gap: float = float(_unlocked_box.get_theme_constant("separation"))
	var left: float = count
	for row: Control in _unlocked_box.get_children():
		if left <= 0.0:
			break
		if height > 0.0:
			height += gap
		height += row.get_combined_minimum_size().y * minf(left, 1.0)
		left -= 1.0
	return ceilf(height)


## With more rows than fit, part of the next one and the scrollbar show that
## the list scrolls.
func _set_list_height(height: float) -> void:
	_scroll.custom_minimum_size.y = height
	var scrolls: bool = height < _rows_height(float(_unlocked_box.get_child_count()))
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if scrolls \
			else ScrollContainer.SCROLL_MODE_AUTO


## With large text or a long list on a short screen, the least needed parts
## give way so that the buttons stay in view.
func _fit_panel() -> void:
	if _entry != null or not _buttons.visible:
		return
	_stage_label.visible = true
	_scales_label.visible = true
	_table_holder.visible = _table_holder.get_child_count() > 0
	var rows: int = _unlocked_box.get_child_count()
	_set_list_height(_rows_height(ROWS_IN_VIEW + 0.5 if rows > ROWS_IN_VIEW else float(rows)))
	for label: Label in [_stage_label, _scales_label]:
		if _excess() <= 0.0:
			return
		label.visible = false
	if rows > 1 and _excess() > 0.0:
		_set_list_height(maxf(_rows_height(1.5), _scroll.custom_minimum_size.y - _excess()))
	if _excess() > 0.0:
		# The leaderboard stays available in the main menu.
		_table_holder.visible = false


## How much taller than the screen the panel is.
func _excess() -> float:
	return _panel.get_combined_minimum_size().y - _root.size.y


func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.go_to_menu()
