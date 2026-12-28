extends Node2D
## A pooled platform: rock, lily pad, drifting log, crumbling slab or slippery
## rock, painted in the skin of the biome it was made for.
##
## The node origin is the top centre of the landing surface. Textures come from
## tools/art/platforms/gen.py; MARGIN, ART_TOP, ART_HEIGHT and CUTS match it.
## The shape tells the kind in every skin, so colour is never the only sign.

const Config := preload("res://scripts/config.gd")
const Biomes := preload("res://scripts/biomes.gd")
const ColorMarks := preload("res://scripts/color_marks.gd")

enum Kind { ROCK, LILY_PAD, LOG, CRUMBLING, WET_ROCK }

# --- Tunables ----------------------------------------------------------------

## Base half width per Kind (index = enum value). +/- WIDTH_JITTER is added.
const HALF_WIDTHS: Array[float] = [62.0, 52.0, 78.0, 56.0, 62.0]
const WIDTH_JITTER := 6.0
## Log drift speed range, px/s (difficulty 0 .. 1).
const LOG_SPEED_MIN := 70.0
const LOG_SPEED_MAX := 190.0
## Duration of the landing nudge / lily pad dip, seconds.
const DIP_TIME := 0.38
## Dip depth (px) for the lily pad and for every other kind.
const LILY_DIP := 9.0
const OTHER_DIP := 2.5
## Duration of the crumble animation, seconds.
const CRUMBLE_TIME := 0.5

## Texture names, indexed by Biomes.Look and by Kind.
const SKIN_NAMES: Array[String] = ["water", "mountain", "sky", "space"]
const KIND_NAMES: Array[String] = ["rock", "lily", "log", "crumble", "wet"]
const ROCK_VARIANTS := 3
## Area of a texture round the origin, for the base half width of its kind.
const MARGIN := 16.0
const ART_TOP := -18.0
const ART_HEIGHT := 70.0
## Gaps of the crumbling slab: x as a fraction of the half width, then the
## zig-zag (dx, y) from top to bottom. The pieces are cut along these lines.
const CUTS: Array[float] = [-0.5, 0.02, 0.5]
const ZIG: Array[Vector2] = [Vector2(0, -18), Vector2(-4, -2), Vector2(5, 8),
		Vector2(-5, 17), Vector2(3, 26), Vector2(0, 52)]

# --- Public state (part of the contract) -------------------------------------

var kind: int = Kind.ROCK
var half_width: float = 62.0
## False = cannot be landed on (crumbled or in the pool).
var active := true

# --- Private state -----------------------------------------------------------

var _skin: int = Biomes.Look.WATER
var _seed := 0
var _dir := 1.0
var _speed := 0.0
## Vertical draw offset (px) used by the landing nudge; never moves `position`.
var _dip := 0.0
## Seconds since the landing nudge started (-1 = not running).
var _dip_t := -1.0
## Seconds since the crumble started (-1 = not running).
var _crumble_t := -1.0
var _texture: Texture2D
var _reduced := false
var _contrast := false
var _marks := false
## Crumbling slab chunks: outline round each centre, texture coordinates, centre.
var _pieces: Array[PackedVector2Array] = []
var _piece_uvs: Array[PackedVector2Array] = []
var _piece_centers := PackedVector2Array()


func _ready() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect("changed", _on_setting_changed)
	_read_settings()
	# If the scene is used without setup() (e.g. in the editor) show it anyway.
	if _texture == null:
		half_width = HALF_WIDTHS[kind]
		_load_art()
	_apply_processing()


# ==============================================================================
# Public interface
# ==============================================================================

## (Re)initialise this pooled node as a platform of [param p_kind] at
## [param p_position]. [param difficulty] is 0..1; [param biome] (Biomes.Id)
## picks the skin.
func setup(p_kind: int, p_position: Vector2, difficulty: float, biome: int = 0) -> void:
	kind = p_kind
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var base_width: float = HALF_WIDTHS[kind]
	half_width = base_width + rng.randf_range(-WIDTH_JITTER, WIDTH_JITTER)
	_seed = rng.randi()

	# Reset every piece of transient state left over from the previous life.
	active = true
	visible = true
	modulate = Color.WHITE
	rotation = 0.0
	scale = Vector2.ONE
	_dip = 0.0
	_dip_t = -1.0
	_crumble_t = -1.0

	# The log drifts; its direction is random and its speed grows with difficulty.
	_dir = 1.0 if rng.randf() < 0.5 else -1.0
	_speed = lerpf(LOG_SPEED_MIN, LOG_SPEED_MAX, clampf(difficulty, 0.0, 1.0))
	position = p_position
	if kind == Kind.LOG:
		position.x = clampf(position.x, half_width, Config.WORLD_WIDTH - half_width)

	_skin = Biomes.skin_for(biome)
	_load_art()
	_apply_processing()


func top_y() -> float:
	return position.y


## Kind-specific reaction to the koi landing on this platform.
func on_bounced(player: Node2D) -> void:
	match kind:
		Kind.CRUMBLING:
			if not active:
				return
			# Unusable at once; the pieces then fall apart and fade out.
			active = false
			_crumble_t = 0.0
			AudioManager.play_sfx(&"crumble")
		Kind.WET_ROCK:
			if player != null and player.has_method("apply_slip"):
				player.apply_slip()
			AudioManager.play_sfx(&"slip")
			_dip_t = 0.0
		_:
			_dip_t = 0.0
	_apply_processing()


## Hide and stop everything; the node goes back to the pool.
func deactivate() -> void:
	active = false
	visible = false
	_dip = 0.0
	_dip_t = -1.0
	_crumble_t = -1.0
	modulate = Color.WHITE
	set_process(false)
	set_physics_process(false)


# ==============================================================================
# Processing
# ==============================================================================

## Enable only the processing that is needed. Only the log uses physics frames.
func _apply_processing() -> void:
	var animating: bool = _dip_t >= 0.0 or _crumble_t >= 0.0
	set_process(animating and visible)
	set_physics_process(kind == Kind.LOG and visible)


## Drifting log: bounce between the column edges.
func _physics_process(delta: float) -> void:
	if kind != Kind.LOG:
		return
	position.x += _dir * _speed * delta
	if position.x <= half_width:
		position.x = half_width
		_dir = 1.0
	elif position.x >= Config.WORLD_WIDTH - half_width:
		position.x = Config.WORLD_WIDTH - half_width
		_dir = -1.0


## Landing nudge and crumble animations (driven by timers, not tweens).
func _process(delta: float) -> void:
	if _dip_t >= 0.0:
		_dip_t += delta
		var p: float = _dip_t / DIP_TIME
		if p >= 1.0:
			_dip_t = -1.0
			_dip = 0.0
		else:
			# Quick dip, then a decaying spring-back wobble.
			var amp: float = LILY_DIP if kind == Kind.LILY_PAD else OTHER_DIP
			if _reduced:
				amp *= 0.4
			_dip = amp * (1.0 - p) * sin(p * PI * 3.0)
		queue_redraw()
	if _crumble_t >= 0.0:
		_crumble_t += delta
		var q: float = _crumble_t / CRUMBLE_TIME
		if q >= 1.0:
			_crumble_t = -1.0
			visible = false
		else:
			# Stay opaque for the first third, then fade out.
			modulate.a = clampf(1.0 - (q - 0.3) / 0.7, 0.0, 1.0)
		queue_redraw()
	if _dip_t < 0.0 and _crumble_t < 0.0:
		set_process(false)


# ==============================================================================
# Art
# ==============================================================================

## Pick the texture for kind, skin and contrast, and cut the chunks if needed.
func _load_art() -> void:
	var art_name: String = KIND_NAMES[kind]
	if kind == Kind.ROCK:
		art_name += str(_seed % ROCK_VARIANTS)
	var suffix: String = "_hc" if _contrast else ""
	_texture = load("res://assets/art/platforms/%s_%s%s.webp" % [SKIN_NAMES[_skin], art_name, suffix])
	_pieces = []
	_piece_uvs = []
	_piece_centers = PackedVector2Array()
	if kind == Kind.CRUMBLING:
		_cut_pieces()
	queue_redraw()


## The texture's area for the base half width of this kind.
func _art_rect() -> Rect2:
	var side: float = HALF_WIDTHS[kind] + MARGIN
	return Rect2(-side, ART_TOP, side * 2.0, ART_HEIGHT)


## Split the slab's texture along the painted gaps.
func _cut_pieces() -> void:
	var rect: Rect2 = _art_rect()
	var lines: Array[PackedVector2Array] = []
	lines.append(PackedVector2Array([rect.position, Vector2(rect.position.x, rect.end.y)]))
	for cut in CUTS:
		var line := PackedVector2Array()
		for point in ZIG:
			line.append(point + Vector2(cut * HALF_WIDTHS[kind], 0.0))
		lines.append(line)
	lines.append(PackedVector2Array([Vector2(rect.end.x, rect.position.y), rect.end]))
	for i in lines.size() - 1:
		var outline: PackedVector2Array = lines[i].duplicate()
		var right: PackedVector2Array = lines[i + 1].duplicate()
		right.reverse()
		outline.append_array(right)
		var centre := Vector2((lines[i][0].x + lines[i + 1][0].x) * 0.5, 13.0)
		var local := PackedVector2Array()
		var uvs := PackedVector2Array()
		for point in outline:
			local.append(point - centre)
			uvs.append((point - rect.position) / rect.size)
		_pieces.append(local)
		_piece_uvs.append(uvs)
		_piece_centers.append(centre)


func _draw() -> void:
	if _texture == null:
		return
	# The jittered width stretches the picture; some are mirrored for variety.
	var stretch := Vector2(half_width / HALF_WIDTHS[kind], 1.0)
	if kind != Kind.LOG and kind != Kind.WET_ROCK and (_seed >> 3) % 2 == 1:
		stretch.x = -stretch.x
	if _crumble_t >= 0.0:
		_draw_falling(stretch)
	else:
		draw_set_transform(Vector2(0.0, _dip), 0.0, stretch)
		draw_texture_rect(_texture, _art_rect(), false)
		if _marks:
			draw_set_transform(Vector2(0.0, _dip))
			ColorMarks.draw_lines(self, mark_lines(), _mark_color())
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The pattern of this kind for the colour blindness marks.
func mark_lines() -> Array[PackedVector2Array]:
	match kind:
		Kind.LOG:
			return ColorMarks.arrows(half_width)
		Kind.CRUMBLING:
			return ColorMarks.dashes(half_width, CUTS)
		Kind.WET_ROCK:
			return ColorMarks.wave(half_width)
	return ColorMarks.plain(half_width)


func _mark_color() -> Color:
	match kind:
		Kind.LOG:
			return ColorMarks.MOVING_COLOR
		Kind.CRUMBLING:
			return ColorMarks.BREAKING_COLOR
		Kind.WET_ROCK:
			return ColorMarks.SLIPPERY_COLOR
	return ColorMarks.SAFE_COLOR


## Each chunk drifts sideways, falls with gravity and spins.
func _draw_falling(stretch: Vector2) -> void:
	var t: float = clampf(_crumble_t / CRUMBLE_TIME, 0.0, 1.0)
	var white := PackedColorArray([Color.WHITE])
	for i in _pieces.size():
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var drift := Vector2(side * (10.0 + 8.0 * float(i)) * t, 260.0 * t * t * (0.8 + 0.25 * float(i)))
		var spin: float = side * (0.3 + 0.2 * float(i)) * t * (0.3 if _reduced else 1.0)
		draw_set_transform(_piece_centers[i] * stretch + drift + Vector2(0.0, _dip), spin, stretch)
		draw_polygon(_pieces[i], white, _piece_uvs[i], _texture)


# ==============================================================================
# Settings
# ==============================================================================

func _read_settings() -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		_reduced = settings.get("reduced_motion") == true
		_contrast = settings.get("high_contrast") == true
		_marks = settings.get("color_marks") == true
		if _texture != null:
			_load_art()


func _on_setting_changed(_key: StringName) -> void:
	_read_settings()
