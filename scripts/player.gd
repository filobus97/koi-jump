extends Node2D
## The koi: movement, input and placeholder art.
##
## The node's origin is the centre of the koi's body. game.gd calls [method step]
## once per physics frame (this script has no _physics_process on purpose) and
## handles landings itself: it calls [method bounce] when the feet cross a
## platform top while falling.
##
## All art is drawn in code in an ink-wash style. The koi evolves through five
## stages (koi, golden koi, whiskered koi, dragon koi, dragon) and slowly gets
## covered in gold scales as `gold` goes from 0 to 1. The collision size
## (HALF_WIDTH / FEET_OFFSET) never changes; only the art grows.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")

# --- Collision (part of the contract with game.gd) ---------------------------

## Half of the collision width.
const HALF_WIDTH := 28.0
## The feet (tail) are at position.y + FEET_OFFSET.
const FEET_OFFSET := 30.0

# --- Tunables ----------------------------------------------------------------

## Distance (px) between koi and finger at which steering reaches full speed.
const TOUCH_FULL_SPEED_DISTANCE := 90.0
## Tilt steering: how strongly the accelerometer is amplified, and its dead zone.
const TILT_SENSITIVITY := 2.5
const TILT_DEAD_ZONE := 0.04
## Terminal falling speed, px/s.
const TERMINAL_FALL_SPEED := 2400.0
## Duration of the squash-and-stretch after a bounce, seconds.
const SQUASH_TIME := 0.28
## Duration of the evolution flash, seconds.
const EVOLVE_FLASH_TIME := 0.8
## Within this distance of a column edge a second copy is drawn on the other side.
const WRAP_DRAW_MARGIN := 70.0
## Number of gold scales shown at gold = 1.
const MAX_SCALES := 60
## Number of samples along the body when building the outline.
const SPINE_STEPS := 20
## Animation speeds (radians per second) of the body wave and the tail.
const SWAY_SPEED := 7.0
const TAIL_SPEED := 8.0
## Maximum body tilt (radians) at full horizontal speed.
const MAX_TILT := 0.28

# --- Public state (part of the contract) -------------------------------------

@export var use_placeholder_art := true

var velocity := Vector2.ZERO
## feet_y() before the last step(); used by the swept landing test.
var prev_feet_y := 0.0
var alive := true
## False = ignore all player input (tests, game over).
var input_enabled := true

# --- Private state -----------------------------------------------------------

var _stage := 0
var _gold := 0.0
var _slip_timer := 0.0
var _charm_timer := 0.0
## Touch steering: fingers currently down, finger index -> world X. A Dictionary
## keeps insertion order, so the last entry is the newest finger, which steers.
var _touches: Dictionary = {}
## Animation clocks.
var _time := 0.0
var _squash_t := SQUASH_TIME
var _flash_t := -1.0

## Body shape parameters, filled by _apply_stage_shape() for the current stage.
var _top := -34.0          # y of the nose
var _bottom := 28.0        # y where the tail fin is attached
var _max_w := 17.0         # maximum half width of the body
var _sway := 4.0           # side-to-side wave amplitude at the tail
var _phase := 3.5          # how many wave crests run along the body
var _taper := 0.5          # how much the body narrows towards the tail
var _profile_pow := 0.5    # roundness of the head (smaller = rounder)
var _tail_len := 26.0
var _tail_w := 14.0
var _fin_len := 16.0
var _whisker_len := 0.0

## Stable pseudo-random positions of the gold scales: x = position along the
## body (0..1), y = sideways position (-1..1). Scale i appears when
## int(gold * MAX_SCALES) > i, so they show up one by one in a fixed order.
var _scale_pos := PackedVector2Array()

## Red patches on the white body: position along the body, sideways offset and
## size, all as fractions of the local body width.
var _patch_t := PackedFloat32Array([0.2, 0.42, 0.62, 0.8])
var _patch_x := PackedFloat32Array([-0.25, 0.25, -0.2, 0.15])
var _patch_s := PackedFloat32Array([0.55, 0.6, 0.5, 0.4])


func _ready() -> void:
	_build_scale_table()
	_apply_stage_shape()
	prev_feet_y = feet_y()


# ==============================================================================
# Public interface
# ==============================================================================

## Put the koi at [param start_position] and clear all transient state.
func reset(start_position: Vector2) -> void:
	position = start_position
	velocity = Vector2.ZERO
	alive = true
	_slip_timer = 0.0
	_charm_timer = 0.0
	_touches.clear()
	_squash_t = SQUASH_TIME
	_flash_t = -1.0
	# A new run starts as a plain koi again.
	_stage = 0
	_gold = 0.0
	_apply_stage_shape()
	prev_feet_y = feet_y()
	queue_redraw()


## One physics step: input, gravity, movement and horizontal wrap.
func step(delta: float) -> void:
	prev_feet_y = feet_y()

	# Horizontal: steer towards the wanted speed; slippery after a wet rock.
	var axis: float = _read_axis()
	var accel: float = Config.MOVE_ACCEL
	if _slip_timer > 0.0:
		accel = Config.SLIP_ACCEL
		_slip_timer = maxf(0.0, _slip_timer - delta)
	velocity.x = move_toward(velocity.x, axis * Config.MOVE_SPEED, accel * delta)

	# Vertical: a wind charm overrides gravity; when it ends the koi hops normally.
	if _charm_timer > 0.0 and alive:
		velocity.y = -Config.CHARM_SPEED
		_charm_timer -= delta
		if _charm_timer <= 0.0:
			_charm_timer = 0.0
			velocity.y = -Config.JUMP_VELOCITY
	else:
		velocity.y = minf(velocity.y + Config.GRAVITY * delta, TERMINAL_FALL_SPEED)

	position += velocity * delta
	# The column wraps around: leaving on one side re-enters on the other.
	position.x = wrapf(position.x, 0.0, Config.WORLD_WIDTH)


func feet_y() -> float:
	return position.y + FEET_OFFSET


func is_falling() -> bool:
	return velocity.y > 0.0 and not is_charm_active()


## Launch upwards and play the squash-and-stretch animation.
func bounce(strength: float = Config.JUMP_VELOCITY) -> void:
	velocity.y = -strength
	_squash_t = 0.0


## Weak steering for Config.SLIP_TIME seconds (wet rock).
func apply_slip() -> void:
	_slip_timer = Config.SLIP_TIME


## Wind charm flight for [param duration] seconds.
func start_charm(duration: float = Config.CHARM_DURATION) -> void:
	_charm_timer = duration


func is_charm_active() -> bool:
	return _charm_timer > 0.0


## Called every frame by the game. Only restarts the flash when the stage rises.
func set_evolution(stage: int, gold: float) -> void:
	_gold = clampf(gold, 0.0, 1.0)
	if stage == _stage:
		return
	if stage > _stage:
		_flash_t = 0.0
	_stage = stage
	_apply_stage_shape()


func die() -> void:
	alive = false
	_charm_timer = 0.0
	_touches.clear()


# ==============================================================================
# Input
# ==============================================================================

## Touch steering. Read here (and not in step) so taps on UI buttons, which are
## consumed by the GUI, never steer the koi.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		# Erase first so a new press always becomes the newest entry. When it
		# lifts, the previous finger that is still down steers again.
		_touches.erase(touch.index)
		if touch.pressed:
			_touches[touch.index] = _to_world_x(touch.position)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _touches.has(drag.index):
			_touches[drag.index] = _to_world_x(drag.position)


## The release of a finger never arrives while the game is paused or in the
## background, so forget all fingers whenever that can happen.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		_touches.clear()


## Convert a viewport position to a world X coordinate.
func _to_world_x(screen_pos: Vector2) -> float:
	var world: Vector2 = get_canvas_transform().affine_inverse() * screen_pos
	return world.x


## The steering axis, -1 (left) .. 1 (right). Priority: keyboard/gamepad, touch, tilt.
func _read_axis() -> float:
	if not alive or not input_enabled:
		return 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		var key_axis: float = Input.get_axis("move_left", "move_right")
		if absf(key_axis) > 0.01:
			return key_axis
	if not _touches.is_empty():
		# Keep the target inside the column: a finger on the side cliffs of a
		# wide screen must not make the koi wrap around again and again.
		var finger_x: float = _touches.values().back()
		var target_x: float = clampf(finger_x, HALF_WIDTH, Config.WORLD_WIDTH - HALF_WIDTH)
		# Glide towards the finger; closer than the full-speed distance = slower.
		return clampf((target_x - position.x) / TOUCH_FULL_SPEED_DISTANCE, -1.0, 1.0)
	if OS.has_feature("mobile"):
		return tilt_to_axis(Input.get_accelerometer().x)
	return 0.0


## Steering axis (-1 .. 1) for an accelerometer X reading in m/s^2. Positive X =
## device tilted to the right. Rescaled so the axis starts at 0 at the edge of
## the dead zone instead of jumping.
static func tilt_to_axis(accel_x: float) -> float:
	var tilt: float = accel_x / 9.8 * TILT_SENSITIVITY
	var strength: float = absf(tilt)
	if strength <= TILT_DEAD_ZONE:
		return 0.0
	var rescaled: float = (strength - TILT_DEAD_ZONE) / (1.0 - TILT_DEAD_ZONE)
	return signf(tilt) * minf(rescaled, 1.0)


# ==============================================================================
# Animation clocks
# ==============================================================================

func _process(delta: float) -> void:
	_time += delta
	if _squash_t < SQUASH_TIME:
		_squash_t += delta
	if _flash_t >= 0.0:
		_flash_t += delta
		if _flash_t >= EVOLVE_FLASH_TIME:
			_flash_t = -1.0
	# The koi is animated all the time, so redraw every frame.
	queue_redraw()


# ==============================================================================
# Shape set-up
# ==============================================================================

## Deterministic scatter of the gold scales over the body.
func _build_scale_table() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20240607
	_scale_pos.clear()
	for i in MAX_SCALES:
		_scale_pos.append(Vector2(rng.randf_range(0.07, 0.95), rng.randf_range(-1.0, 1.0)))


## Pick the body proportions for the current evolution stage.
func _apply_stage_shape() -> void:
	_profile_pow = 0.5
	_taper = 0.5
	_phase = 3.5
	match clampi(_stage, 0, 4):
		0:  # plain koi
			_top = -34.0
			_bottom = 28.0
			_max_w = 17.0
			_sway = 4.0
			_tail_len = 26.0
			_tail_w = 14.0
			_fin_len = 16.0
			_whisker_len = 0.0
		1:  # golden koi: longer flowing tail
			_top = -34.0
			_bottom = 28.0
			_max_w = 17.0
			_sway = 5.0
			_tail_len = 46.0
			_tail_w = 18.0
			_fin_len = 18.0
			_whisker_len = 0.0
		2:  # whiskered koi: barbels and bigger fins
			_top = -34.0
			_bottom = 28.0
			_max_w = 17.0
			_sway = 5.0
			_tail_len = 50.0
			_tail_w = 20.0
			_fin_len = 27.0
			_whisker_len = 38.0
		3:  # dragon koi: longer body, horns and mane
			_top = -38.0
			_bottom = 42.0
			_max_w = 18.0
			_sway = 7.0
			_tail_len = 52.0
			_tail_w = 20.0
			_fin_len = 29.0
			_whisker_len = 48.0
		_:  # dragon: long serpentine body trailing below the feet
			_top = -40.0
			_bottom = 125.0
			_max_w = 13.0
			_sway = 17.0
			_phase = 7.0
			_taper = 0.75
			_profile_pow = 0.45
			_tail_len = 34.0
			_tail_w = 12.0
			_fin_len = 24.0
			_whisker_len = 62.0


# ==============================================================================
# Geometry helpers
# ==============================================================================

## Point on the body's centre line. t = 0 at the nose, 1 at the tail base.
## The wave grows towards the tail so the head stays steady.
func _spine(t: float) -> Vector2:
	var x: float = sin(_time * SWAY_SPEED - t * _phase) * _sway * t
	return Vector2(x, lerpf(_top, _bottom, t))


## Half width of the body at position t along it.
func _half_w(t: float) -> float:
	var s: float = pow(maxf(sin(PI * t), 0.0), _profile_pow)
	return _max_w * s * (1.0 - _taper * t)


## Closed body outline as a simple polygon. [param grow] fattens it, [param shift]
## moves it (used for the wash shadow).
func _body_polygon(grow: float, shift: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rights := PackedVector2Array()
	pts.append(_spine(0.0) + shift + Vector2(0.0, -grow))
	for i in range(1, SPINE_STEPS):
		var t: float = float(i) / float(SPINE_STEPS)
		var p: Vector2 = _spine(t) + shift
		var w: float = _half_w(t) + grow
		pts.append(p + Vector2(-w, 0.0))
		rights.append(p + Vector2(w, 0.0))
	pts.append(_spine(1.0) + shift + Vector2(0.0, grow))
	# Right side runs back up towards the nose.
	for i in range(rights.size() - 1, -1, -1):
		pts.append(rights[i])
	return pts


## Wobbly ellipse used for the red patches.
func _blob(center: Vector2, rx: float, ry: float, seed_val: float, wobble: float) -> PackedVector2Array:
	var n := 12
	var pts := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var k: float = 1.0 + wobble * sin(a * 3.0 + seed_val)
		pts.append(center + Vector2(cos(a) * rx * k, sin(a) * ry * k))
	return pts


## Copy of a polygon with its first point appended, for closed outlines.
func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	out.append(pts[0])
	return out


## A stroke with a dark outline under a lighter core (horns, gold whiskers).
func _stroke(pts: PackedVector2Array, outer: Color, inner: Color, outer_w: float, inner_w: float) -> void:
	draw_polyline(pts, outer, outer_w, true)
	draw_polyline(pts, inner, inner_w, true)


# ==============================================================================
# Drawing
# ==============================================================================

func _draw() -> void:
	if not use_placeholder_art:
		return
	_draw_copy(Vector2.ZERO)
	# Seamless wrap: near an edge draw a second koi on the other side.
	if position.x < WRAP_DRAW_MARGIN:
		_draw_copy(Vector2(Config.WORLD_WIDTH, 0.0))
	elif position.x > Config.WORLD_WIDTH - WRAP_DRAW_MARGIN:
		_draw_copy(Vector2(-Config.WORLD_WIDTH, 0.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw the whole koi (effects + body) with its centre at local [param offset].
func _draw_copy(offset: Vector2) -> void:
	# Effects are not tilted or stretched.
	draw_set_transform(offset, 0.0, Vector2.ONE)
	_draw_flash()
	if is_charm_active():
		_draw_wind()
	# The body leans with its horizontal speed and squashes / stretches.
	var tilt: float = clampf(velocity.x / Config.MOVE_SPEED, -1.0, 1.0) * MAX_TILT
	draw_set_transform(offset, tilt, _body_scale())
	_draw_body()
	draw_set_transform(offset, 0.0, Vector2.ONE)


## Squash right after a bounce, stretch while rising fast, pulse while evolving.
func _body_scale() -> Vector2:
	var rise: float = clampf(-velocity.y / 1400.0, 0.0, 1.0)
	var sx: float = 1.0 - 0.07 * rise
	var sy: float = 1.0 + 0.12 * rise
	if _squash_t < SQUASH_TIME:
		# Starts squashed (wide and short), overshoots into a stretch, settles.
		var p: float = _squash_t / SQUASH_TIME
		var w: float = cos(p * TAU) * (1.0 - p) * 0.22
		sx += w
		sy -= w
	if _flash_t >= 0.0:
		var pulse: float = sin(_flash_t / EVOLVE_FLASH_TIME * PI) * 0.15
		sx += pulse
		sy += pulse
	return Vector2(sx, sy)


## Gold amount used for the visuals: the dragon is always mostly gold.
func _effective_gold() -> float:
	if _stage >= 4:
		return maxf(_gold, 0.9)
	return _gold


func _body_color(g: float) -> Color:
	var c: Color = Palette.KOI_WHITE.lerp(Palette.GOLD_LIGHT, g * 0.85)
	if _stage >= 4:
		c = c.lerp(Palette.GOLD, 0.35)
	return c


func _draw_body() -> void:
	var g: float = _effective_gold()
	var fill: Color = _body_color(g)
	var ink := Color(Palette.INK, 0.85)

	# Wash shadow under everything.
	draw_colored_polygon(_body_polygon(1.5, Vector2(4.0, 5.0)), Palette.INK_WASH)

	_draw_horns()
	_draw_tail(fill, ink)
	_draw_fins(fill, ink)

	# Body fill.
	var poly: PackedVector2Array = _body_polygon(0.0, Vector2.ZERO)
	draw_colored_polygon(poly, fill)

	_draw_patches(g)
	_draw_sheen()
	_draw_dragon_segments()
	_draw_scales(g)
	_draw_mane()

	# Ink outline and a faint brush stroke along the back.
	draw_polyline(_closed(poly), ink, 2.6, true)
	var back := PackedVector2Array()
	for i in range(1, SPINE_STEPS):
		back.append(_spine(float(i) / float(SPINE_STEPS)))
	draw_polyline(back, Color(Palette.INK, 0.18), 1.6, true)

	_draw_eyes()
	_draw_whiskers()


## Red patches (not on the golden dragon).
func _draw_patches(g: float) -> void:
	if _stage >= 4:
		return
	var col: Color = Palette.RED.lerp(Palette.GOLD, g * 0.6)
	for i in _patch_t.size():
		var t: float = _patch_t[i]
		var w: float = _half_w(t)
		var rx: float = w * _patch_s[i]
		var c: Vector2 = _spine(t) + Vector2(_patch_x[i] * w, 0.0)
		draw_colored_polygon(_blob(c, rx, rx * 1.1 + 2.0, float(i) * 1.7, 0.12), col)


## Golden koi and above: a soft light streak along one side of the body.
func _draw_sheen() -> void:
	if _stage < 1:
		return
	var pts := PackedVector2Array()
	for i in range(2, SPINE_STEPS - 3):
		var t: float = float(i) / float(SPINE_STEPS)
		pts.append(_spine(t) + Vector2(-_half_w(t) * 0.45, 0.0))
	draw_polyline(pts, Color(Palette.GOLD_LIGHT, 0.75), 2.2, true)


## Dragon: faint belly segment lines across the long body.
func _draw_dragon_segments() -> void:
	if _stage < 4:
		return
	for i in range(2, SPINE_STEPS - 1, 2):
		var t: float = float(i) / float(SPINE_STEPS)
		var p: Vector2 = _spine(t)
		var w: float = _half_w(t) * 0.8
		draw_line(p + Vector2(-w, 0.0), p + Vector2(w, 0.0), Color(Palette.INK, 0.22), 1.5, true)


## Gold scales: the first int(gold * MAX_SCALES) entries of the fixed table.
func _draw_scales(g: float) -> void:
	var count: int = mini(int(g * float(MAX_SCALES)), _scale_pos.size())
	var arc_col: Color = Palette.GOLD.darkened(0.15)
	for i in count:
		var sp: Vector2 = _scale_pos[i]
		var w: float = _half_w(sp.x)
		if w < 3.0:
			continue
		var c: Vector2 = _spine(sp.x) + Vector2(sp.y * w * 0.85, 0.0)
		draw_arc(c, 3.4, PI * 1.1, PI * 1.9, 6, arc_col, 1.6, true)
		draw_circle(c + Vector2(0.0, 1.2), 0.9, Palette.GOLD_LIGHT)


## Dragon koi and dragon: red mane of little flames along the back.
func _draw_mane() -> void:
	if _stage < 3:
		return
	var count: int = 9 if _stage == 3 else 18
	var size_base: float = 5.0 if _stage == 3 else 7.0
	for j in count:
		var t: float = lerpf(0.1, 0.96, float(j) / float(count - 1))
		var p: Vector2 = _spine(t)
		var s: float = size_base * (1.0 - 0.5 * t)
		var tri := PackedVector2Array([
			p + Vector2(-s * 0.5, -s * 0.2),
			p + Vector2(s * 0.5, -s * 0.2),
			p + Vector2(sin(_time * 5.0 - t * 6.0) * s * 0.4, s * 1.5),
		])
		draw_colored_polygon(tri, Palette.RED)
		draw_polyline(_closed(tri), Color(Palette.RED_DEEP, 0.8), 1.0, true)


func _draw_eyes() -> void:
	var eye_t: float = 16.0 / (_bottom - _top)
	var ex: float = _half_w(eye_t) * 0.6
	var ey: float = _top + 16.0
	for side_i in 2:
		var s: float = -1.0 if side_i == 0 else 1.0
		var p := Vector2(s * ex, ey)
		draw_circle(p, 3.2, Palette.INK)
		draw_circle(p + Vector2(-0.8, -0.8), 1.0, Palette.KOI_WHITE)


## Whiskered koi and above: long curling barbels from the snout.
func _draw_whiskers() -> void:
	if _stage < 2:
		return
	var steps := 12
	for side_i in 2:
		var s: float = -1.0 if side_i == 0 else 1.0
		var pts := PackedVector2Array()
		for k in range(steps + 1):
			var f: float = float(k) / float(steps)
			# Outward line + a curl near the tip + a gentle wave over time.
			var x: float = s * (4.0 + _whisker_len * f) - s * _whisker_len * 0.2 * sin(f * TAU) * f
			var y: float = _top + 10.0 + _whisker_len * 0.3 * f + sin(f * 4.5 - _time * 3.5 + s) * 8.0 * f
			pts.append(Vector2(x, y))
		if _stage >= 4:
			_stroke(pts, Color(Palette.INK, 0.9), Palette.GOLD_LIGHT, 4.0, 2.2)
		else:
			draw_polyline(pts, Color(Palette.INK, 0.9), 2.2, true)


## Dragon koi and dragon: branching horns / antlers.
func _draw_horns() -> void:
	if _stage < 3:
		return
	var outer := Color(Palette.INK, 0.9)
	for side_i in 2:
		var s: float = -1.0 if side_i == 0 else 1.0
		var base := Vector2(s * 5.0, _top + 16.0)
		if _stage == 3:
			var horn := PackedVector2Array([base, base + Vector2(s * 5.0, -12.0), base + Vector2(s * 6.0, -24.0)])
			_stroke(horn, outer, Palette.GOLD_LIGHT, 5.0, 2.8)
		else:
			var horn := PackedVector2Array([
				base,
				base + Vector2(s * 6.0, -14.0),
				base + Vector2(s * 5.0, -30.0),
				base + Vector2(s * 11.0, -42.0),
			])
			var branch := PackedVector2Array([
				base + Vector2(s * 6.0, -14.0),
				base + Vector2(s * 20.0, -22.0),
				base + Vector2(s * 28.0, -34.0),
			])
			_stroke(horn, outer, Palette.GOLD_LIGHT, 5.5, 3.2)
			_stroke(branch, outer, Palette.GOLD_LIGHT, 4.5, 2.4)


## Wiggling tail fin at the end of the body.
func _draw_tail(fill: Color, ink: Color) -> void:
	var base: Vector2 = _spine(1.0)
	var bend: float = sin(_time * TAIL_SPEED) * _tail_len * 0.4
	var pts := PackedVector2Array()
	pts.append(base + Vector2(-3.0, 0.0))
	# Left lobe, notch, right lobe. x grows with f*f so the tip swings most.
	for i in range(3):
		var f: float = [0.35, 0.7, 1.0][i]
		pts.append(base + Vector2(-(3.0 + _tail_w * f) + bend * f * f, f * _tail_len))
	pts.append(base + Vector2(bend * 0.56, 0.75 * _tail_len))
	for i in range(2, -1, -1):
		var f: float = [0.35, 0.7, 1.0][i]
		pts.append(base + Vector2((3.0 + _tail_w * f) + bend * f * f, f * _tail_len))
	pts.append(base + Vector2(3.0, 0.0))
	var tail_col := Color(fill, 0.92)
	if _stage >= 4:
		tail_col = Color(Palette.RED, 0.9)
	draw_colored_polygon(pts, tail_col)
	draw_polyline(_closed(pts), ink, 2.0, true)
	# A few fin rays.
	var tip_l: Vector2 = pts[3]
	var tip_r: Vector2 = pts[5]
	draw_line(base, tip_l, Color(Palette.INK, 0.3), 1.2, true)
	draw_line(base, tip_r, Color(Palette.INK, 0.3), 1.2, true)
	draw_line(base, pts[4], Color(Palette.INK, 0.3), 1.2, true)


## Pectoral and pelvic fins, flapping gently.
func _draw_fins(fill: Color, ink: Color) -> void:
	var col := Color(fill, 0.88)
	var t1 := 0.27
	var p1: Vector2 = _spine(t1)
	var w1: float = _half_w(t1) * 0.8
	_draw_fin(p1 + Vector2(-w1, 0.0), -1.0, _fin_len, 0.0, col, ink)
	_draw_fin(p1 + Vector2(w1, 0.0), 1.0, _fin_len, 0.0, col, ink)
	var t2 := 0.6
	var p2: Vector2 = _spine(t2)
	var w2: float = _half_w(t2) * 0.8
	_draw_fin(p2 + Vector2(-w2, 0.0), -1.0, _fin_len * 0.6, 1.2, col, ink)
	_draw_fin(p2 + Vector2(w2, 0.0), 1.0, _fin_len * 0.6, 1.2, col, ink)


func _draw_fin(base: Vector2, side: float, length: float, phase: float, col: Color, ink: Color) -> void:
	var flap: float = sin(_time * 6.0 + phase) * 4.0
	var pts := PackedVector2Array([
		base,
		base + Vector2(side * length, length * 0.35 + flap),
		base + Vector2(side * length * 0.7, length * 0.95 + flap),
		base + Vector2(0.0, length * 0.5),
	])
	draw_colored_polygon(pts, col)
	draw_polyline(_closed(pts), Color(ink, 0.7), 1.6, true)


## Expanding gold / ink rings when the koi evolves.
func _draw_flash() -> void:
	if _flash_t < 0.0:
		return
	var p: float = _flash_t / EVOLVE_FLASH_TIME
	var fade: float = 1.0 - p
	draw_circle(Vector2.ZERO, lerpf(30.0, 90.0, p), Color(Palette.GOLD_LIGHT, 0.3 * fade))
	draw_arc(Vector2.ZERO, lerpf(24.0, 170.0, p), 0.0, TAU, 48, Color(Palette.GOLD, 0.9 * fade), lerpf(8.0, 2.0, p), true)
	draw_arc(Vector2.ZERO, lerpf(14.0, 130.0, p), 0.0, TAU, 48, Color(Palette.INK, 0.6 * fade), lerpf(4.0, 1.0, p), true)


## Swirling teal wind lines while a wind charm is active.
func _draw_wind() -> void:
	for k in 5:
		var a0: float = _time * (5.0 + float(k)) + float(k) * 1.3
		var r: float = 40.0 + 7.0 * float(k)
		draw_arc(Vector2.ZERO, r, a0, a0 + 1.1, 10, Color(Palette.TEAL_LIGHT, 0.85), 3.0, true)
		draw_arc(Vector2.ZERO, r + 3.0, a0 + 0.2, a0 + 0.8, 8, Color(Palette.TEAL_DEEP, 0.5), 1.5, true)
	# Streaks trailing below the koi.
	for k in 5:
		var x: float = (float(k) - 2.0) * 14.0
		var streak_len: float = 40.0 + 20.0 * sin(_time * 12.0 + float(k) * 2.0)
		draw_line(Vector2(x, 45.0), Vector2(x, 45.0 + streak_len),Color(Palette.TEAL_LIGHT, 0.7), 3.0, true)
