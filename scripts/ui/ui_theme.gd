extends RefCounted
## Builds the ink-wash UI theme shared by every menu and the HUD.
##
## Usage (on the top Control of a scene, in _ready()):
##     const UITheme := preload("res://scripts/ui/ui_theme.gd")
##     theme = UITheme.make_theme()
##
## There is one Theme object. When the high contrast or text size setting
## changes it is refilled in place, so open screens update by themselves.
## Do not override font sizes; pick a type variation instead:
##     label.theme_type_variation = &"TitleLabel"   # or HeaderLabel,
##     ScoreLabel, BigLabel, SmallLabel
## A size that must be overridden goes through UITheme.scaled().
## Textures come from tools/art/ui/generate.py.

const Palette := preload("res://scripts/palette.gd")

const PANEL := preload("res://assets/art/ui/panel.png")
const PLAQUE := preload("res://assets/art/ui/plaque.png")
const BUTTON_NORMAL := preload("res://assets/art/ui/button_normal.png")
const BUTTON_HOVER := preload("res://assets/art/ui/button_hover.png")
const BUTTON_PRESSED := preload("res://assets/art/ui/button_pressed.png")
const BUTTON_DISABLED := preload("res://assets/art/ui/button_disabled.png")
const FOCUS := preload("res://assets/art/ui/focus.png")
const BAR_BG := preload("res://assets/art/ui/bar_bg.png")
const BAR_FILL := preload("res://assets/art/ui/bar_fill.png")
const BAR_GOLD := preload("res://assets/art/ui/bar_gold.png")
const GRABBER := preload("res://assets/art/ui/grabber.png")
const GRABBER_FOCUS := preload("res://assets/art/ui/grabber_focus.png")
const CHECK_ON := preload("res://assets/art/ui/check_on.png")
const CHECK_OFF := preload("res://assets/art/ui/check_off.png")
const RADIO_ON := preload("res://assets/art/ui/radio_on.png")
const RADIO_OFF := preload("res://assets/art/ui/radio_off.png")
const SWITCH_ON := preload("res://assets/art/ui/switch_on.png")
const SWITCH_OFF := preload("res://assets/art/ui/switch_off.png")

## High contrast colours.
const HC_BG := Color.WHITE
const HC_INK := Color.BLACK
const HC_FOCUS := Color("0047d6")
const HC_MARK := Color("ffe45c")

## Base font sizes, before the text size setting.
const SIZE_TEXT := 34
const SIZE_BUTTON := 38
const VARIATIONS := {
	&"TitleLabel": 62,
	&"HeaderLabel": 44,
	&"ScoreLabel": 72,
	&"BigLabel": 88,
	&"SmallLabel": 28,
}

## Cached theme so every scene shares one instance.
static var _cached: Theme = null
static var _signature: String = ""
static var _watcher: RefCounted = null


## Refills the theme when a setting that changes the look is changed.
class Watcher extends RefCounted:
	var builder: GDScript

	func on_changed(_key: StringName) -> void:
		builder.call("make_theme")


## Returns the shared UI theme, building or updating it as needed.
static func make_theme() -> Theme:
	if _cached == null:
		_cached = Theme.new()
		_watch_settings()
	var wanted: String = "%s %.2f" % [high_contrast(), text_scale()]
	if wanted != _signature:
		_signature = wanted
		_fill(_cached)
	return _cached


## A value from the Settings autoload, or `fallback` without it.
static func setting(key: StringName, fallback: Variant) -> Variant:
	var node: Node = _settings()
	if node == null:
		return fallback
	var value: Variant = node.get(key)
	return fallback if value == null else value


static func high_contrast() -> bool:
	return bool(setting(&"high_contrast", false))


static func reduced_motion() -> bool:
	return bool(setting(&"reduced_motion", false))


static func text_scale() -> float:
	return clampf(float(setting(&"text_scale", 1.0)), 1.0, 1.3)


## A font size or length multiplied by the text size setting.
static func scaled(size: float) -> int:
	return roundi(size * text_scale())


## Gives a label a paper-coloured outline, so it stays readable on top of the
## game world and the dark side cliffs.
static func outline_label(label: Label, width: int) -> void:
	var hc: bool = high_contrast()
	label.add_theme_color_override("font_outline_color", HC_BG if hc else Palette.PAPER)
	label.add_theme_constant_override("outline_size", width + 4 if hc else width)


static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"Settings")


static func _watch_settings() -> void:
	var node: Node = _settings()
	if node == null or not node.has_signal(&"changed"):
		return
	var watcher := Watcher.new()
	watcher.builder = load("res://scripts/ui/ui_theme.gd")
	_watcher = watcher
	node.connect(&"changed", watcher.on_changed)


# --- Theme contents -------------------------------------------------------------

static func _fill(t: Theme) -> void:
	t.clear()
	var hc: bool = high_contrast()
	var ink: Color = HC_INK if hc else Palette.INK
	var soft: Color = HC_INK if hc else Palette.INK_SOFT
	var accent: Color = HC_INK if hc else Palette.RED_DEEP
	var paper: Color = HC_BG if hc else Palette.PAPER

	t.default_font_size = scaled(SIZE_TEXT)

	# --- Labels -----------------------------------------------------------
	t.set_font_size("font_size", "Label", scaled(SIZE_TEXT))
	t.set_color("font_color", "Label", ink)
	for variation: StringName in VARIATIONS:
		t.set_type_variation(variation, &"Label")
		t.set_font_size("font_size", variation, scaled(VARIATIONS[variation]))
		t.set_color("font_color", variation, ink)
	t.set_color("font_color", &"TitleLabel", accent)
	t.set_color("font_color", &"HeaderLabel", accent)
	t.set_color("font_color", &"SmallLabel", soft)

	# --- Buttons ----------------------------------------------------------
	for type in ["Button", "OptionButton"]:
		t.set_font_size("font_size", type, scaled(SIZE_BUTTON))
		for state in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(state, type, ink)
		t.set_color("font_pressed_color", type, paper)
		t.set_color("font_hover_pressed_color", type, paper)
		t.set_color("font_disabled_color", type, soft)
		t.set_stylebox("normal", type, _button_box(BUTTON_NORMAL, HC_BG))
		t.set_stylebox("hover", type, _button_box(BUTTON_HOVER, HC_MARK))
		t.set_stylebox("pressed", type, _button_box(BUTTON_PRESSED, HC_INK))
		t.set_stylebox("hover_pressed", type, _button_box(BUTTON_PRESSED, HC_INK))
		t.set_stylebox("disabled", type, _button_box(BUTTON_DISABLED, Color("dddddd")))
		t.set_stylebox("focus", type, _focus_box())

	# Square button on the HUD (the pause button).
	t.set_type_variation(&"HudButton", &"Button")
	t.set_stylebox("normal", &"HudButton", _plaque_box(HC_BG, 12, Color.WHITE))
	t.set_stylebox("hover", &"HudButton", _plaque_box(HC_BG, 12, Color.WHITE))
	t.set_stylebox("pressed", &"HudButton", _plaque_box(HC_MARK, 12, Palette.GOLD_LIGHT))

	# --- Check boxes and switches ------------------------------------------
	for type in ["CheckBox", "CheckButton"]:
		t.set_font_size("font_size", type, scaled(SIZE_TEXT))
		for state in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(state, type, ink)
		t.set_color("font_disabled_color", type, soft)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var empty := StyleBoxEmpty.new()
			_content_margins(empty, 16, 12)
			t.set_stylebox(state, type, empty)
		t.set_stylebox("focus", type, _focus_box())
		t.set_constant("h_separation", type, 16)
	for icons in [["checked", CHECK_ON], ["unchecked", CHECK_OFF],
			["radio_checked", RADIO_ON], ["radio_unchecked", RADIO_OFF]]:
		t.set_icon(icons[0], "CheckBox", icons[1])
		t.set_icon(icons[0] + "_disabled", "CheckBox", icons[1])
	for icons in [["checked", SWITCH_ON], ["unchecked", SWITCH_OFF]]:
		for suffix in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
			t.set_icon(icons[0] + suffix, "CheckButton", icons[1])

	# --- Sliders and bars ---------------------------------------------------
	t.set_stylebox("slider", "HSlider", _bar_box(BAR_BG, HC_BG))
	t.set_stylebox("grabber_area", "HSlider", _bar_box(BAR_FILL, HC_INK))
	t.set_stylebox("grabber_area_highlight", "HSlider", _bar_box(BAR_FILL, HC_FOCUS))
	t.set_icon("grabber", "HSlider", GRABBER)
	t.set_icon("grabber_disabled", "HSlider", GRABBER)
	t.set_icon("grabber_highlight", "HSlider", GRABBER_FOCUS)
	t.set_stylebox("background", "ProgressBar", _bar_box(BAR_BG, HC_BG))
	t.set_stylebox("fill", "ProgressBar", _bar_box(BAR_GOLD, HC_INK))
	t.set_stylebox("scroll", "VScrollBar", _flat(Color(ink, 0.15), ink, 0, 6, 5))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", _flat(accent, ink, 0, 6, 5))

	var rule := StyleBoxLine.new()
	rule.color = ink
	rule.thickness = 3
	t.set_stylebox("separator", "HSeparator", rule)
	t.set_constant("separation", "HSeparator", 16)

	# --- Panels -------------------------------------------------------------
	t.set_stylebox("panel", "PanelContainer", _panel_box())
	t.set_stylebox("panel", "Panel", _panel_box())
	t.set_stylebox("panel", "PopupPanel", _plaque_box(HC_BG, 20, Color.WHITE))
	t.set_stylebox("panel", "PopupMenu", _plaque_box(HC_BG, 20, Color.WHITE))
	t.set_font_size("font_size", "PopupMenu", scaled(SIZE_TEXT))
	t.set_color("font_color", "PopupMenu", ink)
	t.set_color("font_hover_color", "PopupMenu", paper)
	t.set_stylebox("hover", "PopupMenu", _flat(accent, ink, 0, 6, 8))
	t.set_constant("v_separation", "PopupMenu", 40)
	# Small piece of paper: HUD stats, messages, letters.
	t.set_type_variation(&"Plaque", &"PanelContainer")
	t.set_stylebox("panel", &"Plaque", _plaque_box(HC_BG, 28, Color.WHITE))
	t.set_type_variation(&"Row", &"PanelContainer")
	t.set_stylebox("panel", &"Row", _flat(Color(ink, 0.06), Color(ink, 1.0 if hc else 0.3), 2, 8, 8))
	t.set_type_variation(&"RowHighlight", &"PanelContainer")
	t.set_stylebox("panel", &"RowHighlight",
			_flat(HC_MARK if hc else Palette.GOLD_LIGHT, ink, 4, 8, 8))


static func _content_margins(box: StyleBox, horizontal: int, vertical: int) -> void:
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical


static func _flat(fill: Color, border: Color, width: int, radius: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


## A nine-patch whose middle and edges repeat instead of stretching.
static func _patch(texture: Texture2D, horizontal: int, vertical: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = texture
	sb.texture_margin_left = horizontal
	sb.texture_margin_right = horizontal
	sb.texture_margin_top = vertical
	sb.texture_margin_bottom = vertical
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return sb


static func _button_box(texture: Texture2D, hc_fill: Color) -> StyleBox:
	if high_contrast():
		return _flat(hc_fill, HC_INK, 5, 10, 18)
	var sb := _patch(texture, 56, 40)
	_content_margins(sb, 30, 18)
	return sb


## Drawn on top of the normal box, so only its ring is visible.
static func _focus_box() -> StyleBox:
	if high_contrast():
		var flat := _flat(Color.TRANSPARENT, HC_FOCUS, 8, 14, 0)
		flat.draw_center = false
		flat.set_expand_margin_all(6)
		return flat
	var sb := _patch(FOCUS, 56, 40)
	sb.draw_center = false
	return sb


static func _panel_box() -> StyleBox:
	if high_contrast():
		return _flat(HC_BG, HC_INK, 6, 16, 40)
	var sb := _patch(PANEL, 72, 72)
	_content_margins(sb, 50, 48)
	return sb


static func _plaque_box(hc_fill: Color, margin: int, tint: Color) -> StyleBox:
	if high_contrast():
		return _flat(hc_fill, HC_INK, 4, 10, margin)
	var sb := _patch(PLAQUE, 40, 40)
	sb.set_content_margin_all(margin)
	sb.modulate_color = tint
	return sb


static func _bar_box(texture: Texture2D, hc_fill: Color) -> StyleBox:
	if high_contrast():
		var flat := _flat(hc_fill, HC_INK, 3, 6, 0)
		_content_margins(flat, 0, 11)
		return flat
	var sb := _patch(texture, 28, 12)
	_content_margins(sb, 0, 12)
	return sb
