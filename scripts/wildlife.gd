extends CanvasLayer
## Creatures and objects that live in the background of each biome.
##
## Drawn over the scenery and behind gameplay. `game.gd` calls
## `set_scroll(camera_y, height_m)` every physics frame; without calls (menus)
## the pond drifts slowly. Everything here is decoration only.
##
## SPECIES says what appears where. A small pool of actors (a Node2D with a few
## Sprite2D children) is reused for all of them, so nothing is created while
## playing. Positions are in the 720 px column; the layer offset centres it.

const Config := preload("res://scripts/config.gd")
const Biomes := preload("res://scripts/biomes.gd")

const ART_DIR := "res://assets/art/wildlife/"
## Textures are painted 1.5 times larger than their size in the game.
const TEX_SCALE := 1.0 / 1.5
const POOL_SIZE := 18
const PARTS := 5
## Most creatures at once, not counting leaves, petals and snow.
const MAX_CREATURES := 5
const MAX_CREATURES_CALM := 3
const IDLE_SPEED := 14.0
const SMOOTHING := 18.0
const FADE_IN := 0.9
const FADE_OUT := 1.1
## Opacity factor in high contrast mode.
const HIGH_CONTRAST_ALPHA := 0.5
## Width of the side strips where resting creatures appear.
const SIDE_ZONE := 170.0
## Chance that a rare creature shows up when its timer runs out.
const RARE_CHANCE := 0.45

## Keys (all but id, biome, tex and move are optional):
## move  glide, dart, hop, leap, stand, ufo, abduct
## from  edge (enters from a side), side, river (the water in the river painting), edge_stuck (touches a side), top,
##       bottom, any
## vx/vy speed range, px/s (vx points where the creature looks)
## wave  swaying: x, y in px; freq in rad/s; spin in rad/s; tilt: rocking, rad
## fps   animation frames per second (frames are played back and forth)
## par   share of the camera movement; y: height band (share of the screen)
## every seconds between spawns; max alive; a alpha; size scale range
## group offsets of the members of a formation
## small particle (not counted); lively = left out with reduced motion
## rare  only now and then
const SPECIES: Array[Dictionary] = [
	# Quiet Pond
	{"id": &"fish", "biome": 0, "tex": ["fish_shadow_0", "fish_shadow_1"], "move": "glide",
		"from": "edge", "y": [0.45, 0.9], "vx": [25.0, 55.0], "wave": Vector2(0, 14), "freq": 1.1,
		"fps": 2.5,
		"par": 0.3, "every": [2.5, 5.0], "max": 2, "a": 0.45, "size": [0.8, 1.25]},
	{"id": &"frog", "biome": 0, "tex": ["frog_0", "frog_1"], "move": "hop", "from": "side",
		"par": 0.3, "y": [0.45, 0.85], "every": [4.0, 8.0], "max": 2, "a": 0.85},
	{"id": &"dragonfly", "biome": 0, "tex": ["dragonfly_0", "dragonfly_1"], "move": "dart",
		"from": "any", "fps": 11.0, "par": 0.2, "every": [4.0, 8.0], "max": 1, "a": 0.8, "lively": true},
	{"id": &"strider", "biome": 0, "tex": ["strider_0", "strider_1"], "move": "dart",
		"from": "side", "par": 0.3, "y": [0.5, 0.85], "every": [5.0, 9.0], "max": 1, "a": 0.7,
		"size": [0.8, 1.0]},
	{"id": &"turtle", "biome": 0, "tex": ["turtle_0", "turtle_1"], "move": "glide", "from": "edge",
		"vx": [22.0, 30.0], "wave": Vector2(0, 8), "freq": 0.8, "fps": 1.2, "par": 0.3, "a": 0.75,
		"y": [0.5, 0.85], "rare": true},
	# Salmon River
	{"id": &"salmon", "biome": 1, "tex": ["salmon_0", "salmon_1"], "move": "leap", "from": "river",
		"fps": 7.0, "par": 0.3, "y": [0.84, 0.97], "every": [1.8, 4.0], "max": 2, "a": 0.85,
		"size": [0.85, 1.1], "lively": true},
	{"id": &"kingfisher", "biome": 1, "tex": ["kingfisher_0", "kingfisher_1"], "move": "glide",
		"from": "edge", "vx": [230.0, 300.0], "vy": [-15.0, 25.0], "wave": Vector2(0, 10),
		"freq": 3.0, "fps": 8.0, "par": 0.2, "every": [5.0, 10.0], "max": 1, "a": 0.85,
		"lively": true},
	{"id": &"leaf", "biome": 1, "tex": ["leaf_0", "leaf_1"], "move": "glide", "from": "top",
		"pick": true, "vy": [35.0, 70.0], "wave": Vector2(30, 0), "freq": 1.4, "spin": 0.9,
		"par": 0.45, "every": [1.0, 2.2], "max": 5, "a": 0.8, "size": [0.6, 1.0], "small": true},
	{"id": &"heron", "biome": 1, "tex": ["heron_0", "heron_1"], "move": "stand",
		"from": "edge_stuck", "par": 0.22, "y": [0.2, 0.55], "every": [9.0, 15.0], "max": 1,
		"a": 0.82},
	{"id": &"otter", "biome": 1, "tex": ["otter_0", "otter_1"], "move": "glide", "from": "edge",
		"vx": [30.0, 45.0], "wave": Vector2(0, 6), "freq": 1.6, "fps": 1.5, "par": 0.3, "a": 0.85,
		"y": [0.55, 0.85], "rare": true},
	# Waterfall Gorge
	{"id": &"swallow", "biome": 2, "tex": ["swallow_0", "swallow_1"], "move": "glide",
		"from": "edge", "vx": [150.0, 230.0], "wave": Vector2(0, 45), "freq": 2.2, "fps": 7.0,
		"par": 0.2, "every": [2.0, 4.5], "max": 3, "a": 0.8, "size": [0.7, 1.0]},
	{"id": &"monkey", "biome": 2, "tex": ["monkey_0", "monkey_1"], "move": "stand",
		"from": "edge_stuck", "par": 0.22, "every": [7.0, 12.0], "max": 1, "a": 0.82},
	{"id": &"deer", "biome": 2, "tex": ["deer_0", "deer_1"], "move": "stand", "from": "edge_stuck",
		"par": 0.22, "every": [9.0, 16.0], "max": 1, "a": 0.82},
	{"id": &"petal", "biome": 2, "tex": ["petal_0", "petal_1"], "move": "glide", "from": "top",
		"pick": true, "vx": [10.0, 30.0], "vy": [35.0, 65.0], "wave": Vector2(28, 8), "freq": 1.7,
		"spin": 1.6, "par": 0.45, "every": [0.4, 1.1], "max": 7, "a": 0.85, "size": [0.6, 1.0],
		"small": true},
	{"id": &"squirrel", "biome": 2, "tex": ["squirrel_0", "squirrel_1"], "move": "glide",
		"from": "edge", "vx": [120.0, 150.0], "vy": [30.0, 50.0], "fps": 1.5, "par": 0.2, "a": 0.85,
		"rare": true},
	# Misty Summit
	{"id": &"crane", "biome": 3, "tex": ["crane_0", "crane_1", "crane_2"], "move": "glide",
		"from": "edge", "vx": [55.0, 85.0], "vy": [-8.0, 8.0], "wave": Vector2(0, 8), "freq": 1.3,
		"fps": 4.0, "par": 0.18, "every": [3.5, 7.0], "max": 2, "a": 0.82, "size": [0.6, 0.95]},
	{"id": &"eagle", "biome": 3, "tex": ["eagle_0", "eagle_1"], "move": "glide", "from": "any",
		"wave": Vector2(120, 40), "freq": 0.5, "tilt": 0.1, "fps": 0.8, "par": 0.1,
		"every": [9.0, 15.0], "max": 1, "a": 0.75, "size": [0.65, 0.85]},
	{"id": &"snow", "biome": 3, "tex": ["snow_0", "snow_1"], "move": "glide", "from": "top",
		"pick": true, "vy": [30.0, 60.0], "wave": Vector2(16, 0), "freq": 1.2, "spin": 0.6,
		"par": 0.45, "every": [0.3, 0.8], "max": 9, "a": 0.9, "size": [0.35, 0.85], "small": true},
	{"id": &"goat", "biome": 3, "tex": ["goat_0", "goat_1"], "move": "stand", "from": "edge_stuck",
		"par": 0.22, "a": 0.85, "rare": true},
	# Open Sky
	{"id": &"geese", "biome": 4, "tex": ["goose_0", "goose_1"], "move": "glide", "from": "edge",
		"vx": [60.0, 80.0], "vy": [-10.0, 0.0], "wave": Vector2(0, 6), "freq": 1.0, "fps": 4.0,
		"par": 0.15, "every": [8.0, 13.0], "max": 1, "a": 0.8, "size": [0.6, 0.75],
		"group": [Vector2(0, 0), Vector2(-52, -28), Vector2(-52, 30), Vector2(-104, -56),
			Vector2(-104, 60)]},
	{"id": &"kite", "biome": 4, "tex": ["kite_0", "kite_1"], "move": "glide", "from": "side",
		"pick": true, "wave": Vector2(28, 14), "freq": 0.9, "tilt": 0.16, "par": 0.2,
		"every": [5.0, 9.0], "max": 2, "a": 0.8, "size": [0.65, 0.9]},
	{"id": &"balloon", "biome": 4, "tex": ["balloon"], "move": "glide", "from": "side",
		"vx": [4.0, 10.0], "vy": [-14.0, -6.0], "wave": Vector2(0, 6), "freq": 0.6, "par": 0.12,
		"every": [12.0, 20.0], "max": 1, "a": 0.85, "size": [0.65, 1.0]},
	{"id": &"lantern", "biome": 4, "tex": ["lantern"], "move": "glide", "from": "bottom",
		"vy": [-50.0, -30.0], "wave": Vector2(10, 0), "freq": 0.9, "tilt": 0.08, "par": 0.2,
		"every": [4.0, 8.0], "max": 2, "a": 0.9, "size": [0.55, 0.85],
		"group": [Vector2(0, 0), Vector2(44, 58), Vector2(-30, 112)]},
	{"id": &"cloud_dragon", "biome": 4, "tex": ["cloud_dragon"], "move": "glide", "from": "edge",
		"vx": [70.0, 90.0], "wave": Vector2(0, 24), "freq": 1.2, "tilt": 0.05, "par": 0.08,
		"a": 0.7, "rare": true},
	# Edge of Space
	{"id": &"satellite", "biome": 5, "tex": ["satellite"], "move": "glide", "from": "edge",
		"vx": [18.0, 35.0], "vy": [-4.0, 8.0], "spin": 0.08, "par": 0.1, "every": [7.0, 12.0],
		"max": 1, "a": 0.85, "size": [0.65, 0.95]},
	{"id": &"wballoon", "biome": 5, "tex": ["weather_balloon"], "move": "glide", "from": "side",
		"vy": [-18.0, -8.0], "wave": Vector2(12, 0), "freq": 0.7, "tilt": 0.07, "par": 0.16,
		"every": [8.0, 14.0], "max": 1, "a": 0.85, "size": [0.65, 0.9]},
	{"id": &"astronaut", "biome": 5, "tex": ["astronaut_0", "astronaut_1"], "move": "stand",
		"from": "edge_stuck", "fps": 2.0, "wave": Vector2(0, 14), "freq": 0.8, "tilt": 0.05,
		"par": 0.18, "y": [0.2, 0.6], "every": [8.0, 13.0], "max": 1, "a": 0.92},
	{"id": &"meteor", "biome": 5, "tex": ["meteor"], "move": "glide", "from": "edge",
		"vx": [380.0, 520.0], "vy": [100.0, 140.0], "par": 0.05, "y": [0.02, 0.4],
		"every": [3.0, 8.0], "max": 1, "a": 0.8, "size": [0.4, 0.8], "lively": true},
	# Solar System
	{"id": &"ufo", "biome": 6, "tex": ["ufo_0", "ufo_1"], "move": "ufo", "from": "edge",
		"vx": [45.0, 70.0], "wave": Vector2(0, 16), "freq": 2.4, "tilt": 0.12, "fps": 3.0,
		"par": 0.14, "every": [5.0, 9.0], "max": 1, "a": 0.88, "size": [0.7, 1.0]},
	{"id": &"comet", "biome": 6, "tex": ["comet"], "move": "glide", "from": "edge",
		"vx": [70.0, 100.0], "vy": [17.0, 25.0], "par": 0.06, "every": [8.0, 14.0], "max": 1,
		"a": 0.8, "size": [0.6, 0.95]},
	{"id": &"probe", "biome": 6, "tex": ["probe"], "move": "glide", "from": "edge",
		"vx": [14.0, 24.0], "spin": 0.12, "par": 0.1, "every": [9.0, 15.0], "max": 1, "a": 0.82,
		"size": [0.6, 0.9]},
	{"id": &"rocket", "biome": 6, "tex": ["rocket_0", "rocket_1"], "move": "glide",
		"from": "bottom", "vy": [-150.0, -100.0], "wave": Vector2(4, 0), "freq": 5.0, "fps": 9.0,
		"par": 0.12, "every": [7.0, 13.0], "max": 1, "a": 0.85, "size": [0.55, 0.85]},
	{"id": &"abduction", "biome": 6, "tex": ["ufo_0", "ufo_1"], "move": "abduct", "from": "side",
		"wave": Vector2(0, 6), "freq": 2.0, "tilt": 0.05, "fps": 4.0, "par": 0.14,
		"y": [0.15, 0.45], "a": 0.92, "rare": true},
	# Galaxy
	{"id": &"whale", "biome": 7, "tex": ["whale_0", "whale_1"], "move": "glide", "from": "edge",
		"vx": [30.0, 45.0], "vy": [-6.0, 2.0], "wave": Vector2(0, 18), "freq": 0.7, "tilt": 0.05,
		"fps": 0.9, "par": 0.07, "every": [7.0, 12.0], "max": 1, "a": 0.72, "size": [0.85, 1.1]},
	{"id": &"fleet", "biome": 7, "tex": ["ufo_far_0", "ufo_far_1"], "move": "glide", "from": "edge",
		"vx": [25.0, 40.0], "wave": Vector2(0, 5), "freq": 1.8, "fps": 2.0, "par": 0.04,
		"every": [6.0, 11.0], "max": 1, "a": 0.7, "size": [0.7, 1.0],
		"group": [Vector2(0, 0), Vector2(-50, -20), Vector2(-48, 24), Vector2(-100, 2)]},
	{"id": &"shooting_star", "biome": 7, "tex": ["meteor"], "move": "glide", "from": "edge",
		"vx": [420.0, 560.0], "vy": [110.0, 150.0], "par": 0.03, "y": [0.02, 0.5],
		"every": [3.0, 7.0], "max": 1, "a": 0.7, "size": [0.3, 0.55], "lively": true},
	{"id": &"astro_koi", "biome": 7, "tex": ["astro_koi_0", "astro_koi_1"], "move": "glide",
		"from": "edge", "vx": [35.0, 50.0], "wave": Vector2(0, 14), "freq": 1.1, "tilt": 0.35,
		"fps": 2.0, "par": 0.15, "a": 0.9, "rare": true},
	# Deep Space
	{"id": &"jelly", "biome": 8, "tex": ["jelly_0", "jelly_1"], "move": "glide", "from": "bottom",
		"vy": [-40.0, -18.0], "wave": Vector2(18, 0), "freq": 0.7, "fps": 1.3, "par": 0.12,
		"every": [3.0, 6.0], "max": 3, "a": 0.68, "size": [0.45, 0.95], "red": true},
	{"id": &"streak", "biome": 8, "tex": ["streak"], "move": "glide", "from": "top",
		"vy": [420.0, 640.0], "par": 0.1, "every": [0.7, 1.8], "max": 4, "a": 0.6,
		"size": [0.5, 1.1], "small": true, "lively": true, "red": true},
	{"id": &"ray", "biome": 8, "tex": ["ray_0", "ray_1"], "move": "glide", "from": "edge",
		"vx": [40.0, 55.0], "vy": [-8.0, 4.0], "wave": Vector2(0, 20), "freq": 0.8, "fps": 1.0,
		"par": 0.08, "a": 0.75, "rare": true, "red": true},
]

## Textures a biome needs beyond the "tex" lists of its species.
const EXTRA_TEXTURES: Dictionary = {
	0: ["pad"], 1: ["foam"], 4: ["kite_tail"], 6: ["beam", "frog_1"],
}


## One pooled creature.
class Actor extends RefCounted:
	var node: Node2D
	var parts: Array[Sprite2D] = []
	var frames: Array[Texture2D] = []
	var spec: Dictionary = {}
	var active := false
	var leaving := false
	var pos := Vector2.ZERO       ## Column coordinates.
	var vel := Vector2.ZERO
	var dir := 1.0                ## 1 looks right, -1 looks left.
	var size := 1.0
	var age := 0.0
	var fade := 0.0
	var phase := 0.0
	var timer := 0.0              ## Time to the next hop, dart, peck...
	var action := 0.0             ## Time spent in the current hop or dart.
	var extra := Vector2.ZERO     ## Hop side step, water point of a leap...


var _pool: Array[Actor] = []
var _textures: Dictionary = {}
## Files being loaded in the background (file name -> path).
var _pending: Dictionary = {}
## A web build without threads would decode every threaded request at once, so
## there the file names wait in _queue and are loaded one per frame.
var _one_per_frame := OS.has_feature("web") and not OS.has_feature("threads")
var _queue: Array[String] = []
var _timers: Array[float] = []
var _view := Vector2(Config.WORLD_WIDTH, Config.DESIGN_HEIGHT)
var _biome := -1
var _has_scroll := false
var _target_scroll := 0.0
var _scroll := 0.0
var _height := 0.0
var _calm := false
var _faint := false
var _settings: Node


func _ready() -> void:
	_timers.resize(SPECIES.size())
	for i in POOL_SIZE:
		var actor := Actor.new()
		actor.node = Node2D.new()
		actor.node.visible = false
		add_child(actor.node)
		for k in PARTS:
			var sprite := Sprite2D.new()
			actor.node.add_child(sprite)
			actor.parts.append(sprite)
		_pool.append(actor)
	_settings = get_node_or_null("/root/Settings")
	if _settings != null and _settings.has_signal(&"changed"):
		_settings.connect(&"changed", _on_settings_changed)
	_read_settings()


func _exit_tree() -> void:
	# Collect unfinished requests, so the loader does not keep them.
	for file: String in _pending.keys():
		_fetch(file)


## Called by game.gd every physics frame (same values as the background).
func set_scroll(camera_y: float, height_m: float) -> void:
	if not _has_scroll:
		_has_scroll = true
		_scroll = -camera_y
	_target_scroll = -camera_y
	_height = height_m


## For menus: show the life of one height, drifting slowly.
func show_biome(height_m: float) -> void:
	_has_scroll = false
	_height = height_m


func _process(delta: float) -> void:
	_view = get_viewport().get_visible_rect().size
	offset = Vector2((_view.x - Config.WORLD_WIDTH) * 0.5, 0.0)
	var before: float = _scroll
	if _has_scroll:
		_scroll = lerpf(_scroll, _target_scroll, clampf(delta * SMOOTHING, 0.0, 1.0))
	elif not _calm:
		_scroll += IDLE_SPEED * delta
	var moved: float = _scroll - before

	var biome: int = Biomes.biome_at(_height)
	if biome != _biome:
		_enter_biome(biome)
	if not _queue.is_empty():
		_fetch(_queue[0])
	_run_spawners(delta)
	for actor in _pool:
		if actor.active:
			_update_actor(actor, delta, moved)


# --- Spawning ------------------------------------------------------------------

func _enter_biome(biome: int) -> void:
	_biome = biome
	_prepare_textures(biome)
	for actor in _pool:
		if actor.active and int(actor.spec["biome"]) != biome:
			actor.leaving = true
	# Fill the new biome at once, so it never looks empty.
	for i in SPECIES.size():
		var spec: Dictionary = SPECIES[i]
		if int(spec["biome"]) != biome:
			continue
		if spec.get("rare", false):
			_timers[i] = randf_range(5.0, 14.0)
			continue
		_timers[i] = _interval(spec) * randf_range(0.3, 1.0)
		var count: int = 1
		if spec.get("small", false):
			count = int(spec["max"]) / 2
		for n in count:
			_spawn(spec, true)


func _run_spawners(delta: float) -> void:
	for i in SPECIES.size():
		var spec: Dictionary = SPECIES[i]
		if int(spec["biome"]) != _biome:
			continue
		_timers[i] -= delta
		if _timers[i] > 0.0:
			continue
		if spec.get("rare", false):
			_timers[i] = randf_range(30.0, 55.0)
			if randf() < RARE_CHANCE:
				_spawn(spec, false)
		else:
			_timers[i] = _interval(spec)
			_spawn(spec, false)


func _interval(spec: Dictionary) -> float:
	var every: Array = spec["every"]
	return randf_range(every[0], every[1]) * (2.0 if _calm else 1.0)


## Takes an actor from the pool and places it, unless the limits are reached.
## `present` = put it on screen right away (entering a biome).
func _spawn(spec: Dictionary, present: bool) -> void:
	if _calm and spec.get("lively", false):
		return
	var small: bool = spec.get("small", false)
	var same: int = 0
	var creatures: int = 0
	var spare: Actor = null
	for actor in _pool:
		if not actor.active:
			spare = actor
			continue
		if actor.leaving:
			continue
		if actor.spec["id"] == spec["id"]:
			same += 1
		if not actor.spec.get("small", false):
			creatures += 1
	var limit: int = spec.get("max", 1)
	if _calm and small:
		limit = maxi(1, limit / 3)
	if spare == null or same >= limit:
		return
	var rare: bool = spec.get("rare", false)
	# A rare guest may come even when the screen is full.
	if not small and not rare and creatures >= (MAX_CREATURES_CALM if _calm else MAX_CREATURES):
		return
	_setup(spare, spec, present)


func _setup(actor: Actor, spec: Dictionary, present: bool) -> void:
	actor.spec = spec
	actor.frames.clear()
	var files: Array = spec["tex"]
	if spec.get("pick", false):
		files = [files.pick_random()]
	for file: String in files:
		var texture: Texture2D = _textures.get(file)
		if texture != null:
			actor.frames.append(texture)
	if actor.frames.is_empty():
		return
	actor.active = true
	actor.leaving = false
	actor.age = 0.0
	actor.fade = 0.0
	actor.action = 0.0
	actor.phase = randf() * TAU
	actor.timer = randf_range(0.6, 2.5)
	actor.extra = Vector2.ZERO
	actor.dir = 1.0 if randf() < 0.5 else -1.0
	if spec["from"] == "edge_stuck":
		# Resting creatures take turns on the two sides, so they do not overlap.
		for other in _pool:
			if other != actor and other.active and other.spec["from"] == "edge_stuck":
				actor.dir = -other.dir
	var size: Array = spec.get("size", [1.0, 1.0])
	actor.size = randf_range(size[0], size[1])
	var speed: float = 0.4 if _calm else 1.0
	var vx: Array = spec.get("vx", [0.0, 0.0])
	var vy: Array = spec.get("vy", [0.0, 0.0])
	actor.vel = Vector2(randf_range(vx[0], vx[1]) * actor.dir, randf_range(vy[0], vy[1])) * speed

	for part in actor.parts:
		part.visible = false
		part.position = Vector2.ZERO
		part.rotation = 0.0
		part.skew = 0.0
		part.flip_h = actor.dir < 0.0
		part.scale = Vector2.ONE * TEX_SCALE * actor.size
		part.modulate = Color.WHITE
		part.centered = true
		part.offset = Vector2.ZERO

	_place(actor, present)
	_build_parts(actor)
	actor.node.modulate = Color(1.0, 1.0, 1.0, 0.0)
	actor.node.position = actor.pos
	actor.node.visible = true


func _place(actor: Actor, present: bool) -> void:
	var spec: Dictionary = actor.spec
	var half: Vector2 = actor.frames[0].get_size() * TEX_SCALE * actor.size * 0.5
	var band: Array = spec.get("y", [0.08, 0.75])
	var y: float = randf_range(band[0], band[1]) * _view.y
	var width: float = Config.WORLD_WIDTH
	var x: float = randf_range(half.x, width - half.x)
	match String(spec.get("from", "any")):
		"edge":
			if present:
				# Already on its way, near the side it came from.
				var inset: float = randf_range(0.02, 0.3) * width
				x = inset if actor.dir > 0.0 else width - inset
			else:
				x = -half.x if actor.dir > 0.0 else width + half.x
		"side":
			var inset: float = randf_range(minf(half.x, 60.0), SIDE_ZONE)
			x = inset if actor.dir > 0.0 else width - inset
		"river":
			# The leap is about 180 px long and centred on the water.
			x = width * 0.43 - actor.dir * randf_range(70.0, 100.0)
		"edge_stuck":
			x = half.x - 6.0 if actor.dir > 0.0 else width - half.x + 6.0
		"top":
			y = randf_range(0.0, _view.y * 0.8) if present else -half.y
		"bottom":
			y = randf_range(0.3, 0.9) * _view.y if present else _view.y + half.y
	actor.pos = Vector2(x, y)


## Chooses which sprites the actor uses.
func _build_parts(actor: Actor) -> void:
	var move: String = actor.spec["move"]
	var group: Array = actor.spec.get("group", [])
	if not group.is_empty():
		for k in mini(group.size(), PARTS):
			var spot: Vector2 = group[k]
			_use(actor.parts[k], actor.frames[0])
			actor.parts[k].position = Vector2(spot.x * actor.dir, spot.y) * actor.size
		return
	match move:
		"hop":
			# Lily pad, then the frog on top of it.
			_use(actor.parts[0], _textures.get("pad"))
			actor.parts[0].position = Vector2(0, 30) * actor.size
			_use(actor.parts[1], actor.frames[0])
		"leap":
			_use(actor.parts[0], actor.frames[0])
			_use(actor.parts[1], _textures.get("foam"))
			actor.extra = actor.pos
			actor.vel = Vector2(randf_range(80.0, 140.0) * actor.dir, -randf_range(380.0, 470.0))
		"abduct":
			# Beam, saucer and a surprised frog on its way up.
			_use(actor.parts[0], _textures.get("beam"))
			actor.parts[0].position = Vector2(0, 108) * actor.size
			_use(actor.parts[1], actor.frames[0])
			_use(actor.parts[2], _textures.get("frog_1"))
		"ufo":
			_use(actor.parts[0], _textures.get("beam"))
			actor.parts[0].position = Vector2(0, 108) * actor.size
			actor.parts[0].visible = false
			_use(actor.parts[1], actor.frames[0])
		_:
			_use(actor.parts[0], actor.frames[0])
			if actor.spec["id"] == &"kite":
				var tail: Sprite2D = actor.parts[1]
				_use(tail, _textures.get("kite_tail"))
				if tail.texture != null:
					# Hangs from its top end, so skew swings the loose end.
					tail.centered = false
					tail.offset = Vector2(-tail.texture.get_width() * 0.5, 0.0)
					var kite_0: Texture2D = _textures.get("kite_0")
					var below: float = 46.0 if actor.frames[0] == kite_0 else 20.0
					tail.position = Vector2(0.0, below * actor.size)


func _use(sprite: Sprite2D, texture: Texture2D) -> void:
	sprite.texture = texture
	sprite.visible = texture != null


# --- Animation -----------------------------------------------------------------

func _update_actor(actor: Actor, delta: float, moved: float) -> void:
	var spec: Dictionary = actor.spec
	actor.age += delta
	var scroll_step: float = moved * float(spec.get("par", 0.2))
	actor.pos.y += scroll_step
	var move: String = spec["move"]
	match move:
		"leap":
			_move_leap(actor, delta, scroll_step)
		"dart":
			_move_dart(actor, delta)
		"hop":
			_move_hop(actor, delta)
		_:
			actor.pos += actor.vel * delta
			_animate(actor, move, delta)

	# Swaying, rocking and turning.
	var sway := Vector2.ZERO
	var amp: Vector2 = spec.get("wave", Vector2.ZERO)
	if amp != Vector2.ZERO:
		var w: float = actor.age * float(spec.get("freq", 1.0)) + actor.phase
		sway = Vector2(sin(w * 0.7) * amp.x, sin(w) * amp.y) * (0.3 if _calm else 1.0)
	actor.node.position = actor.pos + sway
	if not _calm:
		var tilt: float = spec.get("tilt", 0.0)
		var spin: float = spec.get("spin", 0.0)
		if tilt > 0.0 or spin > 0.0:
			var turn: float = sin(actor.age * float(spec.get("freq", 0.8)) + actor.phase) * tilt
			turn += actor.age * spin * actor.dir
			if move == "abduct" or move == "ufo":
				actor.parts[1].rotation = turn
			elif spec.has("group"):
				for part in actor.parts:
					part.rotation = turn
			else:
				actor.parts[0].rotation = turn

	_fade_and_recycle(actor, delta)


## Frames, played back and forth.
func _frame(actor: Actor, fps: float, offset_time: float = 0.0) -> Texture2D:
	var count: int = actor.frames.size()
	if count < 2 or fps <= 0.0:
		return actor.frames[0]
	if _calm:
		fps = minf(fps * 0.4, 2.0)
	var step: int = int((actor.age + offset_time + actor.phase) * fps) % (count * 2 - 2)
	return actor.frames[step if step < count else count * 2 - 2 - step]


func _animate(actor: Actor, move: String, delta: float) -> void:
	var fps: float = actor.spec.get("fps", 0.0)
	if actor.spec.has("group"):
		for k in PARTS:
			if actor.parts[k].visible:
				actor.parts[k].texture = _frame(actor, fps, k * 0.13)
		return
	match move:
		"stand":
			# Mostly still; now and then it looks around, pecks or waves.
			if fps > 0.0:
				actor.parts[0].texture = _frame(actor, fps)
				return
			actor.timer -= delta
			if actor.timer <= 0.0:
				actor.action = 1.0 - actor.action
				actor.timer = randf_range(0.8, 1.6) if actor.action > 0.0 else randf_range(2.0, 4.5)
			actor.parts[0].texture = actor.frames[int(actor.action) % actor.frames.size()]
		"ufo":
			actor.parts[1].texture = _frame(actor, fps)
			# The beam comes on for a moment now and then.
			actor.parts[0].visible = not _calm and fmod(actor.age + actor.phase, 6.0) < 1.8
		"abduct":
			actor.parts[1].texture = _frame(actor, fps)
			var t: float = fmod(actor.age, 4.5) / 4.5
			var frog: Sprite2D = actor.parts[2]
			frog.position = Vector2(sin(actor.age * 3.0) * 6.0, lerpf(165.0, 25.0, t)) * actor.size
			frog.rotation = 0.0 if _calm else sin(actor.age * 2.0) * 0.5
			frog.scale = Vector2.ONE * TEX_SCALE * actor.size * lerpf(0.75, 0.4, t)
			frog.modulate.a = clampf(minf(t, 1.0 - t) * 6.0, 0.0, 1.0)
		_:
			actor.parts[0].texture = _frame(actor, fps)
			if actor.spec["id"] == &"kite" and not _calm:
				actor.parts[1].skew = sin(actor.age * 2.3 + actor.phase) * 0.25


## Salmon: an arc out of the water with a splash where it leaves and lands.
func _move_leap(actor: Actor, delta: float, scroll_step: float) -> void:
	actor.extra.y += scroll_step
	var fish: Sprite2D = actor.parts[0]
	var water: Sprite2D = actor.parts[1]
	if fish.visible:
		actor.vel.y += 520.0 * delta
		actor.pos += actor.vel * delta
		fish.texture = _frame(actor, actor.spec["fps"])
		fish.rotation = atan(actor.vel.y / actor.vel.x)
		if actor.vel.y > 0.0 and actor.pos.y >= actor.extra.y:
			# Back in the water: only the splash stays for a moment.
			fish.visible = false
			actor.action = 0.0
			actor.extra.x = actor.pos.x
	else:
		actor.action += delta
		if actor.action > 0.6:
			actor.leaving = true
	var since: float = actor.age if fish.visible else actor.action
	water.position = actor.extra - actor.pos
	water.visible = since < 0.5
	water.scale = Vector2.ONE * TEX_SCALE * actor.size * (0.6 + since)
	water.modulate.a = clampf(1.0 - since * 2.0, 0.0, 1.0)


## Dragonfly and water strider: rest, then a quick dash.
func _move_dart(actor: Actor, delta: float) -> void:
	actor.timer -= delta
	if actor.timer <= 0.0:
		actor.timer = randf_range(0.7, 2.0)
		actor.dir = 1.0 if randf() < 0.5 else -1.0
		# Stay on screen: turn back near the sides.
		if actor.pos.x < 100.0:
			actor.dir = 1.0
		elif actor.pos.x > Config.WORLD_WIDTH - 100.0:
			actor.dir = -1.0
		var burst: float = 90.0 if _calm else 260.0
		actor.vel = Vector2(randf_range(0.4, 1.0) * burst * actor.dir, randf_range(-0.4, 0.4) * burst)
		actor.parts[0].flip_h = actor.dir < 0.0
	actor.pos += actor.vel * delta
	actor.vel *= exp(-3.5 * delta)
	var fps: float = actor.spec.get("fps", 0.0)
	if fps > 0.0:
		actor.parts[0].texture = _frame(actor, fps)
	else:
		# The strider moves its legs while it glides.
		actor.parts[0].texture = actor.frames[1 if actor.vel.length() > 60.0 else 0]


## Frog: sits on its pad and hops now and then.
func _move_hop(actor: Actor, delta: float) -> void:
	var frog: Sprite2D = actor.parts[1]
	if _calm:
		return
	actor.timer -= delta
	if actor.timer > 0.0:
		return
	actor.action = minf(actor.action + delta / 0.7, 1.0)
	var lift: float = sin(actor.action * PI)
	# Hops out and, the next time, back again.
	var from: float = actor.extra.x
	var to: float = 0.0 if absf(from) > 1.0 else 28.0 * actor.dir
	frog.position = Vector2(lerpf(from, to, actor.action), -70.0 * lift) * actor.size
	frog.flip_h = (to - from) < 0.0
	frog.texture = actor.frames[1 if actor.action < 1.0 else 0]
	if actor.action >= 1.0:
		actor.extra.x = to
		actor.action = 0.0
		actor.timer = randf_range(1.8, 4.5)


func _fade_and_recycle(actor: Actor, delta: float) -> void:
	if actor.leaving:
		actor.fade -= delta / FADE_OUT
	else:
		actor.fade = minf(actor.fade + delta / FADE_IN, 1.0)
	var color := Color.WHITE
	if actor.spec.get("red", false):
		# Red shift: deeper is redder.
		var deep: float = clampf((_height - Biomes.START_HEIGHTS[Biomes.Id.DEEP]) / 600.0, 0.0, 1.0)
		color = color.lerp(Color(1.0, 0.6, 0.6), deep)
	var alpha: float = float(actor.spec.get("a", 0.8)) * clampf(actor.fade, 0.0, 1.0)
	color.a = alpha * (HIGH_CONTRAST_ALPHA if _faint else 1.0)
	actor.node.modulate = color

	# Gone off screen? The margin covers formations and freshly spawned actors.
	var margin: float = 280.0
	var p: Vector2 = actor.node.position
	var vx: float = actor.vel.x
	var gone: bool = p.y > _view.y + margin or p.y < -margin \
			or (p.x < -margin and vx <= 0.0) or (p.x > Config.WORLD_WIDTH + margin and vx >= 0.0)
	if gone or (actor.leaving and actor.fade <= 0.0):
		_release(actor)


func _release(actor: Actor) -> void:
	actor.active = false
	actor.node.visible = false


# --- Setup ---------------------------------------------------------------------

## Has this biome's textures ready, starts loading the next biome's in the
## background and forgets the rest.
func _prepare_textures(biome: int) -> void:
	var now: Array[String] = _files_of(biome)
	var next: Array[String] = _files_of(biome + 1)
	for file: String in _textures.keys():
		if not now.has(file) and not next.has(file):
			_textures.erase(file)
	for file in now:
		_fetch(file)
	_queue.clear()
	for file in next:
		_request(file)


func _files_of(biome: int) -> Array[String]:
	var files: Array[String] = []
	for spec: Dictionary in SPECIES:
		if int(spec["biome"]) == biome:
			for file: String in spec["tex"]:
				files.append(file)
	for file: String in EXTRA_TEXTURES.get(biome, []):
		files.append(file)
	return files


func _request(file: String) -> void:
	var path: String = ART_DIR + file + ".webp"
	if _textures.has(file) or _pending.has(file) or not ResourceLoader.exists(path):
		return
	if _one_per_frame:
		if not _queue.has(file):
			_queue.append(file)
		return
	# A request left by an earlier scene is simply picked up again.
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		if ResourceLoader.load_threaded_request(path) != OK:
			return
	_pending[file] = path


## Puts a texture in the cache. Instant if its background load has finished.
func _fetch(file: String) -> void:
	_queue.erase(file)
	if _pending.has(file):
		var pending_path: String = _pending[file]
		_pending.erase(file)
		_textures[file] = ResourceLoader.load_threaded_get(pending_path)
		return
	var path: String = ART_DIR + file + ".webp"
	if not _textures.has(file) and ResourceLoader.exists(path):
		_textures[file] = load(path)


func _read_settings() -> void:
	_calm = false
	_faint = false
	if _settings == null:
		return
	_calm = bool(_settings.get(&"reduced_motion"))
	_faint = bool(_settings.get(&"high_contrast"))


func _on_settings_changed(_key: StringName) -> void:
	var was_calm: bool = _calm
	_read_settings()
	if _calm != was_calm:
		# Start over with the new amount of life.
		for actor in _pool:
			_release(actor)
		_biome = -1
