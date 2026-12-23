extends "res://scripts/ui/overlay_screen.gd"
## The best five climbs on this device. build_table() is shared with the game
## over screen.

const Species := preload("res://scripts/species.gd")

const COLUMN_RANK := 56.0
const COLUMN_NAME := 130.0
const COLUMN_HEIGHT := 150.0


func _ready() -> void:
	super()
	_title.text = "Best Climbs"


func _refresh() -> void:
	_clear_content()
	var entries: Array[Dictionary] = Progress.leaderboard()
	if entries.is_empty():
		var empty := Label.new()
		empty.name = "EmptyLabel"
		empty.text = "No climbs yet.\nThe first one is yours:\npress Play and leap!"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(0, 360)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_content.add_child(empty)
		return
	_content.add_child(build_table(entries, -1, true))


## A table of leaderboard entries. `highlight` is a rank (0 = first) or -1.
## With `detailed` every row also names the stage reached.
static func build_table(entries: Array[Dictionary], highlight: int, detailed: bool) -> VBoxContainer:
	var table := VBoxContainer.new()
	table.name = "Table"
	table.add_theme_constant_override("separation", 6)
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var row := PanelContainer.new()
		row.name = "Row%d" % i
		row.theme_type_variation = &"RowHighlight" if i == highlight else &"Row"
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 0)
		row.add_child(lines)
		var line := HBoxContainer.new()
		lines.add_child(line)
		_cell(line, "%d." % (i + 1), COLUMN_RANK, HORIZONTAL_ALIGNMENT_LEFT)
		_cell(line, str(entry["name"]), COLUMN_NAME, HORIZONTAL_ALIGNMENT_LEFT)
		var height: Label = _cell(line, "%d m" % int(entry["height_m"]), COLUMN_HEIGHT,
				HORIZONTAL_ALIGNMENT_RIGHT)
		height.theme_type_variation = &"SmallLabel"
		var score: Label = _cell(line, str(int(entry["score"])), 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
		score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if detailed:
			var stage := Label.new()
			stage.theme_type_variation = &"SmallLabel"
			var fish := StringName(str(entry.get("fish", Species.DEFAULT)))
			var reached: String = GameState.stage_name(int(entry["stage"]), fish)
			# The dragon has one name, so say which fish it was.
			if reached == "Dragon" and Species.short_name_of(fish) != "Koi":
				reached = "Dragon (%s)" % Species.short_name_of(fish)
			stage.text = "      %s" % reached
			lines.add_child(stage)
		table.add_child(row)
	return table


static func _cell(line: HBoxContainer, text: String, width: float, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(width, 0)
	label.horizontal_alignment = align
	line.add_child(label)
	return label
