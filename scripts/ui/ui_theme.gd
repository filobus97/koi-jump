extends RefCounted
## Builds the ink-wash UI theme shared by every menu and the HUD.
##
## Usage (on the top Control of a scene, in _ready()):
##     const UITheme := preload("res://scripts/ui/ui_theme.gd")
##     theme = UITheme.make_theme()

const Palette := preload("res://scripts/palette.gd")

## Cached theme so every scene shares one instance.
static var _cached: Theme = null


## Returns the shared UI theme, building it on first use.
static func make_theme() -> Theme:
	if _cached != null:
		return _cached

	var t := Theme.new()
	t.set_default_font_size(34)

	# --- Labels -----------------------------------------------------------
	t.set_font_size("font_size", "Label", 34)
	t.set_color("font_color", "Label", Palette.INK)

	# --- Buttons ----------------------------------------------------------
	t.set_font_size("font_size", "Button", 38)
	t.set_color("font_color", "Button", Palette.INK)
	t.set_color("font_hover_color", "Button", Palette.INK)
	t.set_color("font_pressed_color", "Button", Palette.PAPER)
	t.set_color("font_focus_color", "Button", Palette.INK)
	t.set_color("font_disabled_color", "Button", Color(Palette.INK, 0.4))

	t.set_stylebox("normal", "Button", _button_box(Palette.PAPER, Palette.INK))
	t.set_stylebox("hover", "Button", _button_box(Palette.PAPER_DARK, Palette.INK))
	t.set_stylebox("pressed", "Button", _button_box(Palette.RED, Palette.INK))
	t.set_stylebox("disabled", "Button", _button_box(
			Color(Palette.PAPER, 0.5), Color(Palette.INK, 0.35)))

	# Focus box is drawn on top of the normal/hover box: transparent fill, gold border.
	var focus := _button_box(Color(0, 0, 0, 0), Palette.GOLD)
	focus.set_border_width_all(5)
	t.set_stylebox("focus", "Button", focus)

	# --- Panels -----------------------------------------------------------
	t.set_stylebox("panel", "PanelContainer", _panel_box())
	t.set_stylebox("panel", "Panel", _panel_box())

	_cached = t
	return t


## Gives a label a paper-coloured outline, so it stays readable on top of the
## game world and the dark side cliffs.
static func outline_label(label: Label, width: int) -> void:
	label.add_theme_color_override("font_outline_color", Palette.PAPER)
	label.add_theme_constant_override("outline_size", width)


## One rounded paper button background.
static func _button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	return sb


## Paper panel with an ink border and a soft shadow.
static func _panel_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.PAPER
	sb.border_color = Palette.INK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(32)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 12
	return sb
