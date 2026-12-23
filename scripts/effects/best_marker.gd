extends Node2D
## A brushed line across the column at the best height so far, with a label.
## Only decoration: nothing collides with it. It is drawn once, not per frame.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")

## Pieces of the brush line.
const SEGMENTS := 24
const LINE_WIDTH := 4.0
## Extra width of the dark edge that keeps the line visible on light and dark.
const EDGE_WIDTH := 4.0
const FONT_SIZE := 28
const LABEL_OUTLINE := 10
const LABEL_X := 24.0
const LABEL_LIFT := 14.0

var _metres: int = 0
var _points := PackedVector2Array()
var _widths := PackedFloat32Array()


## Set the record height to mark. The caller positions the node.
func setup(metres: int) -> void:
	_metres = metres
	_points = PackedVector2Array()
	_widths = PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = metres
	for i in SEGMENTS + 1:
		var t: float = float(i) / float(SEGMENTS)
		_points.append(Vector2(t * Config.WORLD_WIDTH, rng.randf_range(-2.0, 2.0)))
		# Thinner towards both ends, like a single brush stroke.
		_widths.append(LINE_WIDTH * (0.35 + 0.65 * sin(PI * t)) * rng.randf_range(0.8, 1.2))
	queue_redraw()


func _draw() -> void:
	if _points.size() < 2:
		return
	var edge := Color(Palette.INK, 0.55)
	for i in _points.size() - 1:
		draw_line(_points[i], _points[i + 1], edge, _widths[i] + EDGE_WIDTH, true)
	for i in _points.size() - 1:
		draw_line(_points[i], _points[i + 1], Palette.PAPER, _widths[i], true)
	var font: Font = ThemeDB.fallback_font
	var size: int = int(round(FONT_SIZE * Settings.text_scale))
	var text: String = "Your best %d m" % _metres
	var at := Vector2(LABEL_X, -LABEL_LIFT)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, LABEL_OUTLINE, Palette.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, Palette.PAPER)
