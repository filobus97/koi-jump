extends CanvasLayer
## Base of the full-screen menus (leaderboard, achievements): a paper panel
## with a title, a content area and a Back button.
##
## Openers call open() and restore their focus on `closed`. Back / Esc close
## the screen. An opener that also reacts to the Android back button must do
## nothing while is_open() is true.

signal closed

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const PANEL_WIDTH := 680.0
const MAX_HEIGHT := 1240.0

var _root: Control = null
## Subclasses add their widgets here.
var _content: VBoxContainer = null
var _title: Label = null
var _close_button: Button = null


func _init() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_root = Control.new()
	_root.theme = UITheme.make_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.08, 0.1, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(PANEL_WIDTH - 100.0, 0)
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	box.add_child(_content)

	_close_button = Button.new()
	_close_button.text = "Back"
	_close_button.custom_minimum_size = Vector2(420, 96)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(_on_close_pressed)
	box.add_child(_close_button)

	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Height in pixels available for a scrolling list inside the panel.
func _list_height() -> float:
	var view_h: float = minf(_root.get_viewport_rect().size.y, MAX_HEIGHT)
	return view_h - 300.0 - float(UITheme.scaled(90))


func open() -> void:
	visible = true
	_refresh()
	_close_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Subclasses fill _content here; called on every open().
func _refresh() -> void:
	pass


func _clear_content() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") \
			or (InputMap.has_action("pause") and event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_on_close_pressed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		# Deferred, so is_open() stays true while others handle the same press.
		close.call_deferred()


## Keeps keyboard and gamepad focus inside this screen.
func _on_focus_changed(control: Control) -> void:
	if visible and control != null and not _root.is_ancestor_of(control):
		_close_button.grab_focus.call_deferred()


func _on_close_pressed() -> void:
	AudioManager.play_sfx(&"click")
	close()
