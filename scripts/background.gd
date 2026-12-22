extends CanvasLayer
## Ink-wash parallax backdrop: paper, sun, mountains, mist and an endless waterfall.
##
## `game.gd` calls `set_scroll(camera_y, height_m)` every physics frame. Without
## calls (main menu) the scene drifts slowly upwards on its own.
##
## Every layer scrolls by `scroll * parallax` and repeats vertically in tiles;
## each tile derives its shapes from a deterministic hash of the tile index, so
## the repetition is not obvious and nothing flickers between frames.
## All shapes are placeholders: set `use_placeholder_art = false` to draw nothing
## and let real art take over.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")

## When false nothing is drawn (real parallax art replaces the placeholders).
@export var use_placeholder_art := true

# --- Tunables ----------------------------------------------------------------

## Idle drift of the scene (px/s) while `set_scroll` has never been called.
const IDLE_SPEED := 14.0
## How quickly the displayed scroll/height follow the requested values (1/s).
const SMOOTHING := 18.0

## Parallax factors (fraction of the camera movement).
const PARALLAX_SUN := 0.01
const PARALLAX_FAR := 0.04
const PARALLAX_NEAR := 0.10
const PARALLAX_MIST := 0.18
const PARALLAX_WATER := 0.5

## Vertical repeat length of the mountain layers and the mist layer (px).
const MOUNTAIN_TILE := 1400.0
const MIST_TILE := 640.0
const MIST_PER_TILE := 3
const RIDGE_STEPS := 10
## Distance below its base line over which a mountain fades into the mist (px).
## Base offset + depth must not exceed MOUNTAIN_TILE, or ranges would pop in.
const MOUNTAIN_DEPTH := 400.0

## Waterfall: share of the column width, streak counts, flow speeds (px/s).
const WATER_WIDTH_FRACTION := 0.58
const STREAK_COUNT := 28
const FOAM_COUNT := 10
const STREAK_SPEED_MIN := 260.0
const STREAK_SPEED_MAX := 520.0

## Mood keys: height in metres for each colour key below.
const KEY_HEIGHTS: Array[float] = [0.0, 300.0, 600.0, 1000.0]

# --- State -------------------------------------------------------------------

var _canvas: Node2D
var _has_scroll := false
var _target_scroll := 0.0
var _scroll := 0.0      # smoothed scroll in px, grows as the koi climbs
var _target_height := 0.0
var _height := 0.0      # smoothed height in metres
var _time := 0.0

# Mood colour keys (one entry per KEY_HEIGHTS entry), filled in _ready().
var _keys_top: Array = []
var _keys_bottom: Array = []
var _keys_mountain: Array = []
var _keys_mist: Array = []
var _keys_water: Array = []
var _keys_sun: Array = []
var _keys_mist_boost: Array = [1.0, 1.3, 1.0, 1.8]


func _ready() -> void:
	_keys_top = [
		Palette.PAPER,
		Palette.PAPER.lerp(Palette.MIST, 0.35),
		Palette.PAPER.lerp(Palette.RED, 0.22),
		Palette.PAPER.lerp(Palette.GOLD_LIGHT, 0.55),
	]
	_keys_bottom = [
		Palette.PAPER_DARK,
		Palette.PAPER_DARK.lerp(Palette.TEAL_LIGHT, 0.5),
		Palette.PAPER_DARK.lerp(Palette.RED, 0.3),
		Palette.PAPER_DARK.lerp(Palette.GOLD, 0.6),
	]
	_keys_mountain = [
		Palette.INK_SOFT,
		Palette.TEAL_DEEP,
		Palette.RED_DEEP.lerp(Palette.INK, 0.45),
		Palette.GOLD.lerp(Palette.INK_SOFT, 0.45),
	]
	_keys_mist = [
		Palette.MIST,
		Palette.TEAL_LIGHT.lerp(Palette.MIST, 0.5),
		Palette.PAPER.lerp(Palette.RED, 0.25),
		Palette.GOLD_LIGHT.lerp(Palette.PAPER, 0.3),
	]
	_keys_water = [
		Palette.WATER,
		Palette.TEAL_LIGHT,
		Palette.WATER.lerp(Palette.LOTUS_PINK, 0.4),
		Palette.GOLD_LIGHT.lerp(Palette.WATER, 0.4),
	]
	_keys_sun = [Palette.RED, Palette.RED, Palette.RED, Palette.GOLD_LIGHT]

	_canvas = get_node("Canvas") as Node2D
	_canvas.draw.connect(_on_canvas_draw)
	_canvas.queue_redraw()


## Called by game.gd every physics frame. `camera_y` is the world Y of the
## camera centre (decreases while climbing), `height_m` the metres climbed.
func set_scroll(camera_y: float, height_m: float) -> void:
	if not _has_scroll:
		# First call: snap so the scene does not slide in from the idle state.
		_has_scroll = true
		_scroll = -camera_y
		_height = height_m
	_target_scroll = -camera_y
	_target_height = height_m


func _process(delta: float) -> void:
	_time += delta
	if _has_scroll:
		var w: float = clampf(delta * SMOOTHING, 0.0, 1.0)
		_scroll = lerpf(_scroll, _target_scroll, w)
		_height = lerpf(_height, _target_height, w)
	else:
		_scroll += IDLE_SPEED * delta
	if _canvas != null:
		_canvas.queue_redraw()


# --- Helpers -----------------------------------------------------------------

## Deterministic pseudo random number in [0, 1) from an integer.
func _hash01(n: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + 78.233) * 43758.5453, 1.0)


## Hash with a salt, so one index can feed several independent values.
func _h(i: int, salt: int) -> float:
	return _hash01(i * 131 + salt * 7919)


## Returns the segment index and blend weight for the current height.
func _mood_segment() -> Vector2:
	var last: int = KEY_HEIGHTS.size() - 1
	if _height >= KEY_HEIGHTS[last]:
		return Vector2(float(last), 0.0)
	var h: float = maxf(_height, 0.0)
	for i in range(last):
		if h < KEY_HEIGHTS[i + 1]:
			var span: float = KEY_HEIGHTS[i + 1] - KEY_HEIGHTS[i]
			var t: float = clampf((h - KEY_HEIGHTS[i]) / span, 0.0, 1.0)
			return Vector2(float(i), smoothstep(0.0, 1.0, t))
	return Vector2(float(last), 0.0)


func _mood_color(keys: Array) -> Color:
	var seg: Vector2 = _mood_segment()
	var i: int = int(seg.x)
	var a: Color = keys[i]
	if seg.y <= 0.0 or i + 1 >= keys.size():
		return a
	var b: Color = keys[i + 1]
	return a.lerp(b, seg.y)


func _mood_float(keys: Array) -> float:
	var seg: Vector2 = _mood_segment()
	var i: int = int(seg.x)
	var a: float = keys[i]
	if seg.y <= 0.0 or i + 1 >= keys.size():
		return a
	var b: float = keys[i + 1]
	return lerpf(a, b, seg.y)


## First and last tile index whose band [i*tile + off, i*tile + off + tile)
## touches the screen.
func _tile_range(off: float, tile: float, view_h: float) -> Vector2i:
	var i_min: int = floori(-off / tile)
	var i_max: int = ceili((view_h - off) / tile) - 1
	return Vector2i(i_min, i_max)


# --- Drawing -----------------------------------------------------------------

func _on_canvas_draw() -> void:
	if not use_placeholder_art:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var column_left: float = (view.x - Config.WORLD_WIDTH) * 0.5

	_draw_paper(view)
	_draw_sun(view, column_left)
	var mountain: Color = _mood_color(_keys_mountain)
	_draw_mountains(view, PARALLAX_FAR, 0, mountain, false)
	_draw_mountains(view, PARALLAX_NEAR, 2, mountain.darkened(0.25), true)
	_draw_mist(view, column_left)
	_draw_waterfall(view, column_left)


## Paper base with a soft vertical wash.
func _draw_paper(view: Vector2) -> void:
	var top: Color = _mood_color(_keys_top)
	var bottom: Color = _mood_color(_keys_bottom)
	var pts := PackedVector2Array([
		Vector2(0, 0), Vector2(view.x, 0), Vector2(view.x, view.y), Vector2(0, view.y),
	])
	var cols := PackedColorArray([top, top, bottom, bottom])
	_canvas.draw_polygon(pts, cols)


## Red sun disc (turns golden in the heavens). Nearly fixed on the screen.
func _draw_sun(view: Vector2, column_left: float) -> void:
	var dusk: float = smoothstep(300.0, 600.0, _height)
	var radius: float = lerpf(90.0, 130.0, dusk)
	var y: float = 300.0 + minf(_scroll * PARALLAX_SUN, 500.0)
	var c: Color = _mood_color(_keys_sun)
	var centre := Vector2(column_left + 520.0, y)
	c.a = lerpf(0.72, 0.88, dusk)
	_canvas.draw_circle(centre, radius, c)
	# Faint halo, like ink bleeding into wet paper.
	c.a = 0.12
	_canvas.draw_circle(centre, radius * 1.25, c)


## Mountain ranges. `salt` separates the far and near layers' shapes.
func _draw_mountains(view: Vector2, parallax: float, salt: int, tint: Color, pines: bool) -> void:
	var off: float = _scroll * parallax
	var range_idx: Vector2i = _tile_range(off, MOUNTAIN_TILE, view.y)
	# Per layer: [base offset inside the tile, peak amplitude, alpha]
	var bases: Array[float] = [380.0, 520.0]
	var amps: Array[float] = [260.0, 200.0]
	var alphas: Array[float] = [0.14, 0.18]
	if pines:
		bases = [800.0, 1000.0]
		amps = [240.0, 160.0]
		alphas = [0.32, 0.42]
	for i in range(range_idx.x, range_idx.y + 1):
		var tile_y: float = float(i) * MOUNTAIN_TILE + off
		for r in range(2):
			var seed_i: int = i * 977 + (r + salt) * 131
			var phase: float = _hash01(seed_i) * TAU
			var freq: float = 0.6 + _hash01(seed_i + 1) * 0.5
			var base_y: float = tile_y + bases[r]
			var pts := PackedVector2Array()
			var step_x: float = view.x / float(RIDGE_STEPS)
			for k in range(RIDGE_STEPS + 1):
				var swell: float = 0.5 + 0.5 * sin(float(k) * freq + phase)
				var noise: float = _hash01(seed_i + 10 + k)
				var ridge: float = amps[r] * (0.65 * swell + 0.35 * noise)
				pts.append(Vector2(float(k) * step_x, base_y - ridge))
			var col: Color = tint
			col.a = alphas[r]
			_draw_fading_ridge(pts, base_y + MOUNTAIN_DEPTH, col)
			# A few pine silhouettes on the nearer ridge of the near layer.
			if pines and r == 1:
				var pine_col: Color = Palette.INK
				pine_col.a = 0.45
				for k in range(1, RIDGE_STEPS, 2):
					if _hash01(seed_i + 50 + k) < 0.35:
						continue
					var px: float = pts[k].x
					var py: float = pts[k].y + 4.0
					var ph: float = 40.0 + _hash01(seed_i + 70 + k) * 36.0
					var pw: float = ph * 0.34
					_canvas.draw_colored_polygon(PackedVector2Array([
						Vector2(px - pw, py), Vector2(px + pw, py), Vector2(px, py - ph),
					]), pine_col)


## Fills the area below a ridge line, fading from `color` at the ridge to
## transparent at `bottom_y`, like ink running out into mist.
func _draw_fading_ridge(ridge: PackedVector2Array, bottom_y: float, color: Color) -> void:
	var clear := Color(color, 0.0)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in ridge.size():
		points.append(ridge[k])
		points.append(Vector2(ridge[k].x, bottom_y))
		colors.append(color)
		colors.append(clear)
		if k > 0:
			# Two triangles between the previous column of points and this one.
			var n: int = k * 2
			indices.append_array(PackedInt32Array([n - 2, n, n - 1, n, n + 1, n - 1]))
	RenderingServer.canvas_item_add_triangle_array(
			_canvas.get_canvas_item(), indices, points, colors)


## Wide, soft, very transparent horizontal lozenges drifting sideways.
func _draw_mist(view: Vector2, column_left: float) -> void:
	var off: float = _scroll * PARALLAX_MIST
	var range_idx: Vector2i = _tile_range(off, MIST_TILE, view.y)
	var boost: float = _mood_float(_keys_mist_boost)
	var base_col: Color = _mood_color(_keys_mist)
	var centre_x: float = column_left + Config.WORLD_WIDTH * 0.5
	for i in range(range_idx.x - 1, range_idx.y + 1):
		for b in range(MIST_PER_TILE):
			var seed_i: int = i * 53 + b * 17
			var cy: float = float(i) * MIST_TILE + off + _hash01(seed_i) * MIST_TILE
			var rx: float = 220.0 + _hash01(seed_i + 1) * 260.0
			var ry: float = 22.0 + _hash01(seed_i + 2) * 26.0
			var speed: float = 0.05 + _hash01(seed_i + 3) * 0.08
			var sway: float = sin(_time * speed + _hash01(seed_i + 4) * TAU)
			var cx: float = centre_x + sway * 170.0 + (_hash01(seed_i + 5) - 0.5) * 220.0
			var col: Color = base_col.lerp(Palette.PAPER, _hash01(seed_i + 6) * 0.5)
			col.a = clampf(0.2 * boost, 0.0, 0.5)
			var pts := PackedVector2Array()
			for n in range(10):
				var a: float = TAU * float(n) / 10.0
				pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
			_canvas.draw_colored_polygon(pts, col)


## The waterfall band with soft edges, flowing streaks and foam dashes.
func _draw_waterfall(view: Vector2, column_left: float) -> void:
	var cx: float = column_left + Config.WORLD_WIDTH * 0.5
	var half: float = Config.WORLD_WIDTH * WATER_WIDTH_FRACTION * 0.5
	var water: Color = _mood_color(_keys_water)
	var solid: Color = water
	solid.a = 0.42
	var clear: Color = water
	clear.a = 0.0
	# Two gradient quads: transparent edge -> solid centre -> transparent edge.
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(cx - half, 0), Vector2(cx, 0), Vector2(cx, view.y), Vector2(cx - half, view.y),
	]), PackedColorArray([clear, solid, solid, clear]))
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(cx, 0), Vector2(cx + half, 0), Vector2(cx + half, view.y), Vector2(cx, view.y),
	]), PackedColorArray([solid, clear, clear, solid]))

	var scroll_off: float = _scroll * PARALLAX_WATER
	var streak_col: Color = Palette.TEAL_DEEP
	for s in range(STREAK_COUNT):
		var u: float = _hash01(s * 3 + 1)
		var x: float = cx + (u - 0.5) * 2.0 * half * 0.9
		# Streaks near the edge are fainter.
		var edge: float = 1.0 - absf(u - 0.5) * 2.0
		var length: float = 70.0 + _hash01(s * 3 + 2) * 190.0
		var speed: float = lerpf(STREAK_SPEED_MIN, STREAK_SPEED_MAX, _hash01(s * 3 + 3))
		var cycle: float = view.y + length
		var y: float = fposmod(_hash01(s * 7 + 5) * cycle + _time * speed + scroll_off, cycle) - length
		streak_col.a = 0.10 + 0.14 * edge
		_canvas.draw_line(Vector2(x, y), Vector2(x, y + length), streak_col, 1.5 + _hash01(s) * 1.5)

	var foam_col: Color = Palette.KOI_WHITE
	for f in range(FOAM_COUNT):
		var u: float = _hash01(f * 5 + 900)
		var x: float = cx + (u - 0.5) * 2.0 * half * 0.8
		var length: float = 18.0 + _hash01(f * 5 + 901) * 26.0
		var speed: float = lerpf(STREAK_SPEED_MIN, STREAK_SPEED_MAX, _hash01(f * 5 + 902)) * 0.8
		var cycle: float = view.y + length
		var y: float = fposmod(_hash01(f * 5 + 903) * cycle + _time * speed + scroll_off * 1.1, cycle) - length
		foam_col.a = 0.55
		_canvas.draw_line(Vector2(x, y), Vector2(x + 6.0, y + length), foam_col, 3.0)
