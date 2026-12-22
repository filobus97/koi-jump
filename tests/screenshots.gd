extends Node
## Saves screenshots of Koi Jump so that the art and layout can be reviewed.
## It needs a real renderer (not --headless), for example under xvfb:
##
##     godot --path . --import
##     xvfb-run -a -s "-screen 0 1280x1600x24" godot --path . \
##         --rendering-driver opengl3 --audio-driver Dummy \
##         --resolution 720x1280 res://tests/screenshots.tscn
##
## The PNG files go to the directory in the SCREENSHOT_DIR environment variable,
## or to user://screenshots when it is unset. It prints "SCREENSHOTS DONE" and
## exits with code 0 on success, or prints "SCREENSHOTS FAILED: <reason>" and
## exits with 1.
##
## The script restores the player's saved high score and settings when it ends.

const Config := preload("res://scripts/config.gd")
const Palette := preload("res://scripts/palette.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PickupScript := preload("res://scripts/pickup.gd")

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const PLAYER_SCENE := "res://scenes/player.tscn"
const PLATFORM_SCENE := "res://scenes/platform.tscn"
const PICKUP_SCENE := "res://scenes/pickup.tscn"
const BACKGROUND_SCENE := "res://scenes/background.tscn"
const OVERLAY_SCENE := "res://scenes/foreground_overlay.tscn"

const DEFAULT_DIR := "user://screenshots"
const WATCHDOG_SECONDS := 120.0
## Level generator seed, so the layouts are the same from run to run.
const LEVEL_SEED := 20240607

const NORMAL_SIZE := Vector2i(720, 1280)
const TALL_SIZE := Vector2i(720, 1600)
const WIDE_SIZE := Vector2i(1280, 800)

## Physics frames a run plays before it is photographed (0.33 s).
const PLAY_FRAMES := 20
## Height of the "high" shot, metres (dusk, Dragon Koi).
const HIGH_HEIGHT_M := 650
## A frame with fewer distinct colours than this counts as blank.
const MIN_COLOURS := 8

var _failed := false
var _finished := false
var _current: Node = null
var _directory := ""
var _window_size := NORMAL_SIZE

# Saved copies of the persistent stats, restored when the script ends.
var _saved := false
var _saved_high_score := 0
var _saved_best_height := 0
var _saved_total_scales := 0
var _saved_sound_on := true


func _ready() -> void:
	# Keep running while the game pauses the tree (the pause-menu shot).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_saved_high_score = GameState.high_score
	_saved_best_height = GameState.best_height_m
	_saved_total_scales = GameState.total_scales
	_saved_sound_on = GameState.sound_on
	_saved = true
	get_tree().create_timer(WATCHDOG_SECONDS, true, false, true).timeout.connect(_on_watchdog)
	_run.call_deferred()


func _exit_tree() -> void:
	_restore_state()


func _run() -> void:
	_prepare_directory()
	if not _failed:
		await _set_window_size(NORMAL_SIZE)
		await _shot_menu()
	if not _failed:
		await _shot_start("screenshot-2-start.png")
	if not _failed:
		await _shot_platforms()
	if not _failed:
		await _shot_evolution()
	if not _failed:
		await _shot_high()
	if not _failed:
		await _shot_pause()
	if not _failed:
		await _shot_game_over()
	if not _failed:
		await _set_window_size(TALL_SIZE)
		await _shot_start("screenshot-8-tall.png")
	if not _failed:
		await _set_window_size(WIDE_SIZE)
		await _shot_start("screenshot-9-wide.png")
	if not _failed:
		await _clear()
	_finish()


func _prepare_directory() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("a renderer is needed; do not run with --headless")
		return
	_directory = OS.get_environment("SCREENSHOT_DIR")
	if _directory.is_empty():
		_directory = DEFAULT_DIR
	if _directory.begins_with("user://") or _directory.begins_with("res://"):
		_directory = ProjectSettings.globalize_path(_directory)
	var err: int = DirAccess.make_dir_recursive_absolute(_directory)
	if err != OK:
		_fail("cannot create directory %s (error %d)" % [_directory, err])


# --- Shots ---------------------------------------------------------------------

func _shot_menu() -> void:
	await _clear()
	# Plausible records, so the "Best" line is shown.
	GameState.high_score = 1240
	GameState.best_height_m = 815
	_add_scene(MENU_SCENE)
	await _capture("screenshot-1-menu.png")


## A run just after the start, in whatever shape the window has now.
func _shot_start(file_name: String) -> void:
	await _clear()
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	_freeze(game)
	await _capture(file_name)


## All platform kinds and pickups, built from the scenes directly.
func _shot_platforms() -> void:
	await _clear()
	var stage: Node2D = _new_stage()
	var kinds: Array[int] = [
		PlatformScript.Kind.ROCK,
		PlatformScript.Kind.LILY_PAD,
		PlatformScript.Kind.LOG,
		PlatformScript.Kind.CRUMBLING,
		PlatformScript.Kind.WET_ROCK,
	]
	var names: Array[String] = ["Rock", "Lily pad", "Floating log", "Crumbling rock", "Wet rock"]
	for i in kinds.size():
		var at := Vector2(210.0, -430.0 + 200.0 * float(i))
		_add_platform(stage, kinds[i], at)
		_add_label(stage, names[i], at + Vector2(0.0, 55.0))

	# The lotus sits on a platform, placed as the level generator does it.
	var lotus_rock := Vector2(520.0, -250.0)
	_add_platform(stage, PlatformScript.Kind.ROCK, lotus_rock)
	_add_pickup(stage, PickupScript.Kind.LOTUS, lotus_rock + Vector2(0.0, -18.0))
	_add_label(stage, "Lotus spring", lotus_rock + Vector2(0.0, 55.0))
	_add_pickup(stage, PickupScript.Kind.WIND_CHARM, Vector2(520.0, 50.0))
	_add_label(stage, "Wind charm", Vector2(520.0, 95.0))
	_add_pickup(stage, PickupScript.Kind.GOLD_SCALE, Vector2(520.0, 300.0))
	_add_label(stage, "Golden scale", Vector2(520.0, 345.0))
	await _capture("screenshot-3-platforms.png")


## The five evolution stages at 1.5x in a 3 + 2 grid.
func _shot_evolution() -> void:
	await _clear()
	var stage: Node2D = _new_stage()
	# The second row leaves room for the tall dragon.
	var places: Array[Vector2] = [
		Vector2(130.0, -100.0),
		Vector2(360.0, -100.0),
		Vector2(590.0, -100.0),
		Vector2(200.0, 280.0),
		Vector2(520.0, 280.0),
	]
	var golds: Array[float] = [0.0, 0.1, 0.3, 0.6, 1.0]
	var label_ys: Array[float] = [40.0, 40.0, 40.0, 545.0, 545.0]
	var packed: PackedScene = load(PLAYER_SCENE)
	for i in places.size():
		var koi: Node2D = packed.instantiate()
		stage.add_child(koi)
		koi.reset(places[i])
		koi.set_evolution(i, golds[i])
		# The stage does not process, so advance the animation clock by hand:
		# one second is enough to finish the evolution flash.
		koi.call("_process", 1.0)
		koi.scale = Vector2(1.5, 1.5)
		var text: String = "%s\ngold %.1f" % [Config.EVOLUTION_NAMES[i], golds[i]]
		_add_label(stage, text, Vector2(places[i].x, label_ys[i]))
	await _capture("screenshot-4-evolution.png")


## The real game, moved up to HIGH_HEIGHT_M before its first physics frame, so
## the generator, background, HUD and koi all derive their state from it.
func _shot_high() -> void:
	await _clear()
	var game: Node = _start_game()
	var player: Node2D = game.get_player()
	var camera: Camera2D = game.get_node("Camera2D")
	var climbed: float = float(HIGH_HEIGHT_M) * Config.PIXELS_PER_METER
	player.position.y -= climbed
	camera.position.y -= climbed
	await _play(game, PLAY_FRAMES)
	_freeze(game)
	# End the evolution flash and show the "becomes a Dragon Koi" banner fully.
	player.call("_process", 1.0)
	var banner: Label = game.get_node("HUD/Root/BannerHolder/Banner")
	banner.modulate.a = 1.0
	await _capture("screenshot-5-high.png")


func _shot_pause() -> void:
	await _clear()
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	var pause_menu: CanvasLayer = game.get_node("PauseMenu")
	pause_menu.open()
	await _capture("screenshot-6-pause.png")


## Ends a run the real way (the koi falls off) with some height and scales.
func _shot_game_over() -> void:
	await _clear()
	GameState.high_score = 1240
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	GameState.add_scales(12)
	GameState.set_height(487.0)
	var banner: Label = game.get_node("HUD/Root/BannerHolder/Banner")
	banner.visible = false

	var player: Node2D = game.get_player()
	var camera: Camera2D = game.get_node("Camera2D")
	var view_h: float = get_viewport().get_visible_rect().size.y
	player.input_enabled = false
	player.position.y = camera.position.y + view_h * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)

	# The panel appears after a short delay and then fades in.
	var game_over: CanvasLayer = game.get_node("GameOver")
	var root: Control = game_over.get_node("Root")
	while not (game_over.visible and root.modulate.a >= 0.99):
		await get_tree().process_frame
		_close_pause(game)
		if _finished:
			return
	await _capture("screenshot-7-gameover.png")


# --- Scene building ------------------------------------------------------------

## Removes the previous shot's scene, including its CanvasLayers.
func _clear() -> void:
	get_tree().paused = false
	if _current != null:
		_current.queue_free()
		_current = null
	await _frames(3)


func _add_scene(path: String) -> Node:
	var packed: PackedScene = load(path)
	var node: Node = packed.instantiate()
	# This node always processes, and children inherit that by default.
	node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(node)
	_current = node
	return node


## Starts the real game with a level generated from LEVEL_SEED.
func _start_game() -> Node:
	var game: Node = _add_scene(GAME_SCENE)
	var generator: Node = game.get_node("LevelGenerator")
	generator.set_seed(LEVEL_SEED)
	generator.reset(game.start_position)
	return game


## A static scene on the game's backdrop, seen by a camera centred on the column.
func _new_stage() -> Node2D:
	var stage := Node2D.new()
	# Nothing in a staged shot may move.
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(stage)
	_current = stage
	var background: PackedScene = load(BACKGROUND_SCENE)
	stage.add_child(background.instantiate())
	var overlay: PackedScene = load(OVERLAY_SCENE)
	stage.add_child(overlay.instantiate())
	var camera := Camera2D.new()
	camera.position = Vector2(Config.WORLD_WIDTH * 0.5, 0.0)
	stage.add_child(camera)
	camera.make_current()
	camera.force_update_scroll()
	return stage


func _add_platform(stage: Node2D, kind: int, at: Vector2) -> void:
	var packed: PackedScene = load(PLATFORM_SCENE)
	var platform: Node2D = packed.instantiate()
	stage.add_child(platform)
	platform.setup(kind, at, 0.0)


func _add_pickup(stage: Node2D, kind: int, at: Vector2) -> void:
	var packed: PackedScene = load(PICKUP_SCENE)
	var pickup: Node2D = packed.instantiate()
	stage.add_child(pickup)
	pickup.setup(kind, at)


## A small caption whose top centre is at `at`.
func _add_label(stage: Node2D, text: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Palette.INK)
	label.add_theme_color_override("font_outline_color", Palette.PAPER)
	label.add_theme_constant_override("outline_size", 8)
	label.size = Vector2(240.0, 70.0)
	label.position = at - Vector2(120.0, 0.0)
	stage.add_child(label)


# --- Running and capturing -----------------------------------------------------

## Lets the game run for some physics frames.
func _play(game: Node, physics_frames: int) -> void:
	for i in physics_frames:
		await get_tree().physics_frame
		_close_pause(game)


## The game pauses itself when the window loses focus; undo that.
func _close_pause(game: Node) -> void:
	var pause_menu: CanvasLayer = game.get_node("PauseMenu")
	if pause_menu.is_open():
		pause_menu.close()


## Stops all gameplay, animation and tweens so the picture stays as it is.
func _freeze(game: Node) -> void:
	_close_pause(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED


func _set_window_size(size: Vector2i) -> void:
	_window_size = size
	get_window().size = size
	await _frames(10)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _capture(file_name: String) -> void:
	await _frames(5)
	await RenderingServer.frame_post_draw
	if _finished:
		return
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_fail("no image for " + file_name)
		return
	var path: String = _directory.path_join(file_name)
	var err: int = image.save_png(path)
	if err != OK:
		_fail("cannot save %s (error %d)" % [path, err])
		return
	print("[screenshots] %s (%dx%d)" % [path, image.get_width(), image.get_height()])

	# The file is saved first, so that a bad frame can still be inspected.
	var wanted: float = float(_window_size.x) / float(_window_size.y)
	var got: float = float(image.get_width()) / float(image.get_height())
	if absf(got / wanted - 1.0) > 0.02:
		_fail("%s has the wrong shape; the window was not resized to %s" % [file_name, _window_size])
		return
	var colours: int = _count_colours(image)
	if colours < MIN_COLOURS:
		_fail("%s looks blank (%d distinct colours)" % [file_name, colours])


## Distinct colours on a grid of sample points. Colours are rounded to 16 levels
## per channel, so that paper grain alone does not count as content.
func _count_colours(image: Image) -> int:
	var seen: Dictionary = {}
	var columns := 36
	var rows := 64
	for row in rows:
		for column in columns:
			var x: int = int((float(column) + 0.5) / float(columns) * float(image.get_width()))
			var y: int = int((float(row) + 0.5) / float(rows) * float(image.get_height()))
			var c: Color = image.get_pixel(x, y)
			seen[Vector3i(int(c.r * 15.0), int(c.g * 15.0), int(c.b * 15.0))] = true
	return seen.size()


# --- Finishing -----------------------------------------------------------------

func _on_watchdog() -> void:
	_fail("timed out after %d seconds" % int(WATCHDOG_SECONDS))
	_finish()


func _fail(reason: String) -> void:
	if not _failed:
		print("SCREENSHOTS FAILED: " + reason)
	_failed = true


## Puts the player's real progress and settings back.
func _restore_state() -> void:
	if not _saved:
		return
	_saved = false
	GameState.high_score = _saved_high_score
	GameState.best_height_m = _saved_best_height
	GameState.total_scales = _saved_total_scales
	GameState.set_sound_on(_saved_sound_on)
	GameState.save_data()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	get_tree().paused = false
	_restore_state()
	if not _failed:
		print("SCREENSHOTS DONE")
	get_tree().quit(1 if _failed else 0)
