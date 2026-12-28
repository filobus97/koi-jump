extends Control
## Cat mode of the pond view: a note, then a locked screen of water where the
## fish tease a cat. A child of pond_view.gd, which hides its own title, buttons
## and pond while the screen is locked.
##
## Only one small paw stays in a corner. To leave, a person holds it for
## HOLD_TIME and then swipes it, with the same finger, into the circle that
## appears; or holds Esc / gamepad B for KEY_HOLD_TIME. Every other input only
## teases the fish. The screen stays on, and the time does not count as play.
## Nothing is saved or counted.

## A sound was asked for.
signal sounded(sfx: StringName)
## The screen is locked now.
signal locked
## Unlocked again, by the gesture or the held key.
signal left_mode
## "Not now" on the note, or Back.
signal cancelled

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/palette.gd")
const Power := preload("res://scripts/ui/power.gd")
const PondFish := preload("res://scripts/ui/pond_fish.gd")

const ART_PATH := "res://assets/art/pond/%s.webp"
const RIPPLE_PATH := "res://assets/art/koi/fx_ripple.webp"
const TILE := Vector2(720.0, 1024.0)

const NOTE_TOUCH := "The pond is for your cat now. To leave: hold the paw, then swipe it to the circle."
const NOTE_PINNING := "Your phone's Home gesture still works. To block it too, use app pinning (Android) or Guided Access (iPhone)."
const NOTE_KEYS := "The pond is for your cat now. To leave: hold Esc. On a gamepad, hold B."

# --- Leaving -------------------------------------------------------------------

const HOLD_TIME := 0.8
const KEY_HOLD_TIME := 1.5
const PAW_RADIUS := 46.0
## A press this close to the paw takes hold of it.
const PAW_REACH := 58.0
## How far the finger may drift during the hold.
const HOLD_SLOP := 44.0
const TARGET_DISTANCE := 330.0
const TARGET_RADIUS := 62.0
## How far the finger may stray from the straight way to the circle.
const TRACK_WIDTH := 100.0
## A swipe that takes longer than this is given up.
const SWIPE_TIME := 6.0
const PAW_EDGE := 26.0
const PAW_ALPHA := 0.5

# --- Fish ----------------------------------------------------------------------

const MAX_FISH := 4
const FISH_SIZE := 1.6
const DEFAULT_SPEED := 110.0
const SPEEDS := {
	&"salmon": 135.0, &"puffer": 70.0, &"tuna": 170.0, &"swordfish": 185.0,
	&"angler": 75.0, &"bass": 90.0, &"sole": 80.0,
}
const DART_SPEED := 420.0
const HOP_SPEED := 300.0
const HOP_TIME := 0.8
const AWAY_MIN := 1.5
const AWAY_MAX := 5.0
## The screen is never without a fish for longer than this.
const EMPTY_LIMIT := 1.6
const IDLE_SPEED := 25.0
const PEEK_TIME := 2.0
const BURY_TIME := 2.1
## Speed kept with reduced motion, which also has no darts.
const CALM := 0.5

# --- Paws ----------------------------------------------------------------------

const RIPPLES := 8
const RIPPLE_TIME := 0.8
const RIPPLE_SIZE := 210.0
# --- Sounds --------------------------------------------------------------------

## Fish darting off, a paw on open water, a fish crossing the edge, and bubbles.
const PLOP_DB := -4.0
const SWISH_DB := -1.0
const SPLASH_DB := -4.0
const BUBBLES_DB := 0.0
## Shortest times between two of a kind, so that paws cannot use up the players.
const SWISH_GAP := 0.2
const PLOP_GAP := 0.08
const SPLASH_GAP := 1.0
const BUBBLES_GAP := Vector2(3.0, 7.0)

enum Gesture { NONE, HOLD, SWIPE, KEY }
enum Move { CRUISE, DART, PAUSE, WIGGLE, LEAVE, AWAY, PEEK, BURIED }


class CatFish extends RefCounted:
	var id: StringName
	var node: Node2D
	var art: Node2D
	var shadow: Sprite2D
	var radius := 60.0
	var at := Vector2.ZERO
	var heading := 0.0
	var speed := 0.0
	var target := Vector2.ZERO
	var move: int = 0
	## Seconds in this move, and how long it lasts.
	var t := 0.0
	var span := 1.0
	var alpha := 1.0
	## Frog: seconds to the next hop.
	var hop := 0.0
	## Peek: where it waits outside and how far it comes in.
	var outside := Vector2.ZERO
	var inside := Vector2.ZERO


var _fish: Array[CatFish] = []
var _waiting: Array[StringName] = []   # owned, not on screen now
var _ripples: Array[Sprite2D] = []
var _ripple_age: Array[float] = []
var _next_ripple := 0
var _since_splash := SPLASH_GAP
var _since_swish := SWISH_GAP
var _since_plop := PLOP_GAP
var _bubbles_in := 0.0
var _empty := 0.0
var _rng := RandomNumberGenerator.new()
var _view := Vector2.ZERO
var _safe := Vector2.ZERO
var _reduced := false
var _contrast := false

var _note: Control = null
var _start_button: Button = null
var _scene: Control = null   # water, fish and ripples while locked
var _water: Control = null
var _marks: Control = null   # paw, ring, track and circle
var _water_tex: Texture2D = null
var _paw_tex: Texture2D = null

var _gesture: int = Gesture.NONE
var _finger := -1
var _held := 0.0
var _paw_home := Vector2.ZERO
var _paw_at := Vector2.ZERO
var _target := Vector2.ZERO


func _init() -> void:
	name = "CatMode"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)


func is_noting() -> bool:
	return _note != null


func is_locked() -> bool:
	return _scene != null


## Shows the note that comes before the lock. `safe` is the extra room (top,
## bottom) that the screen needs.
func ask(safe: Vector2) -> void:
	if is_noting() or is_locked():
		return
	_safe = safe
	_note = ColorRect.new()
	_note.name = "CatNote"
	(_note as ColorRect).color = Color(0.08, 0.08, 0.1, 0.72)
	_note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_note)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_note.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	var mobile: bool = OS.has_feature("mobile") or OS.has_feature("web_android") \
			or OS.has_feature("web_ios")
	_add_text(box, "Cat mode", &"HeaderLabel")
	_add_text(box, NOTE_TOUCH if mobile else NOTE_KEYS, &"")
	if mobile:
		_add_text(box, NOTE_PINNING, &"SmallLabel")
	_start_button = _add_button(box, "Start", start)
	_start_button.name = "StartButton"
	_add_button(box, "Not now", cancel_note).name = "NotNowButton"
	_start_button.grab_focus()


func cancel_note() -> void:
	if not is_noting():
		return
	_drop_note()
	cancelled.emit()


## Locks the screen and starts the game.
func start() -> void:
	if is_locked():
		return
	AudioManager.play_sfx(&"click")
	_drop_note()
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	_reduced = UITheme.reduced_motion()
	_contrast = UITheme.high_contrast()
	_rng.randomize()
	_build()
	_reset_gesture()
	Power.hold_screen(true)
	GameState.pause_break_clock()
	set_process(true)
	locked.emit()


## Unlocks and frees everything of the game.
func leave() -> void:
	if not is_locked():
		return
	_unlock()
	left_mode.emit()


## The screen and the clock must not stay held if the pond is freed while locked.
func _exit_tree() -> void:
	if is_locked():
		Power.hold_screen(false)
		GameState.resume_break_clock()


func _unlock() -> void:
	set_process(false)
	_gesture = Gesture.NONE
	_finger = -1
	_fish.clear()
	_waiting.clear()
	_ripples.clear()
	_ripple_age.clear()
	_water_tex = null
	_paw_tex = null
	remove_child(_scene)
	_scene.queue_free()
	_scene = null
	_water = null
	_marks = null
	Power.hold_screen(false)
	GameState.resume_break_clock()


func _drop_note() -> void:
	if _note != null:
		remove_child(_note)
		_note.queue_free()
		_note = null
		_start_button = null


func _add_text(box: Control, text: String, variation: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(540, 0)
	box.add_child(label)


func _add_button(box: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(420, 96)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	box.add_child(button)
	return button


# --- The locked screen ------------------------------------------------------------

func _build() -> void:
	_scene = Control.new()
	_scene.name = "CatScene"
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scene)
	_water_tex = load(ART_PATH % "water") as Texture2D
	_paw_tex = load(ART_PATH % "paw") as Texture2D
	_water = Control.new()
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_water.draw.connect(_draw_water)
	_scene.add_child(_water)
	_view = get_viewport_rect().size
	_paw_home = Vector2(_view.x - PAW_EDGE - PAW_RADIUS, _safe.x + PAW_EDGE + PAW_RADIUS)

	var shadow_tex := load(ART_PATH % "shadow") as Texture2D
	_waiting = Progress.owned_fish()
	for i in mini(_waiting.size(), MAX_FISH):
		var fish := CatFish.new()
		fish.id = _waiting.pop_at(_rng.randi_range(0, _waiting.size() - 1))
		fish.node = PondFish.make(fish.id, FISH_SIZE, shadow_tex)
		fish.node.name = "Fish%d" % i
		_scene.add_child(fish.node)
		fish.art = fish.node.get_node("Art")
		fish.shadow = fish.node.get_node("Shadow")
		fish.radius = PondFish.radius_of(fish.id, FISH_SIZE)
		# Spread down the screen, so that they do not start in a heap.
		var band: float = _view.y / float(mini(_waiting.size() + i + 1, MAX_FISH))
		fish.at = Vector2(_rng.randf_range(0.2, 0.8) * _view.x, band * (i + 0.5))
		fish.heading = _rng.randf() * TAU
		_begin(fish, Move.CRUISE)
		_fish.append(fish)
		_pose(fish)
	_empty = 0.0
	_bubbles_in = _rng.randf_range(BUBBLES_GAP.x, BUBBLES_GAP.y)

	var ripple_tex := load(RIPPLE_PATH) as Texture2D
	for i in RIPPLES:
		var ripple := Sprite2D.new()
		ripple.name = "Ripple%d" % i
		ripple.texture = ripple_tex
		ripple.visible = false
		_scene.add_child(ripple)
		_ripples.append(ripple)
		_ripple_age.append(RIPPLE_TIME)

	_marks = Control.new()
	_marks.name = "Marks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	_scene.add_child(_marks)


func _draw_water() -> void:
	var x: float = fposmod((_view.x - TILE.x) * 0.5, TILE.x) - TILE.x
	while x < _view.x:
		var y := 0.0
		while y < _view.y:
			_water.draw_texture_rect(_water_tex, Rect2(Vector2(x, y), TILE), false)
			y += TILE.y
		x += TILE.x
	if _contrast:
		_water.draw_rect(Rect2(Vector2.ZERO, _view), Color(0.8, 0.89, 0.88, 0.72))


# --- Input ------------------------------------------------------------------------

## While locked, everything is taken here, before any other screen sees it.
## Touches are read by finger; the project also turns the mouse into a touch, so
## the mouse events (and those the engine makes from touches) are only swallowed.
func _input(event: InputEvent) -> void:
	if not is_locked():
		return
	get_viewport().set_input_as_handled()
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_press(touch.index, touch.position)
		elif touch.index == _finger:
			_reset_gesture()
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		if drag.index == _finger:
			_drag(drag.position)
		return
	var pad := event as InputEventJoypadButton
	var back: bool = event.is_action(&"ui_cancel") \
			or (pad != null and pad.button_index == JOY_BUTTON_B)
	if not back or event.is_echo():
		return
	if event.is_pressed():
		if _gesture == Gesture.NONE:
			_gesture = Gesture.KEY
			_held = 0.0
	elif _gesture == Gesture.KEY:
		_reset_gesture()


func _press(index: int, at: Vector2) -> void:
	if at.distance_to(_paw_home) <= PAW_REACH:
		# Another finger cannot take the paw over.
		if _gesture == Gesture.NONE:
			_gesture = Gesture.HOLD
			_finger = index
			_held = 0.0
		return
	_tease(at)


func _drag(at: Vector2) -> void:
	if _gesture == Gesture.HOLD:
		if at.distance_to(_paw_home) > HOLD_SLOP + PAW_RADIUS * 0.5:
			_reset_gesture()
	elif _gesture == Gesture.SWIPE:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, _paw_home, _target)
		if at.distance_to(near) > TRACK_WIDTH:
			_reset_gesture()
			return
		_paw_at = at
		_marks.queue_redraw()
		if at.distance_to(_target) <= TARGET_RADIUS:
			leave()


func _reset_gesture() -> void:
	_gesture = Gesture.NONE
	_finger = -1
	_held = 0.0
	_paw_at = _paw_home
	if _marks != null:
		_marks.queue_redraw()


func _update_gesture(delta: float) -> void:
	if _gesture == Gesture.NONE:
		return
	_held += delta
	_marks.queue_redraw()
	if _gesture == Gesture.HOLD and _held >= HOLD_TIME:
		_gesture = Gesture.SWIPE
		_held = 0.0
		_target = _paw_home + Vector2(-0.6, 0.8) * TARGET_DISTANCE
	elif _gesture == Gesture.SWIPE and _held >= SWIPE_TIME:
		_reset_gesture()
	elif _gesture == Gesture.KEY and _held >= KEY_HOLD_TIME:
		leave()


func _draw_marks() -> void:
	var ink: Color = Color.BLACK if _contrast else Palette.INK
	var paper: Color = Color.WHITE if _contrast else Palette.PAPER
	if _gesture == Gesture.SWIPE:
		var way: Vector2 = _target - _paw_home
		for i in range(2, 9):
			var dot: Vector2 = _paw_home + way * (i / 10.0)
			_marks.draw_circle(dot, 9.0, ink)
			_marks.draw_circle(dot, 6.0, paper)
		_marks.draw_arc(_target, TARGET_RADIUS, 0.0, TAU, 48, ink, 14.0, true)
		_marks.draw_arc(_target, TARGET_RADIUS, 0.0, TAU, 48, paper, 7.0, true)
	var alpha: float = PAW_ALPHA if _gesture == Gesture.NONE else 1.0
	_marks.draw_circle(_paw_at, PAW_RADIUS, Color(paper, alpha))
	_marks.draw_arc(_paw_at, PAW_RADIUS, 0.0, TAU, 40, Color(ink, alpha), 4.0, true)
	var print_size := Vector2.ONE * PAW_RADIUS * 1.35
	_marks.draw_texture_rect(_paw_tex, Rect2(_paw_at - print_size * 0.5, print_size), false,
			Color(1, 1, 1, alpha))
	var full: float = KEY_HOLD_TIME if _gesture == Gesture.KEY else HOLD_TIME
	if _gesture == Gesture.HOLD or _gesture == Gesture.KEY or _gesture == Gesture.SWIPE:
		var part: float = 1.0 if _gesture == Gesture.SWIPE else clampf(_held / full, 0.0, 1.0)
		_marks.draw_arc(_paw_at, PAW_RADIUS + 14.0, -PI * 0.5, -PI * 0.5 + TAU * part, 48, ink, 16.0, true)
		_marks.draw_arc(_paw_at, PAW_RADIUS + 14.0, -PI * 0.5, -PI * 0.5 + TAU * part, 48, paper, 9.0, true)


func _notification(what: int) -> void:
	# Fingers and keys are not released while the app is away. It stays locked.
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT) \
			and is_locked():
		_reset_gesture()


# --- Paws and ripples ---------------------------------------------------------------

## A paw at `at`: a ring on the water, and fish close by take off.
func _tease(at: Vector2) -> void:
	var ripple: Sprite2D = _ripples[_next_ripple]
	_ripple_age[_next_ripple] = 0.0
	_next_ripple = (_next_ripple + 1) % RIPPLES
	ripple.position = at
	ripple.visible = true
	_age_ripple(ripple, 0.0)

	var fled: CatFish = null
	for fish in _fish:
		if fish.move == Move.AWAY or at.distance_to(fish.at) > maxf(fish.radius * 1.4, 100.0):
			continue
		_flee(fish, at)
		fled = fish
	if fled == null:
		if _since_plop >= PLOP_GAP:
			_since_plop = 0.0
			_sound(&"plop", PLOP_DB, _rng.randf_range(0.92, 1.08))
	elif _since_swish >= SWISH_GAP:
		_since_swish = 0.0
		_sound(&"swish", SWISH_DB, PondFish.pitch_of(fled.id, _rng))


func _sound(sfx: StringName, db: float, pitch: float) -> void:
	if GameState.sound_on and Settings.sfx_volume > 0.0:
		sounded.emit(sfx)
		AudioManager.play_sfx(sfx, db, pitch)


## A fish goes over the edge, or comes back over it.
func _splash(fish: CatFish) -> void:
	if _since_splash >= SPLASH_GAP:
		_since_splash = 0.0
		_sound(&"splash", SPLASH_DB, PondFish.pitch_of(fish.id, _rng))


func _flee(fish: CatFish, from: Vector2) -> void:
	if fish.move == Move.BURIED:
		# Pop up.
		fish.t = maxf(fish.t, BURY_TIME - 0.3)
		return
	var away: Vector2 = fish.at - from
	if away.length() < 4.0:
		away = Vector2.from_angle(fish.heading)
	away = away.normalized()
	# Often right out of view.
	var gone: bool = _rng.randf() < 0.4
	var stays: int = Move.CRUISE if _reduced else Move.DART
	_begin(fish, Move.LEAVE if gone else stays)
	fish.target = fish.at + away * (_view.length() if gone else 300.0)
	if not gone:
		fish.target = fish.target.clamp(Vector2.ONE * fish.radius, _view - Vector2.ONE * fish.radius)
	if not _reduced:
		fish.heading = (fish.target - fish.at).angle()
		fish.speed = DART_SPEED
		fish.hop = 0.0


func _age_ripple(ripple: Sprite2D, age: float) -> void:
	var part: float = age / RIPPLE_TIME
	var wide: float = RIPPLE_SIZE * (0.3 + 0.7 * part) / ripple.texture.get_width()
	ripple.scale = Vector2(wide, wide)
	ripple.modulate.a = 0.75 * (1.0 - part)


# --- Fish --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_locked():
		return
	delta = minf(delta, 0.1)
	_update_gesture(delta)
	if not is_locked():
		return
	if get_viewport_rect().size != _view:
		_view = get_viewport_rect().size
		_paw_home = Vector2(_view.x - PAW_EDGE - PAW_RADIUS, _safe.x + PAW_EDGE + PAW_RADIUS)
		_reset_gesture()
		_water.queue_redraw()
	_since_splash += delta
	_since_swish += delta
	_since_plop += delta
	_bubbles_in -= delta
	if _bubbles_in <= 0.0:
		_bubbles_in = _rng.randf_range(BUBBLES_GAP.x, BUBBLES_GAP.y)
		_sound(&"bubbles", BUBBLES_DB, _rng.randf_range(0.85, 1.15))
	for i in _ripples.size():
		if _ripples[i].visible:
			_ripple_age[i] += delta
			if _ripple_age[i] >= RIPPLE_TIME:
				_ripples[i].visible = false
			else:
				_age_ripple(_ripples[i], _ripple_age[i])

	var shown := 0
	for fish in _fish:
		_swim(fish, delta)
		_pose(fish)
		if _shows(fish):
			shown += 1
	_part(delta)
	_empty = 0.0 if shown > 0 else _empty + delta
	if _empty >= EMPTY_LIMIT:
		_call_one()


## True if enough of the fish is on screen to be watched.
func _shows(fish: CatFish) -> bool:
	return fish.move != Move.AWAY and fish.alpha > 0.4 \
			and Rect2(Vector2.ZERO, _view).grow(fish.radius * 0.4).has_point(fish.at)


func _call_one() -> void:
	_empty = 0.0
	for fish in _fish:
		if fish.move == Move.AWAY:
			_enter(fish, false)
			return
	for fish in _fish:
		if fish.move == Move.BURIED:
			fish.t = maxf(fish.t, BURY_TIME - 0.3)
			return
		# Still on the way out, or far outside: turn it round.
		_enter(fish, false)
		return


## Fish swim across each other; only two that idle on top of each other drift apart.
func _part(delta: float) -> void:
	for i in _fish.size():
		var a: CatFish = _fish[i]
		for j in range(i + 1, _fish.size()):
			var b: CatFish = _fish[j]
			if a.move == Move.AWAY or b.move == Move.AWAY or a.move == Move.PEEK or b.move == Move.PEEK:
				continue
			if a.speed >= IDLE_SPEED or b.speed >= IDLE_SPEED:
				continue
			var gap: Vector2 = b.at - a.at
			if gap.length() >= (a.radius + b.radius) * 0.8:
				continue
			var push: Vector2 = (gap.normalized() if gap.length() > 1.0 else Vector2.RIGHT) * 90.0 * delta
			a.at -= push
			b.at += push


func _begin(fish: CatFish, move: int) -> void:
	fish.move = move
	fish.t = 0.0
	match move:
		Move.CRUISE:
			fish.span = _rng.randf_range(1.2, 3.0)
			var margin := Vector2.ONE * fish.radius
			fish.target = margin + Vector2(_rng.randf(), _rng.randf()) * (_view - margin * 2.0)
		Move.DART:
			fish.span = _rng.randf_range(0.35, 0.7)
		Move.PAUSE:
			fish.span = _rng.randf_range(0.4, 1.2)
		Move.WIGGLE:
			fish.span = 1.2
		Move.BURIED:
			fish.span = BURY_TIME
		Move.AWAY:
			fish.span = _rng.randf_range(AWAY_MIN, AWAY_MAX)
			fish.node.visible = false


## What comes after a calm swim, a dart or a stop.
func _choose(fish: CatFish) -> void:
	if fish.move == Move.DART:
		_begin(fish, Move.PAUSE)
		return
	var roll: float = _rng.randf()
	if fish.id == &"sole" and roll < 0.25:
		_begin(fish, Move.BURIED)
	elif roll < 0.35 and not _reduced:
		_begin(fish, Move.DART)
		var margin := Vector2.ONE * fish.radius
		fish.target = margin + Vector2(_rng.randf(), _rng.randf()) * (_view - margin * 2.0)
	elif roll < 0.48:
		_begin(fish, Move.PAUSE)
	elif roll < 0.6:
		_begin(fish, Move.WIGGLE)
	elif roll < 0.8:
		_begin(fish, Move.LEAVE)
		fish.target = _beyond(_rng.randi_range(0, 3), fish.at, fish.radius * 2.5)
	else:
		_begin(fish, Move.CRUISE)


## The point `by` past one edge (0 left, 1 right, 2 top, 3 bottom), level with `at`.
func _beyond(edge: int, at: Vector2, by: float) -> Vector2:
	match edge:
		0:
			return Vector2(-by, at.y)
		1:
			return Vector2(_view.x + by, at.y)
		2:
			return Vector2(at.x, -by)
	return Vector2(at.x, _view.y + by)


## Back from away: somewhere else, sometimes as another fish. Now and then only
## a peek in at the edge, if there is other company.
func _enter(fish: CatFish, may_peek: bool) -> void:
	if not _waiting.is_empty() and _rng.randf() < 0.6:
		var next: StringName = _waiting.pop_front()
		_waiting.append(fish.id)
		fish.id = next
		fish.radius = PondFish.radius_of(next, FISH_SIZE)
		PondFish.dress(fish.node, next, FISH_SIZE)
	var edge: int = _rng.randi_range(0, 3)
	var spot := Vector2(_rng.randf_range(0.2, 0.8), _rng.randf_range(0.2, 0.8)) * _view
	var on_edge: Vector2 = _beyond(edge, spot, 0.0)
	var inward: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][edge]
	fish.node.visible = true
	_splash(fish)
	fish.alpha = 1.0
	fish.heading = inward.angle()
	var company := false
	for other in _fish:
		company = company or (other != fish and _shows(other))
	if may_peek and company and _rng.randf() < 0.25:
		_begin(fish, Move.PEEK)
		fish.outside = on_edge - inward * fish.radius * 1.2
		fish.inside = on_edge + inward * fish.radius * 0.1
		fish.at = fish.outside
		return
	_begin(fish, Move.CRUISE)
	fish.at = on_edge - inward * fish.radius * 0.2
	fish.speed = SPEEDS.get(fish.id, DEFAULT_SPEED) * (CALM if _reduced else 1.0)


func _swim(fish: CatFish, delta: float) -> void:
	fish.t += delta
	var calm: float = CALM if _reduced else 1.0
	if fish.move == Move.AWAY:
		if fish.t >= fish.span:
			_enter(fish, true)
		return
	if fish.move == Move.PEEK:
		var k: float = clampf(minf(fish.t, PEEK_TIME - fish.t) / 0.6, 0.0, 1.0)
		fish.at = fish.outside.lerp(fish.inside, smoothstep(0.0, 1.0, k))
		fish.art.call("advance", delta * calm)
		if fish.t >= PEEK_TIME:
			_begin(fish, Move.AWAY)
		return

	var cruise: float = SPEEDS.get(fish.id, DEFAULT_SPEED) * calm
	var wanted := 0.0
	var turn := 3.0
	var frog: bool = fish.id == &"frog"
	match fish.move:
		Move.CRUISE:
			wanted = cruise
		Move.DART:
			wanted = DART_SPEED * calm
			turn = 9.0
		Move.LEAVE:
			wanted = cruise * 1.8
			turn = 6.0
	if fish.move == Move.WIGGLE:
		# On the spot, from side to side.
		fish.heading += cos(fish.t * 9.0) * 3.0 * calm * delta
	elif wanted > 0.0:
		var off: float = wrapf((fish.target - fish.at).angle() - fish.heading, -PI, PI)
		fish.heading += clampf(off, -turn * delta, turn * delta)

	if frog and wanted > 0.0:
		# One hop, then a glide.
		fish.speed *= exp(-3.0 * delta)
		fish.hop -= delta
		if fish.hop <= 0.0:
			fish.hop = HOP_TIME
			fish.speed = HOP_SPEED * calm
	else:
		# Sudden stops and starts.
		fish.speed = move_toward(fish.speed, wanted, (150.0 if _reduced else 900.0) * delta)
	fish.at += Vector2.from_angle(fish.heading) * fish.speed * delta
	var grown: float = FISH_SIZE
	if frog and not _reduced:
		grown *= 1.0 + 0.18 * sin(PI * clampf(1.0 - fish.hop / HOP_TIME, 0.0, 1.0)) * signf(fish.speed)
		fish.art.call("set_motion", Vector2(0.0, -fish.speed * 3.0))
	fish.art.scale = Vector2(grown, grown)

	fish.alpha = 1.0
	if fish.move == Move.BURIED:
		# Fades into the bottom, stays, comes up again; no quick flicker.
		var down: float = clampf(fish.t / 0.6, 0.0, 1.0)
		var up: float = clampf((fish.t - (BURY_TIME - 0.3)) / 0.3, 0.0, 1.0)
		fish.alpha = 1.0 - 0.9 * down * (1.0 - up)
	fish.art.call("advance", delta * (0.4 + fish.speed / 150.0))

	var arrived: bool = fish.at.distance_to(fish.target) < 40.0
	if fish.move == Move.LEAVE:
		if not Rect2(Vector2.ZERO, _view).grow(fish.radius).has_point(fish.at):
			_splash(fish)
			_begin(fish, Move.AWAY)
		elif arrived or fish.t > 8.0:
			fish.target = _beyond(_rng.randi_range(0, 3), fish.at, fish.radius * 2.5)
			fish.t = 0.0
	elif fish.t >= fish.span:
		if fish.move == Move.BURIED:
			_begin(fish, Move.CRUISE)
		else:
			_choose(fish)
	elif arrived and (fish.move == Move.CRUISE or fish.move == Move.DART):
		_choose(fish)


func _pose(fish: CatFish) -> void:
	var turned: float = fish.heading + PI * 0.5   # the pictures are nose up
	fish.node.position = fish.at
	fish.node.modulate.a = fish.alpha
	fish.art.rotation = turned
	fish.shadow.rotation = turned
