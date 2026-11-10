extends CanvasLayer
## Foreground overlay: ink cliffs beside the play column, vignette and paper grain.
##
## Drawn above the game world and below the HUD. It never blocks input (it only
## uses a Node2D for drawing). Everything is static, so the canvas is redrawn
## only when the viewport size changes.
##
## Set `use_placeholder_art = false` to draw nothing (real art takes over).

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")

## When false nothing is drawn.
@export var use_placeholder_art := true

# --- Tunables ----------------------------------------------------------------

const GRAIN_SIZE := 128
const GRAIN_SEED := 4242
## Opacity of the grain texture when drawn over the screen.
const GRAIN_STRENGTH := 0.55
## Vignette: edge width as a fraction of the shorter viewport side, and opacity.
const VIGNETTE_WIDTH := 0.18
const VIGNETTE_ALPHA := 0.15
## Vertical spacing of the points that make up a cliff's inner edge (px).
const CLIFF_STEP := 80.0
## Inner edge wobble relative to the column border: from -4 px (outside)
## to +6 px (intrudes into the column).
const CLIFF_EDGE_MIN := -4.0
const CLIFF_EDGE_MAX := 6.0
const CLIFF_STROKES := 7

var _canvas: Node2D
var _grain: ImageTexture


func _ready() -> void:
	_canvas = get_node("Canvas") as Node2D
	_canvas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_grain = _make_grain()
	_canvas.draw.connect(_on_canvas_draw)
	get_viewport().size_changed.connect(_canvas.queue_redraw)
	_canvas.queue_redraw()


## Small noise image: grey pixels with low random alpha (white noise tiles
## seamlessly). Generated once with a fixed seed.
func _make_grain() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = GRAIN_SEED
	var img := Image.create(GRAIN_SIZE, GRAIN_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(GRAIN_SIZE):
		for x in range(GRAIN_SIZE):
			var g: float = rng.randf_range(0.2, 0.6)
			var a: float = rng.randf_range(0.0, 0.12)
			img.set_pixel(x, y, Color(g, g * 0.97, g * 0.92, a))
	return ImageTexture.create_from_image(img)


## Deterministic pseudo random number in [0, 1) from an integer.
func _hash01(n: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + 78.233) * 43758.5453, 1.0)


func _on_canvas_draw() -> void:
	if not use_placeholder_art:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var column_left: float = (view.x - Config.WORLD_WIDTH) * 0.5
	if column_left > 0.5:
		_draw_cliff(view, column_left, true)
		_draw_cliff(view, column_left + Config.WORLD_WIDTH, false)
	_draw_vignette(view)
	_canvas.draw_texture_rect(_grain, Rect2(Vector2.ZERO, view), true,
		Color(1.0, 1.0, 1.0, GRAIN_STRENGTH))


## One opaque cliff wall. `edge_x` is the column border; `is_left` selects
## which side of it the wall covers.
func _draw_cliff(view: Vector2, edge_x: float, is_left: bool) -> void:
	var sign_out: float = -1.0 if is_left else 1.0   # direction away from the column
	var outer_x: float = -20.0 if is_left else view.x + 20.0
	var salt: int = 0 if is_left else 500
	var wall: Color = Palette.INK.lerp(Palette.INK_SOFT, 0.3)

	# Irregular inner edge, one point per CLIFF_STEP going down the screen.
	var count: int = int(ceilf((view.y + 2.0 * CLIFF_STEP) / CLIFF_STEP)) + 1
	var edge_pts := PackedVector2Array()
	for i in range(count):
		var wobble: float = lerpf(CLIFF_EDGE_MIN, CLIFF_EDGE_MAX, _hash01(i + salt))
		# Positive wobble means "towards the column", i.e. against sign_out.
		edge_pts.append(Vector2(edge_x - sign_out * wobble, -CLIFF_STEP + float(i) * CLIFF_STEP))

	# Closed polygon: outer side first, then the edge points (monotone in y).
	var poly := PackedVector2Array()
	poly.append(Vector2(outer_x, edge_pts[0].y))
	poly.append(Vector2(outer_x, edge_pts[count - 1].y))
	for i in range(count - 1, -1, -1):
		poly.append(edge_pts[i])
	_canvas.draw_colored_polygon(poly, wall)

	# Lighter brush strokes inside the wall, like dry-brush texture.
	var stroke: Color = Palette.INK_SOFT
	for s in range(CLIFF_STROKES):
		var seed_i: int = salt + 100 + s * 11
		var dist: float = 20.0 + _hash01(seed_i) * 220.0
		var x0: float = edge_x + sign_out * dist
		var y0: float = _hash01(seed_i + 1) * view.y
		var stroke_len: float = 120.0 + _hash01(seed_i + 2) * 320.0
		var drift: float = (_hash01(seed_i + 3) - 0.5) * 60.0
		stroke.a = 0.25 + _hash01(seed_i + 4) * 0.35
		var pts := PackedVector2Array([
			Vector2(x0, y0),
			Vector2(x0 + drift * 0.5, y0 + stroke_len * 0.5),
			Vector2(x0 + drift, y0 + stroke_len),
		])
		_canvas.draw_polyline(pts, stroke, 2.0 + _hash01(seed_i + 5) * 5.0, true)

	# Pale rim along the inner edge so the wall reads as a rock face.
	var rim: Color = Palette.PAPER_DARK
	rim.a = 0.18
	_canvas.draw_polyline(edge_pts, rim, 3.0, true)


## Slightly darker, warm edges: gradient quads from transparent to ~15% ink.
func _draw_vignette(view: Vector2) -> void:
	var w: float = minf(view.x, view.y) * VIGNETTE_WIDTH
	var dark: Color = Palette.INK.lerp(Palette.WOOD_DARK, 0.5)
	dark.a = VIGNETTE_ALPHA
	var clear: Color = dark
	clear.a = 0.0
	# Top
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(view.x, 0), Vector2(view.x, w), Vector2(0, w),
	]), PackedColorArray([dark, dark, clear, clear]))
	# Bottom
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(0, view.y - w), Vector2(view.x, view.y - w), Vector2(view.x, view.y), Vector2(0, view.y),
	]), PackedColorArray([clear, clear, dark, dark]))
	# Left
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w, 0), Vector2(w, view.y), Vector2(0, view.y),
	]), PackedColorArray([dark, clear, clear, dark]))
	# Right
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(view.x - w, 0), Vector2(view.x, 0), Vector2(view.x, view.y), Vector2(view.x - w, view.y),
	]), PackedColorArray([clear, dark, dark, clear]))
