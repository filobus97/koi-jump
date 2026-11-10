extends Node2D
## One platform of the waterfall: rock, lily pad, log, crumbling rock or wet rock.
##
## The node's origin is the TOP-CENTRE of the landing surface (local y = 0); the
## body is drawn below it. game.gd uses `position`, `half_width` and `active`
## for the landing test, so all animation here only changes a draw offset
## (`_dip`), never `position` (except the drifting log, which moves on purpose).
##
## Platforms are pooled by the level generator: setup() is called again and
## again on the same node and fully resets it; deactivate() sends it back to
## the pool. Never queue_free() a platform. All random shapes are generated in
## setup() from a stored seed, so _draw() is deterministic.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")

enum Kind { ROCK, LILY_PAD, LOG, CRUMBLING, WET_ROCK }

# --- Tunables ----------------------------------------------------------------

## Base half width per Kind (index = enum value). +/- WIDTH_JITTER is added.
const HALF_WIDTHS: Array[float] = [62.0, 52.0, 78.0, 56.0, 62.0]
const WIDTH_JITTER := 6.0
## Log drift speed range, px/s (difficulty 0 .. 1).
const LOG_SPEED_MIN := 70.0
const LOG_SPEED_MAX := 190.0
## Body thickness below the surface, px.
const ROCK_THICKNESS := 28.0
const CRUMBLE_THICKNESS := 26.0
const LOG_THICKNESS := 26.0
## Duration of the landing nudge / lily pad dip, seconds.
const DIP_TIME := 0.38
## Dip depth (px) for the lily pad and for every other kind.
const LILY_DIP := 9.0
const OTHER_DIP := 2.5
## Duration of the crumble animation, seconds.
const CRUMBLE_TIME := 0.5
## Number of pieces a crumbling rock breaks into.
const CRUMBLE_PIECES := 4

# --- Public state (part of the contract) -------------------------------------

@export var use_placeholder_art := true

var kind: int = Kind.ROCK
var half_width: float = 62.0
## False = cannot be landed on (crumbled or in the pool).
var active := true

# --- Private state -----------------------------------------------------------

var _seed := 0
var _dir := 1.0
var _speed := 0.0
## Vertical draw offset (px) used by the landing nudge; never moves `position`.
var _dip := 0.0
## Seconds since the landing nudge started (-1 = not running).
var _dip_t := -1.0
## Seconds since the crumble started (-1 = not running).
var _crumble_t := -1.0

## Cached shape, built in setup().
var _poly := PackedVector2Array()          # main silhouette
var _top_count := 0                        # first N points of _poly are the top edge
var _marks := PackedVector2Array()         # line segments, two points each
var _dots := PackedVector2Array()          # drips (wet rock) or knots (log)
var _cap := PackedVector2Array()           # log end face
var _pieces: Array[PackedVector2Array] = []   # crumbling rock chunks (centred)
var _piece_centers := PackedVector2Array()


func _ready() -> void:
	# If the scene is used without setup() (e.g. in the editor) build a rock.
	if _poly.is_empty() and _pieces.is_empty():
		half_width = HALF_WIDTHS[kind]
		_seed = 12345
		_build_shape()
	_apply_processing()


# ==============================================================================
# Public interface
# ==============================================================================

## (Re)initialise this pooled node as a platform of [param p_kind] at
## [param p_position]. [param difficulty] is 0..1.
func setup(p_kind: int, p_position: Vector2, difficulty: float) -> void:
	kind = p_kind
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var base_width: float = HALF_WIDTHS[kind]
	half_width = base_width + rng.randf_range(-WIDTH_JITTER, WIDTH_JITTER)
	_seed = rng.randi()

	# Reset every piece of transient state left over from the previous life.
	active = true
	visible = true
	modulate = Color.WHITE
	rotation = 0.0
	scale = Vector2.ONE
	_dip = 0.0
	_dip_t = -1.0
	_crumble_t = -1.0

	# The log drifts; its direction is random and its speed grows with difficulty.
	_dir = 1.0 if rng.randf() < 0.5 else -1.0
	_speed = lerpf(LOG_SPEED_MIN, LOG_SPEED_MAX, clampf(difficulty, 0.0, 1.0))
	position = p_position
	if kind == Kind.LOG:
		position.x = clampf(position.x, half_width, Config.WORLD_WIDTH - half_width)

	_build_shape()
	_apply_processing()
	queue_redraw()


func top_y() -> float:
	return position.y


## Kind-specific reaction to the koi landing on this platform.
func on_bounced(player: Node2D) -> void:
	match kind:
		Kind.CRUMBLING:
			if not active:
				return
			# Unusable at once; the pieces then fall apart and fade out.
			active = false
			_crumble_t = 0.0
			AudioManager.play_sfx(&"crumble")
		Kind.WET_ROCK:
			if player != null and player.has_method("apply_slip"):
				player.apply_slip()
			AudioManager.play_sfx(&"slip")
			_dip_t = 0.0
		_:
			_dip_t = 0.0
	_apply_processing()


## Hide and stop everything; the node goes back to the pool.
func deactivate() -> void:
	active = false
	visible = false
	_dip = 0.0
	_dip_t = -1.0
	_crumble_t = -1.0
	modulate = Color.WHITE
	set_process(false)
	set_physics_process(false)


# ==============================================================================
# Processing
# ==============================================================================

## Enable only the processing that is needed. Only the log uses physics frames.
func _apply_processing() -> void:
	var animating: bool = _dip_t >= 0.0 or _crumble_t >= 0.0
	set_process(animating and visible)
	set_physics_process(kind == Kind.LOG and visible)


## Drifting log: bounce between the column edges.
func _physics_process(delta: float) -> void:
	if kind != Kind.LOG:
		return
	position.x += _dir * _speed * delta
	if position.x <= half_width:
		position.x = half_width
		_dir = 1.0
	elif position.x >= Config.WORLD_WIDTH - half_width:
		position.x = Config.WORLD_WIDTH - half_width
		_dir = -1.0


## Landing nudge and crumble animations (driven by timers, not tweens).
func _process(delta: float) -> void:
	if _dip_t >= 0.0:
		_dip_t += delta
		var p: float = _dip_t / DIP_TIME
		if p >= 1.0:
			_dip_t = -1.0
			_dip = 0.0
		else:
			# Quick dip, then a decaying spring-back wobble.
			var amp: float = LILY_DIP if kind == Kind.LILY_PAD else OTHER_DIP
			_dip = amp * (1.0 - p) * sin(p * PI * 3.0)
		queue_redraw()
	if _crumble_t >= 0.0:
		_crumble_t += delta
		var q: float = _crumble_t / CRUMBLE_TIME
		if q >= 1.0:
			_crumble_t = -1.0
			visible = false
		else:
			# Stay opaque for the first third, then fade out.
			modulate.a = clampf(1.0 - (q - 0.3) / 0.7, 0.0, 1.0)
		queue_redraw()
	if _dip_t < 0.0 and _crumble_t < 0.0:
		set_process(false)


# ==============================================================================
# Shape generation (called from setup, never from _draw)
# ==============================================================================

func _build_shape() -> void:
	_poly = PackedVector2Array()
	_marks = PackedVector2Array()
	_dots = PackedVector2Array()
	_cap = PackedVector2Array()
	_pieces = []
	_piece_centers = PackedVector2Array()
	_top_count = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	match kind:
		Kind.LILY_PAD:
			_build_lily(rng)
		Kind.LOG:
			_build_log(rng)
		Kind.CRUMBLING:
			_build_crumbling(rng)
		_:
			_build_rock(rng)


## Irregular rock silhouette, hatch strokes and (wet rock) highlights + drips.
func _build_rock(rng: RandomNumberGenerator) -> void:
	var hw: float = half_width
	var n := 8
	_poly.append(Vector2(-hw + 3.0, 1.0))
	for i in range(1, n):
		var x: float = lerpf(-hw + 3.0, hw - 3.0, float(i) / float(n))
		_poly.append(Vector2(x + rng.randf_range(-3.0, 3.0), -rng.randf_range(0.0, 3.5)))
	_poly.append(Vector2(hw - 3.0, 1.0))
	_top_count = _poly.size()
	# Right side, jagged bottom (right to left), left side.
	_poly.append(Vector2(hw, 9.0))
	var m := 7
	for i in range(m + 1):
		var x: float = lerpf(hw - 6.0, -hw + 6.0, float(i) / float(m))
		_poly.append(Vector2(x, ROCK_THICKNESS * rng.randf_range(0.72, 1.0)))
	_poly.append(Vector2(-hw, 9.0))

	if kind == Kind.WET_ROCK:
		# Glossy highlight strokes near the top.
		for i in 3:
			var a := Vector2(rng.randf_range(-hw * 0.7, hw * 0.5), 5.0 + float(i) * 4.0)
			_marks.append(a)
			_marks.append(a + Vector2(rng.randf_range(10.0, 18.0), rng.randf_range(-1.0, 1.0)))
		# A couple of drips hanging from the bottom edge.
		for i in 2:
			_dots.append(Vector2(rng.randf_range(-hw * 0.6, hw * 0.6), ROCK_THICKNESS - 2.0))
	else:
		# Dark hatch strokes on the rock face.
		for i in 5:
			var a := Vector2(rng.randf_range(-hw * 0.7, hw * 0.6), rng.randf_range(7.0, ROCK_THICKNESS * 0.6))
			_marks.append(a)
			_marks.append(a + Vector2(rng.randf_range(5.0, 9.0), rng.randf_range(4.0, 8.0)))


## Round pad with a wedge-shaped notch and veins radiating from the centre.
func _build_lily(rng: RandomNumberGenerator) -> void:
	var center := Vector2(0.0, 8.0)
	var rx: float = half_width
	var ry := 9.0
	var notch: float = rng.randf_range(0.2, 0.8) * PI
	var gap := 0.22
	_poly.append(center)
	var n := 22
	for i in range(n + 1):
		var a: float = lerpf(notch + gap, notch + TAU - gap, float(i) / float(n))
		_poly.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	_top_count = 1
	# Veins: from the centre towards the rim at evenly spaced angles.
	for i in range(1, 8):
		var a: float = lerpf(notch + gap, notch + TAU - gap, float(i) / 8.0)
		_marks.append(center)
		_marks.append(center + Vector2(cos(a) * rx * 0.88, sin(a) * ry * 0.88))


## Rounded-end log with bark lines, knots and a cut end face.
func _build_log(rng: RandomNumberGenerator) -> void:
	var hw: float = half_width
	var h := LOG_THICKNESS
	var r := 9.0
	_poly = _arc_points(Vector2(hw - r, h * 0.5), r, h * 0.5, -PI * 0.5, PI * 0.5, 6)
	_poly.append_array(_arc_points(Vector2(-hw + r, h * 0.5), r, h * 0.5, PI * 0.5, PI * 1.5, 6))
	_top_count = 0
	for i in 4:
		var a := Vector2(rng.randf_range(-hw + 14.0, hw - 44.0), rng.randf_range(5.0, h - 5.0))
		_marks.append(a)
		_marks.append(a + Vector2(rng.randf_range(18.0, 40.0), rng.randf_range(-1.0, 1.0)))
	for i in 2:
		_dots.append(Vector2(rng.randf_range(-hw + 18.0, hw - 30.0), rng.randf_range(8.0, h - 8.0)))
	# End face: an ellipse at the right end.
	_cap = _arc_points(Vector2(hw - 6.0, h * 0.5), 4.5, h * 0.5 - 2.5, 0.0, TAU, 12)
	_cap.resize(_cap.size() - 1)


## Cracked rock made of separate chunks that fall apart when bounced on.
func _build_crumbling(rng: RandomNumberGenerator) -> void:
	var hw: float = half_width
	var count := CRUMBLE_PIECES
	# Shared boundary columns so the chunks fit together without gaps.
	var xs := PackedFloat32Array()
	var tops := PackedFloat32Array()
	var bots := PackedFloat32Array()
	for i in range(count + 1):
		var edge: bool = i == 0 or i == count
		var x: float = lerpf(-hw, hw, float(i) / float(count))
		if not edge:
			x += rng.randf_range(-6.0, 6.0)
		xs.append(x)
		tops.append(1.0 if edge else -rng.randf_range(0.0, 3.0))
		bots.append(CRUMBLE_THICKNESS * rng.randf_range(0.72, 1.0))
	for i in range(count):
		var mid_x: float = (xs[i] + xs[i + 1]) * 0.5
		var mid_y: float = (bots[i] + bots[i + 1]) * 0.5 + rng.randf_range(-2.0, 3.0)
		var pts := PackedVector2Array([
			Vector2(xs[i], tops[i]),
			Vector2(xs[i + 1], tops[i + 1]),
			Vector2(xs[i + 1], bots[i + 1]),
			Vector2(mid_x, mid_y),
			Vector2(xs[i], bots[i]),
		])
		# Store each chunk relative to its centre so it can rotate while falling.
		var c := Vector2.ZERO
		for p in pts:
			c += p
		c /= float(pts.size())
		var local := PackedVector2Array()
		for p in pts:
			local.append(p - c)
		_pieces.append(local)
		_piece_centers.append(c)
	# Extra crack lines (zig-zags) drawn while the rock is still whole.
	for i in 2:
		var x0: float = rng.randf_range(-hw * 0.6, hw * 0.6)
		var pts := PackedVector2Array([Vector2(x0, -1.0)])
		pts.append(Vector2(x0 + rng.randf_range(-5.0, 5.0), 7.0))
		pts.append(Vector2(x0 + rng.randf_range(-7.0, 7.0), 14.0))
		pts.append(Vector2(x0 + rng.randf_range(-6.0, 6.0), 21.0))
		for k in range(pts.size() - 1):
			_marks.append(pts[k])
			_marks.append(pts[k + 1])


## Points on an elliptical arc, [param n] + 1 points from a0 to a1 inclusive.
func _arc_points(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n + 1):
		var a: float = lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# ==============================================================================
# Drawing
# ==============================================================================

func _draw() -> void:
	if not use_placeholder_art:
		return
	match kind:
		Kind.LILY_PAD:
			_draw_lily()
		Kind.LOG:
			_draw_log()
		Kind.CRUMBLING:
			_draw_crumbling()
		_:
			_draw_rock()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Set the draw offset (landing nudge included) for the following draw calls.
func _set_offset(shift: Vector2) -> void:
	draw_set_transform(shift + Vector2(0.0, _dip), 0.0, Vector2.ONE)


func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	out.append(pts[0])
	return out


func _draw_marks(col: Color, width: float) -> void:
	for i in range(0, _marks.size() - 1, 2):
		draw_line(_marks[i], _marks[i + 1], col, width, true)


func _draw_rock() -> void:
	var wet: bool = kind == Kind.WET_ROCK
	var base: Color = Palette.ROCK_WET if wet else Palette.ROCK
	var dark: Color = Palette.ROCK_DARK.lerp(Palette.ROCK_WET, 0.5) if wet else Palette.ROCK_DARK
	# Ink wash shadow underneath, then the rock itself.
	_set_offset(Vector2(4.0, 7.0))
	draw_colored_polygon(_poly, Palette.INK_WASH)
	_set_offset(Vector2.ZERO)
	draw_colored_polygon(_poly, base)
	# Darker lower half for a wash gradient.
	var shade := PackedVector2Array()
	for i in range(_top_count, _poly.size()):
		shade.append(_poly[i])
	if shade.size() >= 3:
		draw_colored_polygon(shade, Color(dark, 0.35))
	if wet:
		_draw_marks(Color(Palette.TEAL_LIGHT, 0.6), 2.5)
		for d in _dots:
			draw_line(d + Vector2(0.0, -4.0), d + Vector2(0.0, 2.0), Color(Palette.TEAL_LIGHT, 0.7), 1.5, true)
			draw_circle(d + Vector2(0.0, 4.0), 2.3, Color(Palette.TEAL_LIGHT, 0.85))
	else:
		_draw_marks(Color(dark, 0.8), 2.0)
	# Light top edge and dark ink outline.
	draw_polyline(_poly.slice(0, _top_count), base.lightened(0.3), 3.0, true)
	draw_polyline(_closed(_poly), Color(Palette.INK, 0.8), 2.4, true)


func _draw_lily() -> void:
	# Soft shadow on the water, then the pad's thick underside, then its top.
	_set_offset(Vector2(3.0, 7.0))
	draw_colored_polygon(_poly, Palette.INK_WASH)
	_set_offset(Vector2(0.0, 5.0))
	draw_colored_polygon(_poly, Palette.LEAF_DARK)
	_set_offset(Vector2.ZERO)
	draw_colored_polygon(_poly, Palette.LEAF)
	_draw_marks(Color(Palette.LEAF_DARK, 0.65), 1.6)
	# Rim highlight (everything except the centre point) and outline.
	draw_polyline(_poly.slice(1), Palette.LEAF.lightened(0.25), 2.0, true)
	draw_polyline(_closed(_poly), Color(Palette.INK, 0.6), 2.2, true)


func _draw_log() -> void:
	var hw: float = half_width
	# Ripples and wash shadow on the water.
	_set_offset(Vector2(3.0, 7.0))
	draw_colored_polygon(_poly, Palette.INK_WASH)
	_set_offset(Vector2.ZERO)
	draw_line(Vector2(-hw * 0.7, LOG_THICKNESS + 6.0), Vector2(-hw * 0.2, LOG_THICKNESS + 6.0), Color(Palette.TEAL_LIGHT, 0.6), 2.0, true)
	draw_line(Vector2(hw * 0.1, LOG_THICKNESS + 9.0), Vector2(hw * 0.65, LOG_THICKNESS + 9.0), Color(Palette.TEAL_LIGHT, 0.5), 2.0, true)
	# Body, bark and knots.
	draw_colored_polygon(_poly, Palette.WOOD)
	_draw_marks(Color(Palette.WOOD_DARK, 0.8), 2.0)
	for d in _dots:
		draw_circle(d, 3.2, Palette.WOOD_DARK)
		draw_circle(d, 1.4, Palette.WOOD)
	# Light top stripe and the cut end face with a growth ring.
	draw_line(Vector2(-hw + 12.0, 3.0), Vector2(hw - 14.0, 3.0), Palette.WOOD.lightened(0.3), 2.5, true)
	if _cap.size() >= 3:
		draw_colored_polygon(_cap, Palette.WOOD.lightened(0.35))
		draw_polyline(_closed(_cap), Palette.WOOD_DARK, 1.5, true)
	draw_polyline(_closed(_poly), Color(Palette.INK, 0.8), 2.4, true)


func _draw_crumbling() -> void:
	var col: Color = Palette.ROCK.lerp(Palette.PAPER_DARK, 0.4)
	var t: float = 0.0
	if _crumble_t >= 0.0:
		t = clampf(_crumble_t / CRUMBLE_TIME, 0.0, 1.0)
	var whole: bool = t <= 0.0
	if whole:
		# Wash shadow only while the rock is still in one piece.
		for i in _pieces.size():
			draw_set_transform(Vector2(4.0, 7.0 + _dip) + _piece_centers[i], 0.0, Vector2.ONE)
			draw_colored_polygon(_pieces[i], Palette.INK_WASH)
	for i in _pieces.size():
		var pts: PackedVector2Array = _pieces[i]
		var c: Vector2 = _piece_centers[i]
		# Each chunk drifts sideways, falls with gravity and spins.
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var drift := Vector2(side * (10.0 + 8.0 * float(i)) * t, 260.0 * t * t * (0.8 + 0.25 * float(i)))
		var spin: float = side * (0.3 + 0.2 * float(i)) * t
		draw_set_transform(c + drift + Vector2(0.0, _dip), spin, Vector2.ONE)
		draw_colored_polygon(pts, col)
		draw_polyline(_closed(pts), Color(Palette.INK, 0.8), 2.0, true)
	if whole:
		_set_offset(Vector2.ZERO)
		_draw_marks(Color(Palette.INK, 0.7), 1.8)
		# Light top edge, drawn as one line across the chunks.
		draw_line(Vector2(-half_width + 4.0, -0.5), Vector2(half_width - 4.0, -0.5), col.lightened(0.3), 2.5, true)
