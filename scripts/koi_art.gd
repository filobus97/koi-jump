extends Node2D
## The painted koi: five evolution stages, drawn with the origin at the centre of
## the carp's body, nose up. Used by player.gd and by the menus.
##
## The body is one texture on a small grid mesh; assets/art/koi/koi.gdshader
## bends it and flutters the fins, so nothing is rebuilt while it swims.
## Textures come from tools/art/koi/gen.py.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")
const KoiShader := preload("res://assets/art/koi/koi.gdshader")
const GlowTex := preload("res://assets/art/koi/fx_glow.webp")
const RippleTex := preload("res://assets/art/koi/fx_ripple.webp")
const WindTex := preload("res://assets/art/koi/fx_wind.webp")
const DropletTex := preload("res://assets/art/koi/fx_droplet.webp")

const BODY_PATH := "res://assets/art/koi/koi_%d_%s.webp"
const GOLD_PATH := "res://assets/art/koi/gold_%d.png"

const STAGE_COUNT := 5
const VARIANTS: Array[StringName] = [&"kohaku", &"showa", &"asagi", &"ogon", &"tancho"]

# --- Tunables ----------------------------------------------------------------

## Area covered by each stage's texture (must match tools/art/koi/gen.py).
const RECTS: Array[Rect2] = [
	Rect2(-40, -46, 80, 114),
	Rect2(-44, -46, 88, 136),
	Rect2(-58, -48, 116, 140),
	Rect2(-60, -68, 120, 180),
	Rect2(-68, -82, 136, 262),
]
## Shader values per stage, in the order of SHAPE_PARAMS.
const SHAPE_PARAMS: Array[StringName] = [&"head_y", &"body_len", &"tail_y", &"tail_len",
		&"tail_bend", &"sway", &"waves", &"serpent", &"flap", &"body_half"]
const SHAPES: Array[Array] = [
	[-35.0, 63.0, 24.0, 30.0, 8.0, 3.5, 3.5, 0.0, 0.16, 14.0],
	[-36.0, 64.0, 24.0, 50.0, 14.0, 4.0, 3.5, 0.0, 0.16, 15.0],
	[-37.0, 67.0, 26.0, 52.0, 15.0, 4.0, 3.5, 0.0, 0.17, 16.0],
	[-40.0, 82.0, 38.0, 58.0, 16.0, 5.0, 4.0, 0.0, 0.16, 17.0],
	[-24.0, 162.0, 128.0, 40.0, 7.0, 18.0, 7.0, 1.0, 0.09, 14.0],
]
## Mesh subdivisions across and along.
const COLUMNS := 12
const ROWS := 36
## Duration of the squash-and-stretch after a bounce, seconds.
const SQUASH_TIME := 0.28
## Duration of the evolution flash, seconds.
const FLASH_TIME := 0.8
## Maximum body tilt (radians) at full horizontal speed.
const MAX_TILT := 0.28
## Wobble while slipping.
const SLIP_WOBBLE := 0.12
const SLIP_DROPS := 7

## False when the owner (the player) calls advance() itself.
var auto_advance := true

# --- Private state -----------------------------------------------------------

static var _meshes: Dictionary = {}   # stage -> ArrayMesh

var _stage := 0
var _gold := 0.0
var _variant: StringName = &"kohaku"
var _velocity := Vector2.ZERO
var _time := 0.0
var _squash_t := SQUASH_TIME
var _flash_t := -1.0
var _slipping := false
var _charm := false
var _wrap_x := 0.0
var _reduced := false
var _contrast := false
var _fx_dirty := false
## Body and gold textures of every stage of the variant, so that evolving does
## not have to decode them.
var _kept: Array[Texture2D] = []

var _material := ShaderMaterial.new()
var _under := Node2D.new()
var _body := MeshInstance2D.new()
var _ghost := MeshInstance2D.new()
var _over := Node2D.new()


func _init() -> void:
	_material.shader = KoiShader
	_body.material = _material
	_ghost.material = _material
	_ghost.visible = false
	_under.draw.connect(_draw_under)
	_over.draw.connect(_draw_over)
	add_child(_under)
	add_child(_body)
	add_child(_ghost)
	add_child(_over)
	_apply_stage()


func _enter_tree() -> void:
	_keep_textures()


func _ready() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect("changed", _on_setting_changed)
	_read_settings()
	advance(0.0)


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


# ==============================================================================
# Public interface
# ==============================================================================

func set_evolution(stage: int, gold: float) -> void:
	_gold = clampf(gold, 0.0, 1.0)
	var new_stage: int = clampi(stage, 0, STAGE_COUNT - 1)
	if new_stage != _stage:
		_stage = new_stage
		_apply_stage()
	else:
		_apply_gold()


## Velocity in px/s: leans with the horizontal part, stretches when rising.
func set_motion(velocity: Vector2) -> void:
	_velocity = velocity


func play_bounce() -> void:
	_squash_t = 0.0


func play_flash() -> void:
	_flash_t = 0.0


func set_slipping(on: bool) -> void:
	_slipping = on


## Wind charm effect around the koi.
func set_charm(on: bool) -> void:
	_charm = on


## Cosmetic colouring; unknown ids give the default kohaku.
func set_variant(id: StringName) -> void:
	var next: StringName = id if VARIANTS.has(id) else &"kohaku"
	if next != _variant:
		_variant = next
		if is_inside_tree():
			_keep_textures()
		_apply_stage()


## Show a second koi this far to the side (0 = none), for the column wrap.
func set_wrap_offset(x: float) -> void:
	_wrap_x = x
	_ghost.visible = x != 0.0


## Forget running animations (new run).
func reset() -> void:
	_velocity = Vector2.ZERO
	_squash_t = SQUASH_TIME
	_flash_t = -1.0
	_slipping = false
	_charm = false
	set_wrap_offset(0.0)
	advance(0.0)


## Move the animation clocks on and update the picture.
func advance(delta: float) -> void:
	_time += delta * (0.55 if _reduced else 1.0)
	if _squash_t < SQUASH_TIME:
		_squash_t += delta
	if _flash_t >= 0.0:
		_flash_t += delta
		if _flash_t >= FLASH_TIME:
			_flash_t = -1.0

	var tilt: float = clampf(_velocity.x / Config.MOVE_SPEED, -1.0, 1.0) * MAX_TILT
	if _slipping and not _reduced:
		tilt += sin(_time * 19.0) * SLIP_WOBBLE
	var body_scale: Vector2 = _body_scale()
	_body.rotation = tilt
	_body.scale = body_scale
	_ghost.rotation = tilt
	_ghost.scale = body_scale
	_ghost.position = Vector2(_wrap_x, 0.0)
	_material.set_shader_parameter(&"phase", _time)

	# The effect layers are only redrawn while something is on them.
	var busy: bool = _charm or _slipping or _flash_t >= 0.0
	if busy or _fx_dirty:
		_under.queue_redraw()
		_over.queue_redraw()
		_fx_dirty = busy


# ==============================================================================
# Set-up
# ==============================================================================

## Loads the current variant only; the previous one is let go.
func _keep_textures() -> void:
	var kept: Array[Texture2D] = []
	for stage in STAGE_COUNT:
		kept.append(load(BODY_PATH % [stage, _variant]) as Texture2D)
		kept.append(load(GOLD_PATH % stage) as Texture2D)
	_kept = kept


func _apply_stage() -> void:
	var texture := load(BODY_PATH % [_stage, _variant]) as Texture2D
	var mesh: ArrayMesh = _mesh_for(_stage)
	_body.mesh = mesh
	_body.texture = texture
	_ghost.mesh = mesh
	_ghost.texture = texture
	for i in SHAPE_PARAMS.size():
		_material.set_shader_parameter(SHAPE_PARAMS[i], SHAPES[_stage][i])
	_material.set_shader_parameter(&"gold_tex", load(GOLD_PATH % _stage))
	_apply_gold()
	_apply_look()


func _apply_gold() -> void:
	# The dragon is always mostly gold; less so where the leaf would hide the variety.
	var gold: float = _gold
	if _stage >= 4:
		gold = maxf(_gold, 0.9) if _variant == &"kohaku" or _variant == &"ogon" else 0.35
	_material.set_shader_parameter(&"gold", gold)


## Values that depend on the accessibility settings.
func _apply_look() -> void:
	var calm: float = 0.45 if _reduced else 1.0
	for param in [&"tail_bend", &"sway", &"flap"]:
		var value: float = SHAPES[_stage][SHAPE_PARAMS.find(param)]
		_material.set_shader_parameter(param, value * calm)
	_material.set_shader_parameter(&"shimmer", 0.0 if _reduced else 1.0)
	_material.set_shader_parameter(&"outline", 1.0 if _contrast else 0.0)


func _read_settings() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		_reduced = settings.get("reduced_motion") == true
		_contrast = settings.get("high_contrast") == true
	_apply_look()


func _on_setting_changed(_key: StringName) -> void:
	_read_settings()


## A flat grid over the stage's rectangle, built once per stage.
static func _mesh_for(stage: int) -> ArrayMesh:
	if _meshes.has(stage):
		return _meshes[stage]
	var rect: Rect2 = RECTS[stage]
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in ROWS + 1:
		for col in COLUMNS + 1:
			var uv := Vector2(float(col) / COLUMNS, float(row) / ROWS)
			verts.append(rect.position + uv * rect.size)
			uvs.append(uv)
	for row in ROWS:
		for col in COLUMNS:
			var a: int = row * (COLUMNS + 1) + col
			var b: int = a + COLUMNS + 1
			indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[stage] = mesh
	return mesh


## Squash right after a bounce, stretch while rising fast, pulse while evolving.
func _body_scale() -> Vector2:
	var strength: float = 0.35 if _reduced else 1.0
	var rise: float = clampf(-_velocity.y / 1400.0, 0.0, 1.0) * strength
	var sx: float = 1.0 - 0.07 * rise
	var sy: float = 1.0 + 0.12 * rise
	if _squash_t < SQUASH_TIME:
		# Starts squashed (wide and short), overshoots into a stretch, settles.
		var p: float = _squash_t / SQUASH_TIME
		var w: float = cos(p * TAU) * (1.0 - p) * 0.22 * strength
		sx += w
		sy -= w
	if _flash_t >= 0.0 and not _reduced:
		var pulse: float = sin(_flash_t / FLASH_TIME * PI) * 0.15
		sx += pulse
		sy += pulse
	return Vector2(sx, sy)


# ==============================================================================
# Effects
# ==============================================================================

func _draw_under() -> void:
	_draw_effects_under(Vector2.ZERO)
	if _wrap_x != 0.0:
		_draw_effects_under(Vector2(_wrap_x, 0.0))


func _draw_over() -> void:
	if not _slipping:
		return
	_draw_slip(Vector2.ZERO)
	if _wrap_x != 0.0:
		_draw_slip(Vector2(_wrap_x, 0.0))


## Evolution flash (none with reduced motion) and wind charm swirls.
func _draw_effects_under(at: Vector2) -> void:
	if _flash_t >= 0.0 and not _reduced:
		var p: float = _flash_t / FLASH_TIME
		var fade: float = 1.0 - p
		_stamp(_under, GlowTex, at, lerpf(70.0, 210.0, p), 0.0, Color(1, 1, 1, fade))
		_stamp(_under, RippleTex, at, lerpf(60.0, 360.0, p), p * 2.0, Color(Palette.GOLD, fade))
		_stamp(_under, RippleTex, at, lerpf(40.0, 270.0, p), -p * 3.0, Color(Palette.INK, 0.7 * fade))
	if _charm:
		var spin: float = 0.0 if _reduced else _time * 6.0
		_stamp(_under, WindTex, at, 130.0, spin, Color(1, 1, 1, 0.95))
		_stamp(_under, WindTex, at + Vector2(0.0, 26.0), 170.0, -spin * 0.7, Color(1, 1, 1, 0.6))
		for k in 5:
			var x: float = (float(k) - 2.0) * 14.0
			var length: float = 50.0 + (0.0 if _reduced else 22.0 * sin(_time * 12.0 + float(k) * 2.0))
			_under.draw_line(at + Vector2(x, 45.0), at + Vector2(x, 45.0 + length),
					Color(Palette.TEAL_LIGHT, 0.7), 3.0, true)


## Water drops flung off both sides of a slipping koi.
func _draw_slip(at: Vector2) -> void:
	for i in SLIP_DROPS:
		var f: float = float(i) / SLIP_DROPS
		if not _reduced:
			f = fmod(_time * 1.7 + f, 1.0)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var pos := at + Vector2(side * (19.0 + 22.0 * f), -22.0 + 8.0 * float(i) + 26.0 * f * f)
		_stamp(_over, DropletTex, pos, 15.0 - 5.0 * f, -side * 0.6, Color(1, 1, 1, 1.0 - f * f))


## Draw a texture centred on [param at], [param width] pixels wide.
func _stamp(on: Node2D, texture: Texture2D, at: Vector2, width: float, angle: float, color: Color) -> void:
	var size := Vector2(width, width * texture.get_height() / float(texture.get_width()))
	on.draw_set_transform(at, angle, Vector2.ONE)
	on.draw_texture_rect(texture, Rect2(-size * 0.5, size), false, color)
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
