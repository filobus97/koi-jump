extends Node
## Turns keyboard, gamepad, touch, tilt and on-screen buttons into one steering
## axis. Child of the player, which calls read_axis() once per physics step.
##
## The player decides when steering is allowed (alive, input_enabled).

const Config := preload("res://scripts/config.gd")
const TouchButtonsScene := preload("res://scenes/ui/touch_buttons.tscn")

## Distance (px) between koi and finger at which steering reaches full speed.
const TOUCH_FULL_SPEED_DISTANCE := 90.0
## Tilt steering: how strongly the accelerometer is amplified, and its dead zone.
const TILT_GAIN := 2.5
const TILT_DEAD_ZONE := 0.04
## The finger target stays this far inside the column (the player's HALF_WIDTH).
const TARGET_MARGIN := 28.0

## Touch steering: fingers currently down, finger index -> world X. A Dictionary
## keeps insertion order, so the last entry is the newest finger, which steers.
var _touches: Dictionary = {}
var _buttons: CanvasLayer


func _ready() -> void:
	_buttons = TouchButtonsScene.instantiate()
	add_child(_buttons)
	_update_buttons()
	Settings.changed.connect(_on_setting_changed)


## The steering axis, -1 (left) .. 1 (right), for a koi at world X `koi_x`.
func read_axis(koi_x: float) -> float:
	# Keyboard and gamepad always come first, in every mode.
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		var key_axis: float = Input.get_axis("move_left", "move_right")
		if absf(key_axis) > 0.01:
			return key_axis
	var mode: int = Settings.control_mode
	if mode == Settings.ControlMode.BUTTONS:
		return _buttons.get_axis()
	# Tilt mode ignores fingers, unless there is nothing to tilt with.
	if not _touches.is_empty() and (mode != Settings.ControlMode.TILT or not _has_tilt_sensor()):
		# Keep the target inside the column: a finger on the side cliffs of a
		# wide screen must not make the koi wrap around again and again.
		var finger_x: float = _touches.values().back()
		var target_x: float = clampf(finger_x, TARGET_MARGIN, Config.WORLD_WIDTH - TARGET_MARGIN)
		# Glide towards the finger; closer than the full-speed distance = slower.
		return clampf((target_x - koi_x) / TOUCH_FULL_SPEED_DISTANCE, -1.0, 1.0)
	if mode != Settings.ControlMode.DRAG and OS.has_feature("mobile"):
		var axis: float = tilt_to_axis(Input.get_accelerometer().x, Settings.tilt_sensitivity)
		return -axis if Settings.invert_tilt else axis
	return 0.0


## False on desktops and in browsers. A real sensor always feels gravity.
func _has_tilt_sensor() -> bool:
	return OS.has_feature("mobile") and Input.get_accelerometer() != Vector3.ZERO


## Forgets every finger and on-screen button press.
func clear() -> void:
	_touches.clear()
	if _buttons != null:
		_buttons.clear()


## Steering axis (-1 .. 1) for an accelerometer X reading in m/s^2. Positive X =
## device tilted to the right. Rescaled so the axis starts at 0 at the edge of
## the dead zone instead of jumping.
static func tilt_to_axis(accel_x: float, sensitivity: float = 1.0) -> float:
	var tilt: float = accel_x / 9.8 * TILT_GAIN * sensitivity
	var strength: float = absf(tilt)
	if strength <= TILT_DEAD_ZONE:
		return 0.0
	var rescaled: float = (strength - TILT_DEAD_ZONE) / (1.0 - TILT_DEAD_ZONE)
	return signf(tilt) * minf(rescaled, 1.0)


func _process(_delta: float) -> void:
	_update_buttons()


## Hides the on-screen buttons when the player cannot steer.
func _update_buttons() -> void:
	var koi: Node = get_parent()
	if koi == null:
		return
	# get() returns null if the parent has no such property.
	_buttons.set_enabled(koi.get("alive") != false and koi.get("input_enabled") != false)


## Touch steering. Read here (and not per physics step) so taps on UI buttons,
## which are consumed by the GUI, never steer the koi.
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
		clear()


func _on_setting_changed(key: StringName) -> void:
	if key == &"control_mode":
		clear()


## Convert a viewport position to a world X coordinate.
func _to_world_x(screen_pos: Vector2) -> float:
	var parent := get_parent() as CanvasItem
	if parent == null:
		return screen_pos.x
	var world: Vector2 = parent.get_canvas_transform().affine_inverse() * screen_pos
	return world.x
