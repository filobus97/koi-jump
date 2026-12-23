extends CanvasLayer
## Two large, see-through left / right buttons at the bottom of the screen.
##
## Shown only when Settings.control_mode is BUTTONS. Each finger is tracked on
## its own; the newest one steers. A finger that started on a button can slide
## to the other side without lifting.

const Palette := preload("res://scripts/palette.gd")

const BUTTON_HEIGHT := 200.0
const MAX_BUTTON_WIDTH := 320.0
## Gap to the screen edges and the minimum gap between the two buttons.
const MARGIN := 24.0

## Fingers on the buttons, finger index -> -1 (left) or 1 (right).
var _fingers: Dictionary = {}
var _enabled := true
var _canvas: Node2D
var _left := Rect2()
var _right := Rect2()


func _ready() -> void:
	layer = 9
	_canvas = Node2D.new()
	_canvas.draw.connect(_draw_buttons)
	add_child(_canvas)
	Settings.changed.connect(_on_setting_changed)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_update_visibility()


## -1, 0 or 1.
func get_axis() -> float:
	if not visible or _fingers.is_empty():
		return 0.0
	return _fingers.values().back()


func clear() -> void:
	_fingers.clear()
	if _canvas != null:
		_canvas.queue_redraw()


## False hides the buttons even in BUTTONS mode (for example, after game over).
func set_enabled(on: bool) -> void:
	if on == _enabled:
		return
	_enabled = on
	_update_visibility()


## Screen rectangle of one button: side < 0 is left, otherwise right.
func button_rect(side: int) -> Rect2:
	return _left if side < 0 else _right


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var had: bool = _fingers.erase(touch.index)
		var hit: bool = false
		if touch.pressed:
			if _left.has_point(touch.position):
				_fingers[touch.index] = -1.0
				hit = true
			elif _right.has_point(touch.position):
				_fingers[touch.index] = 1.0
				hit = true
		if had or hit:
			_canvas.queue_redraw()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _fingers.has(drag.index):
			return
		var middle: float = (_left.end.x + _right.position.x) * 0.5
		var side: float = -1.0 if drag.position.x < middle else 1.0
		if _fingers[drag.index] != side:
			_fingers[drag.index] = side
			_canvas.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		clear()


func _on_setting_changed(key: StringName) -> void:
	if key == &"control_mode":
		_update_visibility()
	elif key == &"high_contrast":
		_canvas.queue_redraw()


func _update_visibility() -> void:
	visible = _enabled and Settings.control_mode == Settings.ControlMode.BUTTONS
	clear()


## Places the buttons in the bottom corners, inside the phone's safe area.
func _layout() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var inset_left := 0.0
	var inset_right := 0.0
	var inset_bottom := 0.0
	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var screen: Vector2i = DisplayServer.screen_get_size()
		var win: Vector2i = DisplayServer.window_get_size()
		if win.x > 0 and win.y > 0:
			var scale_x: float = view.x / float(win.x)
			var scale_y: float = view.y / float(win.y)
			inset_left = clampf(float(safe.position.x) * scale_x, 0.0, 200.0)
			inset_right = clampf(float(screen.x - safe.end.x) * scale_x, 0.0, 200.0)
			inset_bottom = clampf(float(screen.y - safe.end.y) * scale_y, 0.0, 200.0)
	var usable: float = view.x - inset_left - inset_right - MARGIN * 3.0
	var size := Vector2(minf(usable * 0.5, MAX_BUTTON_WIDTH), BUTTON_HEIGHT)
	var y: float = view.y - inset_bottom - MARGIN - size.y
	_left = Rect2(Vector2(inset_left + MARGIN, y), size)
	_right = Rect2(Vector2(view.x - inset_right - MARGIN - size.x, y), size)
	_canvas.queue_redraw()


func _draw_buttons() -> void:
	var strong: bool = Settings.high_contrast
	for side: int in [-1, 1]:
		var rect: Rect2 = button_rect(side)
		var pressed: bool = _fingers.values().has(float(side))
		var fill := Color(Palette.PAPER, 0.85 if strong else 0.35)
		var ink := Color(Palette.INK, 1.0 if strong else 0.7)
		if pressed:
			fill = Color(Palette.GOLD_LIGHT, 0.95 if strong else 0.7)
		_canvas.draw_rect(rect, fill)
		# A light line outside the dark one keeps the edge visible on dark skies.
		_canvas.draw_rect(rect.grow(4.0), Color(Palette.PAPER, ink.a), false, 3.0)
		_canvas.draw_rect(rect, ink, false, 10.0 if pressed or strong else 5.0)
		var c: Vector2 = rect.get_center()
		var s := float(side)
		var arrow := PackedVector2Array([
			c + Vector2(44.0 * s, 0.0),
			c + Vector2(-26.0 * s, -48.0),
			c + Vector2(-26.0 * s, 48.0),
		])
		_canvas.draw_colored_polygon(arrow, ink)
		arrow.append(arrow[0])
		_canvas.draw_polyline(arrow, Color(Palette.PAPER, ink.a), 4.0, true)
