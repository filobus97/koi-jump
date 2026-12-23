extends "res://scripts/ui/overlay_screen.gd"
## "Your Pond": the owned swimmers, in their first stage, swimming about. There is
## nothing to do or to win; a tap makes one dart off and tells its name.
##
## Full screen water instead of the paper panel. Each swimmer has its own band of
## water, so they never meet, and the pond grows longer with their number (three
## to a screen). Swimmers out of sight do not move, animate or draw, and nothing
## exists or runs while the screen is closed.
## Pictures: tools/art/pond/gen.py.

const Palette := preload("res://scripts/palette.gd")
const Species := preload("res://scripts/species.gd")
const KoiArt := preload("res://scripts/koi_art.gd")

const ART_PATH := "res://assets/art/pond/%s.webp"
const LAYER := 35
## Size of the water picture, which repeats in both directions.
const TILE := Vector2(720.0, 1024.0)
const PER_SCREEN := 3
const FISH_SCALE := 1.45
const DECO_SCALE := 0.7
const EDGE := 24.0
const BUTTON_SIZE := Vector2(420, 96)
const HINT_HEIGHT := 34.0
## Free water between the title or button and the nearest swimmer. A swimmer
## scrolling towards them fades out over this distance and never covers them.
const FADE := 48.0
## Room left for the banks on both sides, and the widest water a swimmer uses.
const BANK := 56.0
const MAX_SWIM_WIDTH := 960.0
## Pixels between two bank pictures down each side.
const DECO_STEP := 380.0
const DECOS: Array[String] = ["stones_a", "pads", "stones_b", "lotus"]
## Cruising speed in px/s; the koi colours use DEFAULT_SPEED.
const DEFAULT_SPEED := 46.0
const SPEEDS := {
	&"salmon": 58.0, &"puffer": 24.0, &"tuna": 82.0, &"swordfish": 94.0,
	&"angler": 30.0, &"frog": 120.0, &"bass": 36.0, &"sole": 30.0,
}
## Radians per second a swimmer can turn, when cruising and when darting off.
const TURN := 1.3
const DART_TURN := 6.0
const DART_TIME := 0.9
const DART_SPEED := 230.0
## Seconds between two pushes of the frog.
const FROG_PUSH := 1.5
const FROG_DRAG := 1.7
## How much of its speed a swimmer keeps with reduced motion.
const STILL := 0.12
const NAME_TIME := 2.0
## A press that moves less than this is a tap, not a drag.
const TAP_SLOP := 16.0
const WHEEL_STEP := 120.0
const KEY_SPEED := 750.0


class Swimmer extends RefCounted:
	var id: StringName
	var node: Node2D
	var art: Node2D
	var shadow: Sprite2D
	var shadow_offset := Vector2.ZERO
	## Where the middle of the body may be, in pond coordinates.
	var bounds := Rect2()
	var radius := 60.0
	var at := Vector2.ZERO
	var target := Vector2.ZERO
	var heading := 0.0
	var speed := 0.0
	var rest := 0.0
	var dart := 0.0
	var push := 0.0
	## Seconds spent on the way to the target.
	var trip := 0.0
	## The frog's lily pad.
	var home := Vector2.ZERO


var _swimmers: Array[Swimmer] = []
var _scene: Control = null    # water and pond, built on open()
var _water: Control = null
var _pond: Node2D = null
var _header: PanelContainer = null
var _hint: Control = null
var _name_label: Label = null
var _water_tex: Texture2D = null
var _rng := RandomNumberGenerator.new()
var _scroll := 0.0
var _max_scroll := 0.0
var _goal := -1.0             # scroll position being glided to, or -1
var _fling := 0.0
var _top := 0.0               # lower edge of the title
var _bottom := 0.0            # upper edge of the button and hint, from the top
var _pressed := false
var _dragged := 0.0
var _last_drag_usec := 0
var _selected := -1
var _named: Swimmer = null
var _name_left := 0.0
var _reduced := false
var _contrast := false


func _init() -> void:
	super()
	layer = LAYER
	set_process(false)


## Its own layout: overlay_screen.gd's panel is not used.
func _ready() -> void:
	_root = Control.new()
	_root.theme = UITheme.make_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.gui_input.connect(_on_pointer)
	add_child(_root)

	_header = PanelContainer.new()
	_header.name = "TitlePlaque"
	_header.theme_type_variation = &"Plaque"
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_header)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.text = "Your Pond"
	_header.add_child(_title)

	_hint = Control.new()
	_hint.name = "MoreHint"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.draw.connect(_draw_hint)
	_root.add_child(_hint)

	_name_label = Label.new()
	_name_label.name = "NameLabel"
	_name_label.theme_type_variation = &"HeaderLabel"
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.visible = false
	_root.add_child(_name_label)

	_close_button = Button.new()
	_close_button.name = "BackButton"
	_close_button.text = "Back"
	_close_button.pressed.connect(_on_close_pressed)
	_root.add_child(_close_button)

	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_viewport().size_changed.connect(_on_size_changed)


func close() -> void:
	if not visible:
		return
	set_process(false)
	_clear_pond()
	super()


## Builds the pond for the swimmers owned now; called on every open().
func _refresh() -> void:
	_clear_pond()
	_reduced = UITheme.reduced_motion()
	_contrast = UITheme.high_contrast()
	_rng.randomize()
	_scroll = 0.0
	_goal = -1.0
	_fling = 0.0
	_pressed = false
	_selected = -1

	var view: Vector2 = _root.get_viewport_rect().size
	var safe: Vector2 = _safe_margins(view)
	_layout_controls(view, safe)

	var ids: Array[StringName] = Progress.owned_fish()
	var free: float = _bottom - _top - 2.0 * FADE
	var band: float = free / clampi(ids.size(), 1, PER_SCREEN)
	var length: float = maxf(view.y, _top + 2.0 * FADE + band * ids.size() + view.y - _bottom)
	_max_scroll = length - view.y

	_scene = Control.new()
	_scene.name = "Scene"
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_scene)
	_root.move_child(_scene, 0)
	_water_tex = load(ART_PATH % "water") as Texture2D
	_water = Control.new()
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_water.draw.connect(_draw_water)
	_scene.add_child(_water)
	_pond = Node2D.new()
	_pond.name = "Pond"
	_scene.add_child(_pond)
	_place_banks(view.x, length)

	var width: float = minf(view.x, MAX_SWIM_WIDTH)
	var left: float = (view.x - width) * 0.5
	var shadow_tex := load(ART_PATH % "shadow") as Texture2D
	for i in ids.size():
		var zone := Rect2(left, _top + FADE + band * i, width, band)
		_swimmers.append(_make_swimmer(ids[i], zone, shadow_tex))
	_apply_scroll()
	set_process(true)


func _clear_pond() -> void:
	_swimmers.clear()
	_named = null
	_name_label.visible = false
	_water = null
	_pond = null
	_water_tex = null
	if _scene != null:
		_root.remove_child(_scene)
		_scene.queue_free()
		_scene = null


func _on_size_changed() -> void:
	if visible:
		_refresh()


# --- Layout ---------------------------------------------------------------------

## Extra room (top, bottom) for notches and system bars, on phones only.
func _safe_margins(view: Vector2) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var window: Vector2i = DisplayServer.window_get_size()
	if window.y <= 0:
		return Vector2.ZERO
	var ratio: float = view.y / float(window.y)
	return Vector2(clampf(safe.position.y * ratio, 0.0, 200.0),
			clampf((window.y - safe.end.y) * ratio, 0.0, 200.0))


func _layout_controls(view: Vector2, safe: Vector2) -> void:
	_header.reset_size()
	var head: Vector2 = _header.get_combined_minimum_size()
	head.x = maxf(head.x, 460.0)
	_header.position = Vector2((view.x - head.x) * 0.5, safe.x + EDGE)
	_header.size = head
	_top = _header.position.y + head.y

	_close_button.size = BUTTON_SIZE
	_close_button.position = Vector2((view.x - BUTTON_SIZE.x) * 0.5,
			view.y - safe.y - EDGE - BUTTON_SIZE.y)
	_hint.position = Vector2(view.x * 0.5 - 40.0, _close_button.position.y - HINT_HEIGHT)
	_hint.size = Vector2(80.0, HINT_HEIGHT)
	_bottom = _hint.position.y


## Stones, pads and lotus down both banks, the two sides out of step.
func _place_banks(width: float, length: float) -> void:
	for side in 2:
		var y: float = 150.0 + side * DECO_STEP * 0.5
		var i: int = side * 2 + 1
		while y < length:
			var deco: String = DECOS[i % DECOS.size()]
			var sprite := _sprite(load(ART_PATH % deco) as Texture2D, DECO_SCALE)
			var half: float = sprite.texture.get_width() * DECO_SCALE * 0.5
			# Stones lie against the edge; plants float a little way out.
			var inset: float = half if deco.begins_with("stones") else half + 8.0
			sprite.position = Vector2(inset if side == 0 else width - inset, y)
			sprite.flip_h = side == 1
			_pond.add_child(sprite)
			y += DECO_STEP
			i += 1


func _sprite(texture: Texture2D, size: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2(size, size)
	return sprite


func _make_swimmer(id: StringName, zone: Rect2, shadow_tex: Texture2D) -> Swimmer:
	var fish := Swimmer.new()
	fish.id = id
	var body: StringName = id if KoiArt.BODIES.has(id) else &"koi"
	var rect: Rect2 = KoiArt.BODIES[body]["rects"][0]
	fish.radius = rect.size.y * FISH_SCALE * 0.5
	var inset := Vector2(minf(fish.radius + BANK, zone.size.x * 0.5),
			minf(fish.radius, zone.size.y * 0.5))
	fish.bounds = Rect2(zone.position + inset, zone.size - inset * 2.0)
	fish.at = _random_point(fish.bounds)
	fish.target = _random_point(fish.bounds)
	fish.heading = (fish.target - fish.at).angle()
	fish.push = _rng.randf() * FROG_PUSH

	if id == &"frog":
		var pad := _sprite(load(ART_PATH % "pad") as Texture2D, 0.8)
		var on_left: bool = _rng.randf() < 0.5
		fish.home = Vector2(fish.bounds.position.x if on_left else fish.bounds.end.x,
				fish.bounds.get_center().y)
		pad.position = fish.home
		_pond.add_child(pad)

	fish.node = Node2D.new()
	fish.node.name = "Fish_%s" % id
	_pond.add_child(fish.node)
	# The sole keeps close to the bottom, so its shadow hardly shows beside it.
	var low: bool = id == &"sole"
	fish.shadow_offset = Vector2(5.0, 8.0) if low else Vector2(18.0, 30.0)
	fish.shadow = Sprite2D.new()
	fish.shadow.texture = shadow_tex
	fish.shadow.scale = Vector2(rect.size.x * FISH_SCALE * 0.62 / shadow_tex.get_width(),
			rect.size.y * FISH_SCALE * 0.9 / shadow_tex.get_height())
	fish.shadow.modulate.a = 0.45 if low else 0.3
	fish.node.add_child(fish.shadow)
	fish.art = KoiArt.new()
	fish.art.name = "Art"
	fish.art.set("auto_advance", false)
	fish.art.set("keep_all_stages", false)
	fish.art.scale = Vector2(FISH_SCALE, FISH_SCALE)
	if low:
		fish.art.modulate = Color(0.86, 0.9, 0.9)
	fish.art.call("set_variant", id)
	fish.node.add_child(fish.art)
	_pose(fish)
	return fish


func _random_point(area: Rect2) -> Vector2:
	return area.position + Vector2(_rng.randf() * area.size.x, _rng.randf() * area.size.y)


# --- Swimming ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_move_scroll(delta)
	var view_h: float = _root.get_viewport_rect().size.y
	for fish in _swimmers:
		var y: float = fish.at.y - _scroll
		var seen: bool = y > -fish.radius and y < view_h + fish.radius
		fish.node.visible = seen
		if not seen:
			continue
		_swim(fish, delta)
		_pose(fish)
		# Gone before it can cover the title or the button.
		fish.node.modulate.a = clampf(minf(y - fish.radius - _top,
				_bottom - y - fish.radius) / FADE + 0.05, 0.0, 1.0)
	_update_name(delta)


func _swim(fish: Swimmer, delta: float) -> void:
	var cruise: float = SPEEDS.get(fish.id, DEFAULT_SPEED) * (STILL if _reduced else 1.0)
	var frog: bool = fish.id == &"frog"
	var darting: bool = fish.dart > 0.0
	fish.dart = maxf(fish.dart - delta, 0.0)
	fish.rest = maxf(fish.rest - delta, 0.0)
	var to: Vector2 = fish.target - fish.at
	var off: float = 0.0
	if fish.rest <= 0.0:
		fish.trip += delta
		off = wrapf(to.angle() - fish.heading, -PI, PI)
		var turn: float = (DART_TURN if darting else TURN) * delta
		fish.heading += clampf(off, -turn, turn)

	if fish.rest > 0.0:
		fish.speed = move_toward(fish.speed, 0.0, maxf(cruise, 30.0) * delta)
	elif darting:
		fish.speed = move_toward(fish.speed, DART_SPEED, 900.0 * delta)
	elif frog:
		# One push, then a long glide.
		fish.speed *= exp(-FROG_DRAG * delta)
		fish.push -= delta
		if fish.push <= 0.0:
			fish.push = FROG_PUSH
			fish.speed = cruise
	else:
		# Slower while turning round, so that the circle stays small.
		var wanted: float = cruise * (0.35 + 0.65 * maxf(cos(off), 0.0))
		fish.speed = move_toward(fish.speed, wanted, cruise * 0.9 * delta)

	fish.at += Vector2.from_angle(fish.heading) * fish.speed * delta
	var inside: Vector2 = fish.at.clamp(fish.bounds.position, fish.bounds.end)
	var bumped: bool = not inside.is_equal_approx(fish.at)
	fish.at = inside
	if fish.rest <= 0.0 and not darting and (to.length() < 34.0 or fish.trip > 14.0 or bumped):
		_next_target(fish, to.length() < 34.0)

	var beat: float = 0.35 + 0.55 * clampf(fish.speed / maxf(cruise, 1.0), 0.0, 2.0)
	if frog:
		fish.art.call("set_motion", Vector2(0.0, -fish.speed * 7.0))
		beat = 1.0
	fish.art.call("advance", delta * beat)


func _next_target(fish: Swimmer, arrived: bool) -> void:
	fish.trip = 0.0
	if fish.id == &"frog":
		var on_pad: bool = arrived and fish.target.is_equal_approx(fish.home)
		if on_pad:
			fish.rest = _rng.randf_range(4.0, 7.0)
		fish.target = fish.home if not on_pad and _rng.randf() < 0.4 else _random_point(fish.bounds)
		return
	if arrived and _rng.randf() < (0.8 if _reduced else 0.3):
		fish.rest = _rng.randf_range(2.0, 5.0)
	fish.target = _random_point(fish.bounds)


func _pose(fish: Swimmer) -> void:
	var turned: float = fish.heading + PI * 0.5   # the pictures are nose up
	fish.node.position = fish.at
	fish.art.rotation = turned
	fish.shadow.rotation = turned
	fish.shadow.position = fish.shadow_offset


## Dart away from `from` (pond coordinates) and show the name.
func _startle(fish: Swimmer, from: Vector2) -> void:
	AudioManager.play_sfx(&"click")
	_named = fish
	_name_left = NAME_TIME
	_name_label.text = Species.name_of(fish.id)
	_name_label.visible = true
	UITheme.outline_label(_name_label, 14)
	_update_name(0.0)
	if _reduced:
		return
	var away: Vector2 = fish.at - from
	if away.length() < 4.0:
		away = Vector2.from_angle(fish.heading)
	var goal: Vector2 = fish.at + away.normalized() * 220.0
	goal = goal.clamp(fish.bounds.position, fish.bounds.end)
	if goal.distance_to(fish.at) < 90.0:
		# Cornered: across to the other side instead.
		goal = fish.bounds.position + fish.bounds.end - fish.at
	fish.target = goal
	fish.dart = DART_TIME
	fish.rest = 0.0
	fish.trip = 0.0


func _update_name(delta: float) -> void:
	if _named == null:
		return
	_name_left -= delta
	if _name_left <= 0.0:
		_named = null
		_name_label.visible = false
		return
	_name_label.reset_size()
	var size: Vector2 = _name_label.get_combined_minimum_size()
	var y: float = _named.at.y - _scroll
	var above: float = y - _named.radius - size.y
	if above < _top:
		above = y + _named.radius
	var view_w: float = _root.get_viewport_rect().size.x
	_name_label.position = Vector2(clampf(_named.at.x - size.x * 0.5, 8.0, view_w - size.x - 8.0),
			clampf(above, _top, _bottom - size.y))


# --- Scrolling and input -----------------------------------------------------------

func _move_scroll(delta: float) -> void:
	var held: float = Input.get_axis(&"ui_up", &"ui_down")
	if held != 0.0:
		_goal = -1.0
		_fling = 0.0
		_set_scroll(_scroll + held * KEY_SPEED * delta)
	elif _goal >= 0.0:
		_set_scroll(lerpf(_scroll, _goal, 1.0 - exp(-8.0 * delta)))
		if absf(_scroll - _goal) < 1.0:
			_goal = -1.0
	elif not _pressed and absf(_fling) > 8.0:
		_set_scroll(_scroll + _fling * delta)
		_fling *= exp(-3.5 * delta)


func _set_scroll(value: float) -> void:
	var next: float = clampf(value, 0.0, _max_scroll)
	if next != _scroll:
		_scroll = next
		_apply_scroll()


func _apply_scroll() -> void:
	_pond.position.y = -_scroll
	_water.queue_redraw()
	_hint.visible = _scroll < _max_scroll - 4.0
	_hint.queue_redraw()


## Mouse and finger (touches arrive as mouse events): drag, wheel and tap.
func _on_pointer(event: InputEvent) -> void:
	if _pond == null:
		return
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP or button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if button.pressed:
				_goal = -1.0
				_fling = 0.0
				var way: float = -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
				_set_scroll(_scroll + way * WHEEL_STEP)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressed = true
				_dragged = 0.0
				_goal = -1.0
				_fling = 0.0
				_last_drag_usec = Time.get_ticks_usec()
			elif _pressed:
				_pressed = false
				if _dragged < TAP_SLOP:
					_fling = 0.0
					_tap(button.position)
				elif _reduced or Time.get_ticks_usec() - _last_drag_usec > 100000:
					# No glide after the finger has stopped.
					_fling = 0.0
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressed:
		var now: int = Time.get_ticks_usec()
		var seconds: float = maxf((now - _last_drag_usec) / 1000000.0, 0.008)
		_last_drag_usec = now
		_dragged += motion.relative.length()
		_fling = lerpf(_fling, -motion.relative.y / seconds, 0.5)
		_set_scroll(_scroll - motion.relative.y)


func _tap(screen_at: Vector2) -> void:
	var at: Vector2 = screen_at + Vector2(0.0, _scroll)
	for i in _swimmers.size():
		var fish: Swimmer = _swimmers[i]
		if fish.node.visible and at.distance_to(fish.at) < maxf(fish.radius, 56.0):
			_selected = i
			_startle(fish, at)
			return


## Left and right on a keyboard or gamepad: the next swimmer.
func _step(way: int) -> void:
	if _swimmers.is_empty():
		return
	if _selected < 0:
		_selected = 0 if way > 0 else _swimmers.size() - 1
	else:
		_selected = posmod(_selected + way, _swimmers.size())
	var fish: Swimmer = _swimmers[_selected]
	var goal: float = clampf(fish.at.y - (_top + _bottom) * 0.5, 0.0, _max_scroll)
	_fling = 0.0
	if _reduced:
		_goal = -1.0
		_set_scroll(goal)
	else:
		_goal = goal
	_startle(fish, fish.at)


## Back / Esc as on every overlay. The directions and accept are used here, so
## focus stays on Back and nothing behind the pond reacts.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	super(event)
	if not visible:
		return
	for action: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down",
			&"ui_accept", &"ui_focus_next", &"ui_focus_prev"]:
		if not event.is_action(action):
			continue
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(action):
			if action == &"ui_left":
				_step(-1)
			elif action == &"ui_right":
				_step(1)
			elif action == &"ui_accept":
				_on_close_pressed()
		return


## Keeps focus on Back. The opener's own controls are left alone: it has a focus
## guard of its own, and the two would take the focus from each other for ever.
func _on_focus_changed(control: Control) -> void:
	if not visible or control == null or _root.is_ancestor_of(control):
		return
	var opener := get_parent() as CanvasLayer
	if opener == null or not opener.is_ancestor_of(control):
		_close_button.grab_focus.call_deferred()


# --- Painting ---------------------------------------------------------------------

func _draw_water() -> void:
	var view: Vector2 = _water.size
	var x: float = fposmod((view.x - TILE.x) * 0.5, TILE.x) - TILE.x
	while x < view.x:
		var y: float = -fposmod(_scroll, TILE.y)
		while y < view.y:
			_water.draw_texture_rect(_water_tex, Rect2(Vector2(x, y), TILE), false)
			y += TILE.y
		x += TILE.x
	if _contrast:
		# Calmer, flatter water behind the outlined swimmers.
		_water.draw_rect(Rect2(Vector2.ZERO, view), Color(0.8, 0.89, 0.88, 0.72))


## A chevron pointing down: there is more pond below.
func _draw_hint() -> void:
	var mid: float = _hint.size.x * 0.5
	var points := PackedVector2Array([
		Vector2(mid - 30.0, 6.0), Vector2(mid, 24.0), Vector2(mid + 30.0, 6.0)])
	_hint.draw_polyline(points, Palette.INK, 12.0, true)
	_hint.draw_polyline(points, Color.WHITE if _contrast else Palette.PAPER, 5.0, true)
