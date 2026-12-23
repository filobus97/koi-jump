extends "res://scripts/ui/overlay_screen.gd"
## Credits and the licence notices of the game, the font and the engine. The
## texts are long, so they are added over a few frames. Freed by its opener.

const SOURCE_URL := "https://github.com/filobus97/koi-jump"
const CHARS_PER_FRAME := 2500
const SCROLL_STEP := 200
## Open Sans is built into the engine but missing from its list of components.
## Its licence text (OFL-1.1) is among the engine's licence texts.
const FONT_NOTICE := "Font: Open Sans, Copyright 2020 The Open Sans Project Authors " \
		+ "(https://github.com/googlefonts/opensans), SIL Open Font License 1.1."

var _scroll: ScrollContainer = null
var _list: VBoxContainer = null
## Texts still to be added: [text, label variation].
var _pending: Array[Array] = []


func _init() -> void:
	super()
	layer = 35


func _ready() -> void:
	super()
	_title.text = "Credits"
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 12
	_scroll.focus_mode = Control.FOCUS_ALL
	_scroll.draw.connect(_draw_focus)
	_scroll.focus_entered.connect(_scroll.queue_redraw)
	_scroll.focus_exited.connect(_scroll.queue_redraw)
	_content.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 26)
	pad.add_theme_constant_override("margin_right", 26)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	_scroll.add_child(pad)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.add_theme_constant_override("separation", 14)
	pad.add_child(_list)
	_scroll.focus_neighbor_bottom = _scroll.get_path_to(_close_button)
	_close_button.focus_neighbor_top = _close_button.get_path_to(_scroll)


func open() -> void:
	super()
	_scroll.grab_focus()


func is_complete() -> bool:
	return _pending.is_empty()


func _refresh() -> void:
	_scroll.custom_minimum_size.y = _list_height() - 16.0
	_scroll.scroll_vertical = 0
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_pending = _texts()
	_add_some()


func _process(_delta: float) -> void:
	if visible and not _pending.is_empty():
		_add_some()


func _add_some() -> void:
	var added: int = 0
	while not _pending.is_empty() and added < CHARS_PER_FRAME:
		var item: Array = _pending.pop_front()
		var label := Label.new()
		label.text = item[0]
		label.theme_type_variation = item[1]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(label)
		added += label.text.length()


func _texts() -> Array[Array]:
	var out: Array[Array] = []
	out.append(["Koi Jump", &"HeaderLabel"])
	for text: String in ["Copyright (C) 2026 Koi Jump contributors",
			"Code: free software under the GNU General Public License, version 3 or "
			+ "later. It comes without any warranty.",
			"Art, music and sounds: Creative Commons BY-SA 4.0 "
			+ "(https://creativecommons.org/licenses/by-sa/4.0/).",
			"Source: " + SOURCE_URL,
			"Made with Godot Engine.", FONT_NOTICE]:
		out.append([text, &"SmallLabel"])

	out.append(["Godot Engine", &"HeaderLabel"])
	_paragraphs(out, Engine.get_license_text())

	out.append(["Components", &"HeaderLabel"])
	for component: Dictionary in Engine.get_copyright_info():
		var lines: Array[String] = [str(component["name"])]
		var licences: Array[String] = []
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				var line: String = "Copyright " + holder
				if not lines.has(line):
					lines.append(line)
			if not licences.has(str(part["license"])):
				licences.append(str(part["license"]))
		lines.append("Licence: " + ", ".join(licences))
		out.append(["\n".join(lines), &"SmallLabel"])

	out.append(["Licence texts", &"HeaderLabel"])
	# The game's own licences; the presets include these two files.
	for path: String in ["res://LICENSE", "res://assets/LICENSE"]:
		_paragraphs(out, FileAccess.get_file_as_string(path))
	var full: Dictionary = Engine.get_license_info()
	var names: Array = full.keys()
	names.sort()
	for licence: String in names:
		out.append([licence, &"HeaderLabel"])
		_paragraphs(out, full[licence])
	return out


## One label per paragraph, without the fixed line breaks inside it.
func _paragraphs(out: Array[Array], text: String) -> void:
	for paragraph in text.split("\n\n", false):
		out.append([paragraph.strip_edges().replace("\n", " "), &"SmallLabel"])


## Up and down scroll the text; at either end they move the focus on.
func _input(event: InputEvent) -> void:
	if visible and _scroll.has_focus():
		var step: int = 0
		if event.is_action_pressed("ui_down", true):
			step = SCROLL_STEP
		elif event.is_action_pressed("ui_up", true):
			step = -SCROLL_STEP
		var before: int = _scroll.scroll_vertical
		if step != 0:
			_scroll.scroll_vertical = before + step
			if _scroll.scroll_vertical != before:
				get_viewport().set_input_as_handled()
				return
	super(event)


func _draw_focus() -> void:
	if _scroll.has_focus():
		_scroll.draw_style_box(_root.theme.get_stylebox("focus", "Button"),
				Rect2(Vector2.ZERO, _scroll.size))
