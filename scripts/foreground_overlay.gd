extends CanvasLayer
## Foreground overlay: painted walls beside the play column, vignette and grain.
##
## Drawn above the game world and below the HUD. It never blocks input (it only
## uses a Node2D for drawing). The walls change with the biome, which the
## backdrop (group "koi_background") reports; the canvas is redrawn only then,
## or when the viewport size or the settings change.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")

const ART := "res://assets/art/background/"

# --- Tunables ----------------------------------------------------------------

const GRAIN_SIZE := 128
const GRAIN_SEED := 4242
## Opacity of the grain texture when drawn over the screen.
const GRAIN_STRENGTH := 0.55
## Vignette: edge width as a fraction of the shorter viewport side, and opacity.
const VIGNETTE_WIDTH := 0.18
const VIGNETTE_ALPHA := 0.15

## How far down the right wall painting is shifted (px).
const WALL_SHIFT := 520.0
## Wall paintings: file, x of the edge that meets the column, colour beyond.
const WALLS: Array[Dictionary] = [
	{"file": "wall_bank", "inner": 290.0, "beyond": Color("35493c")},
	{"file": "wall_cliff", "inner": 288.0, "beyond": Color("404e4b")},
	{"file": "wall_snow", "inner": 288.0, "beyond": Color("4a4f62")},
	{"file": "wall_cloud", "inner": 284.0, "beyond": Color("c3cde2")},
	{"file": "wall_space", "inner": 286.0, "beyond": Color(0.02, 0.016, 0.055, 0.98)},
]
## Wall used by each biome (see biomes.gd) and its tint.
const BIOME_WALL: Array[int] = [0, 0, 1, 2, 3, 4, 4, 4, 4]
const BIOME_TINT: Array[Color] = [
	Color.WHITE, Color(0.94, 1.0, 1.0), Color.WHITE, Color.WHITE, Color.WHITE,
	Color(0.9, 1.0, 1.0), Color.WHITE, Color(1.0, 0.95, 1.0), Color(2.6, 0.8, 0.7),
]

var _canvas: Node2D
var _grain: ImageTexture
var _textures: Array[Texture2D] = []
var _biome := 0
var _blend := 0.0
var _high_contrast := false


func _ready() -> void:
	_canvas = get_node("Canvas") as Node2D
	_canvas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_grain = _make_grain()
	for wall: Dictionary in WALLS:
		_textures.append(load(ART + str(wall["file"]) + ".webp") as Texture2D)
	_canvas.draw.connect(_on_canvas_draw)
	get_viewport().size_changed.connect(_canvas.queue_redraw)
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect(&"changed", _on_settings_changed)
		_high_contrast = bool(settings.get(&"high_contrast"))
	_follow_background.call_deferred()
	_canvas.queue_redraw()


func _follow_background() -> void:
	var background: Node = get_tree().get_first_node_in_group(&"koi_background")
	if background != null:
		background.connect(&"mood_changed", _on_mood_changed)


func _on_mood_changed(biome: int, blend: float) -> void:
	var redraw: bool = BIOME_WALL[biome] != BIOME_WALL[_biome] or BIOME_TINT[biome] != BIOME_TINT[_biome]
	var next: int = mini(biome + 1, BIOME_WALL.size() - 1)
	var changes: bool = BIOME_WALL[next] != BIOME_WALL[biome] or BIOME_TINT[next] != BIOME_TINT[biome]
	redraw = redraw or (changes and not is_equal_approx(blend, _blend))
	_biome = biome
	_blend = blend
	if redraw and get_viewport().get_visible_rect().size.x > Config.WORLD_WIDTH + 0.5:
		_canvas.queue_redraw()


func _on_settings_changed(_key: StringName) -> void:
	_high_contrast = bool(get_node("/root/Settings").get(&"high_contrast"))
	_canvas.queue_redraw()


## Small noise image: grey pixels with low random alpha (white noise tiles
## seamlessly). Generated once with a fixed seed.
func _make_grain() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = GRAIN_SEED
	var img := Image.create(GRAIN_SIZE, GRAIN_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(GRAIN_SIZE):
		for x in range(GRAIN_SIZE):
			var g: float = rng.randf_range(0.2, 0.6)
			var a: float = rng.randf_range(0.0, 0.12)
			img.set_pixel(x, y, Color(g, g * 0.97, g * 0.92, a))
	return ImageTexture.create_from_image(img)


func _on_canvas_draw() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var column_left: float = (view.x - Config.WORLD_WIDTH) * 0.5
	if column_left > 0.5:
		_draw_walls(view, column_left, _biome, 1.0)
		var next: int = _biome + 1
		if _blend > 0.001 and next < BIOME_WALL.size():
			_draw_walls(view, column_left, next, _blend)
	if _high_contrast:
		return
	_draw_vignette(view)
	_canvas.draw_texture_rect(_grain, Rect2(Vector2.ZERO, view), true,
		Color(1.0, 1.0, 1.0, GRAIN_STRENGTH))


## Both side walls of a biome; the right one is mirrored.
func _draw_walls(view: Vector2, column_left: float, biome: int, alpha: float) -> void:
	var index: int = BIOME_WALL[biome]
	var texture: Texture2D = _textures[index]
	if texture == null:
		return
	var inner: float = WALLS[index]["inner"]
	var tint: Color = BIOME_TINT[biome]
	var beyond: Color = WALLS[index]["beyond"]
	beyond *= tint
	beyond.a *= alpha
	tint.a = alpha
	var size: Vector2 = texture.get_size()
	var outer: float = column_left - inner   # left edge of the painting
	for side in 2:
		var mirror: float = 1.0 if side == 0 else -1.0
		_canvas.draw_set_transform(Vector2(0.0 if side == 0 else view.x, 0.0), 0.0,
				Vector2(mirror, 1.0))
		if outer > 0.0:
			_canvas.draw_rect(Rect2(0.0, 0.0, outer, view.y), beyond)
		# The right wall is shifted so that the two sides do not look mirrored.
		var y: float = 0.0 if side == 0 else -WALL_SHIFT
		while y < view.y:
			_canvas.draw_texture_rect(texture, Rect2(Vector2(outer, y), size), false, tint)
			y += size.y
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Slightly darker, warm edges: gradient quads from transparent to ~15% ink.
func _draw_vignette(view: Vector2) -> void:
	var w: float = minf(view.x, view.y) * VIGNETTE_WIDTH
	var dark: Color = Palette.INK.lerp(Palette.WOOD_DARK, 0.5)
	dark.a = VIGNETTE_ALPHA
	var clear: Color = dark
	clear.a = 0.0
	# Top
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(view.x, 0), Vector2(view.x, w), Vector2(0, w),
	]), PackedColorArray([dark, dark, clear, clear]))
	# Bottom
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(0, view.y - w), Vector2(view.x, view.y - w), Vector2(view.x, view.y), Vector2(0, view.y),
	]), PackedColorArray([clear, clear, dark, dark]))
	# Left
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w, 0), Vector2(w, view.y), Vector2(0, view.y),
	]), PackedColorArray([dark, clear, clear, dark]))
	# Right
	_canvas.draw_polygon(PackedVector2Array([
		Vector2(view.x - w, 0), Vector2(view.x, 0), Vector2(view.x, view.y), Vector2(view.x - w, view.y),
	]), PackedColorArray([clear, dark, dark, clear]))
