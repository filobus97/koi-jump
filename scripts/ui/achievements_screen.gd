extends "res://scripts/ui/overlay_screen.gd"
## Scrolling list of all achievements with medals and progress.

const Medal := preload("res://scripts/ui/medal.gd")
const Prize := preload("res://scripts/ui/prize.gd")


func _ready() -> void:
	super()
	_title.text = "Achievements"


func _refresh() -> void:
	_clear_content()
	var list: Array[Dictionary] = Progress.all_achievements()

	var count := Label.new()
	count.name = "CountLabel"
	count.text = "%d of %d unlocked" % [Progress.unlocked_count(), list.size()]
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(count)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.custom_minimum_size = Vector2(0, _list_height() - float(UITheme.scaled(48)) - 10.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	# A small finger movement still counts as a tap, a larger one scrolls.
	scroll.scroll_deadzone = 12
	_content.add_child(scroll)

	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)

	for achievement in list:
		rows.add_child(_build_row(achievement))
	_link_focus(rows)


func _build_row(achievement: Dictionary) -> PanelContainer:
	var id: StringName = achievement["id"]
	var unlocked: bool = Progress.is_unlocked(id)
	var hidden: bool = bool(achievement["secret"]) and not unlocked
	var target: int = int(achievement["target"])

	var row := PanelContainer.new()
	row.theme_type_variation = &"Row"
	row.focus_mode = Control.FOCUS_ALL
	# PASS lets a drag on the row scroll the list.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.draw.connect(_draw_focus.bind(row))
	row.focus_entered.connect(row.queue_redraw)
	row.focus_exited.connect(row.queue_redraw)

	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 16)
	row.add_child(line)

	var medal := Medal.new()
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.show_medal(&"secret" if hidden else StringName(achievement["icon"]), not unlocked)
	line.add_child(medal)

	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	line.add_child(text)

	_text_line(text, "???" if hidden else str(achievement["title"]), &"")
	_text_line(text, "A secret. Keep climbing." if hidden else str(achievement["description"]), &"SmallLabel")
	var reward: int = int(achievement["reward"])
	if reward > 0:
		text.add_child(Prize.line("Prize: +%d golden scales" % reward))
	# The state is written out, so it does not depend on colour.
	if unlocked:
		_text_line(text, "Unlocked", &"SmallLabel")
	elif hidden or target <= 1:
		_text_line(text, "Locked", &"SmallLabel")
	else:
		var progress := HBoxContainer.new()
		progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(progress)
		var bar := ProgressBar.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.show_percentage = false
		bar.max_value = target
		bar.value = Progress.progress_of(id)
		bar.custom_minimum_size = Vector2(0, 24)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		progress.add_child(bar)
		var amount := Label.new()
		amount.theme_type_variation = &"SmallLabel"
		amount.text = "%d / %d" % [Progress.progress_of(id), target]
		progress.add_child(amount)
	return row


func _text_line(parent: VBoxContainer, text: String, variation: StringName) -> void:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


func _draw_focus(row: PanelContainer) -> void:
	if row.has_focus():
		row.draw_style_box(row.get_theme_stylebox("focus", "Button"), Rect2(Vector2.ZERO, row.size))


## Up and down walk through the rows one by one, then reach the Back button.
func _link_focus(rows: VBoxContainer) -> void:
	var count: int = rows.get_child_count()
	if count == 0:
		return
	for i in count:
		var row: Control = rows.get_child(i)
		var above: Control = rows.get_child(maxi(i - 1, 0))
		var below: Control = _close_button
		if i + 1 < count:
			below = rows.get_child(i + 1)
		row.focus_neighbor_top = row.get_path_to(above)
		row.focus_neighbor_bottom = row.get_path_to(below)
	var last: Control = rows.get_child(count - 1)
	_close_button.focus_neighbor_top = _close_button.get_path_to(last)
