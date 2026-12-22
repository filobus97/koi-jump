extends Node
## Headless smoke test for Koi Jump. Run it with:
##
##     godot --headless --path . --import
##     godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn
##
## It loads every script and scene, checks the score / save logic, then plays
## the real game scene with a small steering bot and verifies that the koi can
## climb, that off-screen platforms are recycled, that the wind charm, pause
## menu and game over all work, and that tilt, touch and the Android back button
## behave. It prints "SMOKE TEST PASSED" and exits with
## code 0 on success, or prints "SMOKE TEST FAILED: <reason>" and exits with 1.
##
## The test restores the player's saved high score and settings when it ends.

const Config := preload("res://scripts/config.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PlayerScript := preload("res://scripts/player.gd")

const GAME_SCENE := "res://scenes/game.tscn"
const SCENES: Array[String] = [
	"res://scenes/player.tscn",
	"res://scenes/platform.tscn",
	"res://scenes/pickup.tscn",
	"res://scenes/background.tscn",
	"res://scenes/foreground_overlay.tscn",
	"res://scenes/effects/splash.tscn",
	"res://scenes/ui/hud.tscn",
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/game_over.tscn",
	"res://scenes/ui/main_menu.tscn",
	GAME_SCENE,
]

## The bot must climb this high (metres) in one of its attempts.
const BOT_TARGET_HEIGHT_M := 40
## Physics frames the bot gets per attempt (60 per simulated second).
const BOT_FRAMES_PER_ATTEMPT := 2400
const BOT_ATTEMPTS := 6
## More live platform nodes than this would mean pooling is broken.
const MAX_PLATFORM_NODES := 90

var _failed := false
var _game: Node = null
var _bot_enabled := false

# Saved copies of the persistent stats, restored when the test ends.
var _saved_high_score := 0
var _saved_best_height := 0
var _saved_total_scales := 0
var _saved_sound_on := true


func _ready() -> void:
	# Keep running while the game pauses the tree (the pause-menu test needs it).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	_saved_high_score = GameState.high_score
	_saved_best_height = GameState.best_height_m
	_saved_total_scales = GameState.total_scales
	_saved_sound_on = GameState.sound_on

	_test_scripts_load()
	if not _failed:
		await _test_scenes_instantiate()
	if not _failed:
		_test_game_state()
	if not _failed:
		await _test_gameplay()
	if not _failed:
		_test_tilt()
	if not _failed:
		await _test_touch_and_back()
	_finish()


# --- Stage 1: every script parses ---------------------------------------------

func _test_scripts_load() -> void:
	print("[smoke] loading scripts")
	var paths: Array[String] = []
	_collect_files("res://scripts", ".gd", paths)
	_check(paths.size() >= 10, "expected at least 10 scripts, found %d" % paths.size())
	for path in paths:
		var script: Resource = load(path)
		_check(script != null, "script failed to load: " + path)


func _collect_files(dir_path: String, extension: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		_fail("cannot open directory " + dir_path)
		return
	for file_name in dir.get_files():
		if file_name.ends_with(extension):
			out.append(dir_path.path_join(file_name))
	for sub_dir in dir.get_directories():
		_collect_files(dir_path.path_join(sub_dir), extension, out)


# --- Stage 2: every scene loads and survives a few frames ----------------------

func _test_scenes_instantiate() -> void:
	print("[smoke] instantiating scenes")
	for path in SCENES:
		var packed: PackedScene = load(path)
		if packed == null:
			_fail("scene failed to load: " + path)
			return
		var node: Node = packed.instantiate()
		if node == null:
			_fail("scene failed to instantiate: " + path)
			return
		add_child(node)
		await _frames(4)
		node.queue_free()
		await _frames(2)
		# A scene may pause the tree or leave input pressed; start clean.
		get_tree().paused = false


# --- Stage 3: score, evolution and settings logic ------------------------------

func _test_game_state() -> void:
	print("[smoke] checking GameState")
	GameState.start_run()
	_check(GameState.score == 0 and GameState.height_m == 0, "start_run() must zero the run")
	_check(GameState.stage == 0, "a run starts at stage 0")

	GameState.set_height(120.7)
	_check(GameState.height_m == 120, "set_height(120.7) should give 120 m")
	_check(GameState.stage == 1, "120 m should be evolution stage 1")
	GameState.set_height(50.0)
	_check(GameState.height_m == 120, "height must never decrease")

	GameState.add_scales(2)
	_check(GameState.scales == 2, "add_scales(2) should give 2 scales")
	_check(GameState.score == 120 + 2 * Config.SCALE_SCORE, "score = height + scales * bonus")
	_check(absf(GameState.gold_amount() - 120.0 / Config.FULL_GOLD_HEIGHT) < 0.001, "gold_amount()")
	_check(GameState.stage_name() == Config.EVOLUTION_NAMES[1], "stage_name()")
	_check(GameState.stage_name(4) == Config.EVOLUTION_NAMES[4], "stage_name(4)")

	GameState.set_height(1000.0)
	_check(GameState.stage == Config.EVOLUTION_NAMES.size() - 1, "1000 m should be the dragon")

	# Sound toggle must flip the setting and mute the Master bus.
	var master := AudioServer.get_bus_index("Master")
	GameState.set_sound_on(false)
	_check(not GameState.sound_on and AudioServer.is_bus_mute(master), "sound off mutes Master")
	GameState.set_sound_on(true)
	_check(GameState.sound_on and not AudioServer.is_bus_mute(master), "sound on unmutes Master")

	for action in ["move_left", "move_right", "pause"]:
		_check(InputMap.has_action(action), "input action missing: " + action)

	# Every sound the game asks for must exist (a missing file would be silent).
	for sfx in ["bounce", "spring", "charm", "scale", "crumble", "slip", "evolve", "game_over", "click"]:
		_check(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % sfx), "missing sound: " + sfx)
	_check(ResourceLoader.exists("res://assets/audio/music/waterfall_theme.wav"), "missing music")


# --- Stage 4: play the real game ----------------------------------------------

func _test_gameplay() -> void:
	print("[smoke] playing the game with the steering bot")
	var packed: PackedScene = load(GAME_SCENE)
	var best_height := 0
	var climbed := false

	for attempt in BOT_ATTEMPTS:
		_start_game(packed)
		await _frames(2)
		_bot_enabled = true
		for i in BOT_FRAMES_PER_ATTEMPT:
			await get_tree().physics_frame
			if _game.run_over or GameState.height_m >= BOT_TARGET_HEIGHT_M:
				break
		_bot_enabled = false
		_release_keys()
		best_height = maxi(best_height, GameState.height_m)
		print("[smoke]   attempt %d: %d m, %d scales" % [attempt + 1, GameState.height_m, GameState.scales])
		if GameState.height_m >= BOT_TARGET_HEIGHT_M and not _game.run_over:
			climbed = true
			break

	if not climbed:
		_fail("the bot never climbed %d m (best: %d m)" % [BOT_TARGET_HEIGHT_M, best_height])
		return

	var player: Node2D = _game.get_player()
	var camera: Camera2D = _game.get_node("Camera2D")
	var generator: Node = _game.get_node("LevelGenerator")
	var platforms_node: Node = _game.get_node("World/Platforms")
	var view_h: float = get_viewport().get_visible_rect().size.y

	# Pooling: the number of platform nodes stays small however far we climb,
	# and nothing active is left far below the screen.
	_check(platforms_node.get_child_count() <= MAX_PLATFORM_NODES,
			"too many platform nodes (%d): pooling is not working" % platforms_node.get_child_count())
	var bottom: float = camera.position.y + view_h * 0.5
	var highest_top: float = INF
	for platform in generator.platforms:
		var top: float = platform.top_y()
		highest_top = minf(highest_top, top)
		_check(top < bottom + 400.0, "an active platform was left far below the screen")
	_check(highest_top < camera.position.y - view_h * 0.5, "no platforms were generated above the screen")
	_check(GameState.score >= GameState.height_m, "score should include the height")
	if _failed:
		return

	# Wind charm: the koi flies up and the camera follows it (upwards only).
	print("[smoke] wind charm")
	var y_before: float = player.position.y
	var camera_before: float = camera.position.y
	player.start_charm()
	await _physics_frames(30)
	_check(player.is_charm_active(), "the wind charm should still be active after 0.5 s")
	_check(player.position.y < y_before - 400.0, "the wind charm should lift the koi")
	_check(camera.position.y < camera_before, "the camera should follow the koi upwards")
	_check(player.position.y > camera.position.y - view_h * 0.5, "the koi left the top of the screen")
	if _failed:
		return

	# Camera never moves down while the koi falls.
	await _physics_frames(int(Config.CHARM_DURATION * 60.0))
	var camera_peak: float = camera.position.y
	_bot_enabled = true
	await _physics_frames(90)
	_bot_enabled = false
	_release_keys()
	_check(camera.position.y <= camera_peak + 0.01, "the camera must never move down")
	if _game.run_over:
		_fail("the bot died right after the wind charm")
		return

	# Pause menu freezes the game and resumes it.
	print("[smoke] pause menu")
	var pause_menu: Node = _game.get_node("PauseMenu")
	pause_menu.open()
	_check(get_tree().paused and pause_menu.is_open(), "open() should pause the game")
	await _physics_frames(3)
	var paused_position: Vector2 = player.position
	await _physics_frames(10)
	_check(player.position == paused_position, "the koi moved while the game was paused")
	pause_menu.close()
	_check(not get_tree().paused and not pause_menu.is_open(), "close() should resume the game")
	if _failed:
		return

	# Game over: drop the koi below the screen.
	print("[smoke] game over")
	var score_before: int = GameState.score
	player.input_enabled = false
	player.position.y = camera.position.y + view_h * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)
	await _physics_frames(10)
	_check(_game.run_over, "falling below the screen should end the run")
	await _physics_frames(90)
	var game_over: CanvasLayer = _game.get_node("GameOver")
	_check(game_over.visible, "the game over screen should be visible")
	_check(GameState.high_score >= score_before, "the high score should be saved at game over")

	_game.queue_free()
	_game = null
	await _frames(2)


func _start_game(packed: PackedScene) -> void:
	if _game != null:
		_game.queue_free()
	_game = packed.instantiate()
	# This test node always processes, and children inherit that by default.
	# The game must pause like it does when it is the main scene.
	_game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_game)


# --- Stage 5: tilt steering ----------------------------------------------------

func _test_tilt() -> void:
	print("[smoke] tilt steering")
	_check(PlayerScript.tilt_to_axis(0.0) == 0.0, "no tilt should not steer")
	_check(PlayerScript.tilt_to_axis(0.1) == 0.0 and PlayerScript.tilt_to_axis(-0.1) == 0.0,
			"tilt inside the dead zone should not steer")
	_check(PlayerScript.tilt_to_axis(1.0) > 0.0, "tilting right should steer right")
	_check(PlayerScript.tilt_to_axis(-1.0) < 0.0, "tilting left should steer left")
	var edge: float = PlayerScript.tilt_to_axis(0.17)
	_check(edge > 0.0 and edge < 0.02, "the axis should not jump at the dead zone edge")
	_check(PlayerScript.tilt_to_axis(20.0) == 1.0 and PlayerScript.tilt_to_axis(-20.0) == -1.0,
			"the tilt axis should be clamped to -1 .. 1")
	var previous: float = -1.0
	for i in range(-100, 101):
		var axis: float = PlayerScript.tilt_to_axis(float(i) * 0.1)
		_check(axis >= previous, "the tilt axis should be monotonic")
		previous = axis


# --- Stage 6: touch steering and the back button -------------------------------

func _test_touch_and_back() -> void:
	print("[smoke] touch steering")
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_release_keys()
	var player: Node2D = _game.get_player()
	var generator: Node = _game.get_node("LevelGenerator")
	# Nothing to land on or collect, so only the touches move the koi sideways.
	for platform in generator.platforms:
		platform.deactivate()
	for pickup in generator.pickups:
		pickup.deactivate()
	var middle: float = Config.WORLD_WIDTH * 0.5

	# Steer towards the finger, follow a drag, stop on release.
	player.position.x = middle
	player.velocity = Vector2.ZERO
	_touch(0, middle + 250.0, true)
	await _hold_koi(20)
	_check(player.position.x > middle + 50.0, "the koi should move towards the finger")
	var x_before: float = player.position.x
	_drag(0, middle - 250.0)
	await _hold_koi(30)
	_check(player.position.x < x_before - 50.0, "the koi should follow a dragged finger")
	_touch(0, middle - 250.0, false)
	await _hold_koi(20)
	x_before = player.position.x
	await _hold_koi(10)
	_check(absf(player.position.x - x_before) < 0.5, "the koi kept steering after release")

	# The newest finger steers; when it lifts, the older one takes over again.
	player.position.x = middle
	_touch(0, middle + 250.0, true)
	_touch(1, middle - 250.0, true)
	await _hold_koi(20)
	_check(player.position.x < middle - 50.0, "a second finger should take over steering")
	x_before = player.position.x
	_touch(1, middle - 250.0, false)
	await _hold_koi(30)
	_check(player.position.x > x_before + 50.0, "the first finger should steer again")
	_touch(0, middle + 250.0, false)
	await _hold_koi(20)

	# A finger far outside the column stops the koi at the edge, without wrapping.
	player.position.x = middle
	player.velocity = Vector2.ZERO
	_touch(0, middle, true)
	_drag(0, Config.WORLD_WIDTH + 800.0)
	await _hold_koi(120)
	_check(absf(player.position.x - (Config.WORLD_WIDTH - PlayerScript.HALF_WIDTH)) < 5.0,
			"a finger outside the column should stop the koi at the edge")
	_touch(0, Config.WORLD_WIDTH + 800.0, false)
	await _hold_koi(20)

	# Pausing with a finger down must forget that finger (its release is lost).
	var pause_menu: Node = _game.get_node("PauseMenu")
	player.position.x = middle
	player.velocity = Vector2.ZERO
	_touch(0, middle + 250.0, true)
	await _hold_koi(3)
	pause_menu.open()
	await _physics_frames(3)
	pause_menu.close()
	player.velocity = Vector2.ZERO
	x_before = player.position.x
	await _hold_koi(20)
	_check(absf(player.position.x - x_before) < 0.5, "a finger held through pause kept steering")
	_touch(0, middle - 250.0, true)
	await _hold_koi(20)
	_check(player.position.x < x_before - 50.0, "a new press after pause should steer")
	_touch(0, middle - 250.0, false)
	if _failed:
		return

	print("[smoke] back button and focus loss")
	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(get_tree().paused and pause_menu.is_open(), "back should pause the game")
	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not get_tree().paused and not pause_menu.is_open(), "back again should resume")
	_game.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_game.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	_check(get_tree().paused and pause_menu.is_open(), "focus loss should only open the menu")
	pause_menu.close()

	_game.queue_free()
	_game = null
	await _frames(2)


## Viewport position of a world X at the koi's height.
func _screen_pos(world_x: float) -> Vector2:
	var player: Node2D = _game.get_player()
	return player.get_canvas_transform() * Vector2(world_x, player.position.y)


## Presses or lifts a finger. Positions are already in viewport coordinates.
func _touch(index: int, world_x: float, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = _screen_pos(world_x)
	get_viewport().push_input(event, true)


func _drag(index: int, world_x: float) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _screen_pos(world_x)
	get_viewport().push_input(event, true)


## Lets the game run while keeping the koi at its height, so it cannot die.
func _hold_koi(count: int) -> void:
	var player: Node2D = _game.get_player()
	var hold_y: float = player.position.y
	for i in count:
		player.position.y = hold_y
		player.velocity.y = 0.0
		await get_tree().physics_frame


# --- Steering bot --------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _bot_enabled or _game == null or _game.run_over:
		return
	var player: Node2D = _game.get_player()
	var target := _pick_target(player, _game.get_node("LevelGenerator"))
	var direction := 0.0
	if target != null:
		var dx: float = target.position.x - player.position.x
		if absf(dx) > 10.0:
			direction = signf(dx)
	_press("move_left", direction < 0.0)
	_press("move_right", direction > 0.0)


## Chooses the highest platform the koi can still land on from its current
## trajectory: the platform top must be below the apex of the jump and the koi
## must have enough time to drift over it.
func _pick_target(player: Node2D, generator: Node) -> Node2D:
	var feet: float = player.feet_y()
	var vy: float = player.velocity.y
	var best: Node2D = null
	var best_top := INF
	var fallback: Node2D = null
	var fallback_top := INF
	for platform in generator.platforms:
		if not platform.active:
			continue
		var top: float = platform.top_y()
		# Time until the feet come down onto this platform top.
		var discriminant: float = vy * vy + 2.0 * Config.GRAVITY * (top - feet)
		if discriminant < 0.0:
			continue  # above the apex of the current jump
		var time_to_reach: float = (-vy + sqrt(discriminant)) / Config.GRAVITY
		if time_to_reach <= 0.0:
			continue
		var dx: float = absf(platform.position.x - player.position.x)
		if dx > platform.half_width + Config.MOVE_SPEED * time_to_reach * 0.75:
			continue  # too far sideways to get there in time
		if platform.kind == PlatformScript.Kind.CRUMBLING or platform.kind == PlatformScript.Kind.LOG:
			# Risky platforms are only used when nothing safer is in reach.
			if top < fallback_top:
				fallback_top = top
				fallback = platform
		elif top < best_top:
			best_top = top
			best = platform
	return best if best != null else fallback


func _press(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_keys() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")


# --- Helpers ------------------------------------------------------------------

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	if not _failed:
		print("SMOKE TEST FAILED: " + message)
	_failed = true


func _finish() -> void:
	_release_keys()
	get_tree().paused = false
	# Put the player's real progress and settings back.
	GameState.high_score = _saved_high_score
	GameState.best_height_m = _saved_best_height
	GameState.total_scales = _saved_total_scales
	GameState.set_sound_on(_saved_sound_on)
	GameState.save_data()
	if not _failed:
		print("SMOKE TEST PASSED")
	get_tree().quit(1 if _failed else 0)
