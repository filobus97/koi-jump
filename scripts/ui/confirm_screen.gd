extends "res://scripts/ui/overlay_screen.gd"
## Asks before the progress is replaced: now against the other side. The focus
## starts on Cancel. Freed by its opener on `closed`.

signal confirmed

var _heading: String
var _rows: Array
var _other_name: String
var _note: String
var _confirm_text: String


func _init(title: String = "", other_name: String = "", rows: Array = [],
		note: String = "", confirm_text: String = "") -> void:
	super()
	layer = 35
	name = "Confirm"
	_other_name = other_name
	_rows = rows
	_note = note
	_confirm_text = confirm_text
	_heading = title


func _ready() -> void:
	super()
	_title.text = _heading
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	_content.add_child(grid)
	for row: Array in [["", "Now", _other_name]] + _rows:
		for i in row.size():
			var label := Label.new()
			label.text = row[i]
			label.theme_type_variation = &"SmallLabel" if i == 0 or row[0] == "" else &""
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if i > 0:
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var note := Label.new()
	note.text = _note
	note.theme_type_variation = &"SmallLabel"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(note)
	var yes := Button.new()
	yes.name = "ConfirmButton"
	yes.text = _confirm_text
	yes.custom_minimum_size = Vector2(420, 96)
	yes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	yes.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		confirmed.emit()
		close())
	_content.add_child(yes)
	_close_button.name = "CancelButton"
	_close_button.text = "Cancel"
