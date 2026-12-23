extends Node2D
## A pooled pickup: lotus spring, wind charm or golden scale.
##
## The node origin is the centre of the pickup. `game.gd` tests the koi against
## it and calls `collect()`. Lotus springs stay active (with a short cooldown),
## charms and scales pop and disappear. Pickups are recycled by the level
## generator through `setup()` / `deactivate()`; they are never freed.
##
## A scale's look tells its value by shape: one scale, a fan of three, or the fan
## on a medallion. A shining scale has turning rays. Taking more than one scale
## floats a "+N" from the spot.
##
## The pictures are Sprite2D children of `_art` (halo, rays, object, sparkle),
## moved in _process; textures come from tools/art/pickups/gen.py.

const HaloTex := preload("res://assets/art/pickups/halo.webp")
const SparkleTex := preload("res://assets/art/pickups/sparkle.webp")
const Palette := preload("res://scripts/palette.gd")

# Every picture is loaded with the script, so none is read from disk mid-run.
# Each pair is [normal, high contrast].
const LotusTex: Array[Texture2D] = [preload("res://assets/art/pickups/lotus.webp"),
		preload("res://assets/art/pickups/lotus_hc.webp")]
const CharmTex: Array[Texture2D] = [preload("res://assets/art/pickups/charm.webp"),
		preload("res://assets/art/pickups/charm_hc.webp")]
const RaysTex: Array[Texture2D] = [preload("res://assets/art/pickups/rays.webp"),
		preload("res://assets/art/pickups/rays_hc.webp")]
## Looks of a scale: plain, rich, ornate, shining; then the same in high contrast.
const ScaleTex: Array[Texture2D] = [preload("res://assets/art/pickups/scale.webp"),
		preload("res://assets/art/pickups/scale_rich.webp"),
		preload("res://assets/art/pickups/scale_ornate.webp"),
		preload("res://assets/art/pickups/scale_shine.webp"),
		preload("res://assets/art/pickups/scale_hc.webp"),
		preload("res://assets/art/pickups/scale_rich_hc.webp"),
		preload("res://assets/art/pickups/scale_ornate_hc.webp"),
		preload("res://assets/art/pickups/scale_shine_hc.webp")]

enum Kind { LOTUS, WIND_CHARM, GOLD_SCALE }

## Collision radius per kind, in pixels.
const RADIUS_LOTUS := 30.0
const RADIUS_WIND_CHARM := 26.0
const RADIUS_GOLD_SCALE := 20.0
const RADIUS_SHINING := 26.0

## Lowest value shown with the second and the third look of a scale.
const RICH_VALUE := 3
const ORNATE_VALUE := 9
## Halo size of each look of a scale, plain to shining.
const SCALE_HALOS: Array[float] = [0.75, 0.9, 1.05, 1.25]
const SHINE_LOOK := 3
## Radians per second of the rays of a shining scale.
const RAYS_SPEED := 0.6

## The floating "+N": seconds, rise in pixels, box and font size.
const POPUP_TIME := 0.6
const POPUP_RISE := 34.0
const POPUP_BOX := Vector2(120.0, 36.0)
const POPUP_FONT_SIZE := 24

## Distance from the origin down to the base of the lotus leaf.
const LOTUS_BASE_OFFSET := 18.0
## Seconds after a lotus fires before it can fire again.
const LOTUS_COOLDOWN := 0.15
## Duration and size of the collect "pop" of charms and scales.
const POP_TIME := 0.25
const POP_SCALE := 1.8

## Textures are painted at this many texels per game pixel.
const TEXELS := 3.0
## Per Kind: centre of the texture round the node origin, point the
## object squashes about, centre and size of the halo.
const ART_CENTRES: Array[Vector2] = [Vector2(0, -9), Vector2(0, 2), Vector2(0, 0)]
const ART_PIVOTS: Array[Vector2] = [Vector2(0, LOTUS_BASE_OFFSET), Vector2.ZERO, Vector2.ZERO]
const HALO_CENTRES: Array[Vector2] = [Vector2(0, -6), Vector2.ZERO, Vector2.ZERO]
const HALO_SCALES: Array[float] = [1.1, 0.95, 0.75]

var kind: int = Kind.GOLD_SCALE
var radius: float = RADIUS_GOLD_SCALE
var active: bool = false
## Golden scales this pickup is worth, and whether it is a shining one.
var value: int = 1
var shining: bool = false

var _time: float = 0.0
var _phase: float = 0.0
var _cooldown: float = 0.0
var _boing: float = 0.0   # 0..1 squash amount of the lotus
var _tween: Tween
var _reduced := false
var _contrast := false
var _text_scale := 1.0
var _art := Node2D.new()
var _halo := Sprite2D.new()
var _rays := Sprite2D.new()
var _body := Sprite2D.new()
var _sparkle := Sprite2D.new()
var _label := Label.new()


func _init() -> void:
	_halo.texture = HaloTex
	_sparkle.texture = SparkleTex
	add_child(_art)
	_art.add_child(_halo)
	_art.add_child(_rays)
	_art.add_child(_body)
	_art.add_child(_sparkle)
	_rays.scale = Vector2.ONE / TEXELS
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.size = POPUP_BOX
	_label.z_index = 5
	_label.visible = false
	add_child(_label)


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
## `p_value` and `p_shining` only matter for golden scales.
func setup(p_kind: int, p_position: Vector2, p_value: int = 1, p_shining: bool = false) -> void:
	_kill_tween()
	kind = p_kind
	value = maxi(p_value, 1) if kind == Kind.GOLD_SCALE else 1
	shining = p_shining and kind == Kind.GOLD_SCALE
	match kind:
		Kind.LOTUS:
			radius = RADIUS_LOTUS
		Kind.WIND_CHARM:
			radius = RADIUS_WIND_CHARM
		_:
			radius = RADIUS_SHINING if shining else RADIUS_GOLD_SCALE
	position = p_position
	rotation = 0.0
	scale = Vector2.ONE
	modulate = Color(1, 1, 1, 1)
	_art.scale = Vector2.ONE
	_art.modulate = Color(1, 1, 1, 1)
	_art.visible = true
	_label.visible = false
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
	_tween.tween_property(_art, "scale", Vector2(pop, pop), POP_TIME)
	_tween.tween_property(_art, "modulate:a", 0.0, POP_TIME)
	if value > 1:
		_show_popup()
	_tween.chain().tween_callback(_on_pop_finished)


## Hide and stop this pickup (back to the pool).
func deactivate() -> void:
	_kill_tween()
	active = false
	visible = false
	_label.visible = false
	set_process(false)


## The "+N" that floats up, or just stays a moment with reduced motion.
func _show_popup() -> void:
	_label.text = "+%d" % value
	_label.position = -POPUP_BOX * 0.5 - Vector2(0.0, radius)
	_label.modulate.a = 1.0
	_label.visible = true
	if not _reduced:
		_tween.tween_property(_label, "position:y", _label.position.y - POPUP_RISE, POPUP_TIME) \
				.set_ease(Tween.EASE_OUT)
	_tween.tween_property(_label, "modulate:a", 0.0, POPUP_TIME * 0.35).set_delay(POPUP_TIME * 0.65)


func _on_pop_finished() -> void:
	_label.visible = false
	visible = false
	set_process(false)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


# --- Art -----------------------------------------------------------------------

## Which of the SCALE_NAMES this scale uses.
func _scale_look() -> int:
	if shining:
		return SHINE_LOOK
	if value >= ORNATE_VALUE:
		return 2
	return 1 if value >= RICH_VALUE else 0


func _load_art() -> void:
	var variant: int = 1 if _contrast else 0
	var halo_size: float = HALO_SCALES[kind]
	match kind:
		Kind.LOTUS:
			_body.texture = LotusTex[variant]
		Kind.WIND_CHARM:
			_body.texture = CharmTex[variant]
		_:
			_body.texture = ScaleTex[variant * SCALE_HALOS.size() + _scale_look()]
			halo_size = SCALE_HALOS[_scale_look()]
	_body.offset = (ART_CENTRES[kind] - ART_PIVOTS[kind]) * TEXELS
	_halo.scale = Vector2.ONE * (halo_size / TEXELS)
	_rays.visible = shining
	if shining:
		_rays.texture = RaysTex[variant]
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
	_rays.position = bob
	_rays.rotation = _time * RAYS_SPEED * move
	var glint_size: float = 1.8 if shining else 1.0
	_sparkle.position = bob + Vector2(10.0, -13.0) * (1.4 if shining else 1.0)
	_sparkle.scale = Vector2.ONE * ((0.6 + 0.6 * pulse) * glint_size / TEXELS)
	_sparkle.rotation = sin(_time * 1.3 + _phase) * 0.5 * move


func _read_settings() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		_reduced = settings.get("reduced_motion") == true
		_contrast = settings.get("high_contrast") == true
		var text_scale: Variant = settings.get("text_scale")
		_text_scale = float(text_scale) if text_scale != null else 1.0
	_style_label()
	_load_art()
	_animate()


## Outlined text in the project font, readable on light and dark places.
func _style_label() -> void:
	_label.add_theme_font_size_override("font_size", roundi(POPUP_FONT_SIZE * _text_scale))
	_label.add_theme_color_override("font_color", Color.WHITE if _contrast else Palette.GOLD_LIGHT)
	_label.add_theme_color_override("font_outline_color",
			Color.BLACK if _contrast else Palette.INK)
	_label.add_theme_constant_override("outline_size", 10 if _contrast else 7)


func _on_setting_changed(_key: StringName) -> void:
	_read_settings()
