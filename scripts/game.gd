extends Node2D
## One run of Koi Jump.
##
## Owns the per-frame game flow: steps the koi, tests pickups and platform
## landings (swept "feet crossed the top while falling" tests, no physics
## engine), moves the camera upwards only, feeds height to `GameState`, drives
## the level generator and background, and ends the run when the koi falls
## below the screen. Also handles pausing.

const Power := preload("res://scripts/ui/power.gd")
const Config := preload("res://scripts/config.gd")
const Biomes := preload("res://scripts/biomes.gd")
const BestMarkerScript := preload("res://scripts/effects/best_marker.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const SplashScene := preload("res://scenes/effects/splash.tscn")

## The camera keeps the koi at most this many px below the screen centre.
const CAMERA_LEAD := 80.0
## Extra px below the screen bottom before the run counts as lost.
const FALL_MARGIN := 80.0
## The run begins once this many frames in a row were drawn quickly (seconds each),
## so that loading cannot swallow the first jump; at the latest after SETTLE_MAX.
const SETTLE_FRAMES := 3
const SETTLE_FRAME_TIME := 0.04
const SETTLE_MAX := 2.0
## Seconds between falling off and the game-over panel appearing.
const GAME_OVER_DELAY := 0.5
## Tolerance (px) of the swept landing tests.
const LAND_TOLERANCE := 4.0
const LOTUS_TOLERANCE := 6.0
## Extra reach (px) of charms and scales around their radius.
const COLLECT_REACH := 30.0
## A CanvasLayer, so its place in the tree does not set the draw order.
const WILDLIFE_SCENE := "res://scenes/wildlife.tscn"
## The best-height line appears only for records above this (metres).
const MARKER_MIN_HEIGHT := 20
## Shown the first time the koi slips on a wet rock.
const SLIPPERY_HINT := "Wet rock: steering is weak"
## The bass bounces this much lower (only the sound).
const BASS_PITCH := 0.6
## A shining scale sounds a musical fifth higher.
const SHINING_PITCH := 1.5

@onready var background: CanvasLayer = $Background
@onready var platforms_node: Node2D = $World/Platforms
@onready var pickups_node: Node2D = $World/Pickups
@onready var player: Node2D = $World/Player
@onready var effects: Node2D = $World/Effects
@onready var camera: Camera2D = $Camera2D
@onready var generator: Node = $LevelGenerator
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var game_over: CanvasLayer = $GameOver

## True once the koi has fallen; the run is over and only the koi still falls.
var run_over: bool = false

var start_position: Vector2 = Vector2.ZERO

## True once the picture runs smoothly; the loading screen waits for it.
var settled: bool = false
## True once the koi may move.
var _started: bool = false
var _quick_frames: int = 0
var _drawn_usec: int = 0
var _waited: float = 0.0

var _wildlife: Node = null
var _biome: int = 0
## Height in metres last reported to Progress.
var _reported_height: int = 0
## Record height when this run began (0 = no marker, or already passed).
var _best_to_beat: int = 0


func _ready() -> void:
	generator.setup(platforms_node, pickups_node)
	GameState.start_run()
	Power.set_running(true)
	Progress.begin_run()
	_add_wildlife()

	start_position = Vector2(Config.WORLD_WIDTH * 0.5, 0.0)
	generator.reset(start_position)
	player.reset(start_position)
	player.bounce()
	_add_best_marker()

	# Koi starts in the lower part of the screen.
	var view_h: float = get_viewport_rect().size.y
	camera.position = Vector2(Config.WORLD_WIDTH * 0.5, start_position.y - view_h * 0.25)
	camera.make_current()
	_scroll_scenery(0.0)

	hud.connect(&"pause_requested", _on_pause_requested)
	GameState.stage_changed.connect(_on_stage_changed)
	AudioManager.set_place(_biome)
	AudioManager.play_music()
	Settings.changed.connect(_on_setting_changed)
	_apply_game_speed()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if GameState.stage_changed.is_connected(_on_stage_changed):
		GameState.stage_changed.disconnect(_on_stage_changed)
	if Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.disconnect(_on_setting_changed)
	# A run left from the pause menu counts like a finished one, a new record
	# included, but it asks for no leaderboard entry.
	if not run_over:
		Progress.end_run()
		GameState.end_run()


func _add_wildlife() -> void:
	if not ResourceLoader.exists(WILDLIFE_SCENE):
		push_warning("Koi Jump: missing scene " + WILDLIFE_SCENE)
		return
	var packed: PackedScene = load(WILDLIFE_SCENE)
	_wildlife = packed.instantiate()
	_wildlife.name = "Wildlife"
	add_child(_wildlife)


## A line in the world at the record height, behind platforms and the koi.
func _add_best_marker() -> void:
	if GameState.best_height_m <= MARKER_MIN_HEIGHT:
		return
	_best_to_beat = GameState.best_height_m
	var marker: Node2D = BestMarkerScript.new()
	marker.name = "BestMarker"
	var world: Node = platforms_node.get_parent()
	world.add_child(marker)
	world.move_child(marker, 0)
	marker.position = Vector2(0.0, start_position.y - _best_to_beat * Config.PIXELS_PER_METER)
	marker.call(&"setup", _best_to_beat)


func get_player() -> Node2D:
	return player


## Only at the start: counts quick frames in real time (`delta` is smoothed), then
## waits for the loading screen to go.
func _process(_delta: float) -> void:
	if settled:
		if not GameState.is_loading():
			_started = true
			set_process(false)
		return
	var now: int = Time.get_ticks_usec()
	if _drawn_usec > 0:
		var frame: float = (now - _drawn_usec) / 1000000.0
		_waited += frame
		_quick_frames = _quick_frames + 1 if frame < SETTLE_FRAME_TIME else 0
	_drawn_usec = now
	if _quick_frames >= SETTLE_FRAMES or _waited >= SETTLE_MAX:
		settled = true


func _physics_process(delta: float) -> void:
	if not _started:
		return
	var x_before: float = player.position.x
	player.step(delta)
	if run_over:
		return
	# A jump of more than half the column in one step is a wrap round the edge.
	if absf(player.position.x - x_before) > Config.WORLD_WIDTH * 0.5:
		Progress.record(&"wrap")

	var lotus_fired: bool = _test_pickups()
	if not lotus_fired and player.alive and player.is_falling():
		_test_platforms()

	_update_camera()

	var height_m: float = maxf(0.0, start_position.y - player.position.y) / Config.PIXELS_PER_METER
	GameState.set_height(height_m)
	player.set_evolution(GameState.stage, GameState.gold_amount())

	var view_h: float = get_viewport_rect().size.y
	generator.update(camera.position.y - view_h * 0.5, camera.position.y + view_h * 0.5, height_m)
	_scroll_scenery(height_m)
	_report_height(height_m)

	if player.position.y > camera.position.y + view_h * 0.5 + FALL_MARGIN:
		_end_run()


func _scroll_scenery(height_m: float) -> void:
	background.set_scroll(camera.position.y, height_m)
	if _wildlife != null and _wildlife.has_method(&"set_scroll"):
		_wildlife.call(&"set_scroll", camera.position.y, height_m)


# --- Collision tests -----------------------------------------------------------

## Test all active pickups. Returns true if a lotus spring fired this frame.
func _test_pickups() -> bool:
	var lotus_fired: bool = false
	var feet: float = player.feet_y()
	var prev_feet: float = player.prev_feet_y
	var falling: bool = player.is_falling()
	var list: Array = generator.pickups
	for entry in list:
		var pk: Node2D = entry
		if not pk.active:
			continue
		var kind: int = pk.kind
		var radius: float = pk.radius
		if kind == PickupScript.Kind.LOTUS:
			if not falling or not player.alive:
				continue
			var dx: float = absf(player.position.x - pk.position.x)
			if dx > radius + PlayerScript.LANDING_HALF_WIDTH:
				continue
			# Feet crossed the lotus top (swept test, with a little tolerance).
			var top: float = pk.position.y - radius * 0.5
			if prev_feet <= top + LOTUS_TOLERANCE and feet >= top:
				player.bounce(Config.SPRING_VELOCITY)
				pk.collect()
				AudioManager.play_sfx(&"spring")
				_spawn_splash(Vector2(pk.position.x, pk.position.y + radius * 0.5))
				lotus_fired = true
				Progress.record(&"lotus")
		else:
			var dist: float = player.position.distance_to(pk.position)
			if dist >= radius + COLLECT_REACH:
				continue
			if kind == PickupScript.Kind.WIND_CHARM:
				player.start_charm()
				AudioManager.play_sfx(&"charm")
				Progress.record(&"charm")
			else:
				# The counters count value, the number the player sees.
				var value: int = pk.value
				GameState.add_scales(value)
				Progress.record(&"scale", value)
				var pitch: float = SHINING_PITCH if pk.shining else randf_range(0.95, 1.1)
				AudioManager.play_sfx(&"scale", 0.0, pitch)
			pk.collect()
	return lotus_fired


## Swept landing test; lands on the highest platform the feet crossed.
func _test_platforms() -> void:
	var feet: float = player.feet_y()
	var prev_feet: float = player.prev_feet_y
	var best: Node2D = null
	var best_top: float = INF
	var list: Array = generator.platforms
	for entry in list:
		var pl: Node2D = entry
		if not pl.active:
			continue
		var top: float = pl.top_y()
		if prev_feet > top + LAND_TOLERANCE or feet < top:
			continue
		var hw: float = pl.half_width
		if absf(player.position.x - pl.position.x) > hw + PlayerScript.LANDING_HALF_WIDTH:
			continue
		if top < best_top:
			best_top = top
			best = pl
	if best == null:
		return

	player.position.y = best_top - PlayerScript.FEET_OFFSET
	player.bounce()
	var kind: int = best.kind
	best.on_bounced(player)
	_report_landing(kind)
	_spawn_splash(Vector2(player.position.x, best_top))
	var pitch: float = randf_range(0.92, 1.08)
	if Progress.equipped_fish() == &"bass":
		pitch *= BASS_PITCH
	AudioManager.play_sfx(&"bounce", -4.0, pitch)


# --- Progress and settings -----------------------------------------------------

func _report_landing(kind: int) -> void:
	Progress.record(&"bounce")
	if kind == PlatformScript.Kind.CRUMBLING:
		Progress.record(&"crumble")
	elif kind == PlatformScript.Kind.WET_ROCK:
		Progress.record(&"wet_rock")
		if not Progress.has_seen_hint(&"slippery") and hud.has_method(&"show_hint"):
			hud.call(&"show_hint", &"slippery", SLIPPERY_HINT)
			Progress.mark_hint_seen(&"slippery")


## Report each new metre, the passed record and each new biome, once.
func _report_height(height_m: float) -> void:
	var metres: int = GameState.height_m
	if metres <= _reported_height:
		return
	_reported_height = metres
	Progress.record(&"height", metres)
	if _best_to_beat > 0 and metres > _best_to_beat:
		_best_to_beat = 0
		Progress.record(&"beat_best")
	var biome: int = Biomes.biome_at(height_m)
	if biome > _biome:
		_biome = biome
		AudioManager.set_place(biome)
		if hud.has_method(&"show_biome"):
			hud.call(&"show_biome", Biomes.NAMES[biome])


## Slower game speed (accessibility) applies only while a run is being played.
func _apply_game_speed() -> void:
	Engine.time_scale = 1.0 if run_over else clampf(Settings.game_speed, 0.6, 1.0)


func _on_setting_changed(key: StringName) -> void:
	if key == &"game_speed":
		_apply_game_speed()


## True while an overlay screen (settings, ...) is open over the pause menu.
## Overlays have is_open() and a `closed` signal; they handle back themselves.
func _overlay_open(node: Node) -> bool:
	if node != pause_menu and node is CanvasLayer and node.has_signal(&"closed") \
			and node.has_method(&"is_open") and node.call(&"is_open"):
		return true
	for child in node.get_children():
		if _overlay_open(child):
			return true
	return false


# --- Camera / run state --------------------------------------------------------

## The camera only ever moves up, so the koi can never leave the top edge.
func _update_camera() -> void:
	var target_y: float = player.position.y - CAMERA_LEAD
	camera.position.y = minf(camera.position.y, target_y)
	camera.position.x = Config.WORLD_WIDTH * 0.5


func _end_run() -> void:
	if run_over:
		return
	run_over = true
	Power.set_running(false)
	player.die()
	# Back to normal speed before the game-over delay and screen.
	_apply_game_speed()
	GameState.end_run()
	Progress.end_run()
	AudioManager.play_sfx(&"game_over")
	await get_tree().create_timer(GAME_OVER_DELAY).timeout
	if not is_inside_tree():
		return
	game_over.show_results()


func _spawn_splash(pos: Vector2) -> void:
	var s: Node2D = SplashScene.instantiate()
	effects.add_child(s)
	s.position = pos
	s.play()


# --- Signals / input -----------------------------------------------------------

func _on_stage_changed(_stage: int) -> void:
	AudioManager.play_sfx(&"evolve")


func _on_pause_requested() -> void:
	_open_pause()


func _unhandled_input(event: InputEvent) -> void:
	if run_over or not InputMap.has_action("pause"):
		return
	if event.is_action_pressed("pause") and not _overlay_open(get_tree().root):
		_open_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Losing focus only ever opens the pause menu, it never closes it.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		_open_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_requested()


## Android back button. This is the only handler in the game scene, so one press
## does exactly one thing: pause, resume, or leave the game-over screen.
func _on_back_requested() -> void:
	# Notifications can arrive before _ready(), when the node refs are still null.
	if pause_menu == null or game_over == null or not is_inside_tree():
		return
	# The open overlay closes itself; this press must do nothing else.
	if _overlay_open(get_tree().root):
		return
	if run_over:
		# Ignored until the game-over panel has appeared. With the initials
		# showing, the first press confirms them.
		if game_over.visible and not game_over.call(&"back_confirms_entry"):
			AudioManager.play_sfx(&"click")
			GameState.go_to_menu()
	elif pause_menu.is_open():
		pause_menu.close()
	else:
		_open_pause()


## Open the pause menu if a run is active and it is not open already.
func _open_pause() -> void:
	# Notifications can arrive before _ready(), when the node refs are still null.
	if pause_menu == null or not is_inside_tree() or run_over:
		return
	if pause_menu.is_open():
		return
	pause_menu.open()
