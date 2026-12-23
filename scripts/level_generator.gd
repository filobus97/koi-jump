extends Node
## Procedural level generator with object pooling.
##
## Builds an endless chain of "safe" platforms (everything except crumbling
## ones) whose vertical gaps never exceed `Config.MAX_SAFE_GAP`, so the level is
## always climbable. Crumbling platforms and pickups are extras placed around
## that chain. Difficulty rises with height (see `difficulty_for`).
##
## `game.gd` calls `setup()` once, `reset()` at the start of a run and
## `update()` every physics frame. Platforms and pickups that fall below the
## screen are deactivated and reused from the pools instead of being freed.

const Config := preload("res://scripts/config.gd")
const Biomes := preload("res://scripts/biomes.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const PlatformScene := preload("res://scenes/platform.tscn")
const PickupScene := preload("res://scenes/pickup.tscn")

## Spawn this far above the top of the screen / recycle this far below the bottom.
const SPAWN_MARGIN := 300.0
const RECYCLE_MARGIN := 150.0

## Vertical gap between safe platforms at difficulty 0 (up to MAX_SAFE_GAP at 1).
const GAP_EASY := 95.0
const GAP_MIN := 70.0
## Conservative half width used for placing platforms inside the column.
const PLACE_HALF_WIDTH := 80.0
const EDGE_MARGIN := 12.0
## Preferred minimum horizontal distance between consecutive platforms.
const MIN_X_DISTANCE := 120.0
## Number of platforms at the start that are only ROCK / LILY_PAD.
const INTRO_COUNT := 10

## Heights (metres) from which the harder kinds appear.
const LOG_MIN_HEIGHT := 30.0
const WET_MIN_HEIGHT := 80.0
const CRUMBLE_MIN_HEIGHT := 50.0
const CHARM_MIN_HEIGHT := 40.0
const CHARM_MIN_SPACING := 60.0

## Pickup chances per safe platform. Scales are common low down and rarer (but
## worth more, Config.SCALE_VALUES) higher up.
const SCALE_CHANCE_LOW := 0.28
const SCALE_CHANCE_HIGH := 0.12
## Height (metres) from which the chance stays at SCALE_CHANCE_HIGH.
const SCALE_THIN_HEIGHT := 1550.0
## After this many platforms in a row without a scale, the next one gets one.
const SCALE_MAX_DRY := 14
const SCALE_LINE_CHANCE := 0.06
const LOTUS_CHANCE := 0.06
const CHARM_CHANCE := 0.015
const INTRO_SCALE_CHANCE := 0.2

## Triple scales: one every TRIPLE_GAP metres (random in that range), the first
## one above TRIPLE_MIN_HEIGHT. It takes the place of a single ordinary scale.
const TRIPLE_MIN_HEIGHT := 100.0
const TRIPLE_GAP := Vector2(200.0, 300.0)

## Shining scales: one every SHINING_GAP metres (random in that range), the first
## one above SHINING_MIN_HEIGHT. Each floats beside a static platform, away from
## the next one, close enough to fetch and still land on the same platform again.
const SHINING_MIN_HEIGHT := 60.0
const SHINING_GAP := Vector2(130.0, 240.0)
## Sideways distance from that platform and height above it, pixels.
const SHINING_OFFSET := Vector2(170.0, 230.0)
const SHINING_RISE := Vector2(160.0, 230.0)

var platforms: Array[Node2D] = []   # active platforms
var pickups: Array[Node2D] = []     # active pickups

var _platform_pool: Array[Node2D] = []
var _pickup_pool: Array[Node2D] = []
var _platform_parent: Node2D
var _pickup_parent: Node2D
var _rng := RandomNumberGenerator.new()

var _start_y: float = 0.0
var _next_y: float = 0.0          # y of the next safe platform to place
var _last_x: float = 0.0
var _last_kind: int = -1
var _count: int = 0               # safe platforms placed since reset()
var _last_charm_height: float = -1000.0
var _dry: int = 0                 # platforms since the last scale
var _next_shining: float = 0.0    # height (m) from which the next one may appear
var _next_triple: float = 0.0     # the same for the next triple scale
var _perch_y: float = 0.0         # y of the last platform a shining scale can hang by
var _has_perch: bool = false      # true if the platform just below is such a one


func _ready() -> void:
	_rng.randomize()


## Provide the nodes the platforms / pickups are added to.
func setup(platform_parent: Node2D, pickup_parent: Node2D) -> void:
	_platform_parent = platform_parent
	_pickup_parent = pickup_parent
	_rng.randomize()


## Use a fixed seed (tests, daily challenges).
func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


## 0..1 difficulty for a given height in metres.
func difficulty_for(height_m: float) -> float:
	return clampf(height_m / Config.MAX_DIFFICULTY_HEIGHT, 0.0, 1.0)


## Recycle everything and build the first screen below/around `start_position`.
func reset(start_position: Vector2) -> void:
	_recycle_all()
	_start_y = start_position.y
	_count = 0
	_last_kind = -1
	_last_charm_height = -1000.0
	_dry = 0
	_next_shining = SHINING_MIN_HEIGHT + _rng.randf() * SHINING_GAP.y
	_next_triple = TRIPLE_MIN_HEIGHT + _rng.randf() * (TRIPLE_GAP.y - TRIPLE_GAP.x)
	_has_perch = false

	# Guaranteed rock centred under the koi.
	var rock_y: float = start_position.y + 60.0
	_spawn_platform(PlatformScript.Kind.ROCK, Vector2(start_position.x, rock_y), 0.0)
	_last_x = start_position.x
	_last_kind = PlatformScript.Kind.ROCK
	_next_y = rock_y - _safe_gap(0.0)

	# First screen (and a bit more).
	var first_top: float = _start_y - Config.DESIGN_HEIGHT - SPAWN_MARGIN
	while _next_y > first_top:
		_place_next()


## Spawn platforms above the screen and recycle those that fell below it.
func update(top_y: float, bottom_y: float, height_m: float) -> void:
	# `height_m` is the player's height; new platforms use their own y instead.
	while _next_y > top_y - SPAWN_MARGIN:
		_place_next()

	var limit: float = bottom_y + RECYCLE_MARGIN
	for i in range(platforms.size() - 1, -1, -1):
		var p: Node2D = platforms[i]
		if p.position.y > limit:
			p.deactivate()
			platforms.remove_at(i)
			_platform_pool.append(p)
	for i in range(pickups.size() - 1, -1, -1):
		var k: Node2D = pickups[i]
		var gone: bool = (not k.active) and (not k.visible)
		if gone or k.position.y > limit:
			k.deactivate()
			pickups.remove_at(i)
			_pickup_pool.append(k)


# --- Placement -------------------------------------------------------------------

## Place the next safe platform at `_next_y`, its pickups and an optional
## crumbling extra, then advance `_next_y` by the following gap.
func _place_next() -> void:
	var y: float = _next_y
	var height_m: float = maxf(0.0, _start_y - y) / Config.PIXELS_PER_METER
	var intro: bool = _count < INTRO_COUNT
	var diff: float = 0.0 if intro else difficulty_for(height_m)

	var kind: int = _pick_kind(diff, height_m, intro)
	var x: float = _pick_x()
	_spawn_platform(kind, Vector2(x, y), diff)
	# A shining scale hangs by the platform below, on the side away from this one.
	if _has_perch and height_m >= _next_shining:
		_spawn_shining(_last_x, _perch_y, x)
		_next_shining = height_m + _rng.randf_range(SHINING_GAP.x, SHINING_GAP.y)
	var pickup_count: int = pickups.size()
	_place_pickups(kind, x, y, height_m, intro)
	# Only a still, dry platform without a lotus is a safe place to fetch from.
	_has_perch = not intro and (kind == PlatformScript.Kind.ROCK \
			or kind == PlatformScript.Kind.LILY_PAD) \
			and (pickups.size() == pickup_count or pickups.back().kind != PickupScript.Kind.LOTUS)
	_perch_y = y

	var gap: float = _safe_gap(diff)

	# Crumbling platforms are extras between this platform and the next one.
	if not intro and height_m > CRUMBLE_MIN_HEIGHT and gap >= 110.0 \
			and _rng.randf() < lerpf(0.08, 0.35, diff):
		var cy: float = y - gap * _rng.randf_range(0.4, 0.6)
		var cx: float = _pick_x_away_from(x)
		_spawn_platform(PlatformScript.Kind.CRUMBLING, Vector2(cx, cy), diff)

	_last_x = x
	_last_kind = kind
	_count += 1
	_next_y = y - gap


func _safe_gap(diff: float) -> float:
	var gap: float = lerpf(GAP_EASY, Config.MAX_SAFE_GAP, diff) * _rng.randf_range(0.7, 1.0)
	return clampf(gap, GAP_MIN, Config.MAX_SAFE_GAP)


func _pick_kind(diff: float, height_m: float, intro: bool) -> int:
	var w_rock: float = lerpf(60.0, 25.0, diff)
	var w_lily: float = lerpf(30.0, 20.0, diff)
	var w_log: float = 0.0
	var w_wet: float = 0.0
	if not intro:
		if height_m >= LOG_MIN_HEIGHT:
			w_log = lerpf(8.0, 28.0, diff)
		if height_m >= WET_MIN_HEIGHT and _last_kind != PlatformScript.Kind.WET_ROCK:
			w_wet = lerpf(6.0, 22.0, diff)
	var total: float = w_rock + w_lily + w_log + w_wet
	var roll: float = _rng.randf() * total
	if roll < w_rock:
		return PlatformScript.Kind.ROCK
	roll -= w_rock
	if roll < w_lily:
		return PlatformScript.Kind.LILY_PAD
	roll -= w_lily
	if roll < w_log:
		return PlatformScript.Kind.LOG
	return PlatformScript.Kind.WET_ROCK if w_wet > 0.0 else PlatformScript.Kind.ROCK


func _pick_x() -> float:
	return _pick_x_away_from(_last_x)


## Random x inside the column, preferably far from `other_x` (a few re-rolls).
func _pick_x_away_from(other_x: float) -> float:
	var lo: float = PLACE_HALF_WIDTH + EDGE_MARGIN
	var hi: float = Config.WORLD_WIDTH - PLACE_HALF_WIDTH - EDGE_MARGIN
	var x: float = _rng.randf_range(lo, hi)
	for _try in 4:
		if absf(x - other_x) >= MIN_X_DISTANCE:
			break
		x = _rng.randf_range(lo, hi)
	return x


## Decide which (single) kind of pickup goes with the platform just placed.
func _place_pickups(kind: int, x: float, y: float, height_m: float, intro: bool) -> void:
	if intro:
		# Only a few scales near the start (never on the very first platform).
		if _count > 0 and _rng.randf() < INTRO_SCALE_CHANCE:
			_spawn_scale_above(x, y)
		return

	# Wind charm: rare, only high enough and not too close to the previous one.
	if height_m > CHARM_MIN_HEIGHT and height_m - _last_charm_height >= CHARM_MIN_SPACING \
			and _rng.randf() < CHARM_CHANCE:
		_spawn_pickup(PickupScript.Kind.WIND_CHARM, Vector2(_clamp_x(x), y - 110.0))
		_last_charm_height = height_m
		return

	# Lotus spring sits on top of static platforms.
	if (kind == PlatformScript.Kind.ROCK or kind == PlatformScript.Kind.LILY_PAD) \
			and _rng.randf() < LOTUS_CHANCE:
		var lx: float = x + _rng.randf_range(-25.0, 25.0)
		_spawn_pickup(PickupScript.Kind.LOTUS, Vector2(lx, y - 18.0))
		return

	# Golden scale(s) floating above the platform.
	_dry += 1
	var chance: float = lerpf(SCALE_CHANCE_LOW, SCALE_CHANCE_HIGH,
			clampf(height_m / SCALE_THIN_HEIGHT, 0.0, 1.0))
	if _rng.randf() < chance or _dry >= SCALE_MAX_DRY:
		_dry = 0
		if _rng.randf() < SCALE_LINE_CHANCE:
			var base_y: float = y - _rng.randf_range(70.0, 90.0)
			for i in 3:
				_spawn_gold(Vector2(_clamp_x(x), base_y - 45.0 * i))
		elif height_m >= _next_triple:
			_next_triple = height_m + _rng.randf_range(TRIPLE_GAP.x, TRIPLE_GAP.y)
			_spawn_scale_above(x, y, PickupScript.Look.TRIPLE)
		else:
			_spawn_scale_above(x, y)


func _spawn_scale_above(x: float, y: float, look: int = PickupScript.Look.PLAIN) -> void:
	var sx: float = _clamp_x(x + _rng.randf_range(-30.0, 30.0))
	_spawn_gold(Vector2(sx, y - _rng.randf_range(70.0, 120.0)), look)


## A shining scale beside the platform at (`x`, `y`), away from `next_x`.
func _spawn_shining(x: float, y: float, next_x: float) -> void:
	var offset: float = _rng.randf_range(SHINING_OFFSET.x, SHINING_OFFSET.y)
	var side: float = -1.0 if next_x > x else 1.0
	if x + side * offset < 30.0 or x + side * offset > Config.WORLD_WIDTH - 30.0:
		side = -side
	_spawn_gold(Vector2(_clamp_x(x + side * offset),
			y - _rng.randf_range(SHINING_RISE.x, SHINING_RISE.y)), PickupScript.Look.SHINING)


## A golden scale, worth what its place says, times TRIPLE_FACTOR or
## SHINING_FACTOR for those looks.
func _spawn_gold(pos: Vector2, look: int = PickupScript.Look.PLAIN) -> void:
	var height_m: float = maxf(0.0, _start_y - pos.y) / Config.PIXELS_PER_METER
	var value: int = Config.SCALE_VALUES[Biomes.biome_at(height_m)]
	if look == PickupScript.Look.TRIPLE:
		value *= Config.TRIPLE_FACTOR
	elif look == PickupScript.Look.SHINING:
		value *= Config.SHINING_FACTOR
	_spawn_pickup(PickupScript.Kind.GOLD_SCALE, pos, value, look)


func _clamp_x(x: float) -> float:
	return clampf(x, 30.0, Config.WORLD_WIDTH - 30.0)


# --- Pooling ---------------------------------------------------------------------

func _spawn_platform(kind: int, pos: Vector2, diff: float) -> Node2D:
	var p: Node2D
	if _platform_pool.is_empty():
		p = PlatformScene.instantiate()
		_platform_parent.add_child(p)
	else:
		p = _platform_pool.pop_back()
	# The biome at the platform's own height picks its look.
	var height_m: float = maxf(0.0, _start_y - pos.y) / Config.PIXELS_PER_METER
	p.setup(kind, pos, diff, Biomes.biome_at(height_m))
	platforms.append(p)
	return p


func _spawn_pickup(kind: int, pos: Vector2, value: int = 1,
		look: int = PickupScript.Look.PLAIN) -> Node2D:
	var k: Node2D
	if _pickup_pool.is_empty():
		k = PickupScene.instantiate()
		_pickup_parent.add_child(k)
	else:
		k = _pickup_pool.pop_back()
	k.setup(kind, pos, value, look)
	pickups.append(k)
	return k


## Return every active platform and pickup to its pool.
func _recycle_all() -> void:
	for p in platforms:
		p.deactivate()
		_platform_pool.append(p)
	platforms.clear()
	for k in pickups:
		k.deactivate()
		_pickup_pool.append(k)
	pickups.clear()
