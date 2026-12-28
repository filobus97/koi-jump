extends "res://scripts/ui/overlay_screen.gd"
## Settings overlay. Open it with open(); every change applies at once.
##
## Choices and numbers are plain buttons (no dragging needed), at least 88 px
## tall, usable by touch, mouse, keyboard and gamepad. The list scrolls.
## Text size and high contrast come from the shared theme.

const RADIO_ON := preload("res://assets/art/ui/radio_on.png")
const RADIO_OFF := preload("res://assets/art/ui/radio_off.png")

const CreditsScreen := preload("res://scripts/ui/credits_screen.gd")
const ProgressGroup := preload("res://scripts/ui/progress_group.gd")
const TARGET := 92.0
const STEPPER_WIDTH := 150.0

const CONTROL_NAMES: Array[String] = ["Auto", "Tilt", "Drag", "Buttons"]
const CONTROL_HINTS: Array[String] = [
	"Drag a finger, or tilt the phone when not touching.",
	"Tilt the phone to steer. Without a tilt sensor, drag.",
	"Touch where the koi should go. Tilt is ignored.",
	"Hold the large arrows at the bottom. Tilt is ignored.",
]
const TEXT_SIZE_NAMES: Array[String] = ["Normal", "Large", "Largest"]

var _scroll: ScrollContainer
var _list: VBoxContainer
var _control_hint: Label
var _first: Button
var _credits_button: Button
## Only there while the credits are open.
var _credits: CreditsScreen = null
## Null where the progress cannot be moved.
var _progress_group: ProgressGroup = null
## Callables that copy the current values into the widgets.
var _refreshers: Array[Callable] = []
## Buttons line by line, top to bottom, for keyboard and gamepad focus.
var _focus_rows: Array[Array] = []


func _ready() -> void:
	super()
	_title.text = "Settings"
	_build()
	_link_focus()
	_refresh()
	Settings.changed.connect(_on_setting_changed)
	GameState.sound_changed.connect(_on_sound_changed)


func open() -> void:
	if is_open():
		return
	super()
	_scroll.scroll_vertical = 0
	if _progress_group != null:
		_progress_group.refresh()
	_first.grab_focus()


# --- Building -------------------------------------------------------------------

func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.scroll_deadzone = 24
	_content.add_child(_scroll)

	# Room around the rows for the focus ring and the scroll bar.
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	_scroll.add_child(pad)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 12)
	pad.add_child(_list)

	_add_sound()
	_add_controls()
	_add_comfort()
	_add_progress()
	_add_about()

	var reset := _button(_content, Button.new(), "Reset to defaults")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset.custom_minimum_size.x = 420.0
	reset.pressed.connect(_on_reset_pressed)
	_focus_rows.append([reset])
	_focus_rows.append([_close_button])


func _add_controls() -> void:
	_section("Steering")
	_label(_list, "Controls", &"")
	var grid := GridContainer.new()
	grid.columns = 2
	_list.add_child(grid)
	var line: Array = []
	for mode in CONTROL_NAMES.size():
		var button := _choice(grid, &"control_mode", CONTROL_NAMES[mode], mode)
		line.append(button)
		if line.size() == grid.columns:
			_focus_rows.append(line)
			line = []
	_control_hint = _hint("")
	_refreshers.append(func() -> void: _control_hint.text = CONTROL_HINTS[Settings.control_mode])
	_stepper(&"tilt_sensitivity", "Tilt sensitivity", 0.1,
			"Higher means less tilting is needed.")
	_toggle(&"invert_tilt", "Invert tilt", "Swaps left and right for tilt steering.")


func _add_comfort() -> void:
	_section("Comfort and vision")
	_stepper(&"game_speed", "Game speed", 0.1, "Slower speed gives more time to react.")
	_toggle(&"high_contrast", "High contrast", "Stronger outlines and a calmer background.")
	_toggle(&"color_marks", "Color blindness marks",
			"Line patterns show what each platform does; rings show pickups.")
	_toggle(&"landing_line", "Landing line",
			"Shows the line under your fish that lands on platforms.")
	_toggle(&"reduced_motion", "Reduced motion", "Less wobble, flashing and background movement.")
	_label(_list, "Text size", &"")
	for i in TEXT_SIZE_NAMES.size():
		_focus_rows.append([_choice(_list, &"text_scale", TEXT_SIZE_NAMES[i], Settings.TEXT_SCALES[i])])
	_toggle(&"vibration", "Vibration", "Short buzz on big events, on phones only.")
	_toggle(&"break_reminder", "Break reminder", "Suggests a pause after 20 minutes.")


func _add_sound() -> void:
	_section("Sound")
	var sound := _switch_row("All sound")
	_first = sound
	sound.pressed.connect(func() -> void:
		GameState.toggle_sound()
		AudioManager.play_sfx(&"click"))
	_refreshers.append(func() -> void: _show_switch(sound, GameState.sound_on))
	_stepper(&"music_volume", "Music volume", 0.1, "Only the music.")
	_stepper(&"sfx_volume", "Effects volume", 0.1, "Jumps, pickups and clicks.")


func _add_progress() -> void:
	if not ProgressGroup.is_supported():
		return
	_section("Progress")
	_progress_group = ProgressGroup.new()
	_list.add_child(_progress_group)
	_progress_group.host = self
	_progress_group.rows_changed.connect(_link_focus)
	# Deferred, so that the label has its place in the list first.
	_progress_group.told.connect(func(label: Control) -> void:
		_scroll.ensure_control_visible.call_deferred(label))
	for button: Button in [_progress_group.export_button, _progress_group.import_button,
			_progress_group.undo_button]:
		_focus_rows.append([button])


func _add_about() -> void:
	_section("About")
	_credits_button = _button(_list, Button.new(), "Credits")
	_credits_button.name = "CreditsButton"
	_credits_button.pressed.connect(_on_credits_pressed)
	_focus_rows.append([_credits_button])
	var version := _hint(_version_text())
	version.name = "VersionLabel"
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## The release workflow adds the build number; it is missing in the editor.
func _version_text() -> String:
	var text: String = "Version %s" % ProjectSettings.get_setting("application/config/version", "?")
	var build: String = str(ProjectSettings.get_setting("application/config/build", ""))
	return text if build.is_empty() else "%s (build %s)" % [text, build]


func _on_credits_pressed() -> void:
	if _credits != null:
		return
	AudioManager.play_sfx(&"click")
	_credits = CreditsScreen.new()
	_credits.name = "Credits"
	add_child(_credits)
	_credits.closed.connect(_on_credits_closed)
	_credits.open()


func _on_credits_closed() -> void:
	_credits.queue_free()
	# Kept until after this frame's back press has been handled.
	_forget_credits.call_deferred()


func _forget_credits() -> void:
	_credits = null
	if is_open():
		_credits_button.grab_focus()


## The Android back button reaches both screens; only the top one closes.
func close() -> void:
	if not _covered():
		super()


func _on_focus_changed(control: Control) -> void:
	if not _covered():
		super(control)


## True while the credits or a question are on top.
func _covered() -> bool:
	return _credits != null or (_progress_group != null and _progress_group.confirm != null)


func _section(text: String) -> void:
	_list.add_child(HSeparator.new())
	_label(_list, text, &"HeaderLabel")


## One button of a "pick one" group. A filled brush dot marks the chosen one.
func _choice(parent: Container, key: StringName, text: String, value: Variant) -> Button:
	var button := _button(parent, Button.new(), text)
	button.toggle_mode = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A smaller dot leaves room for the word at the largest text size.
	button.add_theme_constant_override("icon_max_width", 40)
	button.pressed.connect(func() -> void:
		Settings.set_value(key, value)
		# Pressing the chosen button again must not switch it off.
		_refresh()
		AudioManager.play_sfx(&"click"))
	_refreshers.append(func() -> void:
		var chosen: bool = is_equal_approx(float(Settings.get(key)), float(value))
		button.set_pressed_no_signal(chosen)
		button.icon = RADIO_ON if chosen else RADIO_OFF)
	return button


## Number setting shown as percent, with large - and + buttons.
func _stepper(key: StringName, title: String, step: float, hint: String) -> void:
	_label(_list, title, &"")
	var row := HBoxContainer.new()
	_list.add_child(row)
	var minus := _button(row, Button.new(), "-")
	var value_label := _label(row, "", &"")
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := _button(row, Button.new(), "+")
	for pair: Array in [[minus, -step], [plus, step]]:
		var button: Button = pair[0]
		var amount: float = pair[1]
		button.custom_minimum_size.x = STEPPER_WIDTH
		button.pressed.connect(func() -> void:
			Settings.set_value(key, float(Settings.get(key)) + amount)
			AudioManager.play_sfx(&"click"))
	_focus_rows.append([minus, plus])
	_refreshers.append(func() -> void:
		value_label.text = "%d%%" % roundi(float(Settings.get(key)) * 100.0))
	_hint(hint)


func _toggle(key: StringName, title: String, hint: String) -> void:
	var button := _switch_row(title)
	button.pressed.connect(func() -> void:
		Settings.set_value(key, not bool(Settings.get(key)))
		AudioManager.play_sfx(&"click"))
	_refreshers.append(func() -> void: _show_switch(button, bool(Settings.get(key))))
	_hint(hint)


## A label with an On / Off switch on its right.
func _switch_row(title: String) -> Button:
	var row := HBoxContainer.new()
	_list.add_child(row)
	var label := _label(row, title, &"")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := _button(row, CheckButton.new(), "Off")
	button.custom_minimum_size.x = 220.0
	_focus_rows.append([button])
	return button


## The state is written out and drawn, so it never depends on colour alone.
func _show_switch(button: Button, on: bool) -> void:
	button.set_pressed_no_signal(on)
	button.text = "On" if on else "Off"


func _hint(text: String) -> Label:
	return _label(_list, text, &"SmallLabel")


func _label(parent: Container, text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Container, button: Button, text: String) -> Button:
	button.text = text
	button.custom_minimum_size = Vector2(TARGET, TARGET)
	# PASS lets a finger drag that starts on a button scroll the list.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(button)
	return button


## Up and down go line by line; without this, rows scrolled out of view would
## send the focus straight to the buttons under the list.
func _link_focus() -> void:
	# A hidden button (nothing to undo) is left out of the order.
	var rows: Array = _focus_rows.filter(func(row: Array) -> bool: return row[0].visible)
	for i in rows.size():
		var row: Array = rows[i]
		var above: Array = rows[maxi(i - 1, 0)]
		var below: Array = rows[mini(i + 1, rows.size() - 1)]
		for j in row.size():
			var control: Control = row[j]
			control.focus_neighbor_top = control.get_path_to(above[mini(j, above.size() - 1)])
			control.focus_neighbor_bottom = control.get_path_to(below[mini(j, below.size() - 1)])


# --- Updating -------------------------------------------------------------------

func _refresh() -> void:
	_scroll.custom_minimum_size.y = _list_height() - TARGET - 16.0
	for refresher in _refreshers:
		refresher.call()


func _on_setting_changed(_key: StringName) -> void:
	UITheme.make_theme()
	_refresh()


func _on_sound_changed(_on: bool) -> void:
	_refresh()


func _on_reset_pressed() -> void:
	Settings.reset_to_defaults()
	AudioManager.play_sfx(&"click")
