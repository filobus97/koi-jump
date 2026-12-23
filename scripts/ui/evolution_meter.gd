extends Control
## The evolution indicator: an ink-painted fish that grows with the height climbed,
## with a gold mark under it at each stage. Near the end it grows whiskers, antlers
## and a mane, and as a dragon it undulates. Progress is told by length and
## shape, never by colour alone.
##
## Painted textures (tools/art/ui/meter_art.py) on a few strip meshes, redrawn at
## most REDRAW_FPS times a second and only while visible. With reduced motion it
## is still and only redraws on changes.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

const FISH_TEXTURE := preload("res://assets/art/ui/meter_fish.webp")
const DRAGON_TEXTURE := preload("res://assets/art/ui/meter_dragon.webp")
const PARTS_TEXTURE := preload("res://assets/art/ui/meter_parts.webp")

## Size at text size 1.0; drawing uses these units (the width may be larger).
const BASE_SIZE := Vector2(240.0, 64.0)
const REDRAW_FPS := 30.0
const GLINT_TIME := 0.7
## Cross-fade from the fish to the dragon.
const MORPH_TIME := 0.6
## Progress at which the dragon features start to show.
const DRAGON_FEATURES_FROM := 0.68
const TAIL_X := 19.0
const MID_Y := 30.0
const TRACK_Y := 58.0
## Length of the body at height 0, and room kept right of the longest one.
const MIN_BODY := 52.0
const HEAD_ROOM := 9.0

# Fish cell of meter_fish (80x36; body, fins, ink): tail and head keep their
# proportions, only the part between SLICE_TAIL and SLICE_HEAD stretches.
const FISH_CELL := Vector2(80.0, 36.0)
const FISH_TAIL := 17.0
const FISH_NOSE := 78.6
const SLICE_TAIL := 22.0
const SLICE_HEAD := 48.0
const FISH_COLUMNS: Array[float] = [0.0, 6.0, 11.0, 17.0, 22.0, 25.25, 28.5, 31.75, 35.0,
		38.25, 41.5, 44.75, 48.0, 54.0, 60.0, 66.0, 72.0, 80.0]
## The body outline in that cell: x, top y, bottom y.
const FISH_OUTLINE: Array[Vector3] = [Vector3(16.0, 16.2, 19.8), Vector3(22.0, 15.4, 20.6),
		Vector3(30.0, 10.8, 24.6), Vector3(40.0, 7.6, 27.6), Vector3(50.0, 7.0, 28.4),
		Vector3(60.0, 7.2, 28.6), Vector3(68.0, 9.0, 27.4), Vector3(74.0, 11.8, 25.0),
		Vector3(77.5, 15.0, 22.4), Vector3(78.6, 18.4, 19.8)]

# Dragon cell of meter_dragon (232x50; body, mane, ink): the head stays rigid.
const DRAGON_CELL := Vector2(232.0, 50.0)
const DRAGON_TAIL := 40.0
const DRAGON_NECK := 180.0
## Stretching pieces between tail and neck.
const DRAGON_PIECES := 22

# Regions of meter_parts, in cell units.
const PARTS_SIZE := Vector2(200.0, 72.0)
const PATCH_RECT := Rect2(150.0, 4.0, 40.0, 20.0)
const PATCH_PIECES := 8
const TRACK_RECT := Rect2(0.0, 40.0, 200.0, 8.0)
const MARK_FILL_RECT := Rect2(0.0, 48.0, 16.0, 16.0)
const MARK_EDGE_RECT := Rect2(18.0, 48.0, 16.0, 16.0)
const GLINT_RECT := Rect2(40.0, 48.0, 24.0, 24.0)
## Features that grow on the fish: region, its root, the root on the fish cell, size.
const MANE := [Rect2(0.0, 0.0, 48.0, 40.0), Vector2(38.0, 30.0), Vector2(62.0, 11.0), 0.72]
const ANTLER := [Rect2(48.0, 0.0, 48.0, 40.0), Vector2(36.0, 34.0), Vector2(69.0, 11.5), 0.62]
const WHISKER := [Rect2(96.0, 0.0, 48.0, 40.0), Vector2(16.0, 18.0), Vector2(77.0, 20.0), 0.66]

## Per fish: body, patch, fin, patches as (from, to, depth) along tail -> head.
const LOOKS := {
	&"kohaku": [Color("faf7f0"), Color("c8392b"), Color("c8392b"),
			[Vector3(0.18, 0.44, 0.68), Vector3(0.62, 0.84, 0.68)]],
	&"ogon": [Color("f0cd64"), Color("d4a017"), Color("d4a017"), [Vector3(0.05, 0.95, 0.5)]],
	&"asagi": [Color("b4573c"), Color("46699a"), Color("bd5232"), [Vector3(0.02, 0.98, 0.72)]],
	&"showa": [Color("2b2624"), Color("c8392b"), Color("f2ede2"),
			[Vector3(0.2, 0.45, 0.7), Vector3(0.66, 0.86, 0.6)]],
	&"tancho": [Color("faf7f0"), Color("c8392b"), Color("faf7f0"), [Vector3(0.78, 0.94, 0.62)]],
	&"salmon": [Color("e9a08c"), Color("667784"), Color("667784"), [Vector3(0.02, 0.98, 0.45)]],
	&"puffer": [Color("eee0b0"), Color("8a6a3a"), Color("c9a862"),
			[Vector3(0.15, 0.35, 0.5), Vector3(0.45, 0.65, 0.6), Vector3(0.75, 0.9, 0.45)]],
	&"tuna": [Color("d6dde0"), Color("27476b"), Color("e0b020"), [Vector3(0.02, 0.98, 0.55)]],
	&"swordfish": [Color("c4d2de"), Color("2e3f70"), Color("2e3f70"), [Vector3(0.02, 0.98, 0.5)]],
	&"angler": [Color("6e5042"), Color("3d2d2a"), Color("8a6450"), [Vector3(0.1, 0.9, 0.6)]],
	&"frog": [Color("8ab85a"), Color("3f7a3a"), Color("6a9a46"),
			[Vector3(0.2, 0.4, 0.55), Vector3(0.55, 0.75, 0.65)]],
	&"bass": [Color("8b9a40"), Color("34431c"), Color("d8ddb4"), [Vector3(0.05, 0.95, 0.38)]],
	&"sole": [Color("b8925c"), Color("6e4a29"), Color("dcc292"), [Vector3(0.3, 0.66, 0.7)]],
}

## 0..1 of the way to the last evolution.
var progress: float = 0.0

var _stage: int = 0
var _fish: StringName = &"kohaku"
var _time: float = 0.3
var _wait: float = 0.0
var _glint: float = -1.0
var _glint_stage: int = 0
## 0 = still the fish, 1 = fully the dragon.
var _morph: float = 1.0
var _still: bool = false
var _contrast: bool = false

# Reused for every redraw, so nothing big is allocated.
var _points := PackedVector2Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	Settings.changed.connect(_on_setting_changed)
	visibility_changed.connect(_update_processing)
	_read_settings()


## Show the height reached. `animate` gives a glint when a stage is reached.
func set_height(height_m: int, animate: bool = true) -> void:
	var last: int = Config.EVOLUTION_HEIGHTS.back()
	var value: float = clampf(float(height_m) / float(maxi(last, 1)), 0.0, 1.0)
	var stage: int = 0
	for i in Config.EVOLUTION_HEIGHTS.size():
		if height_m >= Config.EVOLUTION_HEIGHTS[i]:
			stage = i
	if stage > _stage and animate and not _still:
		_glint = 0.0
		_glint_stage = stage
	elif stage < _stage:
		_glint = -1.0
	var changed: bool = stage != _stage or not is_equal_approx(value, progress)
	if value >= 1.0 and progress < 1.0:
		_morph = 0.0 if animate and not _still else 1.0
	_stage = stage
	progress = value
	_update_processing()
	# While it moves, the next tick redraws it.
	if changed and not is_processing():
		queue_redraw()


## Colours of the fish being played.
func set_fish(id: StringName) -> void:
	_fish = id if LOOKS.has(id) else &"kohaku"
	queue_redraw()


func is_dragon() -> bool:
	return progress >= 1.0


func is_glinting() -> bool:
	return _glint >= 0.0


func _process(delta: float) -> void:
	_wait += delta
	if _wait < 1.0 / REDRAW_FPS or not is_visible_in_tree():
		return
	_time += _wait
	if _glint >= 0.0:
		_glint += _wait / GLINT_TIME
		if _glint >= 1.0:
			_glint = -1.0
	if is_dragon():
		_morph = minf(_morph + _wait / MORPH_TIME, 1.0)
	_wait = 0.0
	queue_redraw()


func _update_processing() -> void:
	set_process(not _still and is_visible_in_tree())


func _on_setting_changed(_key: StringName) -> void:
	_read_settings()


func _read_settings() -> void:
	_still = Settings.reduced_motion
	_contrast = Settings.high_contrast
	if _still:
		_time = 0.3
		_glint = -1.0
		_morph = 1.0
	custom_minimum_size = Vector2(UITheme.scaled(BASE_SIZE.x), UITheme.scaled(BASE_SIZE.y))
	_update_processing()
	queue_redraw()


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	var unit: float = size.y / BASE_SIZE.y
	if unit <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(unit, unit))
	var width: float = size.x / unit
	var full: float = width - HEAD_ROOM
	var look: Array = LOOKS[_fish]
	var mane: Color = Color.BLACK if _contrast else (Palette.RED if _fish == &"ogon" else Palette.GOLD)
	var morph: float = _morph if is_dragon() else 0.0
	if morph < 1.0:
		_draw_track(full, 1.0 - morph)
		_draw_fish(full, look, mane, 1.0 - morph)
		_draw_marks(full, 1.0 - morph)
		if _glint >= 0.0:
			_draw_glint(full)
	if morph > 0.0:
		_draw_dragon(width, look, mane, morph)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Where the head is for a progress value.
func _head_x(value: float, full: float) -> float:
	return lerpf(TAIL_X + MIN_BODY, full, value)


## The colour of a painted layer; high contrast makes it a black silhouette.
func _tint(color: Color, alpha: float) -> Color:
	return Color(Color.BLACK if _contrast else color, alpha)


## Screen x of a column of the fish cell, drawn at size `k` with the nose at `head_x`.
func _fish_x(tx: float, head_x: float, k: float) -> float:
	var tail_end: float = TAIL_X + (SLICE_TAIL - FISH_TAIL) * k
	var head_start: float = head_x - (FISH_NOSE - SLICE_HEAD) * k
	if tx <= SLICE_TAIL:
		return TAIL_X + (tx - FISH_TAIL) * k
	if tx >= SLICE_HEAD:
		return head_x + (tx - FISH_NOSE) * k
	return lerpf(tail_end, head_start, (tx - SLICE_TAIL) / (SLICE_HEAD - SLICE_TAIL))


## The reverse of _fish_x.
func _fish_tx(x: float, head_x: float, k: float) -> float:
	var tail_end: float = TAIL_X + (SLICE_TAIL - FISH_TAIL) * k
	var head_start: float = head_x - (FISH_NOSE - SLICE_HEAD) * k
	if x <= tail_end:
		return FISH_TAIL + (x - TAIL_X) / k
	if x >= head_start:
		return FISH_NOSE + (x - head_x) / k
	return lerpf(SLICE_TAIL, SLICE_HEAD, (x - tail_end) / (head_start - tail_end))


## Height of the spine at x: the fish swims mostly with its tail.
func _fish_wave(x: float, head_x: float) -> float:
	var s: float = clampf((x - TAIL_X) / (head_x - TAIL_X), -0.3, 1.0)
	return MID_Y + 2.2 * sin(s * 4.0 + _time * 4.0) * (1.0 - s) * (1.0 - s)


## Top and bottom of the body outline at a column of the fish cell.
func _fish_edges(tx: float) -> Vector2:
	var i: int = 1
	while i < FISH_OUTLINE.size() - 1 and FISH_OUTLINE[i].x < tx:
		i += 1
	var a: Vector3 = FISH_OUTLINE[i - 1]
	var b: Vector3 = FISH_OUTLINE[i]
	var q: float = clampf((tx - a.x) / (b.x - a.x), 0.0, 1.0)
	return Vector2(lerpf(a.y, b.y, q), lerpf(a.z, b.z, q))


func _draw_fish(full: float, look: Array, mane: Color, alpha: float) -> void:
	var head_x: float = _head_x(progress, full)
	var k: float = 0.8 + 0.34 * clampf(progress * 1.5, 0.0, 1.0)
	var features: float = smoothstep(DRAGON_FEATURES_FROM, 0.99, progress)
	# The mane lies behind the body, antlers and whiskers over it.
	if features > 0.0:
		_draw_feature(MANE, head_x, k, features, _tint(mane, alpha))
	_fish_layer(0, head_x, k, _tint(look[0], alpha))
	_fish_layer(1, head_x, k, _tint(look[2], alpha))
	_draw_patches(head_x, k, look[3], _tint(look[1], alpha))
	_fish_layer(2, head_x, k, Color(Color.WHITE, alpha))
	if features > 0.0:
		_draw_feature(ANTLER, head_x, k, features, Color(Color.WHITE, alpha))
		_draw_feature(WHISKER, head_x, k, features, Color(Color.WHITE, alpha))


## One layer of the fish (0 body, 1 fins, 2 ink) on its strip mesh.
func _fish_layer(row: int, head_x: float, k: float, color: Color) -> void:
	_begin()
	for tx: float in FISH_COLUMNS:
		var x: float = _fish_x(tx, head_x, k)
		var y: float = _fish_wave(x, head_x)
		var half: float = FISH_CELL.y * 0.5 * k
		_column(Vector2(x, y - half), Vector2(x, y + half),
				Vector2(tx / FISH_CELL.x, row / 3.0),
				Vector2(tx / FISH_CELL.x, (row + 1) / 3.0), color)
	_flush(FISH_TEXTURE)


## Washes of colour hanging from the back; each is (from, to, depth) along the body.
func _draw_patches(head_x: float, k: float, patches: Array, color: Color) -> void:
	for patch: Vector3 in patches:
		_begin()
		for i in PATCH_PIECES + 1:
			var q: float = float(i) / PATCH_PIECES
			var x: float = lerpf(TAIL_X, head_x, lerpf(patch.x, patch.y, q))
			var tx: float = _fish_tx(x, head_x, k)
			var edges: Vector2 = _fish_edges(tx)
			var top: float = _fish_wave(x, head_x) + (edges.x - FISH_CELL.y * 0.5) * k
			var deep: float = (edges.y - edges.x) * k * minf(patch.z * 1.15, 0.95)
			var u: float = (PATCH_RECT.position.x + PATCH_RECT.size.x * q) / PARTS_SIZE.x
			_column(Vector2(x, top), Vector2(x, top + deep),
					Vector2(u, PATCH_RECT.position.y / PARTS_SIZE.y),
					Vector2(u, PATCH_RECT.end.y / PARTS_SIZE.y), color)
		_flush(PARTS_TEXTURE)


## A dragon feature growing from its root on the fish.
func _draw_feature(feature: Array, head_x: float, k: float, grown: float, color: Color) -> void:
	var region: Rect2 = feature[0]
	var root: Vector2 = feature[2]
	var x: float = _fish_x(root.x, head_x, k)
	var at := Vector2(x, _fish_wave(x, head_x) + (root.y - FISH_CELL.y * 0.5) * k)
	var scale_by: float = float(feature[3]) * k * lerpf(0.4, 1.0, grown)
	var anchor: Vector2 = feature[1]
	color.a *= clampf(grown * 2.5, 0.0, 1.0)
	_stamp(Rect2(at - anchor * scale_by, region.size * scale_by), region, color)


func _draw_dragon(width: float, look: Array, mane: Color, alpha: float) -> void:
	_dragon_layer(1, width, _tint(mane, alpha))
	_dragon_layer(0, width, _tint(look[0], alpha))
	_dragon_patches(width, look, _tint(look[1], alpha))
	_dragon_layer(2, width, Color(Color.WHITE, alpha))


## Screen x of a column of the dragon cell: only the middle stretches.
func _dragon_x(tx: float, width: float) -> float:
	var head_start: float = width - (DRAGON_CELL.x - DRAGON_NECK)
	if tx <= DRAGON_TAIL:
		return tx
	if tx >= DRAGON_NECK:
		return head_start + tx - DRAGON_NECK
	return lerpf(DRAGON_TAIL, head_start, (tx - DRAGON_TAIL) / (DRAGON_NECK - DRAGON_TAIL))


## Height of the dragon's spine at x; the wave calms towards the head.
func _dragon_wave(x: float, width: float) -> float:
	var s: float = x / width
	return MID_Y + 5.5 * sin(s * 9.0 + _time * 2.6) * (1.0 - 0.7 * s * s)


## A point of the dragon cell on screen. The head turns with the wave as one piece.
func _dragon_point(tx: float, ty: float, width: float) -> Vector2:
	var x: float = _dragon_x(tx, width)
	var across: float = ty - DRAGON_CELL.y * 0.5
	if tx < DRAGON_NECK:
		return Vector2(x, _dragon_wave(x, width) + across)
	var neck: float = _dragon_x(DRAGON_NECK, width)
	var at := Vector2(neck, _dragon_wave(neck, width))
	var slope: float = (at.y - _dragon_wave(neck - 6.0, width)) / 6.0
	var turn: float = clampf(slope * 1.6, -0.2, 0.2)
	return at + Vector2(x - neck, across).rotated(turn)


## One layer of the dragon (0 body, 1 mane, 2 ink) on its undulating strip.
func _dragon_layer(row: int, width: float, color: Color) -> void:
	_begin()
	# Five columns of tail, the stretching body, then the rigid head.
	for i in DRAGON_PIECES + 6:
		var tx: float = DRAGON_CELL.x
		if i < 5:
			tx = DRAGON_TAIL * i / 4.0
		elif i < DRAGON_PIECES + 5:
			tx = lerpf(DRAGON_TAIL, DRAGON_NECK, float(i - 4) / DRAGON_PIECES)
		var u: float = tx / DRAGON_CELL.x
		_column(_dragon_point(tx, 0.0, width), _dragon_point(tx, DRAGON_CELL.y, width),
				Vector2(u, row / 3.0), Vector2(u, (row + 1) / 3.0), color)
	_flush(DRAGON_TEXTURE)


## The fish's own patches, on the back of the dragon.
func _dragon_patches(width: float, look: Array, color: Color) -> void:
	var patches: Array = look[3]
	for patch: Vector3 in patches:
		_begin()
		for i in PATCH_PIECES + 1:
			var q: float = float(i) / PATCH_PIECES
			var tx: float = lerpf(50.0, 186.0, lerpf(patch.x, patch.y, q))
			var x: float = _dragon_x(tx, width)
			var back: float = _dragon_wave(x, width) - 7.0
			var u: float = (PATCH_RECT.position.x + PATCH_RECT.size.x * q) / PARTS_SIZE.x
			_column(Vector2(x, back), Vector2(x, back + 13.0 * patch.z),
					Vector2(u, PATCH_RECT.position.y / PARTS_SIZE.y),
					Vector2(u, PATCH_RECT.end.y / PARTS_SIZE.y), color)
		_flush(PARTS_TEXTURE)


func _draw_track(full: float, alpha: float) -> void:
	var color: Color = Color.BLACK if _contrast else Color(Palette.INK, 0.4)
	color.a *= alpha
	_stamp(Rect2(TAIL_X, TRACK_Y - 3.0, full - TAIL_X, 6.0), TRACK_RECT, color)


func _mark_at(stage: int, full: float) -> Vector2:
	var last: float = float(Config.EVOLUTION_HEIGHTS.back())
	return Vector2(_head_x(Config.EVOLUTION_HEIGHTS[stage] / last, full), TRACK_Y)


## A diamond under the body for each stage: filled once reached, else hollow.
func _draw_marks(full: float, alpha: float) -> void:
	for i in range(1, Config.EVOLUTION_HEIGHTS.size()):
		var box := Rect2(_mark_at(i, full) - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
		var fill: Color = Color.WHITE if _contrast else Palette.PAPER
		var edge: Color = Color.BLACK if _contrast else Palette.GOLD.darkened(0.45)
		if i <= _stage:
			fill = Color.BLACK if _contrast else Palette.GOLD
			edge = Color.BLACK if _contrast else Palette.INK
		fill.a = alpha
		edge.a = alpha
		_stamp(box, MARK_FILL_RECT, fill)
		_stamp(box, MARK_EDGE_RECT, edge)


## A short star on the mark of the stage just reached.
func _draw_glint(full: float) -> void:
	var radius: float = 12.0 * sin(_glint * PI)
	if radius < 1.5:
		return
	var at: Vector2 = _mark_at(_glint_stage, full)
	var around := Vector2(radius, radius)
	_stamp(Rect2(at - around * 1.25, around * 2.5), GLINT_RECT,
			Color.BLACK if _contrast else Palette.INK)
	_stamp(Rect2(at - around, around * 2.0), GLINT_RECT,
			Color.WHITE if _contrast else Palette.GOLD_LIGHT)


# --- Triangles ----------------------------------------------------------------------
# Triangle lists are given to the server directly: no triangulation that could fail.

func _begin() -> void:
	_points.clear()
	_uvs.clear()
	_colors.clear()
	_indices.clear()


## Adds one column of a strip and joins it to the column before.
func _column(top: Vector2, bottom: Vector2, top_uv: Vector2, bottom_uv: Vector2,
		color: Color) -> void:
	var first: int = _points.size()
	_points.append(top)
	_points.append(bottom)
	_uvs.append(top_uv)
	_uvs.append(bottom_uv)
	_colors.append(color)
	_colors.append(color)
	if first >= 2:
		_indices.append(first - 2)
		_indices.append(first)
		_indices.append(first + 1)
		_indices.append(first - 2)
		_indices.append(first + 1)
		_indices.append(first - 1)


func _flush(texture: Texture2D) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points,
			_colors, _uvs, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())


## A region of meter_parts drawn into a box.
func _stamp(box: Rect2, region: Rect2, color: Color) -> void:
	draw_texture_rect_region(PARTS_TEXTURE, box,
			Rect2(region.position * _parts_scale(), region.size * _parts_scale()), color)


## Pixels per cell unit of meter_parts.
func _parts_scale() -> float:
	return PARTS_TEXTURE.get_width() / PARTS_SIZE.x
