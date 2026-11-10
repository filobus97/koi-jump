extends Node2D
## A small water splash: droplets flying up and outwards plus an expanding ink ring.
##
## Usage: instantiate, add_child, set position, then call `play()`. The node
## frees itself after DURATION seconds. Nothing is drawn until `play()` is called.

const Palette := preload("res://scripts/palette.gd")

## Total lifetime in seconds.
const DURATION := 0.45
const DROPLETS_MIN := 8
const DROPLETS_MAX := 12
## Droplet launch speed range (px/s) and gravity (px/s^2).
const SPEED_MIN := 160.0
const SPEED_MAX := 340.0
const GRAVITY := 900.0
## Droplet radius range (px); they shrink to 20% over the lifetime.
const RADIUS_MIN := 3.0
const RADIUS_MAX := 6.0
## Ring radius at the start and at the end (px).
const RING_START := 8.0
const RING_END := 56.0

var _playing := false
var _t := 0.0
var _color: Color = Palette.WATER
var _velocities: Array[Vector2] = []
var _radii: Array[float] = []


## Start the animation. Random directions are chosen once, here.
func play(color: Color = Palette.WATER) -> void:
	_color = color
	_t = 0.0
	_velocities.clear()
	_radii.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var count: int = rng.randi_range(DROPLETS_MIN, DROPLETS_MAX)
	for i in range(count):
		# Fan of directions around "straight up".
		var angle: float = -PI * 0.5 + rng.randf_range(-1.1, 1.1)
		var speed: float = rng.randf_range(SPEED_MIN, SPEED_MAX)
		_velocities.append(Vector2(cos(angle), sin(angle)) * speed)
		_radii.append(rng.randf_range(RADIUS_MIN, RADIUS_MAX))
	# Keep animating (and free ourselves) even if the tree gets paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_playing = true
	queue_redraw()


func _process(delta: float) -> void:
	if not _playing:
		return
	_t += delta
	if _t >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if not _playing:
		return
	var k: float = clampf(_t / DURATION, 0.0, 1.0)

	# Expanding, fading ink ring.
	var ring_col: Color = Palette.INK_SOFT
	ring_col.a = 0.45 * (1.0 - k)
	draw_arc(Vector2.ZERO, lerpf(RING_START, RING_END, k), 0.0, TAU, 32, ring_col, 2.5, true)

	# Droplets on ballistic arcs, shrinking and fading.
	var col: Color = _color
	col.a = 1.0 - k * k
	for i in range(_velocities.size()):
		var p: Vector2 = _velocities[i] * _t + Vector2(0.0, 0.5 * GRAVITY * _t * _t)
		var r: float = _radii[i] * (1.0 - 0.8 * k)
		draw_circle(p, r, col)
