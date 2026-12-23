extends Node2D
## The koi: movement and state.
##
## The node's origin is the centre of the koi's body. game.gd calls [method step]
## once per physics frame (this script has no _physics_process on purpose) and
## handles landings itself: it calls [method bounce] when the feet cross a
## platform top while falling.
##
## The picture is koi_art.gd and the input is steering.gd, both child nodes. The
## koi evolves through five stages (koi, golden koi, whiskered koi, dragon koi,
## dragon) and slowly gets covered in gold scales as `gold` goes from 0 to 1. The
## collision size (HALF_WIDTH / FEET_OFFSET) never changes; only the art grows.

const Config := preload("res://scripts/config.gd")
const KoiArt := preload("res://scripts/koi_art.gd")
const Steering := preload("res://scripts/steering.gd")

# --- Collision (part of the contract with game.gd) ---------------------------

## Half of the collision width.
const HALF_WIDTH := 28.0
## The feet (tail) are at position.y + FEET_OFFSET.
const FEET_OFFSET := 30.0

# --- Tunables ----------------------------------------------------------------

## Terminal falling speed, px/s.
const TERMINAL_FALL_SPEED := 2400.0
## Within this distance of a column edge a second copy is drawn on the other side.
const WRAP_DRAW_MARGIN := 70.0

# --- Public state (part of the contract) -------------------------------------

var velocity := Vector2.ZERO
## feet_y() before the last step(); used by the swept landing test.
var prev_feet_y := 0.0
var alive := true
## False = ignore all player input (tests, game over).
var input_enabled := true

# --- Private state -----------------------------------------------------------

var _stage := 0
var _slip_timer := 0.0
var _charm_timer := 0.0
var _art := KoiArt.new()
var _steering: Node   # steering.gd, added in _ready


func _init() -> void:
	_art.name = "Art"
	_art.auto_advance = false
	add_child(_art)


func _ready() -> void:
	_steering = Steering.new()
	_steering.name = "Steering"
	add_child(_steering)
	_art.set_variant(Progress.equipped_fish())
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
	_clear_input()
	# A new run starts at the first stage again, as the equipped fish.
	_stage = 0
	_art.set_variant(Progress.equipped_fish())
	_art.reset()
	_art.set_evolution(0, 0.0)
	prev_feet_y = feet_y()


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
	_art.play_bounce()


## Weak steering for Config.SLIP_TIME seconds (wet rock).
func apply_slip() -> void:
	_slip_timer = Config.SLIP_TIME


func is_slipping() -> bool:
	return _slip_timer > 0.0


## Wind charm flight for [param duration] seconds.
func start_charm(duration: float = Config.CHARM_DURATION) -> void:
	_charm_timer = duration


func is_charm_active() -> bool:
	return _charm_timer > 0.0


## Called every frame by the game. Only restarts the flash when the stage rises.
func set_evolution(stage: int, gold: float) -> void:
	if stage > _stage:
		_art.play_flash()
	_stage = stage
	_art.set_evolution(stage, gold)


func die() -> void:
	alive = false
	_charm_timer = 0.0
	_clear_input()


# ==============================================================================
# Input
# ==============================================================================

## The steering axis, -1 (left) .. 1 (right).
func _read_axis() -> float:
	if not alive or not input_enabled or _steering == null:
		return 0.0
	return _steering.read_axis(position.x)


func _clear_input() -> void:
	if _steering != null:
		_steering.clear()


## Steering axis (-1 .. 1) for an accelerometer X reading; see steering.gd.
static func tilt_to_axis(accel_x: float) -> float:
	return Steering.tilt_to_axis(accel_x)


# ==============================================================================
# Picture
# ==============================================================================

func _process(delta: float) -> void:
	_art.set_motion(velocity)
	_art.set_slipping(is_slipping())
	_art.set_charm(is_charm_active())
	# Seamless wrap: near an edge show a second koi on the other side.
	var wrap_offset := 0.0
	if position.x < WRAP_DRAW_MARGIN:
		wrap_offset = Config.WORLD_WIDTH
	elif position.x > Config.WORLD_WIDTH - WRAP_DRAW_MARGIN:
		wrap_offset = -Config.WORLD_WIDTH
	_art.set_wrap_offset(wrap_offset)
	_art.advance(delta)
