extends "res://scripts/ui/overlay_screen.gd"
## "Your Pond": the owned swimmers, in their first stage, swimming about. There is
## nothing to do or to win; a tap makes one dart off and tells its name.
##
## Full screen water instead of the paper panel. The pond grows longer with the
## number of swimmers (three to a screen). Each has a home stretch, in the order
## of Progress.owned_fish(), but roams the full width and about one stretch up and
## down, so they cross: each keeps its depth (the drawing order never changes),
## all shadows lie under all fish, and only two that idle on top of each other
## drift apart. Far from the screen nothing moves; unseen fish are not animated
## or drawn; nothing exists or runs while the screen is closed.
## "Cat mode" (cat_mode.gd) turns the pond into a game for a cat.
## Pictures: tools/art/pond/gen.py.

const Palette := preload("res://scripts/palette.gd")
const Species := preload("res://scripts/species.gd")
const PondFish := preload("res://scripts/ui/pond_fish.gd")
const CatMode := preload("res://scripts/ui/cat_mode.gd")

const ART_PATH := "res://assets/art/pond/%s.webp"
const LAYER := 35
## Size of the water picture, which repeats in both directions.
const TILE := Vector2(720.0, 1024.0)
const PER_SCREEN := 3
const FISH_SCALE := 1.45
const DECO_SCALE := 0.7
const EDGE := 24.0
const BACK_SIZE := Vector2(200, 96)
const CAT_SIZE := Vector2(380, 96)
const BUTTON_GAP := 20.0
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
## How far up and down a swimmer roams from its home, in home stretches, and the
## frog, which stays round its lily pad.
const ROAM := 1.0
const FROG_ROAM := 0.5
## Each way to a new target has its own speed (times the cruising speed), turning
## rate (radians per second) and weaving (radians off the straight line).
const PACE := Vector2(0.75, 1.3)
const TURN := Vector2(0.9, 1.8)
const WEAVE := Vector2(0.15, 0.55)
const WEAVE_RATE := Vector2(0.5, 1.3)
## Chance that the next target lies past another swimmer, so that they cross.
const VISIT := 0.55
const VISIT_PAST := 160.0
## Chance to rest on arrival (more with reduced motion).
const REST_CHANCE := 0.25
const STILL_REST_CHANCE := 0.8
## Two swimmers slower than IDLE_SPEED that lie on each other this long drift
## apart, at DRIFT_SPEED px/s.
const IDLE_SPEED := 25.0
const IDLE_TIME := 1.0
const DRIFT_SPEED := 22.0
const DART_TURN := 6.0
const DART_TIME := 0.9
const DART_SPEED := 230.0
## Seconds between two pushes of the frog.
const FROG_PUSH := Vector2(1.2, 2.0)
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
	var shadow_alpha := 0.3
	## Where the middle of the body may be, in pond coordinates.
	var bounds := Rect2()
	## Middle of the home stretch.
	var home_y := 0.0
	## Place in the drawing order; higher is on top.
	var depth := 0
	## Near enough to the screen to swim.
	var awake := false
	var beat := 1.0
	var pace := 1.0
	var turn := 1.3
	var weave := 0.3
	var weave_rate := 1.0
	var phase := 0.0
	var idle := 0.0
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
	var pad := Vector2.ZERO


var _cat_button: Button = null
var _cat: CatMode = null
var _swimmers: Array[Swimmer] = []
var _scene: Control = null    # water and pond, built on open()
var _water: Control = null
var _pond: Node2D = null
var _header: PanelContainer = null
var _hint: Control = null
var _name_label: Label = null
var _water_tex: Texture2D = null
var _rng := RandomNumberGenerator.new()
## Not 0: the swimmers move the same way every time (tests).
var fixed_seed := 0
var _shadows: Node2D = null
var _bodies: Node2D = null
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

	_cat_button = Button.new()
	_cat_button.name = "CatButton"
	_cat_button.text = "Cat mode"
	_cat_button.icon = load(ART_PATH % "paw") as Texture2D
	_cat_button.add_theme_constant_override("icon_max_width", 56)
	_cat_button.add_theme_constant_override("h_separation", 12)
	_cat_button.pressed.connect(_on_cat_pressed)
	_root.add_child(_cat_button)

	_cat = CatMode.new()
	_cat.locked.connect(_on_cat_locked)
	_cat.left_mode.connect(_on_cat_left)
	_cat.cancelled.connect(_on_cat_cancelled)
	_root.add_child(_cat)

	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_viewport().size_changed.connect(_on_size_changed)


## Nothing closes a locked pond, the Android back button included; with the note
## showing, Back only puts the note away.
func close() -> void:
	if not visible or _cat.is_locked():
		return
	if _cat.is_noting():
		_cat.cancel_note()
		return
	set_process(false)
	_clear_pond()
	super()


## Builds the pond for the swimmers owned now; called on every open().
func _refresh() -> void:
	_clear_pond()
	_reduced = UITheme.reduced_motion()
	_contrast = UITheme.high_contrast()
	if fixed_seed != 0:
		_rng.seed = fixed_seed
	else:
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
	var water := Rect2(left, _top + FADE, width, band * ids.size())
	for i in ids.size():
		var home_y: float = water.position.y + band * (i + 0.5)
		_swimmers.append(_make_swimmer(ids[i], water, home_y, band, shadow_tex))
	_stack_swimmers()
	for fish in _swimmers:
		_next_target(fish, false)
		fish.heading = (fish.target - fish.at).angle()
		_pose(fish)
	_apply_scroll()
	set_process(true)


func _clear_pond() -> void:
	_swimmers.clear()
	_named = null
	_name_label.visible = false
	_water = null
	_pond = null
	_shadows = null
	_bodies = null
	_water_tex = null
	if _scene != null:
		_root.remove_child(_scene)
		_scene.queue_free()
		_scene = null


func _on_size_changed() -> void:
	if visible and not _cat.is_locked():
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

	var back: Vector2 = BACK_SIZE.max(_close_button.get_combined_minimum_size())
	var cat: Vector2 = CAT_SIZE.max(_cat_button.get_combined_minimum_size())
	var low: float = view.y - safe.y - EDGE - maxf(back.y, cat.y)
	var left: float = (view.x - back.x - BUTTON_GAP - cat.x) * 0.5
	_close_button.size = back
	_close_button.position = Vector2(left, low)
	_cat_button.size = cat
	_cat_button.position = Vector2(left + back.x + BUTTON_GAP, low)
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


## A swimmer at home in `water`, not yet in the tree (see _stack_swimmers).
func _make_swimmer(id: StringName, water: Rect2, home_y: float, band: float,
		shadow_tex: Texture2D) -> Swimmer:
	var fish := Swimmer.new()
	fish.id = id
	fish.radius = PondFish.radius_of(id, FISH_SCALE)
	fish.home_y = home_y
	var reach: float = band * (FROG_ROAM if id == &"frog" else ROAM)
	var inset: float = minf(fish.radius + BANK, water.size.x * 0.5)
	var low: float = minf(maxf(water.position.y + fish.radius, home_y - reach), home_y)
	var high: float = maxf(minf(water.end.y - fish.radius, home_y + reach), home_y)
	fish.bounds = Rect2(water.position.x + inset, low, water.size.x - inset * 2.0, high - low)
	fish.at = Vector2(fish.bounds.position.x + _rng.randf() * fish.bounds.size.x,
			clampf(home_y + _rng.randf_range(-0.35, 0.35) * band, low, high))
	fish.push = _rng.randf() * FROG_PUSH.x
	fish.phase = _rng.randf() * TAU

	if id == &"frog":
		var pad := _sprite(load(ART_PATH % "pad") as Texture2D, 0.8)
		var on_left: bool = _rng.randf() < 0.5
		fish.pad = Vector2(fish.bounds.position.x if on_left else fish.bounds.end.x,
				clampf(home_y, low, high))
		pad.position = fish.pad
		_pond.add_child(pad)

	fish.node = PondFish.make(id, FISH_SCALE, shadow_tex)
	fish.node.name = "Fish_%s" % id
	fish.art = fish.node.get_node("Art")
	# The shadow goes to a layer of its own, below every fish.
	fish.shadow = fish.node.get_node("Shadow")
	fish.node.remove_child(fish.shadow)
	fish.shadow.name = "Shadow_%s" % id
	fish.shadow_offset = fish.shadow.position
	fish.shadow_alpha = fish.shadow.modulate.a
	return fish


## Gives every swimmer its depth and adds them, shadows first. The sole is always
## the lowest.
func _stack_swimmers() -> void:
	var order: Array[Swimmer] = _swimmers.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var other: Swimmer = order[i]
		order[i] = order[j]
		order[j] = other
	for i in order.size():
		if order[i].id == &"sole":
			order.push_front(order.pop_at(i))
			break
	_shadows = Node2D.new()
	_shadows.name = "Shadows"
	_pond.add_child(_shadows)
	_bodies = Node2D.new()
	_bodies.name = "Bodies"
	_pond.add_child(_bodies)
	for i in order.size():
		order[i].depth = i
		_shadows.add_child(order[i].shadow)
		_bodies.add_child(order[i].node)


func _random_point(area: Rect2) -> Vector2:
	return area.position + Vector2(_rng.randf() * area.size.x, _rng.randf() * area.size.y)


# --- Swimming ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_move_scroll(delta)
	var view_h: float = _root.get_viewport_rect().size.y
	for fish in _swimmers:
		# A swimmer whose water reaches the screen moves even while unseen, so
		# that it swims into view and never pops up.
		fish.awake = fish.bounds.position.y - fish.radius - _scroll < view_h \
				and fish.bounds.end.y + fish.radius - _scroll > 0.0
		if fish.awake:
			_swim(fish, delta)
	_drift_apart(delta)
	for fish in _swimmers:
		var y: float = fish.at.y - _scroll
		var seen: bool = y > -fish.radius and y < view_h + fish.radius
		fish.node.visible = seen
		fish.shadow.visible = seen
		if not seen:
			continue
		_pose(fish)
		fish.art.call("advance", delta * fish.beat)
		# Gone before it can cover the title or the button.
		var alpha: float = clampf(minf(y - fish.radius - _top,
				_bottom - y - fish.radius) / FADE + 0.05, 0.0, 1.0)
		fish.node.modulate.a = alpha
		fish.shadow.modulate.a = fish.shadow_alpha * alpha
	_update_name(delta)


func _swim(fish: Swimmer, delta: float) -> void:
	var cruise: float = SPEEDS.get(fish.id, DEFAULT_SPEED) * fish.pace * (STILL if _reduced else 1.0)
	var frog: bool = fish.id == &"frog"
	var darting: bool = fish.dart > 0.0
	fish.dart = maxf(fish.dart - delta, 0.0)
	fish.rest = maxf(fish.rest - delta, 0.0)
	var to: Vector2 = fish.target - fish.at
	var off: float = 0.0
	if fish.rest <= 0.0:
		fish.trip += delta
		var wanted_heading: float = to.angle()
		if not darting and not _reduced:
			# A curved way, straightening out near the target.
			wanted_heading += sin(fish.trip * fish.weave_rate + fish.phase) * fish.weave \
					* minf(to.length() / 200.0, 1.0)
		off = wrapf(wanted_heading - fish.heading, -PI, PI)
		var turn: float = (DART_TURN if darting else fish.turn) * delta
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
			fish.push = _rng.randf_range(FROG_PUSH.x, FROG_PUSH.y)
			fish.speed = cruise
	else:
		# Slower while turning round, so that the circle stays small.
		var wanted: float = cruise * (0.35 + 0.65 * maxf(cos(off), 0.0))
		fish.speed = move_toward(fish.speed, wanted, cruise * 0.9 * delta)

	fish.at += Vector2.from_angle(fish.heading) * fish.speed * delta
	var inside: Vector2 = fish.at.clamp(fish.bounds.position, fish.bounds.end)
	var bumped: bool = not inside.is_equal_approx(fish.at)
	fish.at = inside
	# A target inside the turning circle would be circled for ever.
	var arrived: bool = to.length() < maxf(34.0, fish.speed / fish.turn * 0.8)
	if fish.rest <= 0.0 and not darting and (arrived or fish.trip > 14.0 or bumped):
		_next_target(fish, arrived)

	fish.beat = 0.35 + 0.55 * clampf(fish.speed / maxf(cruise, 1.0), 0.0, 2.0)
	if frog:
		fish.art.call("set_motion", Vector2(0.0, -fish.speed * 7.0))
		fish.beat = 1.0


func _next_target(fish: Swimmer, arrived: bool) -> void:
	fish.trip = 0.0
	fish.pace = _rng.randf_range(PACE.x, PACE.y)
	fish.turn = _rng.randf_range(TURN.x, TURN.y)
	fish.weave = _rng.randf_range(WEAVE.x, WEAVE.y)
	fish.weave_rate = _rng.randf_range(WEAVE_RATE.x, WEAVE_RATE.y)
	if fish.id == &"frog":
		var on_pad: bool = arrived and fish.target.is_equal_approx(fish.pad)
		if on_pad:
			fish.rest = _rng.randf_range(4.0, 7.0)
		fish.target = fish.pad if not on_pad and _rng.randf() < 0.4 else _roam_point(fish)
		return
	if arrived and _rng.randf() < (STILL_REST_CHANCE if _reduced else REST_CHANCE):
		fish.rest = _rng.randf_range(1.5, 5.0)
	if _rng.randf() < VISIT:
		var other: Swimmer = _neighbour(fish)
		if other != null:
			var past: Vector2 = other.at + (other.at - fish.at).normalized() * VISIT_PAST
			fish.target = past.clamp(fish.bounds.position, fish.bounds.end)
			return
	fish.target = _roam_point(fish)


## Anywhere across, and more often near home than far up or down.
func _roam_point(fish: Swimmer) -> Vector2:
	var spread: float = (_rng.randf() + _rng.randf() - 1.0) * fish.bounds.size.y * 0.75
	return Vector2(fish.bounds.position.x + _rng.randf() * fish.bounds.size.x,
			clampf(fish.home_y + spread, fish.bounds.position.y, fish.bounds.end.y))


## One of the other swimmers within reach, picked at random, or null.
func _neighbour(fish: Swimmer) -> Swimmer:
	var picked: Swimmer = null
	var seen := 0
	for other in _swimmers:
		if other == fish or other.at.y < fish.bounds.position.y - other.radius \
				or other.at.y > fish.bounds.end.y + other.radius:
			continue
		seen += 1
		if _rng.randi_range(1, seen) == 1:
			picked = other
	return picked


## Swimmers cross freely; only two that rest or idle on each other move apart.
func _drift_apart(delta: float) -> void:
	for i in _swimmers.size():
		var a: Swimmer = _swimmers[i]
		var stacked := false
		if a.awake and a.speed < IDLE_SPEED:
			for j in range(i + 1, _swimmers.size()):
				var b: Swimmer = _swimmers[j]
				if not b.awake or b.speed >= IDLE_SPEED \
						or a.at.distance_to(b.at) >= (a.radius + b.radius) * 0.5:
					continue
				stacked = true
				if a.idle >= IDLE_TIME:
					# The frog keeps its pad.
					var mover: Swimmer = b if a.id == &"frog" else a
					var stays: Swimmer = a if mover == b else b
					var away: Vector2 = mover.at - stays.at
					away = away.normalized() if away.length() > 1.0 else Vector2.RIGHT
					# At a wall it cannot go that way: the other side then.
					if not mover.bounds.has_point(mover.at + away * 8.0):
						away = (mover.bounds.get_center() - mover.at).normalized()
					mover.at = (mover.at + away * DRIFT_SPEED * delta).clamp(
							mover.bounds.position, mover.bounds.end)
		a.idle = a.idle + delta if stacked else 0.0


func _pose(fish: Swimmer) -> void:
	var turned: float = fish.heading + PI * 0.5   # the pictures are nose up
	fish.node.position = fish.at
	fish.shadow.position = fish.at + fish.shadow_offset
	fish.art.rotation = turned
	fish.shadow.rotation = turned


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


## The topmost swimmer whose body is under the finger; failing that, the nearest
## one close by.
func _tap(screen_at: Vector2) -> void:
	var at: Vector2 = screen_at + Vector2(0.0, _scroll)
	var on_top := -1
	var near := -1
	var nearest := INF
	for i in _swimmers.size():
		var fish: Swimmer = _swimmers[i]
		if not fish.node.visible or fish.node.modulate.a < 0.3:
			continue
		var half: Vector2 = Vector2.from_angle(fish.heading) * fish.radius * 0.6
		var body: Vector2 = Geometry2D.get_closest_point_to_segment(at, fish.at - half, fish.at + half)
		if at.distance_to(body) < maxf(fish.radius * 0.4, 32.0):
			if on_top < 0 or fish.depth > _swimmers[on_top].depth:
				on_top = i
		var distance: float = at.distance_to(fish.at)
		if distance < maxf(fish.radius, 56.0) and distance < nearest:
			near = i
			nearest = distance
	var hit: int = on_top if on_top >= 0 else near
	if hit >= 0:
		_selected = hit
		_startle(_swimmers[hit], at)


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
	# A locked pond takes its input in cat_mode.gd.
	if not visible or _cat.is_locked():
		return
	super(event)
	# With the note showing, the arrows and accept work its buttons.
	if not visible or _cat.is_noting():
		return
	for action: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down",
			&"ui_accept", &"ui_focus_next", &"ui_focus_prev"]:
		if not event.is_action(action):
			continue
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(action):
			# Tab, or "down" at the end of the pond, goes from Back to Cat mode and back.
			if action == &"ui_focus_next" or action == &"ui_focus_prev" \
					or (action == &"ui_down" and _scroll >= _max_scroll):
				(_close_button if _cat_button.has_focus() else _cat_button).grab_focus()
			elif action == &"ui_left":
				_step(-1)
			elif action == &"ui_right":
				_step(1)
			elif action == &"ui_accept":
				if _cat_button.has_focus():
					_on_cat_pressed()
				else:
					_on_close_pressed()
		return


## Keeps focus on Back. The opener's own controls are left alone: it has a focus
## guard of its own, and the two would take the focus from each other for ever.
func _on_focus_changed(control: Control) -> void:
	if not visible or _cat.is_locked() or control == null or _root.is_ancestor_of(control):
		return
	var opener := get_parent() as CanvasLayer
	if opener == null or not opener.is_ancestor_of(control):
		_close_button.grab_focus.call_deferred()


# --- Cat mode ----------------------------------------------------------------------

func _on_cat_pressed() -> void:
	if not _cat.is_noting():
		AudioManager.play_sfx(&"click")
		_cat.ask(_safe_margins(_root.get_viewport_rect().size))


func _on_cat_cancelled() -> void:
	_cat_button.grab_focus()


## Everything of the calm pond goes; cat_mode.gd has its own water and fish.
func _on_cat_locked() -> void:
	set_process(false)
	_clear_pond()
	_pressed = false
	_set_controls(false)


func _on_cat_left() -> void:
	_set_controls(true)
	_refresh()
	_cat_button.grab_focus()


func _set_controls(on: bool) -> void:
	_header.visible = on
	_close_button.visible = on
	_cat_button.visible = on
	_hint.visible = on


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
