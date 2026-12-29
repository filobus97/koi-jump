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
## The save files are backed up first, the shots use made-up sample data, and
## the files are put back when the script ends.

const Config := preload("res://scripts/config.gd")
const Transfer := preload("res://scripts/transfer.gd")
const Palette := preload("res://scripts/palette.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const Biomes := preload("res://scripts/biomes.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const KoiArt := preload("res://scripts/koi_art.gd")
const BreakClock := preload("res://scripts/ui/break_clock.gd")
const EvolutionMeter := preload("res://scripts/ui/evolution_meter.gd")

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const PLAYER_SCENE := "res://scenes/player.tscn"
const PLATFORM_SCENE := "res://scenes/platform.tscn"
const PICKUP_SCENE := "res://scenes/pickup.tscn"
const BACKGROUND_SCENE := "res://scenes/background.tscn"
const OVERLAY_SCENE := "res://scenes/foreground_overlay.tscn"

const DEFAULT_DIR := "user://screenshots"
## Real-time limit for the whole script and for loading the art of one shot.
const WATCHDOG_MSEC := 240000
const WAIT_MSEC := 20000
## Time the scenery keeps moving before a shot, so that creatures fade in.
const SETTLE_MSEC := 800
## Level generator seed, so the layouts are the same from run to run.
const LEVEL_SEED := 20240607

const NORMAL_SIZE := Vector2i(720, 1280)
const TALL_SIZE := Vector2i(720, 1600)
const WIDE_SIZE := Vector2i(1280, 800)

## Physics frames a run plays before it is photographed (0.33 s).
const PLAY_FRAMES := 20
## Metres above the start of the last biome for its shot.
const LAST_BIOME_DEPTH := 200.0
## Names of the biome shots, indexed by Biomes.Id.
const BIOME_FILES: Array[String] = ["pond", "river", "gorge", "summit", "sky", "space-edge",
		"solar-system", "galaxy", "deep-space"]
## A frame with fewer distinct colours than this counts as blank.
const MIN_COLOURS := 8

var _failed := false
var _finished := false
var _current: Node = null
var _directory := ""
var _window_size := NORMAL_SIZE

var _started_at := 0
## Save file path -> its bytes before the script, or null if it did not exist.
var _backup: Dictionary = {}
var _backed_up := false


func _ready() -> void:
	# Keep running while the game pauses the tree (the pause-menu shot).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_started_at = Time.get_ticks_msec()
	_backup_saves()
	_fresh_state()
	_run.call_deferred()


func _exit_tree() -> void:
	_restore_saves()


func _process(_delta: float) -> void:
	if not _finished and Time.get_ticks_msec() - _started_at > WATCHDOG_MSEC:
		_fail("timed out after %d seconds" % (WATCHDOG_MSEC / 1000))
		_finish()


func _run() -> void:
	_prepare_directory()
	if not _failed:
		await _set_window_size(NORMAL_SIZE)
		_set_sample_records()
		await _shot_menu("screenshot-01-menu.png")
	if not _failed:
		await _set_window_size(WIDE_SIZE)
		await _shot_menu("screenshot-02-menu-wide.png")
		await _set_window_size(NORMAL_SIZE)
	for biome in Biomes.NAMES.size():
		if not _failed:
			await _shot_biome(biome)
	if not _failed:
		await _shot_news()
	if not _failed:
		await _shot_hint()
	if not _failed:
		await _shot_pause()
	if not _failed:
		await _shot_screen("%SettingsButton", "screenshot-15-settings.png")
	if not _failed:
		Settings.set_value(&"high_contrast", true)
		Settings.set_value(&"text_scale", 1.3)
		await _shot_screen("%SettingsButton", "screenshot-16-settings-high-contrast-large.png")
		Settings.reset_to_defaults()
	if not _failed:
		await _clear()
		_add_sample_progress()
		await _shot_screen("%AchievementsButton", "screenshot-17-achievements.png")
	if not _failed:
		await _shot_screen("%LeaderboardButton", "screenshot-18-leaderboard.png")
	if not _failed:
		await _shot_credits()
	if not _failed:
		await _shot_progress_file()
	if not _failed:
		await _shot_game_over()
	if not _failed:
		await _shot_hud_heights()
	if not _failed:
		await _shot_meter_grid()
	if not _failed:
		await _shot_break_reminder()
	if not _failed:
		await _shot_platforms()
	if not _failed:
		await _shot_evolution()
	if not _failed:
		await _set_window_size(TALL_SIZE)
		await _shot_start("screenshot-23-game-tall.png")
	if not _failed:
		await _set_window_size(WIDE_SIZE)
		await _shot_start("screenshot-24-game-wide.png")
	if not _failed:
		await _set_window_size(NORMAL_SIZE)
		await _shot_shop()
	if not _failed:
		await _shot_fish_game()
	if not _failed:
		await _shot_fish_grid()
	if not _failed:
		await _shot_results_achievements()
	if not _failed:
		await _shot_scales()
	if not _failed:
		await _shot_scale_places()
	if not _failed:
		await _shot_secrets()
	if not _failed:
		await _shot_secret_results()
	if not _failed:
		await _shot_landing_line()
	if not _failed:
		await _shot_color_marks()
	if not _failed:
		await _shot_pond()
	if not _failed:
		await _shot_cat_mode()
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

func _shot_menu(file_name: String) -> void:
	await _clear()
	_add_scene(MENU_SCENE)
	await _capture(file_name)


## An overlay screen, opened from the main menu the way a player does it.
func _shot_screen(button_path: String, file_name: String) -> void:
	await _clear()
	var menu: Node = _add_scene(MENU_SCENE)
	await _frames(3)
	var button: Button = menu.get_node(button_path)
	button.pressed.emit()
	await _capture(file_name)


## The settings' About section, then the credits.
func _shot_credits() -> void:
	await _clear()
	var menu: Node = _add_scene(MENU_SCENE)
	await _frames(3)
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	await _frames(3)
	var settings: Node = menu.get_node("SettingsScreen")
	var version: Label = settings.find_child("VersionLabel", true, false)
	(version.get_parent().get_parent().get_parent() as ScrollContainer).ensure_control_visible(version)
	await _frames(3)
	await _capture("screenshot-57-settings-version.png")
	(settings.find_child("CreditsButton", true, false) as Button).pressed.emit()
	await _frames(5)
	await _capture("screenshot-53-credits.png")


## The settings' Progress group and the question before an import.
func _shot_progress_file() -> void:
	for large: bool in [false, true]:
		Settings.set_value(&"high_contrast", large)
		Settings.set_value(&"text_scale", 1.3 if large else 1.0)
		var suffix: String = "-high-contrast-large" if large else ""
		await _clear()
		var menu: Node = _add_scene(MENU_SCENE)
		await _frames(3)
		(menu.get_node("%SettingsButton") as Button).pressed.emit()
		await _frames(3)
		var settings: Node = menu.get_node("SettingsScreen")
		var group: Node = settings.find_child("ProgressGroup", true, false)
		if group == null:
			_fail("no progress group in the settings")
			return
		(settings.find_child("Scroll", true, false) as ScrollContainer).ensure_control_visible(
				group as Control)
		await _frames(3)
		await _capture("screenshot-80-settings-progress%s.png" % suffix)
		var file: Dictionary = JSON.parse_string(GameState.export_text())
		file["best_height_m"] = 1234
		file["total_scales"] = 5678
		group.call("import_bytes", JSON.stringify(file).to_utf8_buffer())
		await _frames(3)
		await _capture("screenshot-81-import-question%s.png" % suffix)
	Settings.reset_to_defaults()


## A run just after the start, in whatever shape the window has now.
func _shot_start(file_name: String) -> void:
	await _clear()
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	await _freeze(game)
	await _capture(file_name)


## Play in one biome, with the koi's stage for that height and no messages.
func _shot_biome(biome: int) -> void:
	await _clear()
	var height_m: int = _biome_height(biome)
	var game: Node = _start_game_at(height_m)
	await _play(game, PLAY_FRAMES)
	await _freeze(game)
	if _finished:
		return
	if Biomes.biome_at(GameState.height_m) != biome:
		_fail("the shot at %d m is not in %s" % [GameState.height_m, Biomes.NAMES[biome]])
		return
	_hide_news(game)
	await _capture("screenshot-%02d-biome-%d-%s.png" % [biome + 3, biome + 1, BIOME_FILES[biome]])


## Half way to the cross-fade into the next biome.
func _biome_height(biome: int) -> int:
	var start: float = Biomes.START_HEIGHTS[biome]
	if biome + 1 >= Biomes.START_HEIGHTS.size():
		return int(start + LAST_BIOME_DEPTH)
	var clear: float = Biomes.START_HEIGHTS[biome + 1] - Biomes.BLEND_METERS
	return maxi(5, int(lerpf(start, clear, 0.5)))


## The quiet news line under the stats, just after the koi evolves.
func _shot_news() -> void:
	await _clear()
	var game: Node = _start_game_at(Config.EVOLUTION_HEIGHTS[1] + 5)
	await _play(game, PLAY_FRAMES)
	await _freeze(game)
	await _capture_line(game, "screenshot-12-evolution-line.png")


## The wet rock hint, with the koi slipping above a wet rock.
func _shot_hint() -> void:
	await _clear()
	var game: Node = _start_game_at(100)
	await _play(game, PLAY_FRAMES)
	var hud: Node = game.get_node("HUD")
	var player: Node2D = game.get_player()
	var generator: Node = game.get_node("LevelGenerator")
	generator.call("_spawn_platform", PlatformScript.Kind.WET_ROCK,
			Vector2(player.position.x, player.feet_y() + 40.0), 0.0)
	player.apply_slip()
	hud.call("show_hint", &"slippery", game.SLIPPERY_HINT)
	await _play(game, 6)
	await _freeze(game)
	await _capture_line(game, "screenshot-13-hud-hint.png")


func _capture_line(game: Node, file_name: String) -> void:
	var line: Label = game.get_node("HUD").get_node("%Line")
	if not line.visible:
		_fail("the news line is not on screen")
		return
	line.modulate.a = 1.0
	await _capture(file_name)


func _hide_news(game: Node) -> void:
	(game.get_node("HUD").get_node("%Line") as Control).visible = false


func _shot_pause() -> void:
	await _clear()
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	var pause_menu: CanvasLayer = game.get_node("PauseMenu")
	pause_menu.open()
	await _capture("screenshot-14-pause.png")


## Ends a run the real way (the koi falls off) with a height that makes the
## sample leaderboard: the name entry first, then the results with the table.
func _shot_game_over() -> void:
	await _clear()
	_set_sample_records()
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	GameState.add_scales(12)
	# Just past the dragon, so that there are prizes to show.
	GameState.set_height(float(Config.EVOLUTION_HEIGHTS.back() + 10))
	_hide_news(game)

	var player: Node2D = game.get_player()
	var camera: Camera2D = game.get_node("Camera2D")
	var view_h: float = get_viewport().get_visible_rect().size.y
	player.input_enabled = false
	player.position.y = camera.position.y + view_h * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)

	# The panel appears after a short delay and then fades in.
	var game_over: CanvasLayer = game.get_node("GameOver")
	var root: Control = game_over.get_node("Root")
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while not (game_over.visible and root.modulate.a >= 0.99):
		await get_tree().process_frame
		_close_pause(game)
		if _finished:
			return
		if Time.get_ticks_msec() > deadline:
			_fail("the game over panel did not appear")
			return
	var entry: Node = game_over.get_node("%EntryHolder").get_node_or_null("NameEntry")
	if entry == null:
		_fail("no name entry for a height that makes the leaderboard")
		return
	await _capture("screenshot-19-name-entry.png")

	# The name entry ignores presses for a moment after it appears.
	var armed_at: int = Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < armed_at:
		await get_tree().process_frame
	var ok_button: Button = entry.get("ok_button")
	ok_button.pressed.emit()
	await _capture("screenshot-20-game-over.png")


## The HUD early on, just before the dragon and just after it.
func _shot_hud_heights() -> void:
	var dragon: int = Config.EVOLUTION_HEIGHTS.back()
	var shots: Array[Array] = [[Config.EVOLUTION_HEIGHTS[1] + 10, "screenshot-33-hud-early.png"],
			[dragon - 15, "screenshot-34-hud-before-dragon.png"],
			[dragon + 15, "screenshot-35-hud-dragon.png"]]
	for shot in shots:
		if _failed:
			return
		await _clear()
		_fresh_state()
		var game: Node = _start_game_at(shot[0])
		await _play(game, PLAY_FRAMES)
		await _freeze(game)
		_hide_news(game)
		await _capture(shot[1])
	_fresh_state()


## The evolution meter, enlarged: progress (rows) for three fish, and high contrast.
func _shot_meter_grid() -> void:
	await _clear()
	var stage: Node2D = _new_stage()
	var parts: Array[float] = [0.0, 0.15, 0.4, 0.7, 0.92, 1.0]
	var fish: Array[StringName] = [&"kohaku", &"asagi", &"frog"]
	var last: int = Config.EVOLUTION_HEIGHTS.back()
	for row in parts.size():
		for column in fish.size():
			var paper := PanelContainer.new()
			paper.theme = UITheme.make_theme()
			paper.theme_type_variation = &"Plaque"
			paper.position = Vector2(8.0 + 236.0 * column, -520.0 + 150.0 * row)
			var meter: EvolutionMeter = EvolutionMeter.new()
			paper.add_child(meter)
			stage.add_child(paper)
			paper.scale = Vector2(0.75, 0.75)
			meter.set_fish(fish[column])
			meter.set_height(int(last * parts[row]), false)
	await _capture("screenshot-36-meter.png")

	await _clear()
	_fresh_state()
	Settings.set_value(&"high_contrast", true)
	stage = _new_stage()
	for row in parts.size():
		var paper := PanelContainer.new()
		paper.theme = UITheme.make_theme()
		paper.theme_type_variation = &"Plaque"
		paper.position = Vector2(100.0, -520.0 + 180.0 * row)
		var meter: EvolutionMeter = EvolutionMeter.new()
		paper.add_child(meter)
		stage.add_child(paper)
		paper.scale = Vector2(1.6, 1.6)
		meter.set_height(int(last * parts[row]), false)
	await _capture("screenshot-37-meter-high-contrast.png")
	Settings.reset_to_defaults()


## The break reminder in the menu, then with high contrast and large text.
func _shot_break_reminder() -> void:
	for high in [false, true]:
		if _failed:
			return
		await _clear()
		_set_sample_records()
		Settings.set_value(&"high_contrast", high)
		Settings.set_value(&"text_scale", 1.3 if high else 1.0)
		GameState.break_clock.played = BreakClock.REMIND_SEC
		var menu: Node = _add_scene(MENU_SCENE)
		var reminder: CanvasLayer = menu.get_node("BreakReminder")
		var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
		while not reminder.call("is_open"):
			if Time.get_ticks_msec() > deadline:
				_fail("the break reminder did not appear")
				return
			await get_tree().process_frame
		await _capture("screenshot-%s.png" % (
				"39-break-reminder-high-contrast-large" if high else "38-break-reminder"))
	_fresh_state()


## The Fish Pond: a fish to buy, an owned one, the mystery before and after,
## and high contrast with large text.
func _shot_shop() -> void:
	_set_shop_progress()
	var screen: Node = await _open_shop()
	_pick(screen, &"tuna")
	await _capture("screenshot-25-shop.png")
	# A stage not reached yet with this fish.
	var next: Button = screen.find_child("NextStage", true, false)
	next.pressed.emit()
	next.pressed.emit()
	await _capture("screenshot-54-shop-locked-stage.png")
	_pick(screen, &"salmon")
	await _capture("screenshot-26-shop-owned.png")
	_pick(screen, &"frog")
	await _capture("screenshot-27-shop-mystery.png")
	var buy: Button = screen.find_child("BuyButton", true, false)
	buy.pressed.emit()
	# A second tap right away is ignored.
	var armed_at: int = Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < armed_at:
		await get_tree().process_frame
	buy.pressed.emit()
	var blot: Control = screen.find_child("Blot", true, false)
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while blot.visible:
		if Time.get_ticks_msec() > deadline:
			_fail("the reveal did not end")
			return
		await get_tree().process_frame
	await _capture("screenshot-28-shop-revealed.png")

	# After the progress, which also resets the settings.
	_set_shop_progress()
	Settings.set_value(&"high_contrast", true)
	Settings.set_value(&"text_scale", 1.3)
	screen = await _open_shop()
	_pick(screen, &"swordfish")
	await _capture("screenshot-29-shop-high-contrast-large.png")
	Settings.reset_to_defaults()


func _set_shop_progress() -> void:
	_set_sample_records()
	# Enough for two purchases and the mystery, with something left.
	GameState.total_scales = 100
	for id: StringName in [&"ogon", &"salmon", &"frog"]:
		GameState.total_scales += Species.price_of(id)
	Progress.buy(&"ogon")
	Progress.buy(&"salmon")


func _open_shop() -> Node:
	await _clear()
	var menu: Node = _add_scene(MENU_SCENE)
	await _frames(3)
	var button: Button = menu.get_node("%ShopButton")
	button.pressed.emit()
	await _frames(5)
	return menu.get_node("ShopScreen")


## Selects a row and scrolls the list to it.
func _pick(screen: Node, id: StringName) -> void:
	var row: Button = screen.find_child("Fish_%s" % id, true, false)
	row.pressed.emit()
	row.grab_focus()


## The hidden swimmers: locked in the Fish Pond, the reveal, and in a run.
func _shot_secrets() -> void:
	# Owned and locked mixed: bought fish and the bass on top, the sole last.
	await _clear()
	_fresh_state()
	_set_shop_progress()
	Progress.unlock_secret(&"bass")
	var screen: Node = await _open_shop()
	_pick(screen, &"bass")
	await _capture("screenshot-52-shop-order.png")

	await _clear()
	_fresh_state()
	screen = await _open_shop()
	_pick(screen, &"sole")
	await _capture("screenshot-43-shop-secret.png")

	await _clear()
	var menu: Node = _add_scene(MENU_SCENE)
	await _frames(3)
	var sound: Button = menu.get_node("%SoundButton")
	for i in 10:
		sound.pressed.emit()
	await _frames(20)
	if menu.get_node_or_null("SecretReveal") == null:
		_fail("the reveal did not appear")
		return
	await _capture("screenshot-44-secret-reveal.png")

	var shots: Array[Array] = [[&"bass", "screenshot-45-game-bass.png"],
			[&"sole", "screenshot-46-game-sole.png"]]
	for shot in shots:
		await _clear()
		Progress.unlock_secret(shot[0])
		Progress.equip(shot[0])
		var game: Node = _start_game_at(_biome_height(Biomes.Id.RIVER))
		await _play(game, PLAY_FRAMES)
		await _freeze(game)
		_hide_news(game)
		await _capture(shot[1])
	_fresh_state()


## The results after confirming the silly initials.
func _shot_secret_results() -> void:
	await _clear()
	_fresh_state()
	_set_sample_records()
	Progress.last_name = "LOL"
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	GameState.set_height(float(Config.EVOLUTION_HEIGHTS.back() + 10))
	_hide_news(game)
	var player: Node2D = game.get_player()
	var camera: Camera2D = game.get_node("Camera2D")
	player.input_enabled = false
	player.position.y = camera.position.y + get_viewport().get_visible_rect().size.y * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)
	var game_over: CanvasLayer = game.get_node("GameOver")
	var root: Control = game_over.get_node("Root")
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while not (game_over.visible and root.modulate.a >= 0.99):
		await get_tree().process_frame
		_close_pause(game)
		if _finished:
			return
		if Time.get_ticks_msec() > deadline:
			_fail("the game over panel did not appear")
			return
	var entry: Node = game_over.get_node("%EntryHolder").get_node_or_null("NameEntry")
	if entry == null:
		_fail("no name entry for the silly initials")
		return
	var armed_at: int = Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < armed_at:
		await get_tree().process_frame
	(entry.get("ok_button") as Button).pressed.emit()
	# The reveal fades its picture in.
	await _frames(40)
	if game_over.get_node_or_null("SecretReveal") == null:
		_fail("the sole reveal did not appear")
		return
	await _capture("screenshot-47-game-over-secret.png")
	_fresh_state()


## The landing line on a light and a dark place, under a dragon and in high
## contrast.
func _shot_landing_line() -> void:
	var shots: Array[Array] = [
			[_biome_height(Biomes.Id.POND), false, "screenshot-48-landing-line-light.png"],
			[_biome_height(Biomes.NAMES.size() - 1), false, "screenshot-49-landing-line-dark.png"],
			[Config.EVOLUTION_HEIGHTS.back() + 40, false, "screenshot-50-landing-line-dragon.png"],
			[_biome_height(Biomes.Id.RIVER), true, "screenshot-51-landing-line-high-contrast.png"]]
	for shot in shots:
		if _failed:
			return
		await _clear()
		_fresh_state()
		Settings.set_value(&"landing_line", true)
		Settings.set_value(&"high_contrast", shot[1])
		var game: Node = _start_game_at(shot[0])
		await _play(game, PLAY_FRAMES)
		await _freeze(game)
		_hide_news(game)
		await _capture(shot[2])
	Settings.reset_to_defaults()
	_fresh_state()


## The colour blindness marks in the four skins, once with high contrast.
func _shot_color_marks() -> void:
	var biomes: Array[int] = [Biomes.Id.RIVER, Biomes.Id.SUMMIT, Biomes.Id.SKY,
			Biomes.NAMES.size() - 1]
	for i in biomes.size():
		if _failed:
			return
		await _clear()
		_fresh_state()
		Settings.set_value(&"color_marks", true)
		Settings.set_value(&"high_contrast", i == 1)
		var game: Node = _start_game_at(_biome_height(biomes[i]))
		await _play(game, PLAY_FRAMES)
		await _freeze(game)
		_hide_news(game)
		await _capture("screenshot-%d-color-marks.png" % (82 + i))
	Settings.reset_to_defaults()
	_fresh_state()


## Your Pond with a few swimmers, then with all of them.
func _shot_pond() -> void:
	for many: bool in [false, true]:
		await _clear()
		_fresh_state()
		_set_shop_progress()
		if many:
			GameState.total_scales = 1000000
			for id: StringName in Species.ORDER:
				Progress.buy(id)
			for id: StringName in Species.SECRETS:
				Progress.unlock_secret(id)
		var pond: CanvasLayer = (load("res://scripts/ui/pond_view.gd") as GDScript).new()
		add_child(pond)
		_current = pond
		pond.call("open")
		await _frames(20)
		await _capture("screenshot-%s.png" % ("56-pond-all" if many else "55-pond-few"))
	_fresh_state()


## Cat mode: the note, the locked pond with paws on it, and the way out.
func _shot_cat_mode() -> void:
	await _clear()
	_fresh_state()
	_set_shop_progress()
	var pond: CanvasLayer = (load("res://scripts/ui/pond_view.gd") as GDScript).new()
	add_child(pond)
	_current = pond
	pond.call("open")
	await _frames(5)
	var cat: Control = pond.get("_cat")
	(pond.find_child("CatButton", true, false) as Button).pressed.emit()
	await _frames(5)
	await _capture("screenshot-58-cat-note.png")

	cat.call("start")
	await _frames(30)
	var fish: Array = cat.get("_fish")
	cat.call("_tease", fish[0].at + Vector2(40.0, 30.0))
	cat.call("_tease", Vector2(520.0, 900.0))
	await _frames(8)
	await _capture("screenshot-59-cat-locked.png")

	cat.call("_press", 0, cat.get("_paw_home"))
	for step in 10:
		cat.call("_update_gesture", 0.1)
	cat.call("_drag", (cat.get("_paw_home") as Vector2) + Vector2(-0.6, 0.8) * 130.0)
	await _capture("screenshot-60-cat-leaving.png")
	cat.call("leave")
	_fresh_state()


## A run as the salmon low down, and as a tuna's dragon higher up.
func _shot_fish_game() -> void:
	var shots: Array[Array] = [[&"salmon", _biome_height(Biomes.Id.RIVER), "screenshot-30-game-salmon.png"],
			[&"tuna", Config.EVOLUTION_HEIGHTS.back() + 80, "screenshot-31-game-tuna-dragon.png"]]
	for shot in shots:
		if _failed:
			return
		await _clear()
		_fresh_state()
		GameState.total_scales = Species.price_of(shot[0])
		Progress.buy(shot[0])
		Progress.equip(shot[0])
		var game: Node = _start_game_at(shot[1])
		await _play(game, PLAY_FRAMES)
		await _freeze(game)
		_hide_news(game)
		await _capture(shot[2])
	_fresh_state()


## Every swimmer (rows) in all five stages (columns).
func _shot_fish_grid() -> void:
	await _clear()
	var stage: Node2D = _new_stage()
	# The names take the left edge.
	var names_width := 150.0
	var column_width: float = (Config.WORLD_WIDTH - names_width) / float(KoiArt.STAGE_COUNT)
	var ids: Array[StringName] = Species.shop_ids()
	var row_height: float = 1240.0 / float(ids.size())
	for row in ids.size():
		var id: StringName = ids[row]
		var y: float = -620.0 + row_height * (float(row) + 0.5)
		for column in KoiArt.STAGE_COUNT:
			var art: Node2D = KoiArt.new()
			art.set("auto_advance", false)
			stage.add_child(art)
			art.call("set_variant", id)
			art.call("set_evolution", column, float(column) / float(KoiArt.STAGE_COUNT - 1))
			var body: StringName = id if KoiArt.BODIES.has(id) else &"koi"
			var rect: Rect2 = KoiArt.BODIES[body]["rects"][column]
			var fit: float = minf((column_width - 8.0) / rect.size.x, (row_height - 4.0) / rect.size.y)
			art.scale = Vector2(fit, fit)
			var x: float = names_width + column_width * (float(column) + 0.5)
			art.position = Vector2(x, y) - rect.get_center() * fit
		_add_label(stage, Species.name_of(id), Vector2(names_width * 0.5, y - 14.0))
	await _capture("screenshot-32-fish-stages.png")


## The results after a run that unlocked many achievements, at the largest text.
func _shot_results_achievements() -> void:
	await _clear()
	_fresh_state()
	_set_sample_records()
	Settings.set_value(&"text_scale", 1.3)
	var game: Node = _start_game()
	await _play(game, PLAY_FRAMES)
	var unlocked := 0
	for achievement in Progress.all_achievements():
		if unlocked < 8 and not Progress.is_unlocked(achievement["id"]):
			Progress.call("_unlock", achievement["id"])
			unlocked += 1
	_hide_news(game)
	var player: Node2D = game.get_player()
	var camera: Camera2D = game.get_node("Camera2D")
	player.input_enabled = false
	player.position.y = camera.position.y + get_viewport().get_visible_rect().size.y * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)
	var game_over: CanvasLayer = game.get_node("GameOver")
	var root: Control = game_over.get_node("Root")
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while not (game_over.visible and root.modulate.a >= 0.99):
		await get_tree().process_frame
		_close_pause(game)
		if _finished:
			return
		if Time.get_ticks_msec() > deadline:
			_fail("the game over panel did not appear")
			return
	await _capture("screenshot-40-game-over-achievements.png")
	Settings.reset_to_defaults()
	_fresh_state()


## The three looks of a golden scale, side by side round the koi in the river.
func _shot_scales() -> void:
	await _clear()
	_fresh_state()
	var height_m: int = _biome_height(Biomes.Id.RIVER)
	var game: Node = _start_game_at(height_m)
	await _play(game, PLAY_FRAMES)
	var player: Node2D = game.get_player()
	var pickups: Node2D = game.get_node("World/Pickups")
	var value: int = Config.SCALE_VALUES[Biomes.Id.RIVER]
	for look: int in PickupScript.Look.values():
		_add_pickup(pickups, PickupScript.Kind.GOLD_SCALE,
				player.position + Vector2(140.0 * float(look - 1), -210.0),
				value * _look_factor(look), look)
	_hide_news(game)
	await _freeze(game)
	await _capture("screenshot-41-scales.png")
	_fresh_state()


## The plain, triple and shining scale of every place, with their values.
func _shot_scale_places() -> void:
	await _clear()
	var stage: Node2D = _new_stage()
	for biome in Biomes.NAMES.size():
		var y: float = -540.0 + 132.0 * float(biome)
		_add_label(stage, Biomes.NAMES[biome], Vector2(110.0, y - 16.0))
		for look: int in PickupScript.Look.values():
			var worth: int = Config.SCALE_VALUES[biome] * _look_factor(look)
			var x: float = 250.0 + 170.0 * float(look)
			_add_pickup(stage, PickupScript.Kind.GOLD_SCALE, Vector2(x, y), worth, look)
			_add_label(stage, "+%d" % worth, Vector2(x + 75.0, y - 16.0))
	await _capture("screenshot-42-scale-places.png")


## How many ordinary scales of its place a look is worth.
func _look_factor(look: int) -> int:
	if look == PickupScript.Look.SHINING:
		return Config.SHINING_FACTOR
	return Config.TRIPLE_FACTOR if look == PickupScript.Look.TRIPLE else 1


# --- Sample data ---------------------------------------------------------------

## Records and a full leaderboard. The real files are restored at the end.
func _set_sample_records() -> void:
	_fresh_state()
	GameState.best_height_m = 1460
	GameState.total_scales = 137
	var rows: Array[Array] = [["AKI", 1460, 4], ["MEI", 1090, 4], ["REN", 780, 4],
			["KOI", 420, 3], ["SUI", 185, 2]]
	for row in rows:
		Progress.add_leaderboard_entry(row[0], row[1], row[2])


## Some unlocked, partly filled and locked achievements.
func _add_sample_progress() -> void:
	_set_sample_records()
	Progress.begin_run()
	Progress.record(&"bounce", 420)
	Progress.record(&"scale", 12)
	Progress.record(&"height", 320)
	Progress.record(&"lotus", 4)
	Progress.record(&"charm")
	Progress.record(&"crumble", 9)
	Progress.end_run()


## All platform kinds in all four skins, and the pickups.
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
	# One biome of each skin.
	var biomes: Array[int] = [Biomes.Id.POND, Biomes.Id.SUMMIT, Biomes.Id.SKY, Biomes.Id.ORBIT]
	var skins: Array[String] = ["Water", "Mountain", "Sky", "Space"]
	for column in biomes.size():
		var x: float = 90.0 + 180.0 * float(column)
		_add_label(stage, skins[column], Vector2(x, -560.0))
		for i in kinds.size():
			_add_platform(stage, kinds[i], Vector2(x, -450.0 + 170.0 * float(i)), biomes[column])
	for i in names.size():
		_add_label(stage, names[i], Vector2(Config.WORLD_WIDTH * 0.5, -385.0 + 170.0 * float(i)))

	# The lotus sits on a platform, placed as the level generator does it.
	var lotus_rock := Vector2(150.0, 470.0)
	_add_platform(stage, PlatformScript.Kind.ROCK, lotus_rock, Biomes.Id.POND)
	_add_pickup(stage, PickupScript.Kind.LOTUS, lotus_rock + Vector2(0.0, -18.0))
	_add_label(stage, "Lotus spring", lotus_rock + Vector2(0.0, 55.0))
	_add_pickup(stage, PickupScript.Kind.WIND_CHARM, Vector2(360.0, 450.0))
	_add_label(stage, "Wind charm", Vector2(360.0, 525.0))
	_add_pickup(stage, PickupScript.Kind.GOLD_SCALE, Vector2(570.0, 450.0))
	_add_label(stage, "Golden scale", Vector2(570.0, 525.0))
	await _capture("screenshot-21-platforms.png")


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
		var text: String = "%s\n%d%% gold leaf" % [Config.EVOLUTION_NAMES[i], roundi(golds[i] * 100.0)]
		_add_label(stage, text, Vector2(places[i].x, label_ys[i]))
	await _capture("screenshot-22-evolution-stages.png")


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


## A run that counts as `height_m` high from its first physics frame, so the
## generator, scenery, HUD and koi all derive their state from it. Only the
## start point moves; the platforms of one screen are rebuilt for it.
func _start_game_at(height_m: int) -> Node:
	var game: Node = _start_game()
	var player: Node2D = game.get_player()
	var generator: Node = game.get_node("LevelGenerator")
	var start := Vector2(Config.WORLD_WIDTH * 0.5, float(height_m) * Config.PIXELS_PER_METER)
	game.start_position = start
	# The machine that takes the pictures is slow: do not wait for smooth frames,
	# and show the scenery of this height at once.
	game.set("settled", true)
	game.set("_started", true)
	game.set_process(false)
	game.get_node("Background").set("_has_scroll", false)
	generator.set("_start_y", start.y)
	generator.set("_count", 100)
	generator.call("_recycle_all")
	generator.call("_spawn_platform", PlatformScript.Kind.ROCK,
			Vector2(player.position.x, player.position.y + 60.0), 0.0)
	generator.set("_next_y", player.position.y - 120.0)
	GameState.add_scales(height_m / 40)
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


func _add_platform(stage: Node2D, kind: int, at: Vector2, biome: int) -> void:
	var packed: PackedScene = load(PLATFORM_SCENE)
	var platform: Node2D = packed.instantiate()
	stage.add_child(platform)
	platform.setup(kind, at, 0.0, biome)


func _add_pickup(stage: Node2D, kind: int, at: Vector2, value: int = 1,
		look: int = PickupScript.Look.PLAIN) -> void:
	var packed: PackedScene = load(PICKUP_SCENE)
	var pickup: Node2D = packed.instantiate()
	stage.add_child(pickup)
	pickup.setup(kind, at, value, look)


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


## Stops gameplay, the koi and the HUD tweens so the picture stays as it is.
## The scenery and wildlife keep running until their art is loaded.
func _freeze(game: Node) -> void:
	_close_pause(game)
	# End the evolution flash.
	game.get_player().call("_process", 1.0)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var background: Node = game.get_node("Background")
	background.process_mode = Node.PROCESS_MODE_ALWAYS
	var wildlife: Node = game.get_node_or_null("Wildlife")
	if wildlife != null:
		wildlife.process_mode = Node.PROCESS_MODE_ALWAYS
	var started: int = Time.get_ticks_msec()
	# The background loads textures in threads and collects them in _process.
	while Time.get_ticks_msec() - started < SETTLE_MSEC \
			or not (background.get("_pending") as Dictionary).is_empty():
		if Time.get_ticks_msec() - started > WAIT_MSEC:
			_fail("the scenery art did not finish loading")
			return
		await get_tree().process_frame
		if _finished:
			return
		_close_pause(game)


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

func _fail(reason: String) -> void:
	if not _failed:
		print("SCREENSHOTS FAILED: " + reason)
	_failed = true


func _finish() -> void:
	if _finished:
		return
	_finished = true
	get_tree().paused = false
	# Free everything first: a game or a panel may still save when it leaves.
	_current = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	Engine.time_scale = 1.0
	_restore_saves()
	if not _failed:
		print("SCREENSHOTS DONE")
	get_tree().quit(1 if _failed else 0)


# --- Save files ---------------------------------------------------------------

func _save_paths() -> Array[String]:
	var paths: Array[String] = []
	for path: String in [Config.SAVE_PATH, Progress.SAVE_PATH, Settings.PATH, Transfer.UNDO_PATH]:
		paths.append_array([path, path + ".tmp", path + ".bak", path + Transfer.STAGED])
	paths.append(Transfer.MARKER_PATH)
	return paths


func _backup_saves() -> void:
	for path in _save_paths():
		_backup[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	_backed_up = true


## Puts the player's files back and makes the autoloads read them again.
func _restore_saves() -> void:
	if not _backed_up:
		return
	_backed_up = false
	for path: String in _backup:
		if _backup[path] == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
			continue
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			push_error("Koi Jump screenshots: could not restore " + path)
			continue
		file.store_buffer(_backup[path])
		file.close()
	_reload_autoloads()


## Empty save files and default settings.
func _fresh_state() -> void:
	for path in _save_paths():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_reload_autoloads()
	GameState.start_run()
	# Writes the empty save file.
	GameState.set_sound_on(true)


func _reload_autoloads() -> void:
	GameState.best_height_m = 0
	GameState.total_scales = 0
	GameState.sound_on = true
	GameState.break_clock = BreakClock.new()
	GameState.load_data()
	GameState.set("_unsaved", false)
	GameState.call("_apply_sound")
	Settings.load_data()
	UITheme.make_theme()
	Progress.set("_run_active", false)
	Progress.load_data()
