extends Node2D
## A small water splash: painted droplets flying up and outwards plus a brush
## ring spreading flat on the surface.
##
## Usage: instantiate, add_child, set position, then call `play()`. The node
## frees itself after DURATION seconds. Nothing is drawn until `play()` is called.

const Palette := preload("res://scripts/palette.gd")
const DropletTex := preload("res://assets/art/koi/fx_droplet.webp")
const RippleTex := preload("res://assets/art/koi/fx_ripple.webp")

## Total lifetime in seconds.
const DURATION := 0.45
const DROPLETS_MIN := 8
const DROPLETS_MAX := 12
## Droplet launch speed range (px/s) and gravity (px/s^2).
const SPEED_MIN := 160.0
const SPEED_MAX := 340.0
const GRAVITY := 900.0
## Droplet radius range (px); they shrink over the lifetime.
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
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null and settings.get("reduced_motion") == true:
		count = DROPLETS_MIN / 2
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

	# The ring is squashed, as if lying on the water.
	var ring: float = lerpf(RING_START, RING_END, k)
	var ring_col: Color = Palette.INK_SOFT
	ring_col.a = 0.6 * (1.0 - k)
	draw_texture_rect(RippleTex, Rect2(-ring, -ring * 0.4, ring * 2.0, ring * 0.8), false, ring_col)

	# Droplets on ballistic arcs, pointing where they fly, shrinking and fading.
	# The call colour only tints the drops; their ink edge keeps them readable.
	var col: Color = _color.lerp(Color.WHITE, 0.5)
	col.a = 1.0 - k * k
	for i in range(_velocities.size()):
		var p: Vector2 = _velocities[i] * _t + Vector2(0.0, 0.5 * GRAVITY * _t * _t)
		var velocity: Vector2 = _velocities[i] + Vector2(0.0, GRAVITY * _t)
		var r: float = _radii[i] * (1.0 - 0.6 * k)
		draw_set_transform(p, velocity.angle() + PI * 0.5, Vector2.ONE)
		draw_texture_rect(DropletTex, Rect2(-r * 1.4, -r * 1.75, r * 2.8, r * 3.5), false, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
