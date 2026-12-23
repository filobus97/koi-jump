extends VBoxContainer
## Arcade name entry: three big letters.
##
## Touch / mouse: the arrows above and below each letter. Keyboard: type, or
## arrows. Gamepad: left/right picks a letter, up/down changes it, A moves on.

signal confirmed(initials: String)

const ARROW_UP := preload("res://assets/art/ui/arrow_up.png")
const ARROW_DOWN := preload("res://assets/art/ui/arrow_down.png")

const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const LENGTH := 3
## Ignore confirming right after appearing, so a late key or tap cannot skip it.
const ARM_MSEC := 450
## Slowest step repeat of a held gamepad stick.
const STICK_REPEAT_MSEC := 180

var ok_button: Button = null

var _indices: Array[int] = [0, 0, 0]
var _boxes: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _cursor: int = 0
var _shown_at: int = 0
var _stick_at: int = 0


func _init() -> void:
	add_theme_constant_override("separation", 14)


func _ready() -> void:
	var columns := HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 20)
	add_child(columns)
	for i in LENGTH:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		columns.add_child(column)
		column.add_child(_arrow(ARROW_UP, i, 1))

		var box := PanelContainer.new()
		box.name = "Letter%d" % i
		box.theme_type_variation = &"Plaque"
		box.custom_minimum_size = Vector2(140, 124)
		box.focus_mode = Control.FOCUS_ALL
		box.focus_entered.connect(_on_box_focus.bind(i))
		box.focus_exited.connect(box.queue_redraw)
		box.gui_input.connect(_on_box_input.bind(i))
		box.draw.connect(_draw_focus.bind(box))
		var label := Label.new()
		label.theme_type_variation = &"BigLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(label)
		column.add_child(box)
		_boxes.append(box)
		_labels.append(label)

		column.add_child(_arrow(ARROW_DOWN, i, -1))

	ok_button = Button.new()
	ok_button.name = "OkButton"
	ok_button.text = "OK"
	ok_button.custom_minimum_size = Vector2(420, 100)
	ok_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_button.pressed.connect(_confirm)
	add_child(ok_button)

	for i in LENGTH:
		var box: PanelContainer = _boxes[i]
		var right: Control = ok_button
		if i + 1 < LENGTH:
			right = _boxes[i + 1]
		box.focus_neighbor_left = box.get_path_to(_boxes[maxi(i - 1, 0)])
		box.focus_neighbor_right = box.get_path_to(right)
	ok_button.focus_neighbor_top = ok_button.get_path_to(_boxes[LENGTH - 1])
	_update_letters()


## Shows `initial` (the last name used) and focuses the first letter.
func setup(initial: String) -> void:
	var text: String = initial.to_upper()
	for i in LENGTH:
		var at: int = ALPHABET.find(text[i]) if i < text.length() else -1
		_indices[i] = maxi(at, 0)
	_update_letters()
	_shown_at = Time.get_ticks_msec()
	_boxes[0].grab_focus()


func initials() -> String:
	var text: String = ""
	for index in _indices:
		text += ALPHABET[index]
	return text


func _arrow(icon: Texture2D, column: int, step: int) -> Button:
	var button := Button.new()
	button.name = "%s%d" % ["Up" if step > 0 else "Down", column]
	button.icon = icon
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(140, 96)
	# Keyboard and gamepad change letters with up / down instead.
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "Next letter" if step > 0 else "Previous letter"
	button.pressed.connect(_on_arrow_pressed.bind(column, step))
	return button


func _update_letters() -> void:
	for i in _labels.size():
		_labels[i].text = ALPHABET[_indices[i]]


func _change(column: int, step: int) -> void:
	_indices[column] = posmod(_indices[column] + step, ALPHABET.length())
	_update_letters()


func _on_arrow_pressed(column: int, step: int) -> void:
	AudioManager.play_sfx(&"click")
	_boxes[column].grab_focus()
	_change(column, step)


func _on_box_focus(column: int) -> void:
	_cursor = column
	_boxes[column].queue_redraw()


func _draw_focus(box: PanelContainer) -> void:
	if box.has_focus():
		box.draw_style_box(box.get_theme_stylebox("focus", "Button"), Rect2(Vector2.ZERO, box.size))


func _on_box_input(event: InputEvent, column: int) -> void:
	var step: int = 0
	if event.is_action_pressed("ui_up", true):
		step = 1
	elif event.is_action_pressed("ui_down", true):
		step = -1
	elif event.is_action_pressed("ui_accept"):
		_boxes[column].accept_event()
		if column + 1 < LENGTH:
			_boxes[column + 1].grab_focus()
		else:
			ok_button.grab_focus()
		return
	if step == 0:
		return
	_boxes[column].accept_event()
	if event is InputEventJoypadMotion:
		var now: int = Time.get_ticks_msec()
		if now - _stick_at < STICK_REPEAT_MSEC:
			return
		_stick_at = now
	_change(column, step)


## Typing letters and digits, before they reach the game's actions.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	if key.keycode == KEY_BACKSPACE:
		_boxes[maxi(_cursor - 1, 0)].grab_focus()
		get_viewport().set_input_as_handled()
		return
	if key.unicode <= 32 or key.unicode >= 128:
		return
	var at: int = ALPHABET.find(String.chr(key.unicode).to_upper())
	if at < 0:
		return
	get_viewport().set_input_as_handled()
	_indices[_cursor] = at
	_update_letters()
	if _cursor + 1 < LENGTH:
		_boxes[_cursor + 1].grab_focus()
	else:
		ok_button.grab_focus()


## False right after appearing, so a press meant for the game does nothing.
func is_armed() -> bool:
	return Time.get_ticks_msec() - _shown_at >= ARM_MSEC


func _confirm() -> void:
	if not is_armed():
		return
	AudioManager.play_sfx(&"click")
	confirmed.emit(initials())
