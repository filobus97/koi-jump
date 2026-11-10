extends Node2D
## A pooled pickup: lotus spring, wind charm or golden scale.
##
## The node origin is the centre of the pickup. `game.gd` tests the koi against
## it and calls `collect()`. Lotus springs stay active (with a short cooldown),
## charms and scales pop and disappear. Pickups are recycled by the level
## generator through `setup()` / `deactivate()`; they are never freed.
##
## Placeholder art is drawn in `_draw()`. To use real art, add a Sprite2D child
## and set `use_placeholder_art` to false.

const Palette := preload("res://scripts/palette.gd")

enum Kind { LOTUS, WIND_CHARM, GOLD_SCALE }

## Collision radius per kind, in pixels.
const RADIUS_LOTUS := 30.0
const RADIUS_WIND_CHARM := 26.0
const RADIUS_GOLD_SCALE := 20.0

## Distance from the origin down to the base of the lotus leaf.
const LOTUS_BASE_OFFSET := 18.0
## Seconds after a lotus fires before it can fire again.
const LOTUS_COOLDOWN := 0.15
## Duration and size of the collect "pop" of charms and scales.
const POP_TIME := 0.25
const POP_SCALE := 1.8

@export var use_placeholder_art := true

var kind: int = Kind.GOLD_SCALE
var radius: float = RADIUS_GOLD_SCALE
var active: bool = false

var _time: float = 0.0
var _phase: float = 0.0
var _cooldown: float = 0.0
var _boing: float = 0.0   # 0..1 squash amount of the lotus
var _tween: Tween


func _process(delta: float) -> void:
	_time += delta
	# Re-arm the lotus once its cooldown has passed.
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0 and kind == Kind.LOTUS and visible:
			active = true
	queue_redraw()


## (Re)initialise this pickup completely; used for fresh and pooled nodes.
func setup(p_kind: int, p_position: Vector2) -> void:
	_kill_tween()
	kind = p_kind
	match kind:
		Kind.LOTUS:
			radius = RADIUS_LOTUS
		Kind.WIND_CHARM:
			radius = RADIUS_WIND_CHARM
		_:
			radius = RADIUS_GOLD_SCALE
	position = p_position
	rotation = 0.0
	scale = Vector2.ONE
	modulate = Color(1, 1, 1, 1)
	visible = true
	active = true
	_cooldown = 0.0
	_boing = 0.0
	_time = 0.0
	_phase = randf() * TAU
	set_process(true)
	queue_redraw()


## Play the pickup animation. Charms and scales deactivate, the lotus stays.
func collect() -> void:
	if kind == Kind.LOTUS:
		# Squash-and-spring "boing"; stays usable after a short cooldown.
		active = false
		_cooldown = LOTUS_COOLDOWN
		_kill_tween()
		_tween = create_tween()
		_tween.tween_property(self, "_boing", 1.0, 0.06)
		_tween.tween_property(self, "_boing", 0.0, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	active = false
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2(POP_SCALE, POP_SCALE), POP_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, POP_TIME)
	_tween.chain().tween_callback(_on_pop_finished)


## Hide and stop this pickup (back to the pool).
func deactivate() -> void:
	_kill_tween()
	active = false
	visible = false
	set_process(false)


func _on_pop_finished() -> void:
	visible = false
	set_process(false)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


# --- Drawing -------------------------------------------------------------------

func _draw() -> void:
	if not use_placeholder_art:
		return
	match kind:
		Kind.LOTUS:
			_draw_lotus()
		Kind.WIND_CHARM:
			_draw_charm()
		_:
			_draw_scale()


## A diamond-shaped petal growing from `base` in direction `angle` (0 = up).
func _petal(base: Vector2, angle: float, length: float, half_w: float) -> PackedVector2Array:
	var pts := PackedVector2Array([
		Vector2(0, 0),
		Vector2(half_w, -length * 0.45),
		Vector2(0, -length),
		Vector2(-half_w, -length * 0.45),
	])
	for i in pts.size():
		pts[i] = base + pts[i].rotated(angle)
	return pts


func _draw_lotus() -> void:
	# Work in a frame whose origin is the leaf base, squashed by the boing.
	var sx: float = 1.0 + 0.25 * _boing
	var sy: float = 1.0 - 0.35 * _boing
	draw_set_transform(Vector2(0, LOTUS_BASE_OFFSET), 0.0, Vector2(sx, sy))

	# Leaf: a flat ellipse.
	var leaf := PackedVector2Array()
	for i in 20:
		var a: float = float(i) / 20.0 * TAU
		leaf.append(Vector2(cos(a) * 28.0, -4.0 + sin(a) * 6.0))
	draw_colored_polygon(leaf, Palette.LEAF)
	draw_polyline(_closed(leaf), Palette.LEAF_DARK, 1.5, true)

	# Petals fan out from the blossom base; back row first.
	var base := Vector2(0, -4)
	var back := [-0.9, 0.9, -0.45, 0.45]
	for a in back:
		var ang: float = a
		var pts := _petal(base, ang, 30.0, 8.0)
		draw_colored_polygon(pts, Palette.LOTUS_PINK.darkened(0.12))
		draw_polyline(_closed(pts), Palette.RED_DEEP, 1.0, true)
	var front_pts := _petal(base, 0.0, 34.0, 9.0)
	draw_colored_polygon(front_pts, Palette.LOTUS_PINK)
	draw_polyline(_closed(front_pts), Palette.RED_DEEP, 1.2, true)

	# Golden centre.
	draw_circle(Vector2(0, -12), 4.5, Palette.GOLD)
	draw_circle(Vector2(0, -13), 2.2, Palette.GOLD_LIGHT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_charm() -> void:
	var bob: float = sin(_time * 2.2 + _phase) * 3.0
	var tilt: float = sin(_time * 1.6 + _phase) * 0.14
	draw_set_transform(Vector2(0, bob), tilt, Vector2.ONE)

	# Tassel under the charm.
	draw_line(Vector2(0, 14), Vector2(0, 24), Palette.RED_DEEP, 2.0, true)
	draw_circle(Vector2(0, 25), 2.5, Palette.GOLD)

	# Red disc with a gold rim.
	draw_circle(Vector2.ZERO, 17.0, Palette.RED)
	draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 28, Palette.GOLD, 2.5, true)
	draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 24, Palette.RED_DEEP, 1.0, true)

	# Teal wind swirl that slowly turns.
	var spin: float = _time * 2.0
	draw_arc(Vector2.ZERO, 9.0, spin, spin + PI * 1.4, 14, Palette.TEAL_LIGHT, 3.0, true)
	draw_arc(Vector2.ZERO, 4.5, spin + PI, spin + PI * 2.3, 10, Palette.TEAL, 2.5, true)
	draw_circle(Vector2.ZERO, 1.8, Palette.GOLD_LIGHT)

	# Loop on top.
	draw_arc(Vector2(0, -20), 4.0, 0.0, TAU, 12, Palette.GOLD, 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_scale() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.0 + _phase)
	var bob: float = sin(_time * 2.0 + _phase) * 2.0
	draw_set_transform(Vector2(0, bob), 0.0, Vector2.ONE)

	# Rounded fan on top, pointed at the bottom.
	var pts := PackedVector2Array()
	for i in 11:
		var a: float = PI + float(i) / 10.0 * PI
		pts.append(Vector2(cos(a) * 16.0, -2.0 + sin(a) * 16.0))
	pts.append(Vector2(0, 17))
	draw_colored_polygon(pts, Palette.GOLD)
	draw_polyline(_closed(pts), Palette.RED_DEEP, 1.5, true)

	# Concentric ridges.
	draw_arc(Vector2(0, -2), 10.0, PI + 0.3, TAU - 0.3, 12, Palette.GOLD_LIGHT, 1.5, true)
	draw_arc(Vector2(0, -2), 5.0, PI + 0.4, TAU - 0.4, 8, Palette.GOLD_LIGHT, 1.5, true)

	# Shimmer: a pulsing highlight and a small sparkle.
	var glow: Color = Palette.GOLD_LIGHT
	glow.a = 0.25 + 0.55 * pulse
	draw_circle(Vector2(-5, -9), 4.0 + 2.0 * pulse, glow)
	var sp: float = 3.0 + 4.0 * pulse
	var sparkle: Color = Color(1, 1, 1, 0.3 + 0.6 * pulse)
	draw_line(Vector2(8 - sp, -12), Vector2(8 + sp, -12), sparkle, 1.5, true)
	draw_line(Vector2(8, -12 - sp), Vector2(8, -12 + sp), sparkle, 1.5, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Return `pts` with its first point appended, for outlining a polygon.
func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	out.append(pts[0])
	return out
