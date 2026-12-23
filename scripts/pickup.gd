extends Node2D
## A pooled pickup: lotus spring, wind charm or golden scale.
##
## The node origin is the centre of the pickup. `game.gd` tests the koi against
## it and calls `collect()`. Lotus springs stay active (with a short cooldown),
## charms and scales pop and disappear. Pickups are recycled by the level
## generator through `setup()` / `deactivate()`; they are never freed.
##
## The pictures are three Sprite2D children (halo, object, sparkle), moved in
## _process; textures come from tools/art/pickups/gen.py.

const HaloTex := preload("res://assets/art/pickups/halo.webp")
const SparkleTex := preload("res://assets/art/pickups/sparkle.webp")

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

## Textures are painted at this many texels per game pixel.
const TEXELS := 3.0
## Per Kind: texture name, centre of the texture round the node origin, point the
## object squashes about, centre and size of the halo.
const ART_NAMES: Array[String] = ["lotus", "charm", "scale"]
const ART_CENTRES: Array[Vector2] = [Vector2(0, -9), Vector2(0, 2), Vector2(0, 0)]
const ART_PIVOTS: Array[Vector2] = [Vector2(0, LOTUS_BASE_OFFSET), Vector2.ZERO, Vector2.ZERO]
const HALO_CENTRES: Array[Vector2] = [Vector2(0, -6), Vector2.ZERO, Vector2.ZERO]
const HALO_SCALES: Array[float] = [1.1, 0.95, 0.75]

var kind: int = Kind.GOLD_SCALE
var radius: float = RADIUS_GOLD_SCALE
var active: bool = false

var _time: float = 0.0
var _phase: float = 0.0
var _cooldown: float = 0.0
var _boing: float = 0.0   # 0..1 squash amount of the lotus
var _tween: Tween
var _reduced := false
var _contrast := false
var _halo := Sprite2D.new()
var _body := Sprite2D.new()
var _sparkle := Sprite2D.new()


func _init() -> void:
	_halo.texture = HaloTex
	_sparkle.texture = SparkleTex
	add_child(_halo)
	add_child(_body)
	add_child(_sparkle)


func _ready() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect("changed", _on_setting_changed)
	_read_settings()


func _process(delta: float) -> void:
	_time += delta
	# Re-arm the lotus once its cooldown has passed.
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0 and kind == Kind.LOTUS and visible:
			active = true
	_animate()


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
	_load_art()
	_animate()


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
	var pop: float = 1.2 if _reduced else POP_SCALE
	_tween.tween_property(self, "scale", Vector2(pop, pop), POP_TIME)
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


# --- Art -----------------------------------------------------------------------

func _load_art() -> void:
	var suffix: String = "_hc" if _contrast else ""
	_body.texture = load("res://assets/art/pickups/%s%s.webp" % [ART_NAMES[kind], suffix])
	_body.offset = (ART_CENTRES[kind] - ART_PIVOTS[kind]) * TEXELS
	_halo.scale = Vector2.ONE * (HALO_SCALES[kind] / TEXELS)
	_sparkle.visible = kind == Kind.GOLD_SCALE


## Place the sprites: bobbing, swinging, the lotus "boing" and the sparkle.
func _animate() -> void:
	var move: float = 0.0 if _reduced else 1.0
	var bob := Vector2.ZERO
	var tilt := 0.0
	var squash := Vector2.ONE
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.0 + _phase) * move
	match kind:
		Kind.LOTUS:
			squash = Vector2(1.0 + 0.25 * _boing, 1.0 - 0.35 * _boing)
		Kind.WIND_CHARM:
			bob.y = sin(_time * 2.2 + _phase) * 3.0 * move
			tilt = sin(_time * 1.6 + _phase) * 0.14 * move
		_:
			bob.y = sin(_time * 2.0 + _phase) * 2.0 * move
	_body.position = ART_PIVOTS[kind] + bob
	_body.rotation = tilt
	_body.scale = squash / TEXELS
	_halo.position = HALO_CENTRES[kind] + bob
	_halo.modulate.a = 0.7 + 0.3 * pulse
	_sparkle.position = bob + Vector2(10.0, -13.0)
	_sparkle.scale = Vector2.ONE * ((0.6 + 0.6 * pulse) / TEXELS)
	_sparkle.rotation = sin(_time * 1.3 + _phase) * 0.5 * move


func _read_settings() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		_reduced = settings.get("reduced_motion") == true
		_contrast = settings.get("high_contrast") == true
	_load_art()
	_animate()


func _on_setting_changed(_key: StringName) -> void:
	_read_settings()
