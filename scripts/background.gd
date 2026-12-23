extends CanvasLayer
## Painted ink-wash backdrop of the journey, one set of textures per biome.
##
## `game.gd` calls `set_scroll(camera_y, height_m)` every physics frame. Menus
## call `show_biome(height_m)` (or nothing) and the scene drifts on its own.
##
## Each biome is drawn as: sky (full screen wash), vista (large painting that
## sinks slowly while the koi climbs through the biome), props (small paintings
## scattered in repeating vertical tiles) and accents (ripples, spray, snow,
## stars). Near the end of a biome the next one is drawn on top, fading in.
## The textures of the current and next biome only are kept in memory.
## The art comes from tools/art/background/make_art.py.

## The biome or the cross-fade changed (the side walls follow this).
signal mood_changed(biome: int, blend: float)

const Config := preload("res://scripts/config.gd")
const Biomes := preload("res://scripts/biomes.gd")

const ART := "res://assets/art/background/"

# --- Tunables ----------------------------------------------------------------

## Idle drift of the scene (px/s) while `set_scroll` is not being called.
const IDLE_SPEED := 14.0
## How quickly the displayed scroll/height follow the requested values (1/s).
const SMOOTHING := 18.0
## Size of the vista paintings.
const VISTA_SIZE := Vector2(720.0, 1280.0)
## Metres the last biome needs for its vista to sink all the way.
const LAST_BIOME_SPAN := 900.0
## How far side props reach beyond the column border (px).
const SIDE_BLEED := 24.0
## Lanes of a prop: free in the column, or hugging the left, right or either side.
const FREE := 0
const LEFT := -1
const RIGHT := 1
const BOTH := 2
## Share of the column width a one-sided prop reaches outside it.
const ONE_SIDE_OUT := 0.25
## Share of the parallax movement that stays with reduced motion.
const CALM_PARALLAX := 0.4
## Layer opacity with high contrast.
const CONTRAST_VISTA := 0.45
const CONTRAST_PROPS := 0.35

## Props: [texture letter, lane, parallax, tile height, opacity, scale,
## sideways drift in px/s]. Listed back to front.
## Accents: [kind, count, colour]; petals are snow flakes in pink.
const LOOKS: Array[Dictionary] = [
	{  # Pond
		"key": "pond", "drift": 460.0,
		"props": [["d", FREE, 0.07, 1500.0, 0.6, 0.85, 0.0],
			["c", FREE, 0.16, 760.0, 0.55, 0.8, 4.0],
			["b", BOTH, 0.24, 940.0, 0.9, 1.0, 0.0],
			["a", BOTH, 0.34, 1180.0, 0.95, 1.0, 0.0]],
		"fx": ["ripple", 9, Color(0.97, 0.98, 0.93, 0.75)],
	},
	{  # River
		"key": "river", "drift": 340.0,
		"props": [["d", FREE, 0.07, 1300.0, 0.7, 0.9, 0.0],
			["c", FREE, 0.14, 700.0, 0.7, 1.3, 9.0],
			["b", BOTH, 0.26, 820.0, 0.95, 1.0, 0.0],
			["a", BOTH, 0.34, 1020.0, 0.95, 1.0, 0.0]],
		"fx": ["petal", 14, Color(0.93, 0.62, 0.66, 0.9)],
	},
	{  # Gorge
		"key": "gorge", "drift": 260.0,
		"props": [["d", LEFT, 0.08, 1200.0, 0.55, 0.9, 0.0],
			["c", FREE, 0.16, 660.0, 0.6, 1.2, 11.0],
			["a", BOTH, 0.26, 860.0, 0.9, 0.95, 0.0],
			["b", BOTH, 0.36, 1140.0, 0.9, 0.95, 0.0]],
		"fx": ["streak", 22, Color(0.98, 1.0, 0.98, 0.6)],
	},
	{  # Summit
		"key": "summit", "drift": 260.0,
		"props": [["d", FREE, 0.08, 1300.0, 0.6, 0.9, 0.0],
			["c", FREE, 0.14, 720.0, 0.75, 1.1, 7.0],
			["a", BOTH, 0.26, 960.0, 0.9, 0.75, 0.0],
			["b", BOTH, 0.36, 1220.0, 0.9, 0.75, 0.0]],
		"fx": ["snow", 34, Color(1.0, 1.0, 1.0, 0.85)],
	},
	{  # Sky
		"key": "sky", "drift": 240.0,
		"props": [["c", FREE, 0.10, 620.0, 0.8, 1.0, 16.0],
			["b", FREE, 0.18, 760.0, 0.75, 0.9, 10.0],
			["a", FREE, 0.32, 900.0, 0.85, 1.3, 7.0]],
		"fx": ["wisp", 7, Color(1.0, 0.98, 0.94, 0.45)],
	},
	{  # Edge of space
		"key": "orbit", "drift": 260.0,
		"props": [["b", FREE, 0.12, 700.0, 0.8, 1.2, 12.0],
			["c", FREE, 0.07, 1500.0, 0.9, 1.0, 0.0],
			["a", FREE, 0.18, 1700.0, 0.9, 1.1, 5.0]],
		"fx": ["star", 16, Color(0.85, 0.92, 1.0, 0.85)],
	},
	{  # Solar system
		"key": "solar", "drift": 220.0,
		"props": [["c", FREE, 0.09, 1100.0, 0.75, 0.9, 2.0],
			["a", LEFT, 0.12, 1500.0, 0.8, 0.65, 0.0],
			["b", RIGHT, 0.24, 1800.0, 0.85, 0.6, 0.0]],
		"fx": ["star", 18, Color(1.0, 0.95, 0.85, 0.85)],
	},
	{  # Galaxy
		"key": "galaxy", "drift": 180.0,
		"props": [["a", FREE, 0.10, 900.0, 0.65, 1.2, 3.0],
			["b", FREE, 0.16, 1100.0, 0.6, 1.1, 2.0],
			["c", FREE, 0.24, 1300.0, 0.85, 0.9, 0.0]],
		"fx": ["star", 24, Color(0.9, 0.9, 1.0, 0.9)],
	},
	{  # Deep space
		"key": "deep", "drift": 160.0,
		"props": [["c", FREE, 0.09, 640.0, 0.55, 0.7, 2.0],
			["b", FREE, 0.15, 1080.0, 0.65, 0.9, 1.0],
			["a", FREE, 0.22, 1360.0, 0.75, 1.0, 1.5]],
		"fx": ["star", 16, Color(1.0, 0.62, 0.52, 0.8)],
	},
]

## Texture file of each accent kind.
const FX_TEXTURES := {
	"ripple": "fx_ripple", "streak": "fx_streak", "wisp": "fx_streak",
	"snow": "fx_snow", "petal": "fx_snow", "star": "fx_star",
}

# --- State -------------------------------------------------------------------

var _canvas: Node2D
var _has_scroll := false
var _target_scroll := 0.0
var _scroll := 0.0      # smoothed scroll in px, grows as the koi climbs
var _target_height := 0.0
var _height := 0.0      # smoothed height in metres
var _time := 0.0
var _high_contrast := false
var _reduced_motion := false
var _sent_biome := -1
var _sent_blend := -1.0

var _cache: Dictionary = {}     # path -> Texture2D
var _pending: Dictionary = {}   # path -> true while loading in a thread
## A web build without threads would decode every threaded request at once, so
## there the files wait in _queue and are loaded one per frame.
var _one_per_frame := OS.has_feature("web") and not OS.has_feature("threads")
var _queue: Array[String] = []
var _wanted: Array[int] = []    # biomes whose textures are kept
var _paths: Array = []          # texture paths of each biome, see _biome_paths()


func _enter_tree() -> void:
	add_to_group(&"koi_background")


func _ready() -> void:
	_canvas = get_node("Canvas") as Node2D
	for biome in LOOKS.size():
		_paths.append(_biome_paths(biome))
	_canvas.draw.connect(_on_canvas_draw)
	get_viewport().size_changed.connect(_canvas.queue_redraw)
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect(&"changed", _on_settings_changed)
		_read_settings(settings)
	_update_textures()
	_canvas.queue_redraw()


func _exit_tree() -> void:
	# Collect unfinished loads so that nothing is left behind.
	for path: String in _pending.keys():
		ResourceLoader.load_threaded_get(path)
	_pending.clear()


## Called by game.gd every physics frame. `camera_y` is the world Y of the
## camera centre (decreases while climbing), `height_m` the metres climbed.
func set_scroll(camera_y: float, height_m: float) -> void:
	if not _has_scroll:
		# First call: snap so the scene does not slide in from the idle state.
		_has_scroll = true
		_scroll = -camera_y
		_height = height_m
	_target_scroll = -camera_y
	_target_height = height_m


## For menus: shows the scenery of a height and lets it drift.
func show_biome(height_m: float) -> void:
	_has_scroll = false
	_height = maxf(height_m, 0.0)
	_target_height = _height
	if _canvas != null:
		_update_textures()
		_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not _reduced_motion:
		_time += delta
	if _has_scroll:
		var w: float = clampf(delta * SMOOTHING, 0.0, 1.0)
		_scroll = lerpf(_scroll, _target_scroll, w)
		_height = lerpf(_height, _target_height, w)
	elif not _reduced_motion:
		_scroll += IDLE_SPEED * delta
	_update_textures()
	if not _queue.is_empty():
		_texture(_queue[0])
	if _canvas != null:
		_canvas.queue_redraw()


func _on_settings_changed(_key: StringName) -> void:
	_read_settings(get_node("/root/Settings"))
	_canvas.queue_redraw()


func _read_settings(settings: Node) -> void:
	_high_contrast = bool(settings.get(&"high_contrast"))
	_reduced_motion = bool(settings.get(&"reduced_motion"))


# --- Textures ----------------------------------------------------------------

## Sky, vista and accent first, then one texture per prop.
func _biome_paths(biome: int) -> Array[String]:
	var look: Dictionary = LOOKS[biome]
	var key: String = look["key"]
	var fx: Array = look["fx"]
	var paths: Array[String] = []
	paths.append(ART + key + "_sky.webp")
	paths.append(ART + key + "_vista.webp")
	paths.append(ART + str(FX_TEXTURES[fx[0]]) + ".webp")
	for prop: Array in look["props"]:
		paths.append(ART + key + "_" + str(prop[0]) + ".webp")
	return paths


## Keeps the current biome loaded, loads the next one in the background and
## frees the others. Also tells listeners when the mood changes.
func _update_textures() -> void:
	var biome: int = Biomes.biome_at(_height)
	var blend: float = snappedf(Biomes.blend_at(_height), 0.01)
	for path: String in _pending.keys():
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_cache[path] = ResourceLoader.load_threaded_get(path)
			_pending.erase(path)
			_release_unused()
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.erase(path)

	if biome != _sent_biome:
		_wanted = [biome]
		if biome + 1 < LOOKS.size():
			_wanted.append(biome + 1)
		_release_unused()
		_queue.clear()
		if biome + 1 < LOOKS.size():
			for path: String in _paths[biome + 1]:
				if not _cache.has(path) and not _pending.has(path):
					if _one_per_frame:
						_queue.append(path)
					elif ResourceLoader.load_threaded_request(path) == OK:
						_pending[path] = true

	if biome != _sent_biome or not is_equal_approx(blend, _sent_blend):
		_sent_biome = biome
		_sent_blend = blend
		mood_changed.emit(biome, blend)


func _release_unused() -> void:
	var keep: Dictionary = {}
	for biome in _wanted:
		for path: String in _paths[biome]:
			keep[path] = true
	for path: String in _cache.keys():
		if not keep.has(path):
			_cache.erase(path)


## The texture at `path`; waits for it if it is not ready yet.
func _texture(path: String) -> Texture2D:
	if not _cache.has(path):
		_queue.erase(path)
		if _pending.has(path):
			_pending.erase(path)
			_cache[path] = ResourceLoader.load_threaded_get(path)
		else:
			_cache[path] = load(path)
	return _cache[path] as Texture2D


# --- Drawing -----------------------------------------------------------------

## Deterministic pseudo random number in [0, 1) from two integers.
func _hash01(i: int, salt: int) -> float:
	return fposmod(sin(float(i * 131 + salt * 7919) * 12.9898 + 78.233) * 43758.5453, 1.0)


func _on_canvas_draw() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var biome: int = Biomes.biome_at(_height)
	var blend: float = Biomes.blend_at(_height)
	if blend < 0.999:
		_draw_biome(view, biome, 1.0)
	if blend > 0.001:
		_draw_biome(view, biome + 1, blend)


func _draw_biome(view: Vector2, biome: int, alpha: float) -> void:
	var look: Dictionary = LOOKS[biome]
	var paths: Array = _paths[biome]
	var column_left: float = (view.x - Config.WORLD_WIDTH) * 0.5

	# The sky is never squashed: short windows crop it, tall ones stretch it a little.
	var sky: Texture2D = _texture(paths[0])
	if sky != null:
		var height: float = maxf(view.y, VISTA_SIZE.y)
		_draw_painting(view, sky, column_left, (view.y - height) * 0.5, height, alpha)

	var sink: float = _vista_sink(biome, float(look["drift"]))
	var vista: Texture2D = _texture(paths[1])
	if vista != null:
		var strength: float = CONTRAST_VISTA if _high_contrast else 1.0
		# The vista sits on the bottom of tall screens and is centred on short ones.
		var y: float = view.y - VISTA_SIZE.y
		if y < 0.0:
			y *= 0.5
		_draw_painting(view, vista, column_left, y + sink, VISTA_SIZE.y, alpha * strength)

	var props: Array = look["props"]
	for i in props.size():
		var prop: Array = props[i]
		var texture: Texture2D = _texture(paths[3 + i])
		if texture != null:
			_draw_props(view, texture, prop, biome * 10 + i, column_left, alpha)

	if not _high_contrast:
		_draw_accents(view, look["fx"], _texture(paths[2]), column_left, sink, alpha)


## How far down the vista has moved: 0 at the start of the biome.
func _vista_sink(biome: int, drift: float) -> float:
	var start: float = Biomes.START_HEIGHTS[biome]
	var span: float = LAST_BIOME_SPAN
	if biome + 1 < Biomes.START_HEIGHTS.size():
		span = Biomes.START_HEIGHTS[biome + 1] - start
	var progress: float = clampf((_height - start) / span, 0.0, 1.0)
	return progress * drift * (CALM_PARALLAX if _reduced_motion else 1.0)


## A painting as wide as the column; wider windows get mirrored copies at the sides.
func _draw_painting(view: Vector2, texture: Texture2D, column_left: float, y: float,
		height: float, alpha: float) -> void:
	var copies: int = ceili(maxf(column_left, 0.0) / VISTA_SIZE.x)
	for i in range(-copies, copies + 1):
		var flip: bool = absi(i) % 2 == 1
		_draw_sprite(texture, Vector2(column_left + float(i) * VISTA_SIZE.x, y),
				Vector2(VISTA_SIZE.x, height), flip, alpha)


## Draws a texture with its top-left corner at `at`, optionally mirrored.
func _draw_sprite(texture: Texture2D, at: Vector2, size: Vector2, flip: bool,
		alpha: float) -> void:
	if flip:
		_canvas.draw_set_transform(Vector2(at.x + size.x, at.y), 0.0, Vector2(-1.0, 1.0))
	else:
		_canvas.draw_set_transform(at, 0.0, Vector2.ONE)
	_canvas.draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, alpha))
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One prop per vertical tile, at a position derived from the tile number.
func _draw_props(view: Vector2, texture: Texture2D, prop: Array, salt: int,
		column_left: float, alpha: float) -> void:
	var lane: int = prop[1]
	var parallax: float = prop[2]
	var tile: float = prop[3]
	var opacity: float = prop[4]
	var base_scale: float = prop[5]
	var speed: float = prop[6]
	if _reduced_motion:
		parallax *= CALM_PARALLAX
	if _high_contrast:
		opacity *= CONTRAST_PROPS
	var off: float = _scroll * parallax + _hash01(salt, 1) * tile
	var reach: float = float(texture.get_height()) * base_scale * 1.15
	var first: int = floori((-off - reach) / tile)
	var last: int = floori((view.y - off) / tile)
	for i in range(first, last + 1):
		var size: Vector2 = texture.get_size() * base_scale * (0.75 + 0.4 * _hash01(i, salt + 2))
		var y: float = float(i) * tile + off + _hash01(i, salt + 3) * tile * 0.4
		if y > view.y or y + size.y < 0.0:
			continue
		var x: float
		var flip: bool
		if lane != FREE:
			# Menus on wide windows have no walls to hide the cut side of a prop.
			if not _has_scroll and column_left > SIDE_BLEED and lane == BOTH:
				continue
			flip = lane == RIGHT or (lane == BOTH and posmod(i + salt, 2) == 1)
			var outside: float = SIDE_BLEED
			if lane != BOTH:
				outside = size.x * ONE_SIDE_OUT
			# Some stand further out than others, so that repeats look different.
			outside += _hash01(i, salt + 6) * size.x * 0.22
			x = column_left - outside
			if flip:
				x = column_left + Config.WORLD_WIDTH + outside - size.x
		else:
			flip = _hash01(i, salt + 4) > 0.5
			var span: float = Config.WORLD_WIDTH + size.x
			var start: float = _hash01(i, salt + 5) * Config.WORLD_WIDTH + size.x * 0.5
			x = column_left - size.x + fposmod(start + _time * speed, span)
		_draw_sprite(texture, Vector2(x, y), size, flip, alpha * opacity)


func _draw_accents(view: Vector2, fx: Array, texture: Texture2D, column_left: float,
		sink: float, alpha: float) -> void:
	if texture == null:
		return
	var kind: String = fx[0]
	var count: int = fx[1]
	var colour: Color = fx[2]
	colour.a *= alpha
	var size: Vector2 = texture.get_size()
	var width: float = Config.WORLD_WIDTH
	var scroll: float = _scroll * (CALM_PARALLAX if _reduced_motion else 1.0)
	for i in count:
		var u: float = _hash01(i, 11)
		var v: float = _hash01(i, 12)
		var w: float = _hash01(i, 13)
		var tint: Color = colour
		var centre := Vector2(column_left + u * width, v * view.y)
		var scale_by := Vector2.ONE
		var angle := 0.0
		match kind:
			"ripple":
				# Rings open on the water of the pond and sink with it.
				var age: float = fposmod(_time * (0.18 + w * 0.12) + v, 1.0)
				centre.y = view.y - VISTA_SIZE.y * (0.04 + 0.38 * v) + sink
				scale_by = Vector2.ONE * (0.3 + age * (0.5 + w * 0.5))
				tint.a *= sin(age * PI)
			"streak":
				# Falling spray in the middle of the column.
				centre.x = column_left + width * (0.27 + 0.46 * u)
				var fall: float = _time * (240.0 + w * 220.0) + scroll * 0.4
				centre.y = fposmod(v * (view.y + 200.0) + fall, view.y + 200.0) - 100.0
				scale_by = Vector2(0.4 + w * 0.6, 0.4 + u * 0.7)
				tint.a *= 0.4 + 0.6 * _hash01(i, 14)
			"wisp":
				centre.x = column_left + fposmod(u * width + _time * (20.0 + w * 30.0),
						width + 400.0) - 200.0
				centre.y = fposmod(v * view.y + scroll * 0.25, view.y)
				scale_by = Vector2(0.8, 0.8 + w * 1.2)
				angle = PI * 0.5
			"snow", "petal":
				centre.x += sin(_time * (0.6 + w) + u * TAU) * 26.0
				var drop: float = _time * (28.0 + w * 46.0) + scroll * 0.3
				centre.y = fposmod(v * view.y + drop, view.y)
				scale_by = Vector2.ONE * (0.25 + w * w * 0.55)
			"star":
				centre.y = fposmod(v * view.y + scroll * (0.03 + 0.05 * w), view.y)
				scale_by = Vector2.ONE * (0.2 + w * w * 0.45)
				tint.a *= 0.55 + 0.45 * sin(_time * (0.8 + w * 1.6) + u * TAU)
		_canvas.draw_set_transform(centre, angle, scale_by)
		_canvas.draw_texture(texture, -size * 0.5, tint)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
