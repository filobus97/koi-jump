extends Node2D
## The painted koi (or another species, the frog, sole or bass): five evolution stages,
## drawn with the origin at the centre of the body, nose up. Used by player.gd
## and by the menus.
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
const SPECIES_GOLD_PATH := "res://assets/art/koi/gold_%d_%s.webp"

const STAGE_COUNT := 5
## Koi colours first, then the other species; the order is not the shop's.
const VARIANTS: Array[StringName] = [&"kohaku", &"showa", &"asagi", &"ogon", &"tancho",
		&"salmon", &"puffer", &"tuna", &"swordfish", &"angler", &"frog",
		&"sole", &"bass"]

# --- Tunables ----------------------------------------------------------------

## Body shapes. The koi colours share &"koi"; every other variant has its own.
## "rects": area covered by each stage's texture (must match tools/art/koi/gen.py
## and species.py). "shapes": shader values per stage, in the order of SHAPE_PARAMS.
const SHAPE_PARAMS: Array[StringName] = [&"head_y", &"body_len", &"tail_y", &"tail_len",
		&"tail_bend", &"sway", &"waves", &"serpent", &"flap", &"body_half"]
const BODIES: Dictionary = {
	&"koi": {
		"rects": [Rect2(-40, -46, 80, 114), Rect2(-44, -46, 88, 136), Rect2(-58, -48, 116, 140), Rect2(-60, -68, 120, 180), Rect2(-68, -82, 136, 262)],
		"shapes": [
			[-35.0, 63.0, 24.0, 30.0, 8.0, 3.5, 3.5, 0.0, 0.16, 14.0],
			[-36.0, 64.0, 24.0, 50.0, 14.0, 4.0, 3.5, 0.0, 0.16, 15.0],
			[-37.0, 67.0, 26.0, 52.0, 15.0, 4.0, 3.5, 0.0, 0.17, 16.0],
			[-40.0, 82.0, 38.0, 58.0, 16.0, 5.0, 4.0, 0.0, 0.16, 17.0],
			[-24.0, 162.0, 128.0, 40.0, 7.0, 18.0, 7.0, 1.0, 0.09, 18.0],
		],
	},
	&"salmon": {
		"rects": [Rect2(-38, -52, 76, 114), Rect2(-40, -53, 80, 126), Rect2(-50, -55, 100, 132), Rect2(-54, -66, 108, 156), Rect2(-68, -86, 136, 266)],
		"shapes": [
			[-38.0, 66.0, 24.0, 23.0, 8.0, 3.8, 3.5, 0.0, 0.16, 16.0],
			[-39.0, 68.0, 25.0, 31.0, 12.0, 4.3, 3.5, 0.0, 0.16, 16.0],
			[-40.0, 70.0, 26.0, 35.0, 12.0, 4.3, 3.5, 0.0, 0.16, 17.0],
			[-41.0, 79.0, 34.0, 37.0, 12.0, 4.3, 3.5, 0.0, 0.16, 17.0],
			[-24.0, 162.0, 128.0, 40.0, 7.0, 18.0, 7.0, 1.0, 0.09, 18.0],
		],
	},
	&"puffer": {
		"rects": [Rect2(-42, -42, 84, 88), Rect2(-46, -44, 92, 96), Rect2(-52, -46, 104, 100), Rect2(-54, -66, 108, 132), Rect2(-68, -82, 136, 232)],
		"shapes": [
			[-30.0, 52.0, 18.0, 14.0, 4.0, 1.8, 3.5, 0.0, 0.16, 30.0],
			[-31.0, 54.0, 19.0, 20.0, 6.0, 2.3, 3.5, 0.0, 0.16, 31.0],
			[-31.0, 55.0, 20.0, 22.0, 6.0, 2.3, 3.5, 0.0, 0.16, 31.0],
			[-33.0, 62.0, 25.0, 24.0, 6.0, 2.3, 3.5, 0.0, 0.16, 31.0],
			[-24.0, 132.0, 98.0, 40.0, 7.0, 10.0, 7.0, 1.0, 0.09, 27.0],
		],
	},
	&"tuna": {
		"rects": [Rect2(-42, -46, 84, 112), Rect2(-50, -48, 100, 126), Rect2(-54, -50, 108, 132), Rect2(-58, -64, 116, 160), Rect2(-68, -82, 136, 262)],
		"shapes": [
			[-36.0, 66.0, 26.0, 19.0, 7.0, 3.0, 3.5, 0.0, 0.16, 21.0],
			[-37.0, 68.0, 27.0, 26.0, 10.0, 3.5, 3.5, 0.0, 0.16, 21.0],
			[-38.0, 70.0, 28.0, 29.0, 10.0, 3.5, 3.5, 0.0, 0.16, 22.0],
			[-40.0, 80.0, 36.0, 31.0, 10.0, 3.5, 3.5, 0.0, 0.16, 23.0],
			[-24.0, 162.0, 128.0, 40.0, 7.0, 17.0, 7.0, 1.0, 0.09, 21.0],
		],
	},
	&"swordfish": {
		"rects": [Rect2(-40, -78, 80, 144), Rect2(-50, -82, 100, 160), Rect2(-52, -84, 104, 166), Rect2(-56, -92, 112, 188), Rect2(-68, -116, 136, 296)],
		"shapes": [
			[-33.0, 63.0, 26.0, 22.0, 8.0, 3.2, 3.5, 0.0, 0.16, 15.0],
			[-34.0, 65.0, 27.0, 30.0, 12.0, 3.7, 3.5, 0.0, 0.16, 15.0],
			[-35.0, 67.0, 28.0, 33.0, 12.0, 3.7, 3.5, 0.0, 0.16, 15.0],
			[-37.0, 77.0, 36.0, 36.0, 12.0, 3.7, 3.5, 0.0, 0.16, 16.0],
			[-24.0, 162.0, 128.0, 40.0, 7.0, 18.0, 7.0, 1.0, 0.09, 18.0],
		],
	},
	&"angler": {
		"rects": [Rect2(-42, -62, 84, 108), Rect2(-46, -66, 92, 120), Rect2(-52, -70, 104, 126), Rect2(-56, -80, 112, 146), Rect2(-68, -100, 136, 280)],
		"shapes": [
			[-31.0, 57.0, 22.0, 18.0, 6.0, 2.4, 3.5, 0.0, 0.16, 27.0],
			[-32.0, 59.0, 23.0, 25.0, 9.0, 2.9, 3.5, 0.0, 0.16, 28.0],
			[-33.0, 61.0, 24.0, 29.0, 9.0, 2.9, 3.5, 0.0, 0.16, 28.0],
			[-35.0, 69.0, 30.0, 31.0, 9.0, 2.9, 3.5, 0.0, 0.16, 29.0],
			[-24.0, 162.0, 128.0, 40.0, 7.0, 17.0, 7.0, 1.0, 0.09, 19.0],
		],
	},
	&"frog": {
		"rects": [Rect2(-42, -40, 84, 92), Rect2(-44, -42, 88, 98), Rect2(-52, -44, 104, 102), Rect2(-54, -62, 108, 124), Rect2(-76, -84, 152, 174)],
		"shapes": [
			[-31.0, 60.0, 14.0, 30.0, 0.0, 1.0, 1.2, 0.0, 0.06, 24.0],
			[-31.93, 61.0, 14.0, 30.0, 0.0, 1.0, 1.2, 0.0, 0.06, 24.0],
			[-32.86, 63.0, 14.0, 30.0, 0.0, 1.0, 1.2, 0.0, 0.06, 24.0],
			[-33.48, 64.0, 14.0, 30.0, 0.0, 1.0, 1.2, 0.0, 0.06, 24.0],
			[-40.0, 83.0, 22.0, 40.0, 0.0, 1.6, 1.5, 0.0, 0.06, 33.0],
		],
	},
	&"bass": {
		"rects": [Rect2(-38, -46, 76, 100), Rect2(-42, -48, 84, 108), Rect2(-50, -50, 100, 114), Rect2(-54, -56, 108, 128), Rect2(-68, -82, 136, 262)],
		"shapes": [
			[-33.0, 60.0, 23.0, 16.0, 6.0, 3.0, 3.5, 0.0, 0.16, 19.0],
			[-34.0, 62.0, 24.0, 21.0, 9.0, 3.5, 3.5, 0.0, 0.16, 20.0],
			[-35.0, 64.0, 25.0, 23.0, 9.0, 3.5, 3.5, 0.0, 0.16, 21.0],
			[-37.0, 72.0, 31.0, 26.0, 9.0, 3.5, 3.5, 0.0, 0.16, 22.0],
			[-24.0, 162.0, 128.0, 40.0, 7.0, 17.0, 7.0, 1.0, 0.09, 20.0],
		],
	},
	&"sole": {
		"rects": [Rect2(-34, -40, 68, 88), Rect2(-38, -42, 76, 94), Rect2(-44, -46, 88, 102), Rect2(-48, -52, 96, 120), Rect2(-68, -82, 136, 262)],
		"shapes": [
			[-31.0, 56.0, 21.0, 14.0, 5.0, 2.6, 3.5, 0.0, 0.16, 17.0],
			[-32.0, 58.0, 22.0, 18.0, 7.0, 3.0, 3.5, 0.0, 0.16, 18.0],
			[-33.0, 60.0, 23.0, 20.0, 7.0, 3.0, 3.5, 0.0, 0.16, 19.0],
			[-35.0, 68.0, 29.0, 24.0, 7.0, 3.0, 3.5, 0.0, 0.16, 20.0],
			[-24.0, 154.0, 118.0, 40.0, 7.0, 16.0, 7.0, 1.0, 0.09, 20.0],
		],
	},
}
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
## The frog's hind legs: how far they stretch while rising and tuck after a bounce.
const KICK_STRETCH := 0.4
const KICK_TUCK := 0.2
## Upward speed (px/s) at which the legs are fully stretched.
const KICK_SPEED := 800.0

## False when the owner (the player) calls advance() itself.
var auto_advance := true
## False where only one stage is ever shown (the pond view): the textures of the
## other stages are not loaded. Set it before adding the node to the tree.
var keep_all_stages := true

# --- Private state -----------------------------------------------------------

static var _meshes: Dictionary = {}   # "body/stage" -> ArrayMesh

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
	_material.set_shader_parameter(&"kick", _leg_kick())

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
	for stage in (STAGE_COUNT if keep_all_stages else 0):
		kept.append(load(BODY_PATH % [stage, _variant]) as Texture2D)
		kept.append(_gold_texture(stage))
	_kept = kept


func _apply_stage() -> void:
	var texture := load(BODY_PATH % [_stage, _variant]) as Texture2D
	var mesh: ArrayMesh = _mesh_for(_body_id(), _stage)
	_body.mesh = mesh
	_body.texture = texture
	_ghost.mesh = mesh
	_ghost.texture = texture
	for i in SHAPE_PARAMS.size():
		_material.set_shader_parameter(SHAPE_PARAMS[i], _shape()[i])
	_material.set_shader_parameter(&"gold_tex", _gold_texture(_stage))
	_apply_gold()
	_apply_look()


func _apply_gold() -> void:
	# The dragon is always mostly gold; less so where the leaf would hide the variety.
	var gold: float = _gold
	if _stage >= 4:
		# The other species keep their own colours, so only a little leaf.
		gold = maxf(_gold, 0.9) if _variant == &"kohaku" or _variant == &"ogon" else 0.35
	_material.set_shader_parameter(&"gold", gold)


## Values that depend on the accessibility settings.
func _apply_look() -> void:
	var calm: float = 0.45 if _reduced else 1.0
	for param in [&"tail_bend", &"sway", &"flap"]:
		var value: float = _shape()[SHAPE_PARAMS.find(param)]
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


func _body_id() -> StringName:
	return _variant if BODIES.has(_variant) else &"koi"


func _shape() -> Array:
	return BODIES[_body_id()]["shapes"][_stage]


func _gold_texture(stage: int) -> Texture2D:
	if BODIES.has(_variant):
		return load(SPECIES_GOLD_PATH % [stage, _variant]) as Texture2D
	return load(GOLD_PATH % stage) as Texture2D


## Stretch (+) or tuck (-) of the frog's hind legs; nothing else has any.
func _leg_kick() -> float:
	if _variant != &"frog" or _reduced or _stage >= 4:
		return 0.0
	var kick: float = clampf(-_velocity.y / KICK_SPEED, 0.0, 1.0) * KICK_STRETCH
	if _squash_t < SQUASH_TIME:
		kick = lerpf(-KICK_TUCK, kick, _squash_t / SQUASH_TIME)
	return kick


## A flat grid over the stage's rectangle, built once per body and stage.
static func _mesh_for(body: StringName, stage: int) -> ArrayMesh:
	var key := "%s/%d" % [body, stage]
	if _meshes.has(key):
		return _meshes[key]
	var rect: Rect2 = BODIES[body]["rects"][stage]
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
	_meshes[key] = mesh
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
