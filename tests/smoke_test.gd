extends Node
## Headless smoke test for Koi Jump. Run it with:
##
##     godot --headless --path . --import
##     godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn
##
## It loads every script and scene, checks the height / save logic, settings,
## progress, prizes, the break reminder, the music places and the menu screens, then plays the real game scene with a small
## steering bot and verifies that the koi can climb, that off-screen platforms
## are recycled, that the wind charm, pause menu and game over all work, and
## that tilt, touch and the Android back button behave. It prints
## "SMOKE TEST PASSED" and exits with code 0 on success, or prints
## "SMOKE TEST FAILED: <reason>" and exits with 1.
##
## The save files are backed up first, the test starts from empty ones, and
## they are put back when it ends (also on failure and on timeout).

const Config := preload("res://scripts/config.gd")
const Transfer := preload("res://scripts/transfer.gd")
const PlatformScript := preload("res://scripts/platform.gd")
const PondFish := preload("res://scripts/ui/pond_fish.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const Steering := preload("res://scripts/steering.gd")
const Biomes := preload("res://scripts/biomes.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Species := preload("res://scripts/species.gd")
const LevelGenerator := preload("res://scripts/level_generator.gd")
const KoiArt := preload("res://scripts/koi_art.gd")
const BreakClock := preload("res://scripts/ui/break_clock.gd")
const BreakReminder := preload("res://scripts/ui/break_reminder.gd")
const Power := preload("res://scripts/ui/power.gd")
const EvolutionMeter := preload("res://scripts/ui/evolution_meter.gd")

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SHOP_SCENE := "res://scenes/ui/shop_screen.tscn"

const GAME_SCENE := "res://scenes/game.tscn"
const GAME_SCRIPT := "res://scripts/game.gd"
const HUD_SCENE := "res://scenes/ui/hud.tscn"
const PLATFORM_SCENE := "res://scenes/platform.tscn"
## Overlay screens with open(), close(), is_open() and `closed`.
const OVERLAY_SCENES: Array[String] = [
	"res://scenes/ui/leaderboard_screen.tscn",
	"res://scenes/ui/achievements_screen.tscn",
	"res://scenes/ui/settings_screen.tscn",
	SHOP_SCENE,
]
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
	"res://scenes/ui/leaderboard_screen.tscn",
	"res://scenes/ui/achievements_screen.tscn",
	"res://scenes/ui/settings_screen.tscn",
	SHOP_SCENE,
	"res://scenes/ui/touch_buttons.tscn",
	"res://scenes/wildlife.tscn",
	GAME_SCENE,
]

## The bot must climb this high (metres) in one of its attempts.
const BOT_TARGET_HEIGHT_M := 40
## Physics frames the bot gets per attempt (60 per simulated second).
const BOT_FRAMES_PER_ATTEMPT := 2400
const BOT_ATTEMPTS := 6
## More live platform nodes than this would mean pooling is broken.
const MAX_PLATFORM_NODES := 90
## Real-time limits. Physics frames are not used, as --fixed-fps and the game
## speed setting make simulated time differ from the clock.
const WATCHDOG_MSEC := 210000
const WAIT_MSEC := 10000
## Design size that every overlay panel must fit.
const SCREEN_SIZE := Vector2(720.0, 1280.0)
const MIN_TARGET := 88.0

var _failed := false
var _done := false
var _started_at := 0
var _game: Node = null
var _bot_enabled := false
## Simulated monotonic clock of the break reminder test, milliseconds.
var _clock_ms := 0

## Save file path -> its bytes before the test, or null if it did not exist.
var _backup: Dictionary = {}
var _backed_up := false


func _ready() -> void:
	# Keep running while the game pauses the tree (the pause-menu test needs it).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_started_at = Time.get_ticks_msec()
	_backup_saves()
	_use_normal_font_scale()
	_fresh_state()
	_run.call_deferred()


## Without a window the engine scales fonts for a tiny screen and rounds their
## heights up a lot, which would make every panel look too big.
func _use_normal_font_scale() -> void:
	var server: TextServer = TextServerManager.get_primary_interface()
	print("[smoke] font oversampling was %.3f" % server.font_get_global_oversampling())
	server.font_set_global_oversampling(1.0)


func _exit_tree() -> void:
	_restore_saves()


## A script error stops a test half way without ending the run; this does.
func _process(_delta: float) -> void:
	if not _done and Time.get_ticks_msec() - _started_at > WATCHDOG_MSEC:
		_fail("timed out after %d seconds" % (WATCHDOG_MSEC / 1000))
		_finish()


func _run() -> void:
	# Every stage runs, so that one report shows all problems.
	var stages: Array[Callable] = [
		_test_scripts_load,
		_test_scenes_instantiate,
		_test_game_state,
		_test_settings,
		_test_progress,
		_test_old_saves,
		_test_safe_saves,
		_test_seen_stages,
		_test_prizes,
		_test_break_clock,
		_test_meter,
		_test_screens,
		_test_catalogue,
		_test_fish_save,
		_test_shop,
		_test_main_menu,
		_test_pond_order,
		_test_pond_view,
		_test_cat_mode,
		_test_secret_shop,
		_test_secret_bass,
		_test_secret_sole,
		_test_run_start,
		_test_landing_line,
		_test_color_marks,
		_test_fish_in_run,
		_test_hud,
		_test_scale_values,
		_test_scale_generator,
		_test_gameplay,
		_test_tilt,
		_test_touch_and_back,
		_test_control_modes,
		_test_game_speed_and_abandon,
		_test_marker_and_biomes,
		_test_slippery_hint,
		_test_game_over_entry,
		_test_game_over_prizes,
		_test_many_achievements,
		_test_break_reminder,
		_test_music_places,
		_test_pause_settings,
		_test_transfer,
		_test_transfer_screens,
		_test_back_and_battery,
		_test_credits,
		_test_locked_stages,
		_test_pond_rows,
	]
	var failed_stages: int = 0
	for stage in stages:
		_failed = false
		await stage.call()
		get_tree().paused = false
		if _failed:
			failed_stages += 1
			# A stage that stopped early may have left its scene behind.
			for child in get_children():
				child.queue_free()
			await _frames(2)
	_failed = failed_stages > 0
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


# --- Stage 3: height, evolution and settings logic ------------------------------

func _test_game_state() -> void:
	print("[smoke] checking GameState")
	_check(Config.EVOLUTION_HEIGHTS.size() == Config.EVOLUTION_NAMES.size()
			and Config.EVOLUTION_HEIGHTS[0] == 0, "one height per stage, the first at 0")
	for i in range(1, Config.EVOLUTION_HEIGHTS.size()):
		GameState.start_run()
		GameState.set_height(float(Config.EVOLUTION_HEIGHTS[i] - 1))
		_check(GameState.stage == i - 1, "stage %d came too early" % i)
		GameState.set_height(float(Config.EVOLUTION_HEIGHTS[i]))
		_check(GameState.stage == i, "stage %d did not come at its height" % i)

	GameState.start_run()
	_check(GameState.height_m == 0 and GameState.scales == 0, "start_run() must zero the run")
	_check(GameState.stage == 0, "a run starts at stage 0")

	var first: int = Config.EVOLUTION_HEIGHTS[1]
	GameState.set_height(first + 0.7)
	_check(GameState.height_m == first and GameState.stage == 1, "set_height() should floor")
	GameState.set_height(first * 0.5)
	_check(GameState.height_m == first, "height must never decrease")

	GameState.add_scales(2)
	_check(GameState.scales == 2 and GameState.height_m == first, "add_scales(2) gives 2 scales only")
	_check(absf(GameState.gold_amount() - clampf(first / Config.FULL_GOLD_HEIGHT, 0.0, 1.0)) < 0.001,
			"gold_amount()")
	_check(GameState.stage_name() == Config.EVOLUTION_NAMES[1], "stage_name()")
	_check(GameState.stage_name(4) == Config.EVOLUTION_NAMES[4], "stage_name(4)")

	GameState.set_height(float(Config.EVOLUTION_HEIGHTS.back() + 500))
	_check(GameState.stage == Config.EVOLUTION_NAMES.size() - 1, "far up should be the dragon")

	# Sound toggle must flip the setting and mute the Master bus.
	var master := AudioServer.get_bus_index("Master")
	GameState.set_sound_on(false)
	_check(not GameState.sound_on and AudioServer.is_bus_mute(master), "sound off mutes Master")
	GameState.set_sound_on(true)
	_check(GameState.sound_on and not AudioServer.is_bus_mute(master), "sound on unmutes Master")

	for action in ["move_left", "move_right", "pause"]:
		_check(InputMap.has_action(action), "input action missing: " + action)

	# Every sound the game asks for must exist (a missing file would be silent).
	for sfx in ["bounce", "spring", "charm", "scale", "crumble", "slip", "evolve", "game_over", "click",
			"pond_low", "pond_high", "pond_drop"]:
		_check(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % sfx), "missing sound: " + sfx)
	_check(ResourceLoader.exists("res://assets/audio/music/waterfall_theme.wav"), "missing music")


# --- Settings -------------------------------------------------------------------

func _test_settings() -> void:
	print("[smoke] checking Settings")
	_fresh_state()
	var changes: Array[StringName] = []
	var on_changed := func(key: StringName) -> void: changes.append(key)
	Settings.changed.connect(on_changed)

	Settings.set_value(&"game_speed", 0.1)
	_check(is_equal_approx(Settings.game_speed, 0.6), "game_speed should be clamped to 0.6")
	Settings.set_value(&"game_speed", 0.6)
	_check(changes == [&"game_speed"], "changed should be emitted once, and only on a change")
	Settings.set_value(&"tilt_sensitivity", 9)
	_check(is_equal_approx(Settings.tilt_sensitivity, 2.0), "tilt_sensitivity should be clamped")
	Settings.set_value(&"text_scale", 1.2)
	_check(is_equal_approx(Settings.text_scale, 1.15), "text_scale should snap to a step")
	Settings.reset_to_defaults()

	changes.clear()
	Settings.set_value(&"vibration", 1)
	Settings.set_value(&"control_mode", 7)
	Settings.set_value(&"control_mode", 1.5)
	Settings.set_value(&"tilt_sensitivity", NAN)
	Settings.set_value(&"music_volume", "loud")
	Settings.set_value(&"no_such_setting", 1)
	_check(changes.is_empty(), "invalid values must be ignored")
	_check_default_settings("invalid values")
	Settings.changed.disconnect(on_changed)

	# Persistence.
	Settings.set_value(&"control_mode", Settings.ControlMode.BUTTONS)
	Settings.set_value(&"tilt_sensitivity", 1.5)
	Settings.set_value(&"invert_tilt", true)
	Settings.set_value(&"high_contrast", true)
	Settings.control_mode = Settings.ControlMode.AUTO
	Settings.tilt_sensitivity = 1.0
	Settings.invert_tilt = false
	Settings.high_contrast = false
	Settings.load_data()
	_check(Settings.control_mode == Settings.ControlMode.BUTTONS
			and is_equal_approx(Settings.tilt_sensitivity, 1.5)
			and Settings.invert_tilt and Settings.high_contrast, "settings were not saved and loaded")

	# Damaged files fall back to the defaults, field by field.
	DirAccess.remove_absolute(Settings.PATH + ".bak")
	for garbage in ["{not json", "[1, 2]", ""]:
		_write_text(Settings.PATH, garbage)
		Settings.load_data()
		_check_default_settings("a garbage file")
	_write_text(Settings.PATH,
			'{"game_speed": "fast", "control_mode": -3, "text_scale": 99, "high_contrast": true}')
	Settings.load_data()
	_check(is_equal_approx(Settings.game_speed, 1.0) and Settings.control_mode == Settings.ControlMode.AUTO,
			"bad fields should keep their defaults")
	_check(is_equal_approx(Settings.text_scale, 1.3) and Settings.high_contrast,
			"good fields next to bad ones should load")
	_fresh_state()

	for bus in ["Music", "SFX"]:
		_check(AudioServer.get_bus_index(bus) >= 0, "missing audio bus: " + bus)
	Settings.set_value(&"music_volume", 0.0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "volume 0 should mute Music")
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "music volume must not change the effects")
	Settings.set_value(&"sfx_volume", 0.5)
	_check(is_equal_approx(Settings.music_volume, 0.0), "effects volume must not change the music")
	Settings.set_value(&"sfx_volume", 1.0)
	Settings.set_value(&"music_volume", 1.0)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Music should be audible again")

	Settings.set_value(&"text_scale", 1.3)
	_check(UITheme.make_theme().get_font_size("font_size", "Label") == 44,
			"text_scale 1.3 should give a Label font size of 44")
	Settings.set_value(&"text_scale", 1.0)
	_check(UITheme.make_theme().get_font_size("font_size", "Label") == 34, "text size did not go back")


func _check_default_settings(after: String) -> void:
	for key: StringName in Settings.DEFAULTS:
		_check(Settings.get(key) == Settings.DEFAULTS[key], "%s changed by %s" % [key, after])


# --- Progress --------------------------------------------------------------------

func _test_progress() -> void:
	print("[smoke] checking Progress")
	_fresh_state()
	var ids: Dictionary = {}
	for achievement in Progress.all_achievements():
		ids[achievement["id"]] = true
	_check(Progress.all_achievements().size() >= 24, "expected at least 24 achievements")
	_check(ids.size() == Progress.all_achievements().size(), "achievement ids must be unique")

	var unlocked: Array[StringName] = []
	var on_unlocked := func(id: StringName) -> void: unlocked.append(id)
	Progress.achievement_unlocked.connect(on_unlocked)
	Progress.begin_run()
	Progress.record(&"bounce")
	Progress.record(&"bounce")
	Progress.end_run()
	_check(unlocked.count(&"first_ripple") == 1, "an achievement should be announced once")
	_check(Progress.is_unlocked(&"first_ripple"), "first_ripple should be unlocked")
	Progress.achievement_unlocked.disconnect(on_unlocked)

	_check(Progress.progress_of(&"runs_10") == 0, "a run without height is not counted")
	Progress.begin_run()
	Progress.record(&"height", 5)
	Progress.end_run()
	Progress.end_run()
	_check(Progress.progress_of(&"runs_10") == 1, "end_run should count a run once")

	# Leaderboard: names, order, size.
	_check(Progress.leaderboard().is_empty(), "the test should start with an empty leaderboard")
	_check(not Progress.qualifies(0), "a height of 0 must not qualify")
	Progress.add_leaderboard_entry("a!b9z", 100, 1)
	_check(str(Progress.leaderboard()[0]["name"]) == "AB9", '"a!b9z" should become "AB9"')
	Progress.add_leaderboard_entry("", 300, 2)
	_check(str(Progress.leaderboard()[0]["name"]) == "KOI", 'a blank name should become "KOI"')
	for height in [200, 400, 500]:
		Progress.add_leaderboard_entry("ABC", height, 1)
	_check(Progress.add_leaderboard_entry("TOP", 600, 4) == 0, "the best height should rank first")
	_check(_board_heights() == [600, 500, 400, 300, 200],
			"the leaderboard should keep the best five, got %s" % [_board_heights()])
	_check(not Progress.qualifies(200) and Progress.qualifies(201), "qualifies() at the bottom of the board")
	_check(Progress.add_leaderboard_entry("LOW", 150, 0) == -1, "a low climb should be refused")

	# Golden scales to spend: collected plus achievement prizes.
	var balances: Array[int] = []
	var on_balance := func(value: int) -> void: balances.append(value)
	Progress.balance_changed.connect(on_balance)
	var bonus: int = Progress.achievement_bonus()
	GameState.total_scales = 50
	_check(Progress.balance() == 50 + bonus, "balance() should be collected scales and prizes")
	_check(Progress.spend(20) and Progress.balance() == 30 + bonus, "spend(20) should take 20")
	_check(not Progress.spend(31 + bonus) and not Progress.spend(0) and not Progress.spend(-5),
			"spend() must refuse too much, zero and negative amounts")
	_check(Progress.balance() == 30 + bonus and balances == [30 + bonus],
			"balance_changed should report once")
	Progress.balance_changed.disconnect(on_balance)

	# Persistence, the backup, and damaged files.
	Progress.mark_hint_seen(&"test_hint")
	Progress.save_data()
	Progress.load_data()
	_check(Progress.leaderboard().size() == 5 and str(Progress.leaderboard()[0]["name"]) == "TOP"
			and int(Progress.leaderboard()[0]["height_m"]) == 600, "the leaderboard was not saved")
	_check(Progress.is_unlocked(&"first_ripple") and Progress.has_seen_hint(&"test_hint")
			and Progress.balance() == 30 + bonus and Progress.last_name == "TOP", "progress was not saved")
	Progress.save_data()
	_write_text(Progress.SAVE_PATH, "{broken")
	Progress.load_data()
	_check(Progress.leaderboard().size() == 5, "a damaged file should be recovered from the backup")
	_write_text(Progress.SAVE_PATH, "{broken")
	_write_text(Progress.BACKUP_PATH, "[]")
	Progress.load_data()
	_check(Progress.leaderboard().is_empty() and Progress.unlocked_count() == 0
			and Progress.last_name == "KOI", "garbage files should give an empty start")


func _board_heights() -> Array[int]:
	var heights: Array[int] = []
	for entry in Progress.leaderboard():
		heights.append(int(entry["height_m"]))
	return heights


func _reward_of(id: StringName) -> int:
	for achievement in Progress.all_achievements():
		if achievement["id"] == id:
			return int(achievement["reward"])
	_fail("no achievement %s" % id)
	return 0


# --- Saves from before height was the only result -------------------------------

func _test_old_saves() -> void:
	print("[smoke] old saves")
	_fresh_state()
	_write_text(Config.SAVE_PATH, "[progress]\nhigh_score=2210\nbest_height_m=640\ntotal_scales=57\n")
	GameState.load_data()
	_check(GameState.best_height_m == 640 and GameState.total_scales == 57, "an old save should load")

	var rows: Array[String] = [
		'{"name": "PTS", "score": 900, "height_m": 100, "stage": 1}',
		'{"name": "UP", "score": 300, "height_m": 300, "stage": 2}',
		'{"name": "NOH", "score": 800, "stage": 2}',
		'{"name": "BAD", "score": 700, "height_m": "high"}',
		'{"name": "NEG", "height_m": -4}',
		'{"name": "TWO", "score": 100, "height_m": 300}',
	]
	_write_text(Progress.SAVE_PATH, '{"version": 1, "board": [%s]}' % ", ".join(rows))
	Progress.load_data()
	var names: Array[String] = []
	for entry in Progress.leaderboard():
		names.append(str(entry["name"]))
		_check(not entry.has("score"), "a leaderboard entry still has a score")
	_check(names == ["UP", "TWO", "PTS"],
			"old rows should be re-sorted by height, got %s" % [names])
	Progress.save_data()
	_check(not FileAccess.get_file_as_string(Progress.SAVE_PATH).contains("score"),
			"the save still writes a score")

	# A record is a height.
	_fresh_state()
	GameState.best_height_m = 100
	GameState.start_run()
	GameState.set_height(99.0)
	GameState.add_scales(50)
	GameState.end_run()
	_check(not GameState.new_record and GameState.best_height_m == 100, "99 m is no record over 100 m")
	GameState.start_run()
	GameState.set_height(101.0)
	GameState.end_run()
	_check(GameState.new_record and GameState.best_height_m == 101, "101 m should be a record")
	_fresh_state()


# --- Safe saving ----------------------------------------------------------------

## The three files as version 0.1.0 wrote them. Players' files of 0.1.0 must
## always load: add new fixtures when the format grows, never change these.
const OLD_CFG := """[progress]

best_height_m=640
total_scales=1234

[settings]

sound_on=false

[sitting]

played=300.5
next_due=1200.0
saved_at=1766000000.0
"""
const OLD_PROGRESS := """{"best":{"bounce":80,"height":640},"board":[{"fish":"ogon","height_m":640,"name":"ABC","stage":3}],"equipped":"ogon","hints":["slippery"],"last_name":"ABC","life":{"bounce":500,"runs":12},"owned":["kohaku","ogon"],"spent":100,"unlocked":["first_ripple","first_glint"],"version":1}"""
const OLD_SETTINGS := """{
	"break_reminder": false,
	"control_mode": 2,
	"game_speed": 0.8,
	"high_contrast": true,
	"invert_tilt": false,
	"landing_line": true,
	"music_volume": 0.5,
	"reduced_motion": false,
	"sfx_volume": 1.0,
	"text_scale": 1.15,
	"tilt_sensitivity": 1.5,
	"vibration": true
}"""


func _test_safe_saves() -> void:
	print("[smoke] safe saving")
	_check_old_files()
	_check_damaged_files()
	_check_full_disk()
	_check_newer_version()
	_check_record_after_pause()
	_fresh_state()


func _check_old_files() -> void:
	_fresh_state()
	_write_files(OLD_CFG, OLD_PROGRESS, OLD_SETTINGS)
	for pass_number in 2:  # as found, then as written back
		_reload_autoloads()
		_check(GameState.best_height_m == 640 and GameState.total_scales == 1234
				and not GameState.sound_on, "0.1.0 cfg, pass %d" % pass_number)
		_check(Progress.equipped_fish() == &"ogon" and Progress.is_unlocked(&"first_glint")
				and Progress.last_name == "ABC" and Progress.has_seen_hint(&"slippery")
				and _board_heights() == [640] and Progress.balance()
				== 1234 + Progress.achievement_bonus() - 100, "0.1.0 progress, pass %d" % pass_number)
		_check(Settings.control_mode == 2 and Settings.landing_line and not Settings.break_reminder
				and is_equal_approx(Settings.text_scale, 1.15), "0.1.0 settings, pass %d" % pass_number)
		GameState.save_data()
		Progress.save_data()
		Settings.save_data()


func _check_damaged_files() -> void:
	for path: String in [Config.SAVE_PATH, Progress.SAVE_PATH, Settings.PATH]:
		var good: String = {Config.SAVE_PATH: OLD_CFG, Progress.SAVE_PATH: OLD_PROGRESS,
				Settings.PATH: OLD_SETTINGS}[path]
		# (The cfg is cut inside a number, where both keys are still there.)
		var cut: String = good.left(good.find("total_scales=") + 14
				if path == Config.SAVE_PATH else good.length() / 2)
		# Cut short, with a good backup: the backup loads and stays good.
		_fresh_state()
		_remove_saves()
		_write_text(path, cut)
		_write_text(path + ".bak", good)
		_reload_autoloads()
		_check_loaded(path, "from the backup")
		_save(path)
		_check(FileAccess.get_file_as_string(path + ".bak") == good,
				"a damaged file replaced the backup of " + path)
		_reload_autoloads()
		_check_loaded(path, "after the repair")
		# Stopped before the rename: only the .tmp is left.
		_remove_saves()
		_write_text(path + ".tmp", good)
		_reload_autoloads()
		_check_loaded(path, "from the .tmp")
		_save(path)
		_check(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"),
				"saving should finish the interrupted write of " + path)
		# A damaged .tmp is passed over.
		_remove_saves()
		_write_text(path + ".tmp", cut)
		_write_text(path + ".bak", good)
		_reload_autoloads()
		_check_loaded(path, "past a damaged .tmp")


## A directory where the .tmp should go makes every write fail.
func _check_full_disk() -> void:
	_fresh_state()
	_write_files(OLD_CFG, OLD_PROGRESS, OLD_SETTINGS)
	_reload_autoloads()
	var paths: Array[String] = [Config.SAVE_PATH, Progress.SAVE_PATH, Settings.PATH]
	for path in paths:
		DirAccess.make_dir_absolute(path + ".tmp")
	GameState.add_scales(5)
	GameState.save_if_unsaved()
	Progress.mark_hint_seen(&"new_hint")
	Progress.save_if_dirty()
	Settings.set_value(&"game_speed", 0.9)
	_check(FileAccess.get_file_as_string(Config.SAVE_PATH) == OLD_CFG
			and FileAccess.get_file_as_string(Progress.SAVE_PATH) == OLD_PROGRESS
			and FileAccess.get_file_as_string(Settings.PATH) == OLD_SETTINGS,
			"a failed save must leave the good files alone")
	_check(GameState.get("_unsaved") and Progress.get("_dirty") and Settings.get("_unsaved"),
			"a failed save must be tried again")
	for path in paths:
		DirAccess.remove_absolute(path + ".tmp")
	GameState.save_if_unsaved()
	Progress.save_if_dirty()
	Settings.notification(NOTIFICATION_APPLICATION_PAUSED)
	_reload_autoloads()
	_check(GameState.total_scales == 1239 and Progress.has_seen_hint(&"new_hint")
			and is_equal_approx(Settings.game_speed, 0.9), "the second try should save")


func _check_newer_version() -> void:
	_fresh_state()
	var progress: String = """{"version":7,"future":{"a":[1,2]},"unlocked":["first_ripple","moon_ripple"],
"life":{"bounce":3,"warp":9},"best":{"warp":2},"owned":["kohaku","narwhal"],"equipped":"narwhal",
"spent":999999,"board":[{"name":"NEW","height_m":500,"stage":2,"fish":"narwhal","hat":"red"}]}"""
	_write_files("[progress]\n\nbest_height_m=10\ntotal_scales=5\nstars=3\n\n[future]\n\nname=\"x\"\n",
			progress, '{"game_speed": 0.8, "new_option": "yes"}')
	_reload_autoloads()
	_check(Progress.equipped_fish() == &"kohaku" and Progress.balance() == 0
			and str(Progress.leaderboard()[0]["fish"]) == "kohaku", "unknown things show as the koi")
	GameState.save_data()
	Progress.save_data()
	Settings.save_data()
	var before: Dictionary = JSON.parse_string(progress)
	var after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Progress.SAVE_PATH))
	for key: String in ["version", "future", "equipped", "spent"]:
		_check(after[key] == before[key], "a newer version's %s changed: %s" % [key, after[key]])
	_check(after["unlocked"].has("moon_ripple") and after["owned"].has("narwhal")
			and after["life"]["warp"] == 9 and after["best"]["warp"] == 2
			and after["board"][0]["fish"] == "narwhal" and after["board"][0]["hat"] == "red",
			"a newer version's ids were lost: %s" % after)
	var cfg := ConfigFile.new()
	cfg.load(Config.SAVE_PATH)
	_check(cfg.get_value("progress", "stars", 0) == 3 and cfg.get_value("future", "name", "") == "x",
			"a newer version's cfg keys were lost")
	_check(FileAccess.get_file_as_string(Settings.PATH).contains("new_option"),
			"a newer version's setting was lost")
	_check(Progress.equip(&"kohaku"), "the koi can be chosen")
	after = JSON.parse_string(FileAccess.get_file_as_string(Progress.SAVE_PATH))
	_check(after["equipped"] == "kohaku", "the player's own choice should be saved")


## Killed in the background: the height reached is on disk, the run goes on.
func _check_record_after_pause() -> void:
	_fresh_state()
	GameState.best_height_m = 100
	GameState.start_run()
	GameState.set_height(150.0)
	_pause_app()
	_check(_saved_best() == 150 and GameState.best_height_m == 100,
			"pausing should write the height and keep the record to beat")
	_check(Progress.leaderboard().is_empty() and Progress.progress_of(&"runs_10") == 0,
			"pausing is not the end of a run")
	GameState.end_run()
	_check(GameState.new_record and GameState.best_height_m == 150, "still a new record")
	GameState.start_run()
	GameState.set_height(300.0)
	_pause_app()
	GameState.end_run()  # what leaving from the pause menu does
	_check(_saved_best() == 300 and GameState.best_height_m == 300
			and Progress.leaderboard().is_empty(), "a left run keeps its height, nothing else")
	# Any save during a run writes the height, not only the pause.
	GameState.start_run()
	GameState.set_height(400.0)
	GameState.set_sound_on(true)
	_check(_saved_best() == 400 and GameState.best_height_m == 300, "a save during a run")
	GameState.end_run()
	_check(GameState.new_record, "that run still ends as a record")


func _pause_app() -> void:
	GameState.notification(NOTIFICATION_APPLICATION_PAUSED)
	GameState.notification(NOTIFICATION_APPLICATION_RESUMED)


func _saved_best() -> int:
	var cfg := ConfigFile.new()
	cfg.load(Config.SAVE_PATH)
	return int(cfg.get_value("progress", "best_height_m", 0))


func _write_files(cfg: String, progress: String, settings: String) -> void:
	_remove_saves()
	_write_text(Config.SAVE_PATH, cfg)
	_write_text(Progress.SAVE_PATH, progress)
	_write_text(Settings.PATH, settings)


func _remove_saves() -> void:
	for path in _save_paths():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Whether the file at `path` (or a copy of it) was the one read.
func _check_loaded(path: String, how: String) -> void:
	var loaded: bool = Settings.control_mode == 2
	if path == Config.SAVE_PATH:
		loaded = GameState.total_scales == 1234
	elif path == Progress.SAVE_PATH:
		loaded = Progress.last_name == "ABC"
	_check(loaded, "%s not loaded %s" % [path, how])


func _save(path: String) -> void:
	if path == Config.SAVE_PATH:
		GameState.save_data()
	elif path == Progress.SAVE_PATH:
		Progress.save_data()
	else:
		Settings.save_data()


func _test_seen_stages() -> void:
	print("[smoke] stages seen")
	_fresh_state()
	var top: int = Config.EVOLUTION_NAMES.size() - 1
	var announced: Array[String] = []
	var on_seen := func(id: StringName, stage: int) -> void: announced.append("%s %d" % [id, stage])
	Progress.stage_seen.connect(on_seen)
	# Climbing outside a run is not seeing a stage.
	Progress.set("_run_active", false)
	GameState.start_run()
	GameState.set_height(Config.EVOLUTION_HEIGHTS[top])
	_check(Progress.seen_stage(&"kohaku") == 0 and announced.is_empty(), "only a run counts")

	GameState.total_scales = 100000
	_check(Progress.buy(&"salmon") and Progress.equip(&"salmon"), "the salmon should be bought")
	GameState.start_run()
	Progress.begin_run()
	GameState.set_height(Config.EVOLUTION_HEIGHTS[2])
	_check(Progress.seen_stage(&"salmon") == 2 and Progress.seen_stage(&"kohaku") == 0
			and announced == ["salmon 2"], "the fish of the run sees the stage, got %s" % [announced])
	# Left from the pause menu.
	Progress.end_run()
	GameState.end_run()
	Progress.load_data()
	_check(Progress.seen_stage(&"salmon") == 2, "a left run should keep the stage")
	# A restart from the bottom lowers nothing.
	GameState.start_run()
	Progress.begin_run()
	GameState.set_height(Config.EVOLUTION_HEIGHTS[1])
	Progress.end_run()
	Progress.load_data()
	_check(Progress.seen_stage(&"salmon") == 2 and announced.size() == 1, "a restart lowered the stage")
	Progress.stage_seen.disconnect(on_seen)

	# The koi scene can show a stage without it being seen.
	var koi: Node2D = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	add_child(koi)
	koi.call("set_evolution", top, 1.0)
	_check(Progress.seen_stage(&"salmon") == 2, "set_evolution alone must not count")
	koi.queue_free()

	# A save from before: leaderboard fish and stages, the best height for the koi.
	_fresh_state()
	GameState.best_height_m = int(Config.EVOLUTION_HEIGHTS[3])
	_write_text(Progress.SAVE_PATH, '{"owned": ["salmon"], "board": [{"name": "A", "height_m": 70,'
			+ ' "stage": 1, "fish": "salmon"}]}')
	Progress.load_data()
	_check(Progress.seen_stage(&"salmon") == 1 and Progress.seen_stage(&"kohaku") == 3
			and Progress.seen_stage(&"tuna") == 0, "an old save should keep what was seen")
	# Damaged values, and a fish this version does not know.
	_write_text(Progress.SAVE_PATH, '{"seen": {"salmon": 99, "tuna": "x", "narwhal": 3}}')
	Progress.load_data()
	_check(Progress.seen_stage(&"salmon") == top and Progress.seen_stage(&"tuna") == 0
			and Progress.seen_stage(&"kohaku") == 0, "damaged stages")
	Progress.save_data()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Progress.SAVE_PATH))
	_check(saved["seen"]["narwhal"] == 3, "a newer version's fish was lost")

	GameState.reset_progress()
	Progress.load_data()
	_check(Progress.seen_stage(&"salmon") == 0 and Progress.seen_stage(&"kohaku") == 0,
			"reset should hide the stages again")
	_fresh_state()


# --- Achievement prizes -------------------------------------------------------------

func _test_prizes() -> void:
	print("[smoke] achievement prizes")
	_fresh_state()
	var reward: int = _reward_of(&"first_ripple")
	_check(reward > 0, "first_ripple should have a prize")
	_check(Progress.achievement_bonus() == 0 and Progress.balance() == 0, "a new player has nothing")

	var balances: Array[int] = []
	var on_balance := func(value: int) -> void: balances.append(value)
	Progress.balance_changed.connect(on_balance)
	Progress.record(&"bounce")
	Progress.record(&"bounce")
	Progress.balance_changed.disconnect(on_balance)
	_check(Progress.achievement_bonus() == reward and Progress.balance() == reward,
			"the prize should be in the balance once")
	_check(balances == [reward], "balance_changed should follow an unlock, got %s" % [balances])
	_check(GameState.total_scales == 0 and Progress.progress_of(&"scales_100") == 0,
			"a prize is not a collected scale")

	# Derived, so loading again never pays again; spending it survives a reload.
	Progress.save_data()
	Progress.load_data()
	Progress.load_data()
	_check(Progress.balance() == reward, "the prize was paid again after loading")
	_check(Progress.spend(reward), "the prize should be spendable")
	Progress.load_data()
	_check(Progress.balance() == 0, "a spent prize came back")

	# An old save gets its prizes; spent is capped at collected plus prizes.
	_write_text(Progress.SAVE_PATH, '{"version": 1, "unlocked": ["first_ripple"], "spent": 999999}')
	Progress.load_data()
	_check(Progress.balance() == 0, "spent should be capped")
	GameState.total_scales += 7
	_check(Progress.balance() == 7, "spent was not capped at collected plus prizes")

	var screen: CanvasLayer = (load(OVERLAY_SCENES[1]) as PackedScene).instantiate()
	add_child(screen)
	screen.call("open")
	await _frames(2)
	var wanted: String = "Prize: +%d scales" % reward
	var found := false
	for label: Node in screen.find_children("Amount", "Label", true, false):
		found = found or (label as Label).text == wanted
	_check(found, "the achievements screen should write the prize out")
	screen.queue_free()
	await _frames(2)
	_fresh_state()


# --- Break reminder timing, with a simulated clock ----------------------------------

func _test_break_clock() -> void:
	print("[smoke] break reminder timing")
	var due: float = BreakClock.REMIND_SEC
	var away: float = BreakClock.AWAY_SEC
	var clock: BreakClock = BreakClock.new()
	var unix := 1.0e9
	_clock_ms = 0
	clock.tick(_clock_ms)
	_play_clock(clock, int(due) - 1)
	_check(not clock.is_due(), "a break came too early")
	_play_clock(clock, 1)
	_check(clock.is_due() and clock.minutes() == int(due / 60.0), "a break should be due")
	clock.shown()
	_play_clock(clock, int(due) - 1)
	_check(not clock.is_due(), "the next break came too early")
	_play_clock(clock, 1)
	_check(clock.is_due(), "another break after as long again")

	# A short time away does not count, a long one starts a new sitting.
	var before: float = clock.played
	clock.leave(_clock_ms, unix)
	clock.tick(_clock_ms + 1000)
	_clock_ms += int((away - 10.0) * 1000.0)
	clock.come_back(_clock_ms, unix + away - 10.0)
	_check(is_equal_approx(clock.played, before), "time in the background was counted")
	clock.leave(_clock_ms, unix)
	_clock_ms += int(away * 1000.0)
	clock.come_back(_clock_ms, unix + away)
	_check(clock.played == 0.0 and not clock.is_due(), "a long pause should start a new sitting")

	# The phone slept: only the wall clock moved. The wall clock set back: kept.
	_play_clock(clock, 60)
	clock.leave(_clock_ms, unix)
	clock.come_back(_clock_ms + 1000, unix + away + 1.0)
	_check(clock.played == 0.0, "time asleep should count as away")
	_clock_ms += 1000
	_play_clock(clock, 60)
	clock.leave(_clock_ms, unix)
	clock.come_back(_clock_ms + 1000, unix - 90000.0)
	_check(is_equal_approx(clock.played, 60.0), "a changed wall clock moved the play time")
	_clock_ms += 1000

	# A long gap between frames is not play.
	_clock_ms += 30000
	clock.tick(_clock_ms)
	_check(is_equal_approx(clock.played, 60.0), "a frozen stretch was counted")

	# After a restart: a brief one goes on, a long one does not.
	var resumed: BreakClock = BreakClock.new()
	resumed.restore(900.0, due, unix, unix + 60.0)
	_check(is_equal_approx(resumed.played, 900.0), "a brief restart should keep the sitting")
	for later: float in [unix + away + 1.0, unix - 1.0]:
		var fresh: BreakClock = BreakClock.new()
		fresh.restore(900.0, due, unix, later)
		_check(fresh.played == 0.0, "an old or future sitting was restored")

	# The sitting is written to the save file.
	_fresh_state()
	GameState.break_clock.played = 300.0
	GameState.save_data()
	GameState.load_data()
	_check(absf((GameState.get("_sitting") as Array)[0] - 300.0) < 5.0, "the sitting was not saved")
	_fresh_state()


## Plays `seconds` of simulated time, one tick a second.
func _play_clock(clock: BreakClock, seconds: int) -> void:
	for i in seconds:
		_clock_ms += 1000
		clock.tick(_clock_ms)


# --- Evolution meter ------------------------------------------------------------------

func _test_meter() -> void:
	print("[smoke] evolution meter")
	_fresh_state()
	var last: int = Config.EVOLUTION_HEIGHTS.back()
	var meter: EvolutionMeter = EvolutionMeter.new()
	add_child(meter)
	meter.size = meter.custom_minimum_size
	meter.set_height(0, false)
	await _frames(3)
	_check(meter.progress == 0.0 and not meter.is_dragon() and not meter.is_glinting(), "meter at 0")
	meter.set_height(Config.EVOLUTION_HEIGHTS[1])
	_check(meter.is_glinting(), "reaching a stage should glint")
	meter.set_height(roundi(last * 0.5))
	_check(absf(meter.progress - 0.5) < 0.01 and not meter.is_dragon(), "meter half way")
	for fish: StringName in Species.shop_ids():
		meter.set_fish(fish)
		await _frames(1)
	meter.set_height(last + 100)
	_check(meter.progress == 1.0 and meter.is_dragon(), "meter at the dragon")
	await _frames(5)
	_check(meter.is_processing(), "the dragon should undulate")

	Settings.set_value(&"reduced_motion", true)
	Settings.set_value(&"high_contrast", true)
	Settings.set_value(&"text_scale", 1.3)
	_check(not meter.is_processing(), "with reduced motion the meter is still")
	_check(meter.custom_minimum_size.y > EvolutionMeter.BASE_SIZE.y, "the meter should follow the text size")
	meter.set_height(0, false)
	meter.set_height(Config.EVOLUTION_HEIGHTS[1])
	_check(not meter.is_glinting() and not meter.is_processing(), "no glint with reduced motion")
	await _frames(2)
	meter.queue_free()
	await _frames(2)

	# The HUD panel and the pause button fit side by side.
	for text_scale in [1.0, 1.3]:
		Settings.set_value(&"text_scale", text_scale)
		GameState.start_run()
		var hud: CanvasLayer = (load(HUD_SCENE) as PackedScene).instantiate()
		add_child(hud)
		GameState.set_height(float(last * 3))
		await _frames(3)
		var stats: Control = hud.get_node("%Stats")
		var pause_button: Control = hud.get_node("%PauseButton")
		_check(stats.size.x + pause_button.size.x + 40.0 <= SCREEN_SIZE.x,
				"the HUD does not fit at text size %.2f: %s" % [text_scale, stats.size])
		_check((hud.get_node("%HeightLabel") as Label).text == "%d m" % (last * 3), "the HUD height")
		hud.queue_free()
		await _frames(2)
	_fresh_state()


# --- Overlay screens ---------------------------------------------------------------

func _test_screens() -> void:
	print("[smoke] overlay screens")
	for text_scale in [1.0, 1.3]:
		_fresh_state()
		Settings.set_value(&"text_scale", text_scale)
		for i in 5:
			Progress.add_leaderboard_entry("ABC", 9000 + i, 4)
		for path in OVERLAY_SCENES:
			await _test_screen(path, text_scale)
	_fresh_state()


func _test_screen(path: String, text_scale: float) -> void:
	var packed: PackedScene = load(path)
	var screen: CanvasLayer = packed.instantiate()
	add_child(screen)
	var closes: Array[int] = [0]
	screen.connect(&"closed", func() -> void: closes[0] += 1)
	var what: String = "%s at text size %.2f" % [path.get_file(), text_scale]
	_check(not screen.call("is_open") and not screen.visible, what + " should start hidden")

	screen.call("open")
	await _frames(4)
	_check(screen.call("is_open"), what + ": open() should open it")
	var focus: Control = get_viewport().gui_get_focus_owner()
	_check(focus != null and screen.is_ancestor_of(focus), what + " should take the focus")
	_check_panel_fits(screen.find_child("Panel", true, false), what)
	if path.ends_with("settings_screen.tscn"):
		var buttons: Array[Node] = screen.find_children("*", "BaseButton", true, false)
		_check(buttons.size() >= 15, "expected the settings buttons, found %d" % buttons.size())
		for button: Control in buttons:
			_check(button.size.y >= MIN_TARGET - 0.5,
					"%s: a button is only %d px high" % [what, int(button.size.y)])

	_action(&"ui_cancel", true)
	_action(&"ui_cancel", false)
	_check(not screen.call("is_open"), what + ": ui_cancel should close it")
	_check(closes[0] == 1, what + " should emit closed once")
	screen.queue_free()
	await _frames(2)


func _check_panel_fits(node: Node, what: String) -> void:
	var panel := node as Control
	if panel == null:
		_fail(what + ": no panel found")
		return
	if panel.size.x > SCREEN_SIZE.x + 0.5 or panel.size.y > SCREEN_SIZE.y + 0.5:
		_fail("%s: the panel is %s, too big for 720x1280" % [what, panel.size])
		_print_sizes(panel, 1)


## Lists the visible controls below `node`, to show which one is too big.
func _print_sizes(node: Node, depth: int) -> void:
	for child in node.get_children():
		var control := child as Control
		if control == null or not control.visible or depth > 6:
			continue
		print("%s%s %s %s, minimum %s" % ["  ".repeat(depth), control.get_class(), control.name,
				control.size, control.get_combined_minimum_size()])
		_print_sizes(control, depth + 1)


# --- Fish Pond ----------------------------------------------------------------------

func _test_catalogue() -> void:
	print("[smoke] fish catalogue")
	_fresh_state()
	_check(Species.ORDER.size() + Species.SECRETS.size() == Species.ENTRIES.size()
			and Species.shop_ids().all(Species.exists), "every entry must be in the shop order")
	_check(Species.ORDER[0] == Species.DEFAULT and Species.price_of(Species.DEFAULT) == 0,
			"the koi comes first and is free")
	for i in range(1, Species.ORDER.size()):
		_check(Species.price_of(Species.ORDER[i]) > Species.price_of(Species.ORDER[i - 1]),
				"prices must strictly rise, see %s" % Species.ORDER[i])
	for id in Species.shop_ids():
		_check(KoiArt.VARIANTS.has(id), "koi_art.gd cannot draw %s" % id)
	var mysteries: Array[StringName] = []
	for id in Species.ORDER:
		if Species.is_mystery(id, Progress.owned_fish()):
			mysteries.append(id)
	_check(mysteries == [Species.ORDER.back()], "exactly the last entry should be a mystery")
	_check(Species.stage_name(&"salmon", 1) == "Golden Salmon", "stage name of the salmon")
	_check(Species.stage_name(&"ogon", 2) == "Whiskered Koi", "koi colours keep the koi names")
	_check(Species.stage_name(&"frog", 3) == "Dragon Frog", "stage name of the last entry")
	_check(Species.stage_name(&"tuna", 4) == "Dragon", "the last stage is always the dragon")
	_check(Species.stage_name(&"nothing", 0) == "Koi", "an unknown fish is a koi")
	_check(Species.article_for("Angler") == "an" and Species.article_for("Golden Koi") == "a", "a / an")


func _test_fish_save() -> void:
	print("[smoke] buying fish and saving them")
	_fresh_state()
	_check(Progress.owned_fish() == [&"kohaku"] and Progress.equipped_fish() == &"kohaku",
			"a new player has the koi only")
	var equipped: Array[StringName] = []
	var on_fish := func(id: StringName) -> void: equipped.append(id)
	Progress.fish_changed.connect(on_fish)

	var price: int = Species.price_of(&"salmon")
	GameState.total_scales = price - 1
	_check(not Progress.buy(&"salmon") and not Progress.is_owned(&"salmon")
			and Progress.balance() == price - 1, "too few scales must buy nothing")
	_check(not Progress.equip(&"salmon") and Progress.equipped_fish() == &"kohaku",
			"an unowned fish cannot be equipped")
	_check(not Progress.buy(&"nothing") and not Progress.equip(&"nothing"), "unknown ids are refused")
	var total := 0
	for id in Species.ORDER:
		total += Species.price_of(id)
	GameState.total_scales = total
	_check(not Progress.buy(&"kohaku"), "the koi is already owned")
	_check(Progress.buy(&"salmon"), "the salmon should be bought")
	var left: int = total + Progress.achievement_bonus() - price
	_check(Progress.balance() == left, "buying the salmon should cost its price")
	_check(not Progress.buy(&"salmon") and Progress.balance() == left, "a fish is paid for once")
	_check(Progress.is_unlocked(&"first_fish_bought"), "the first purchase is an achievement")
	_check(Progress.equip(&"salmon") and Progress.equip(&"salmon") and equipped == [&"salmon"],
			"equip() should report one change")
	Progress.fish_changed.disconnect(on_fish)
	Progress.load_data()
	_check(Progress.is_owned(&"salmon") and Progress.equipped_fish() == &"salmon"
			and Progress.balance() == left, "the purchase was not saved")

	for id in Species.FIVE_FISH:
		Progress.buy(id)
	_check(Progress.is_unlocked(&"all_species"), "the five fish are an achievement")
	_check(not Progress.is_unlocked(&"mystery_friend"), "the secret came too early")
	_check(Progress.buy(&"frog") and Progress.is_unlocked(&"mystery_friend"), "the secret achievement")

	# A save from before the shop.
	_fresh_state()
	GameState.total_scales = 100
	_write_text(Progress.SAVE_PATH,
			'{"version": 1, "spent": 10, "board": [{"name": "OLD", "score": 50, "height_m": 40, "stage": 1}]}')
	Progress.load_data()
	_check(Progress.balance() == 90 and Progress.owned_fish() == [&"kohaku"]
			and Progress.equipped_fish() == &"kohaku", "an old save should load")
	_check(Progress.leaderboard().size() == 1 and str(Progress.leaderboard()[0]["fish"]) == "kohaku",
			"an old leaderboard entry counts as a koi")

	# Damaged values.
	_write_text(Progress.SAVE_PATH, '{"owned": ["salmon", 5, null, "nope", ["x"]], "equipped": "frog",'
			+ ' "board": [{"name": "A", "height_m": 5, "fish": 7}]}')
	Progress.load_data()
	_check(Progress.owned_fish() == [&"kohaku", &"salmon"] and Progress.equipped_fish() == &"kohaku",
			"bad ids should be ignored and an unowned fish not equipped")
	_check(str(Progress.leaderboard()[0]["fish"]) == "kohaku", "a bad fish on the board")
	_write_text(Progress.SAVE_PATH, '{"owned": "frog", "equipped": 3, "spent": 999999}')
	Progress.load_data()
	_check(Progress.owned_fish() == [&"kohaku"] and Progress.equipped_fish() == &"kohaku",
			"wrong types should give the koi")
	GameState.total_scales += 5
	_check(Progress.balance() == 5, "spent must not exceed the scales collected")

	# Prizes and prices may change between versions: a save that spent more than
	# it now earns keeps its fish, shows 0 and counts new scales from there.
	_fresh_state()
	GameState.total_scales = 100
	_write_text(Progress.SAVE_PATH, '{"version": 1, "unlocked": ["first_ripple"], "spent": 1650,'
			+ ' "owned": ["ogon", "asagi"], "equipped": "asagi"}')
	Progress.load_data()
	_check(Progress.balance() == 0, "a balance must never go below zero")
	_check(Progress.owned_fish() == [&"kohaku", &"ogon", &"asagi"]
			and Progress.equipped_fish() == &"asagi", "a bought fish was lost")
	_check(Progress.is_unlocked(&"first_ripple"), "an unlocked achievement was lost")
	GameState.total_scales += 7
	_check(Progress.balance() == 7, "new scales should count again")
	_fresh_state()


func _test_shop() -> void:
	print("[smoke] Fish Pond screen")
	for text_scale in [1.0, 1.3]:
		_fresh_state()
		Settings.set_value(&"text_scale", text_scale)
		Settings.set_value(&"high_contrast", text_scale > 1.0)
		Settings.set_value(&"reduced_motion", text_scale > 1.0)
		var price: int = Species.price_of(&"frog")
		GameState.total_scales = price + 100
		var screen: CanvasLayer = (load(SHOP_SCENE) as PackedScene).instantiate()
		add_child(screen)
		screen.call("open")
		await _frames(4)
		var panel: Node = screen.find_child("Panel", true, false)
		var buy: Button = screen.find_child("BuyButton", true, false)
		var previous: Button = screen.find_child("PreviousStage", true, false)
		var next: Button = screen.find_child("NextStage", true, false)
		var art: Node2D = screen.find_child("Art", true, false)
		var blot: Control = screen.find_child("Blot", true, false)
		_check(get_viewport().gui_get_focus_owner() == screen.find_child("Fish_kohaku", true, false),
				"the swimming fish should have the focus")
		for button: Control in screen.find_children("*", "BaseButton", true, false):
			_check(button.size.y >= MIN_TARGET - 0.5, "a shop button is only %d px high" % int(button.size.y))

		# The mystery: no name anywhere, no picture, no stages.
		_press_row(screen, &"frog")
		await _frames(3)
		_check(not art.visible and blot.visible, "the mystery should be an ink blot")
		_check(not previous.visible and not next.visible, "the mystery has no stage preview")
		_check(art.get("_variant") != &"frog", "the mystery must not be loaded into the preview")
		_check_name_hidden(screen, "frog")
		_check_panel_fits(panel, "the mystery in the shop at text size %.2f" % text_scale)
		buy.pressed.emit()
		_check(buy.text == "Tap again to buy", "the first tap should ask for a second")
		_check_name_hidden(screen, "frog")
		buy.pressed.emit()
		_check(not Progress.is_owned(&"frog"), "a double tap must not buy")
		if not await _arm():
			return
		buy.pressed.emit()
		_check(Progress.is_owned(&"frog") and Progress.equipped_fish() == &"frog"
				and Progress.balance() == 100 + Progress.achievement_bonus(),
				"the second tap should buy and equip")
		_check(art.visible and previous.visible and art.get("_variant") == &"frog",
				"buying should reveal the mystery")
		_check(blot.visible == (text_scale == 1.0), "a short reveal, none with reduced motion")
		if not await _wait_until(func() -> bool: return not blot.visible, "the reveal to end"):
			return
		await _frames(4)
		var list: Control = screen.find_child("Scroll", true, false)
		var frog_row: Control = screen.find_child("Fish_frog", true, false)
		_check(list.get_global_rect().grow(1.0).encloses(frog_row.get_global_rect()),
				"the revealed row should stay in view at text size %.2f" % text_scale)
		# As if a run had reached the dragon with it.
		Progress.call("_mark_seen", &"frog", KoiArt.STAGE_COUNT - 1)
		for i in KoiArt.STAGE_COUNT:
			next.pressed.emit()
		var stage_label: Label = screen.find_child("StageName", true, false)
		_check(next.disabled and stage_label.text.begins_with("Dragon"), "the preview ends at the dragon")
		await _frames(2)
		_check_panel_fits(panel, "the shop at text size %.2f" % text_scale)

		# Too dear, then owned.
		_press_row(screen, &"angler")
		_check(buy.disabled and buy.text == "Needs %d scales" % Species.price_of(&"angler"),
				"too poor: the button says what is needed")
		_press_row(screen, &"kohaku")
		_check(not buy.disabled and buy.text == "Swim as this", "an owned fish can be chosen")
		buy.pressed.emit()
		_check(Progress.equipped_fish() == &"kohaku" and buy.disabled, "Swim as this should equip")

		_action(&"ui_cancel", true)
		_action(&"ui_cancel", false)
		_check(not screen.call("is_open"), "ui_cancel should close the shop")
		screen.queue_free()
		await _frames(2)

		# Still revealed after a reload.
		Progress.load_data()
		_check(Progress.is_owned(&"frog") and not Species.is_mystery(&"frog", Progress.owned_fish()),
				"the reveal should last after a reload")
	_fresh_state()


func _press_row(screen: Node, id: StringName) -> void:
	var row: Button = screen.find_child("Fish_%s" % id, true, false)
	row.pressed.emit()


## Waits long enough for a second tap on "Buy" to count.
func _arm() -> bool:
	var from: int = Time.get_ticks_msec()
	return await _wait_until(func() -> bool: return Time.get_ticks_msec() - from >= 450,
			"the buy button to arm")


## No visible text or tooltip may contain `word`.
func _check_name_hidden(screen: Node, word: String) -> void:
	for node: Node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var text: String = control.tooltip_text
		if control is Label:
			text += " " + (control as Label).text
		elif control is Button:
			text += " " + (control as Button).text + " " + control.accessibility_name
		_check(not text.containsn(word), "the mystery is named: " + text)


func _test_main_menu() -> void:
	print("[smoke] main menu and Fish Pond")
	for text_scale in [1.0, 1.3]:
		_fresh_state()
		Settings.set_value(&"text_scale", text_scale)
		GameState.best_height_m = 214
		var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
		add_child(menu)
		await _frames(4)
		_check((menu.get_node("%BestLabel") as Label).text == "Highest 214 m", "the menu record")
		var title: Control = menu.get_node("%Title")
		var column: Control = menu.get_node("%Menu")
		_check(column.position.y >= title.position.y + title.size.y - 1.0
				and column.position.y + column.size.y <= menu.size.y + 0.5,
				"the menu does not fit at text size %.2f" % text_scale)
		var button: Button = menu.get_node("%ShopButton")
		_check(button.is_visible_in_tree() and button.size.y >= MIN_TARGET, "the Fish Pond button")
		button.pressed.emit()
		var screen: Node = menu.get_node_or_null("ShopScreen")
		_check(screen != null and screen.call("is_open"), "the button should open the Fish Pond")
		if _failed:
			return
		await _frames(2)
		menu.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
		_check(not screen.call("is_open"), "back should close the shop")
		_check(get_viewport().gui_get_focus_owner() == button, "the focus should return to Fish Pond")
		menu.queue_free()
		await _frames(2)
	_fresh_state()


# --- Fish Pond order ----------------------------------------------------------------

## Fish, then the Special ones, each with the owned first; kept right while open.
func _test_pond_order() -> void:
	print("[smoke] Fish Pond order")
	_fresh_state()
	_check_pond_groups()
	Progress.unlock_secret(&"bass")
	GameState.total_scales = Species.price_of(&"salmon") + Species.price_of(&"tuna")
	var screen: CanvasLayer = (load(SHOP_SCENE) as PackedScene).instantiate()
	add_child(screen)
	screen.call("open")
	await _frames(4)
	_check_row_order(screen, &"kohaku", &"ogon")
	_press_row(screen, &"tuna")
	var buy: Button = screen.find_child("BuyButton", true, false)
	buy.grab_focus()
	buy.pressed.emit()
	if not await _arm():
		return
	buy.pressed.emit()
	await _frames(4)
	_check(Progress.is_owned(&"tuna"), "the tuna should be bought")
	_check_row_order(screen, &"kohaku", &"tuna")
	var row: Button = screen.find_child("Fish_tuna", true, false)
	var list: Control = screen.find_child("Scroll", true, false)
	_check(row.button_pressed and list.get_global_rect().grow(1.0).encloses(row.get_global_rect()),
			"the bought row should stay selected and in view")
	var focus: Control = get_viewport().gui_get_focus_owner()
	_check(focus != null and screen.is_ancestor_of(focus), "the focus was lost")
	# Last: it moves the focus and scrolls the list.
	await _check_headings(screen)
	screen.queue_free()
	await _frames(2)
	_fresh_state()


## Fish (owned, then for sale) before the Special ones (found, then locked).
func _check_pond_groups() -> void:
	var fish: Array[StringName] = Species.ORDER
	var all: Array[StringName] = Species.shop_ids()
	var none: Array[StringName] = [Species.DEFAULT]
	_check(Species.pond_order(none) == all, "a new player sees the catalogue order")
	var some: Array[StringName] = [&"kohaku", &"salmon"]
	var expected: Array[StringName] = [&"kohaku", &"salmon"]
	for id in all:
		if not expected.has(id):
			expected.append(id)
	_check(Species.pond_order(some) == expected, "some bought: %s" % [Species.pond_order(some)])
	for found: StringName in Species.SECRETS:
		var other: StringName = Species.SECRETS[1 - Species.SECRETS.find(found)]
		for bought: Array[StringName] in [none, some]:
			var owned: Array[StringName] = bought.duplicate()
			owned.append(found)
			var order: Array[StringName] = Species.pond_order(owned)
			_check(order.slice(fish.size()) == [found, other], "%s found: %s" % [found, order])
			_check(order.slice(0, fish.size()) == Species.pond_order(bought).slice(0, fish.size()),
					"a Special fish moved the others")
	_check(Species.pond_order(all) == all, "everything owned")


## The headings sit above their groups, take no focus or touch, and focus walks
## past them.
func _check_headings(screen: Node) -> void:
	var box: Node = screen.find_child("Rows", true, false)
	var fish_heading: Label = box.get_node("FishHeading")
	var special: Label = box.get_node("SpecialHeading")
	_check(fish_heading.get_index() == 0 and special.get_index() == Species.ORDER.size() + 1,
			"the headings are out of place")
	_check(special.text == Species.SPECIAL_NAME, "wrong heading: " + special.text)
	for heading: Label in [fish_heading, special]:
		_check(heading.focus_mode == Control.FOCUS_NONE
				and heading.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"a heading takes focus or touches")
	var above: Button = box.get_child(special.get_index() - 1)
	var below: Button = box.get_child(special.get_index() + 1)
	_check(above.get_node(above.focus_neighbor_bottom) == below
			and below.get_node(below.focus_neighbor_top) == above, "focus should skip the heading")
	var list: Control = screen.find_child("Scroll", true, false)
	below.grab_focus()
	await _frames(2)
	_check(list.get_global_rect().grow(1.0).encloses(special.get_global_rect()),
			"focusing the first Special row should show its heading")


## The rows follow Species.pond_order(), starting with `first` and then
## `second`, and the focus links follow the rows.
func _check_row_order(screen: Node, first: StringName, second: StringName) -> void:
	var ids: Array[StringName] = Species.pond_order(Progress.owned_fish())
	var rows: Array[Node] = screen.find_child("Rows", true, false).find_children("Fish_*", "Button", false, false)
	_check(rows.size() == ids.size(), "%d rows for %d fish" % [rows.size(), ids.size()])
	_check(rows[0].name == "Fish_%s" % first and rows[1].name == "Fish_%s" % second,
			"wrong rows on top: %s" % [ids])
	for i in ids.size():
		var row: Button = rows[i]
		_check(row.name == "Fish_%s" % ids[i], "row %d is %s" % [i, row.name])
		if i + 1 < ids.size():
			_check(row.get_node(row.focus_neighbor_bottom) == rows[i + 1],
					"the focus order is off at row %d" % i)


# --- Your Pond ----------------------------------------------------------------------

## Only owned swimmers, in stage 0, always all inside one screen of water, free to
## go everywhere in it; new places on every visit; its sounds; nothing left behind.
func _test_pond_view() -> void:
	print("[smoke] Your Pond")
	# Every fish has a note of its own, from the scale of the music (D major pentatonic).
	var notes: Array[int] = []
	for id: StringName in Species.shop_ids():
		var note: int = PondFish.NOTES.get(id, 0)
		_check(not notes.has(note) and (note - 62) % 12 in [0, 2, 4, 7, 9], "the note of %s: %d" % [id, note])
		notes.append(note)
		var voice: Array = PondFish.voice_of(id)
		var made_at: int = PondFish.LOW_NOTE if voice[0] == &"pond_low" else PondFish.HIGH_NOTE
		_check(is_equal_approx(made_at + 12.0 * log(voice[1]) / log(2.0), note),
				"%s does not play its note" % id)
	var window: Window = get_window()
	var aspect: Window.ContentScaleAspect = window.content_scale_aspect
	for count: int in [1, 3, 13]:
		_fresh_state()
		# The shape of a phone, and once the wide window of the test machine.
		window.content_scale_aspect = aspect if count == 3 else Window.CONTENT_SCALE_ASPECT_KEEP
		await _frames(2)
		var width: float = get_viewport().get_visible_rect().size.x
		_check(count == 3 or is_equal_approx(width, 720.0), "not the shape of a phone: %.0f" % width)
		Settings.set_value(&"text_scale", 1.3 if count == 13 else 1.0)
		GameState.total_scales = 1000000
		for id: StringName in Species.ORDER.slice(0, mini(count, Species.ORDER.size())):
			Progress.buy(id)
		if count > Species.ORDER.size():
			for id: StringName in Species.SECRETS:
				Progress.unlock_secret(id)
		var owned: Array[StringName] = Progress.owned_fish()
		_check(owned.size() == count, "expected %d swimmers to be owned" % count)
		var pond: CanvasLayer = (load("res://scripts/ui/pond_view.gd") as GDScript).new()
		pond.set("fixed_seed", 7)
		add_child(pond)
		var closes: Array[int] = [0]
		pond.connect(&"closed", func() -> void: closes[0] += 1)
		var heard: Array[StringName] = []
		pond.connect(&"sounded", func(sfx: StringName) -> void: heard.append(sfx))
		pond.call("open")
		await _frames(3)
		var back: Button = pond.find_child("BackButton", true, false)
		_check(get_viewport().gui_get_focus_owner() == back, "Back should have the focus")
		var swimmers: Array = pond.get("_swimmers")
		_check(swimmers.size() == count, "%d swimmers for %d owned" % [swimmers.size(), count])
		var size: float = pond.get("_scale")
		_check(size >= 0.9 and size <= 1.45 and (count > 4 or size == 1.45),
				"%d swimmers drawn at %.2f" % [count, size])
		for i in mini(swimmers.size(), count):
			var art: Node2D = swimmers[i].art
			_check(swimmers[i].id == owned[i] and art.get("_variant") == owned[i],
					"swimmer %d is not %s" % [i, owned[i]])
			_check(art.get("_stage") == 0 and art.get("_gold") == 0.0 and is_equal_approx(art.scale.x, size),
					"%s should be in its first form, all at one size" % owned[i])
			for j in i:
				_check((swimmers[i].at as Vector2).distance_to(swimmers[j].at)
						>= (swimmers[i].radius + swimmers[j].radius) * 0.5,
						"%s starts on top of %s" % [owned[i], owned[j]])
		_watch_pond(pond, count)

		# A tap on a swimmer, and one on open water.
		heard.clear()
		var first: RefCounted = swimmers[0]
		pond.call("_tap", first.at)
		_check(heard == [PondFish.voice_of(first.id)[0]], "a poked fish should play its note: %s" % [heard])
		heard.clear()
		# The very corner: no swimmer's middle can come near it.
		var open_water := Vector2(2.0, float(pond.get("_top")) + 2.0)
		pond.call("_tap", open_water)
		_check(heard == [&"pond_drop"], "open water should drip once: %s" % [heard])
		heard.clear()
		for step in 130:
			pond.call("_process", 0.1)
		_check(heard.is_empty(), "an untouched pond should be quiet: %s" % [heard])
		Settings.set_value(&"sfx_volume", 0.0)
		heard.clear()
		pond.call("_tap", first.at)
		_check(heard.is_empty(), "a sound with the effects off")
		Settings.set_value(&"sfx_volume", 1.0)

		var label: Label = pond.find_child("NameLabel", true, false)
		for step in 30:
			pond.call("_process", 0.1)
		_check(not label.visible, "the name should go away")
		_action(&"ui_right", true)
		_action(&"ui_right", false)
		_check(label.visible, "right should name a swimmer")
		var cat_button: Button = pond.find_child("CatButton", true, false)
		_action(&"ui_down", true)
		_action(&"ui_down", false)
		_check(get_viewport().gui_get_focus_owner() == cat_button, "down should go to Cat mode")
		_action(&"ui_up", true)
		_action(&"ui_up", false)
		_check(get_viewport().gui_get_focus_owner() == null, "up should leave the buttons")
		_action(&"ui_down", true)
		_action(&"ui_down", false)
		_check(get_viewport().gui_get_focus_owner() == back, "down should come back to Back")

		var spots: Array[Vector2] = []
		for seed_value: int in [1, 2]:
			pond.set("fixed_seed", seed_value)
			pond.call("close")
			pond.call("open")
			spots.append(swimmers[0].at)
		_check(spots[0] != spots[1], "two visits should not start alike")

		closes[0] = 0
		_action(&"ui_cancel", true)
		_action(&"ui_cancel", false)
		await _frames(3)
		_check(not pond.call("is_open") and closes[0] == 1, "Back should close the pond once")
		_check(pond.find_child("Scene", true, false) == null and not pond.is_processing(),
				"a closed pond should keep and run nothing")
		pond.queue_free()
		await _frames(2)
	window.content_scale_aspect = aspect
	await _frames(1)
	_fresh_state()


## Four seeded minutes: every swimmer stays all inside, reaches all four quarters,
## never stays against an edge and keeps its depth; they cross.
func _watch_pond(pond: CanvasLayer, count: int) -> void:
	var swimmers: Array = pond.get("_swimmers")
	var top: float = pond.get("_top")
	var width: float = get_viewport().get_visible_rect().size.x
	var water := Rect2(0.0, top, width, float(pond.get("_bottom")) - top).grow(0.5)
	var quarters: Array[int] = []
	var pressed: Array[float] = []
	quarters.resize(count)
	quarters.fill(0)
	pressed.resize(count)
	pressed.fill(0.0)
	var longest := 0.0
	var outside := 0
	var reordered := 0
	var crossings := 0
	var over: Dictionary = {}
	for step in 2400:
		pond.call("_process", 0.1)
		for i in count:
			var a: RefCounted = swimmers[i]
			var at: Vector2 = a.at
			var reach := Vector2.ONE * float(a.radius)
			if not water.encloses(Rect2(at - reach, reach * 2.0)):
				outside += 1
			var side := Vector2i(int(at.x > water.get_center().x), int(at.y > water.get_center().y))
			quarters[i] |= 1 << (side.x + 2 * side.y)
			var edge: bool = not (a.bounds as Rect2).grow(-4.0).has_point(at)
			pressed[i] = pressed[i] + 0.1 if edge else 0.0
			longest = maxf(longest, pressed[i])
			if a.node.get_index() != a.depth or a.shadow.get_index() != a.depth:
				reordered += 1
			for j in range(i + 1, count):
				var key := Vector2i(i, j)
				var apart: float = at.distance_to(swimmers[j].at) / (a.radius + swimmers[j].radius)
				if apart < 0.5 and not over.has(key):
					over[key] = true
					crossings += 1
				elif apart > 0.65:
					over.erase(key)
	_check(outside == 0, "a swimmer was not all inside %d times" % outside)
	for i in count:
		_check(quarters[i] == 15, "%s saw only quarters %d" % [swimmers[i].id, quarters[i]])
	_check(longest < 6.0, "a swimmer stayed against an edge for %.1f s" % longest)
	_check(reordered == 0, "the drawing order changed")
	_check(count == 1 or crossings >= 3, "only %d crossings in four minutes" % crossings)
	_check(pond.find_child("Shadows", true, false).get_index()
			< pond.find_child("Bodies", true, false).get_index(),
			"shadows should lie under every swimmer")


# --- Cat mode -----------------------------------------------------------------------

## Starts through the note, holds against everything but the two ways out, keeps
## fish coming and going, stops the break clock and leaves the calm pond as it was.
func _test_cat_mode() -> void:
	print("[smoke] cat mode")
	_test_cat_clock()
	for count: int in [1, 13]:
		_fresh_state()
		if count > 1:
			GameState.total_scales = 1000000
			for id: StringName in Species.ORDER:
				Progress.buy(id)
			for id: StringName in Species.SECRETS:
				Progress.unlock_secret(id)
		var pond: CanvasLayer = (load("res://scripts/ui/pond_view.gd") as GDScript).new()
		add_child(pond)
		pond.call("open")
		await _frames(3)
		var cat: Control = pond.get("_cat")
		var button: Button = pond.find_child("CatButton", true, false)
		_check(button.size.y >= MIN_TARGET, "the Cat mode button is too small")

		button.pressed.emit()
		await _frames(2)
		_check(cat.call("is_noting") and not cat.call("is_locked"), "the note should come first")
		_action(&"ui_cancel", true)
		_action(&"ui_cancel", false)
		await _frames(2)
		_check(not cat.call("is_noting") and pond.call("is_open"), "Back should only drop the note")
		if not await _lock_pond(pond):
			return
		_check(pond.find_child("Scene", true, false) == null
				and not (pond.find_child("BackButton", true, false) as Button).visible,
				"the calm pond and its buttons should be gone")
		_check(Power.holding, "the screen should stay on")
		var played: float = GameState.break_clock.played
		GameState.break_clock.tick(Time.get_ticks_msec() + 1000)
		_check(GameState.break_clock.played == played, "cat time was counted as play")

		var heard: Array[StringName] = []
		cat.connect(&"sounded", func(sfx: StringName) -> void: heard.append(sfx))
		_watch_cat_fish(cat, count)
		_check(heard.is_empty(), "untouched, cat mode should be quiet: %s" % [heard])
		cat.call("_process", 0.3)
		cat.call("_tease", cat.get("_fish")[0].at)
		_check(heard.size() == 1, "a paw should be heard once: %s" % [heard])
		if count > 1:
			await _test_cat_ways_out(pond, cat)
		cat.call("leave")
		await _frames(2)
		_check(not Power.holding and pond.find_child("CatScene", true, false) == null
				and not cat.is_processing(), "nothing of cat mode should stay")
		_check(pond.get("_swimmers").size() == count
				and button.visible, "the calm pond should be back")
		pond.queue_free()
		await _frames(2)
	_fresh_state()


func _test_cat_clock() -> void:
	var clock: BreakClock = BreakClock.new()
	_clock_ms = 0
	clock.tick(_clock_ms)
	_play_clock(clock, 10)
	clock.pause(_clock_ms)
	_play_clock(clock, 100)
	clock.leave(_clock_ms, 1.0e9)
	_clock_ms += 5000
	clock.come_back(_clock_ms, 1.0e9 + 5.0)
	_play_clock(clock, 100)
	clock.resume(_clock_ms)
	_play_clock(clock, 5)
	_check(is_equal_approx(clock.played, 15.0), "paused time was counted: %f" % clock.played)


func _lock_pond(pond: CanvasLayer) -> bool:
	(pond.find_child("CatButton", true, false) as Button).pressed.emit()
	await _frames(2)
	var start: Button = pond.find_child("StartButton", true, false)
	if start == null:
		_fail("no Start button on the note")
		return false
	start.pressed.emit()
	await _frames(2)
	_check(pond.get("_cat").call("is_locked"), "Start should lock the pond")
	return true


## A minute and a half of the game in steps of its own time.
func _watch_cat_fish(cat: Control, count: int) -> void:
	(cat.get("_rng") as RandomNumberGenerator).seed = 5
	var fish: Array = cat.get("_fish")
	_check(fish.size() == mini(count, 4), "%d fish for %d owned" % [fish.size(), count])
	var away: Array[float] = []
	away.resize(fish.size())
	away.fill(0.0)
	var returns := 0
	var empty := 0.0
	var longest_empty := 0.0
	var longest_away := 0.0
	for step in 1800:
		cat.call("_process", 0.05)
		var shown := false
		for i in fish.size():
			shown = shown or cat.call("_shows", fish[i])
			# Move.AWAY
			if fish[i].move == 5:
				away[i] += 0.05
				longest_away = maxf(longest_away, away[i])
			else:
				returns += 1 if away[i] > 0.0 else 0
				away[i] = 0.0
		empty = 0.0 if shown else empty + 0.05
		longest_empty = maxf(longest_empty, empty)
	_check(returns > 0, "no fish left and came back")
	_check(longest_away <= 5.1, "a fish stayed away for %.1f s" % longest_away)
	_check(longest_empty <= 2.0, "the screen was empty for %.1f s" % longest_empty)


func _test_cat_ways_out(pond: CanvasLayer, cat: Control) -> void:
	var paw: Vector2 = cat.get("_paw_home")
	var goal: Vector2 = paw + Vector2(-0.6, 0.8) * 330.0
	var half: Vector2 = paw.lerp(goal, 0.5)

	pond.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_action(&"ui_cancel", true)
	_action(&"ui_cancel", false)
	_action(&"ui_accept", true)
	_action(&"ui_accept", false)
	await _frames(3)
	_check(pond.call("is_open") and cat.call("is_locked"), "back or a short press unlocked")

	_cat_touch(0, paw, true)
	_cat_touch(0, paw, false)
	_cat_touch(0, paw, true)
	_cat_wait(cat, 0.4)
	_cat_touch(0, paw, false)
	_cat_wait(cat, 1.0)
	_cat_touch(0, paw, true)
	_cat_drag(0, goal)
	_cat_touch(0, goal, false)
	_check(cat.call("is_locked"), "a tap, a short hold or a swipe alone unlocked")
	_cat_touch(0, paw, true)
	_cat_wait(cat, 1.0)
	_cat_touch(0, paw, false)
	_cat_touch(0, paw, true)
	_cat_wait(cat, 1.0)
	_cat_drag(0, paw + Vector2(-300.0, 0.0))
	_cat_drag(0, goal)
	_cat_touch(0, goal, false)
	_check(cat.call("is_locked"), "a lifted or straying finger unlocked")
	_cat_touch(0, paw, true)
	_cat_wait(cat, 0.5)
	cat.notification(NOTIFICATION_APPLICATION_PAUSED)
	_cat_wait(cat, 1.0)
	_cat_drag(0, goal)
	_check(cat.call("is_locked"), "the gesture went on after the app was away")

	_cat_touch(1, Vector2(200.0, 700.0), true)
	_check((pond.find_child("Ripple0", true, false) as Sprite2D) != null
			and not pond.find_children("Ripple*", "Sprite2D", true, false).filter(
			func(ripple: Sprite2D) -> bool: return ripple.visible).is_empty(), "a paw should make a ripple")
	_cat_touch(0, paw, true)
	_cat_wait(cat, 0.5)
	_cat_touch(2, paw, true)
	_cat_drag(1, goal)
	_cat_drag(2, goal)
	_cat_touch(2, goal, false)
	_cat_wait(cat, 0.5)
	_cat_drag(1, goal)
	_cat_touch(1, goal, false)
	_check(cat.call("is_locked"), "another finger unlocked")
	_cat_drag(0, half)
	_cat_drag(0, goal)
	_cat_touch(0, goal, false)
	_check(not cat.call("is_locked"), "hold and swipe should unlock")
	await _frames(2)
	_check(get_viewport().gui_get_focus_owner() == pond.find_child("CatButton", true, false),
			"focus should be on Cat mode after leaving")

	if not await _lock_pond(pond):
		return
	_action(&"ui_cancel", true)
	_cat_wait(cat, 1.6)
	_check(not cat.call("is_locked"), "a held Esc should unlock")
	_action(&"ui_cancel", false)
	_check(pond.call("is_open"), "the release of Esc closed the pond")
	await _lock_pond(pond)


func _cat_wait(cat: Control, seconds: float) -> void:
	for step in int(ceilf(seconds / 0.1)):
		cat.call("_process", 0.1)


func _cat_touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _cat_drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	get_viewport().push_input(event, true)


# --- Hidden swimmers ----------------------------------------------------------------

## Not for sale, and "???" in the Fish Pond with nothing of them shown or loaded.
func _test_secret_shop() -> void:
	print("[smoke] hidden swimmers in the Fish Pond")
	_fresh_state()
	GameState.total_scales = 100000
	var balance: int = Progress.balance()
	var shop: CanvasLayer = (load(SHOP_SCENE) as PackedScene).instantiate()
	add_child(shop)
	shop.call("open")
	await _frames(2)
	var buy: Button = shop.find_child("BuyButton", true, false)
	var art: Node2D = shop.find_child("Art", true, false)
	for id: StringName in Species.SECRETS:
		_check(not Progress.buy(id) and not Progress.equip(id), "%s can be bought" % id)
		_press_row(shop, id)
		await _frames(2)
		var row: Button = shop.find_child("Fish_%s" % id, true, false)
		_check(row.accessibility_name == "???", "the locked row reads " + row.accessibility_name)
		_check(buy.disabled and buy.text == "Not for sale", "a secret has no price")
		_check(art.get("_variant") != id and not art.visible, "%s was loaded" % id)
		_check_name_hidden(shop, String(id))
		buy.pressed.emit()
		_check(not Progress.is_owned(id), "%s was bought" % id)
	_check(Progress.balance() == balance, "the balance must not change")
	_check(not Progress.unlock_secret(&"salmon"), "only secrets can be unlocked")
	shop.queue_free()
	await _frames(2)
	_fresh_state()


## Ten presses of the menu's sound button in a row.
func _test_secret_bass() -> void:
	print("[smoke] the sound button secret")
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)
	Settings.set_value(&"high_contrast", true)
	Settings.set_value(&"reduced_motion", true)
	Settings.set_value(&"break_reminder", false)
	# A break is due, so that the reminder would like to appear too.
	GameState.break_clock.played = BreakClock.REMIND_SEC + 30.0
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await _frames(3)
	var reminder: BreakReminder = menu.get_node("BreakReminder")
	var sound: Button = menu.get_node("%SoundButton")
	var balance: int = Progress.balance()
	var bonus: int = Progress.achievement_bonus()

	_press_times(sound, 9)
	_check(not Progress.is_owned(&"bass") and not GameState.sound_on, "nine presses do nothing")
	# A pause starts the count again.
	menu.set("_sound_pressed_at", Time.get_ticks_msec() - 3000)
	_press_times(sound, 9)
	_check(not Progress.is_owned(&"bass"), "a pause should start the count again")
	# So does another button.
	(menu.get_node("%LeaderboardButton") as Button).pressed.emit()
	await _frames(2)
	menu.get_node("LeaderboardScreen").call("close")
	_press_times(sound, 1)
	_check(not Progress.is_owned(&"bass"), "another button should start the count again")

	menu.set("_sound_pressed_at", Time.get_ticks_msec() - 3000)
	var was_on: bool = GameState.sound_on
	_press_times(sound, 9)
	_check(menu.get_node_or_null("SecretReveal") == null, "revealed too early")
	Settings.set_value(&"break_reminder", true)
	_press_times(sound, 1)
	var reveal: CanvasLayer = menu.get_node_or_null("SecretReveal")
	_check(Progress.is_owned(&"bass") and reveal != null and reveal.call("is_open"),
			"ten presses should unlock the bass")
	if _failed:
		return
	_check(GameState.sound_on == was_on, "ten presses must leave the sound as it was")
	_check(Progress.balance() == balance and Progress.achievement_bonus() == bonus,
			"a secret must change no balance or achievement")
	Progress.load_data()
	_check(Progress.is_owned(&"bass") and not Progress.is_owned(&"sole")
			and Progress.balance() == balance, "the bass was not saved")

	# Early input is ignored.
	var swim: Button = reveal.find_child("SwimButton", true, false)
	var close: Button = reveal.find_child("CloseButton", true, false)
	swim.pressed.emit()
	close.pressed.emit()
	_action(&"ui_cancel", true)
	_action(&"ui_cancel", false)
	reveal.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(reveal.call("is_open") and Progress.equipped_fish() != &"bass",
			"early input must not close or confirm the reveal")
	_check(reveal.find_child("Art", true, false).get("_variant") == &"bass", "no picture of the bass")
	_check((reveal.find_child("Message", true, false) as Label).text.contains("ten times"),
			"the reveal should say why")
	_check(get_viewport().gui_get_focus_owner() == swim, "the reveal should take the focus")
	_check_panel_fits(reveal.find_child("Panel", true, false), "the reveal at text size 1.3")
	reminder.offer()
	await get_tree().create_timer(BreakReminder.SHOW_DELAY + 0.3).timeout
	_check(not reminder.is_open(), "the break reminder must not cover the reveal")
	# Tests run faster than the clock the reveal listens to.
	if not await _wait_until(func() -> bool: return reveal.call("is_armed"), "the reveal to arm"):
		return
	swim.pressed.emit()
	await _frames(3)
	_check(Progress.equipped_fish() == &"bass" and menu.get_node_or_null("SecretReveal") == null,
			"Swim as the bass should equip and close")

	Settings.set_value(&"break_reminder", false)
	_press_times(sound, 10)
	_check(menu.get_node_or_null("SecretReveal") == null, "an owned bass is not revealed again")
	menu.queue_free()
	await _frames(2)

	GameState.reset_progress()
	Progress.load_data()
	_check(not Progress.is_owned(&"bass") and Progress.equipped_fish() == &"kohaku",
			"resetting progress should hide the bass again")
	_fresh_state()


func _press_times(button: Button, count: int) -> void:
	for i in count:
		button.pressed.emit()


## Confirming the initials LOL on the leaderboard.
func _test_secret_sole() -> void:
	print("[smoke] the silly name secret")
	# Another name does nothing; leaving the app saves LOL but unlocks nothing.
	for leave in [false, true]:
		_fresh_state()
		if leave:
			Progress.last_name = "LOL"
		if not await _lose_run(80, 0):
			return
		var over: CanvasLayer = _game.get_node("GameOver")
		if leave:
			over.notification(NOTIFICATION_APPLICATION_PAUSED)
		elif not await _confirm_name(over):
			return
		_check(Progress.leaderboard().size() == 1, "the entry should be on the board")
		_check(not Progress.is_owned(&"sole"), "only a confirmed LOL unlocks the sole")
		_check(over.get_node_or_null("SecretReveal") == null, "nothing should be said")
		await _end_game()
	Progress.load_data()
	_check(not Progress.is_owned(&"sole"), "loading a board must unlock nothing")

	# LOL, also as the prefilled last name, with many achievements at once.
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)
	Settings.set_value(&"high_contrast", true)
	# A break is due, so that the reminder would like to appear too.
	GameState.break_clock.played = BreakClock.REMIND_SEC + 30.0
	for i in Progress.BOARD_SIZE - 1:
		Progress.add_leaderboard_entry("ABC", i + 1, 0)
	Progress.last_name = "LOL"
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_clear_level()
	var unlocked := 0
	for achievement in Progress.all_achievements():
		if unlocked < 8 and not Progress.is_unlocked(achievement["id"]):
			Progress.call("_unlock", achievement["id"])
			unlocked += 1
	GameState.set_height(9999.0)
	_drop_koi()
	var game_over: CanvasLayer = _game.get_node("GameOver")
	if not await _wait_until(func() -> bool: return game_over.visible, "the game over panel"):
		return
	var balance: int = Progress.balance()
	if not await _confirm_name(game_over):
		return
	await _frames(4)
	_check(Progress.is_owned(&"sole") and Progress.balance() >= balance,
			"LOL should unlock the sole and cost nothing")
	var reveal: CanvasLayer = game_over.get_node_or_null("SecretReveal")
	_check(reveal != null and reveal.call("is_open"), "the reveal should open over the results")
	if _failed:
		return
	_check((reveal.find_child("Art", true, false) as Node2D).get("_variant") == &"sole",
			"no picture of the sole")
	_check((reveal.find_child("Message", true, false) as Label).text.contains("LOL"),
			"the reveal should say why")
	_check_panel_fits(reveal.find_child("Panel", true, false), "the sole reveal at text size 1.3")
	var swim: Button = reveal.find_child("SwimButton", true, false)
	var close: Button = reveal.find_child("CloseButton", true, false)
	_check(get_viewport().gui_get_focus_owner() == swim, "the reveal should take the focus")
	for button: Button in [swim, close]:
		for path: NodePath in [button.focus_neighbor_top, button.focus_neighbor_bottom,
				button.focus_neighbor_left, button.focus_neighbor_right, button.focus_next]:
			_check(button.get_node(path) in [swim, close], "the focus can leave the reveal")

	# Early input does nothing, and back never leaves the results.
	close.pressed.emit()
	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_action(&"ui_cancel", true)
	_action(&"ui_cancel", false)
	await _frames(3)
	_check(reveal.call("is_open") and game_over.visible, "early input closed something")
	var reminder: BreakReminder = game_over.get_node("BreakReminder")
	await get_tree().create_timer(BreakReminder.SHOW_DELAY + 0.3).timeout
	_check(not reminder.is_open(), "the break reminder must not cover the reveal")
	# Leaving the app now loses nothing.
	game_over.notification(NOTIFICATION_APPLICATION_PAUSED)
	Progress.load_data()
	_check(Progress.is_owned(&"sole") and str(Progress.leaderboard()[0]["name"]) == "LOL",
			"the sole or the entry was not saved")
	if not await _wait_until(func() -> bool: return reveal.call("is_armed"), "the reveal to arm"):
		return
	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(game_over.get_node_or_null("SecretReveal") == null and game_over.visible,
			"back should close the reveal only")
	_check(get_viewport().gui_get_focus_owner() == game_over.get_node("%RestartButton"),
			"Try Again should have the focus after the reveal")
	_check((game_over.get_node("%Unlocked") as Node).get_child_count() >= unlocked,
			"the achievements should all be listed")
	_check_results_fit(game_over, "results after the reveal")
	if not await _wait_until(func() -> bool: return reminder.is_open(), "the reminder after the reveal"):
		return
	await _end_game()

	# Owned already: nothing more happens.
	if not await _lose_run(10000, 0):
		return
	game_over = _game.get_node("GameOver")
	if not await _confirm_name(game_over):
		return
	_check(game_over.get_node_or_null("SecretReveal") == null, "the sole was found twice")
	await _end_game()
	_fresh_state()


## Presses OK on the name entry, once it listens.
func _confirm_name(game_over: Node) -> bool:
	var entry: Node = game_over.get_node("%EntryHolder").get_node_or_null("NameEntry")
	_check(entry != null, "expected the name entry")
	if entry == null:
		return false
	var shown_at: int = entry.get("_shown_at")
	if not await _wait_until(func() -> bool: return Time.get_ticks_msec() - shown_at >= 500,
			"the name entry to arm"):
		return false
	(entry.get("ok_button") as Button).pressed.emit()
	return true


# --- Start of a run -------------------------------------------------------------------

## Loading must not swallow the first jump: the koi waits for quick frames, but
## never long, and a hiccup later can only catch up a little.
func _test_run_start() -> void:
	print("[smoke] start of a run")
	_fresh_state()
	_check(Engine.max_physics_steps_per_frame <= 3, "a hiccup may catch up too far")
	_start_game(load(GAME_SCENE))
	_game.set_process(false)
	var player: Node2D = _game.get_player()
	var start: Vector2 = player.position
	for step in 8:
		_game.call("_physics_process", 1.0 / 60.0)
	_check(player.position == start, "the koi should wait while the game loads")
	# Slow frames: it starts all the same after a moment.
	_game.set("_waited", 10.0)
	_game.call("_process", 0.0)
	_game.call("_process", 0.0)
	_game.call("_physics_process", 1.0 / 60.0)
	_check(player.position.y < start.y and not _game.is_processing(), "the run should begin")
	await _end_game()

	_start_game(load(GAME_SCENE))
	await _frames(60)
	_check(_game.get("_started"), "the run should begin by itself")
	await _end_game()

	# The loading screen, once left alone and once with a scene that never settles.
	for stuck: bool in [false, true]:
		var screen: CanvasLayer = (load("res://scripts/ui/loading_screen.gd") as GDScript).new(GAME_SCENE)
		var waiting := Node.new()
		waiting.set_script(_waiting_scene_script())
		waiting.scene_file_path = GAME_SCENE
		waiting.set("settled", not stuck)
		add_child(waiting)
		add_child(screen)
		var before: Node = get_tree().current_scene
		get_tree().current_scene = null
		waiting.reparent(get_tree().root)
		get_tree().current_scene = waiting
		screen.set("_step", 2)
		screen.call("_process", 0.0)
		_check(is_instance_valid(screen) and screen.get("_step") == 2, "it should show for a moment")
		screen.set("_shown_usec", Time.get_ticks_usec() - (11000000 if stuck else 600000))
		screen.call("_process", 0.0)
		if not stuck:
			_check(screen.get("_step") == 3, "it should fade once the game is ready")
			screen.set("_fade_usec", Time.get_ticks_usec() - 1000000)
			screen.call("_process", 0.0)
		_check(screen.is_queued_for_deletion() and not get_tree().paused, "the loading screen should go")
		get_tree().current_scene = before
		waiting.queue_free()
		await _frames(2)
	_fresh_state()


func _waiting_scene_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar settled := false\n"
	script.reload()
	return script


# --- Colour blindness marks -----------------------------------------------------------

## Off at first, saved, switched at once, and another pattern for each kind that
## behaves in another way; the game itself stays the same.
func _test_color_marks() -> void:
	print("[smoke] colour blindness marks")
	_fresh_state()
	_check(not Settings.color_marks, "the marks should be off at first")
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_clear_level()
	var generator: Node = _game.get_node("LevelGenerator")
	var spot := Vector2(300.0, _game.get_player().position.y - 400.0)
	var patterns: Dictionary = {}
	var platforms: Array[Node2D] = []
	for kind: int in PlatformScript.Kind.values():
		var platform: Node2D = generator.call("_spawn_platform", kind,
				spot - Vector2(0.0, 80.0 * kind), 0.0)
		platforms.append(platform)
		var lines: Array[PackedVector2Array] = platform.call("mark_lines")
		var shape: Array[int] = []
		for line in lines:
			shape.append(line.size())
			for point in line:
				_check(absf(point.x) <= platform.half_width, "a mark is wider than its platform")
		patterns[kind] = shape
	var kinds := PlatformScript.Kind
	_check(patterns[kinds.ROCK] == patterns[kinds.LILY_PAD], "both safe kinds share a mark")
	for pair: Array in [[kinds.ROCK, kinds.LOG], [kinds.ROCK, kinds.CRUMBLING],
			[kinds.ROCK, kinds.WET_ROCK], [kinds.LOG, kinds.CRUMBLING],
			[kinds.LOG, kinds.WET_ROCK], [kinds.CRUMBLING, kinds.WET_ROCK]]:
		_check(patterns[pair[0]] != patterns[pair[1]], "kinds %s have the same mark" % [pair])

	var pickup: Node2D = PickupScript.new()
	add_child(pickup)
	pickup.setup(PickupScript.Kind.GOLD_SCALE, Vector2.ZERO)
	var ring: Node2D = pickup.get("_ring")
	_check(not ring.visible and not platforms[0].get("_marks"), "marks while off")
	Settings.set_value(&"color_marks", true)
	_check(ring.is_visible_in_tree() and platforms[0].get("_marks"), "the marks should show at once")
	Settings.load_data()
	_check(Settings.color_marks, "the marks were not saved")
	await _frames(3)
	# A broken slab must not keep its line.
	var slab: Node2D = platforms[kinds.CRUMBLING]
	slab.call("on_bounced", null)
	await _frames(2)
	_check(not slab.active, "the slab should be broken")
	Settings.set_value(&"color_marks", false)
	_check(not ring.visible and not platforms[0].get("_marks"), "the marks should go at once")
	pickup.queue_free()
	await _end_game()
	_fresh_state()


# --- Landing line -------------------------------------------------------------------

## Off at first, saved, and exactly where the landing test looks.
func _test_landing_line() -> void:
	print("[smoke] landing line")
	_fresh_state()
	_check(not Settings.landing_line, "the landing line should be off at first")
	_start_game(load(GAME_SCENE))
	await _frames(2)
	var player: Node2D = _game.get_player()
	var line: Node2D = player.get_node("LandingLine")
	_check(not line.visible, "the line should be hidden when off")
	Settings.set_value(&"landing_line", true)
	_check(line.visible, "the line should show at once")
	Settings.load_data()
	_check(Settings.landing_line, "the setting was not saved")

	var half: float = PlayerScript.LANDING_HALF_WIDTH
	var bar: Rect2 = player.landing_line_rect()
	_check(bar.position.x == -half and bar.end.x == half and bar.get_center().y == 0.0,
			"the line is not as wide as the landing test: %s" % bar)
	for id: StringName in Species.shop_ids():
		player.get_node("Art").call("set_variant", id)
		for stage in Config.EVOLUTION_HEIGHTS.size():
			player.set_evolution(stage, 1.0)
			player.call("_process", 0.1)
			_check(line.global_position.is_equal_approx(
					player.global_position + Vector2(0.0, PlayerScript.FEET_OFFSET))
					and line.global_rotation == 0.0 and line.global_scale == Vector2.ONE
					and player.landing_line_rect() == bar, "the line moved for %s" % id)

	for inside in [true, false]:
		_clear_level()
		player.position.x = Config.WORLD_WIDTH * 0.5
		player.velocity = Vector2(0.0, 100.0)
		var platform: Node2D = _game.get_node("LevelGenerator").call("_spawn_platform",
				PlatformScript.Kind.ROCK, Vector2(0.0, player.feet_y() + 20.0), 0.0)
		var side: float = platform.half_width + half + (-1.0 if inside else 1.0)
		platform.position.x = player.position.x + side
		var top: float = platform.top_y()
		var settled := func() -> bool: return player.velocity.y < 0.0 or player.feet_y() > top + 40.0
		if not await _wait_until(settled, "the koi to reach the edge"):
			return
		_check((player.velocity.y < 0.0) == inside, "the edge of the line, inside: %s" % inside)

	_drop_koi()
	if not await _wait_until(func() -> bool: return _game.run_over, "the run to end"):
		return
	_check(not line.visible, "the line should go after the fall")
	await _end_game()
	_fresh_state()


func _test_fish_in_run() -> void:
	print("[smoke] swimming as the equipped fish")
	_fresh_state()
	GameState.total_scales = Species.price_of(&"salmon")
	_check(Progress.buy(&"salmon") and Progress.equip(&"salmon"), "could not get the salmon")
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_check(_game.get_player().get_node("Art").get("_variant") == &"salmon",
			"the player should be the salmon")
	_check(GameState.stage_name() == "Salmon" and GameState.stage_name(1) == "Golden Salmon",
			"stage names should follow the fish")
	var hud: Node = _game.get_node("HUD")
	GameState.set_height(float(Config.EVOLUTION_HEIGHTS[1]))
	var line: Label = hud.get_node("%Line")
	_check(line.visible and line.text == "Now a Golden Salmon!",
			"the news line should name the salmon stage: " + line.text)
	Progress.add_leaderboard_entry("FIN", 400, 3)
	Progress.load_data()
	_check(str(Progress.leaderboard()[0]["fish"]) == "salmon", "the board should remember the fish")
	await _end_game()
	_fresh_state()


# --- HUD ----------------------------------------------------------------------------

func _test_hud() -> void:
	print("[smoke] HUD news line")
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)
	Settings.set_value(&"high_contrast", true)
	GameState.start_run()
	var packed: PackedScene = load(HUD_SCENE)
	var hud: CanvasLayer = packed.instantiate()
	add_child(hud)
	await _frames(3)
	var pause_button: Control = hud.get_node("%PauseButton")
	var stats: Control = hud.get_node("%Stats")
	var line: Label = hud.get_node("%Line")
	_check(pause_button.size.x >= MIN_TARGET and pause_button.size.y >= MIN_TARGET,
			"the pause button is only %s" % pause_button.size)
	_check(not line.visible, "no news at the start")

	# The newest news replaces the older one.
	hud.call("show_biome", "Salmon River")
	GameState.set_height(float(Config.EVOLUTION_HEIGHTS[1]))
	_check(_hud_count(hud, &"evolution") == 1 and _hud_count(hud, &"biome Salmon River") == 0,
			"newer news should replace older news")
	# A hint replaces news at once, but is not cut: only the newest news waits.
	hud.call("show_hint", &"first", "First hint")
	hud.call("show_hint", &"first", "First hint")
	_check(line.text == "First hint", "the hint should replace the news")
	hud.call("show_biome", "Salmon River")
	hud.call("show_biome", "Waterfall Gorge")
	_check(line.text == "First hint", "a hint must not be cut")
	_check(_hud_count(hud, &"biome Salmon River") == 0
			and _hud_count(hud, &"biome Waterfall Gorge") == 1, "only the newest news should wait")
	if not await _wait_until(func() -> bool: return line.text == "Waterfall Gorge",
			"the waiting news after the hint"):
		return
	if not await _wait_until(func() -> bool: return not line.visible, "the news line to go"):
		return
	_check((hud.get("_current") as Dictionary).is_empty(), "the line should be empty")

	# Every text stays short: two lines at most, left, clear of the pause
	# button and the middle of the screen.
	var texts: Array[String] = [String(load(GAME_SCRIPT).SLIPPERY_HINT)]
	for biome_name: String in Biomes.NAMES:
		texts.append(biome_name)
	for id: StringName in Species.shop_ids():
		for stage in range(1, Config.EVOLUTION_HEIGHTS.size()):
			var became: String = Species.stage_name(id, stage)
			texts.append("Now %s %s!" % [Species.article_for(became), became])
	for text in texts:
		hud.call("_show", {"id": &"fit", "text": text, "time": 5.0, "hint": false})
		await _frames(2)
		var rect: Rect2 = line.get_global_rect()
		_check(line.get_line_count() <= 2, "more than two lines: " + text)
		_check(rect.size.x <= SCREEN_SIZE.x * 0.5 + 0.5 and rect.end.x < pause_button.global_position.x,
				"the news line is too wide: " + text)
		_check(rect.position.y >= stats.get_global_rect().end.y and rect.end.y < SCREEN_SIZE.y * 0.4,
				"the news line is not under the stats: %s %s" % [text, rect])
		if _failed:
			break
	hud.queue_free()
	await _frames(2)
	_fresh_state()


## How often a message id is on screen or waiting.
func _hud_count(hud: Node, id: StringName) -> int:
	var count := 0
	for message: Dictionary in [hud.get("_current"), hud.get("_next")]:
		if message.get("id", &"") == id:
			count += 1
	return count


# --- Golden scales ------------------------------------------------------------------

## Collecting adds the pickup's value to the balance, the run and the total.
func _test_scale_values() -> void:
	print("[smoke] scale values")
	_fresh_state()
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_clear_level()
	var player: Node2D = _game.get_player()
	var generator: Node = _game.get_node("LevelGenerator")
	var ordinary: int = Config.SCALE_VALUES.back()
	var expected := 0
	for look: int in [PickupScript.Look.PLAIN, PickupScript.Look.TRIPLE, PickupScript.Look.SHINING]:
		var value: int = ordinary * _look_factor(look)
		var pickup: Node2D = generator.call("_spawn_pickup", PickupScript.Kind.GOLD_SCALE,
				player.position, value, look)
		if not await _wait_until(func() -> bool: return not pickup.active, "the scale to be taken"):
			return
		expected += value
		var run: Dictionary = Progress.get("_run")
		_check(GameState.scales == expected and GameState.total_scales == expected,
				"a scale of %d was not counted once: %d" % [value, GameState.scales])
		_check(int(run.get(&"scale", 0)) == expected, "the run counter should count value")
		_check(Progress.balance() == expected + Progress.achievement_bonus(),
				"the balance should count value once")
	await _end_game()
	_fresh_state()


## How many ordinary scales of its place a look is worth.
func _look_factor(look: int) -> int:
	if look == PickupScript.Look.SHINING:
		return Config.SHINING_FACTOR
	return Config.TRIPLE_FACTOR if look == PickupScript.Look.TRIPLE else 1


## Climbs generated levels: values follow the place, triple and shining scales
## are rare and never near the start, shining ones are in reach of a platform
## below; pooled nodes reset.
func _test_scale_generator() -> void:
	print("[smoke] generated scales")
	_check(Config.SCALE_VALUES.size() == Biomes.NAMES.size(), "one scale value per place")
	for i in range(1, Config.SCALE_VALUES.size()):
		_check(Config.SCALE_VALUES[i] >= Config.SCALE_VALUES[i - 1], "scale values must not fall")
	var climb_m: float = Biomes.START_HEIGHTS.back() + 300.0
	for level_seed in [1, 2, 3]:
		var platforms := Node2D.new()
		var pickups := Node2D.new()
		var generator: Node = LevelGenerator.new()
		add_child(platforms)
		add_child(pickups)
		add_child(generator)
		generator.setup(platforms, pickups)
		generator.set_seed(level_seed)
		generator.reset(Vector2(Config.WORLD_WIDTH * 0.5, 0.0))
		var seen: Dictionary = {}
		var shining := 0
		var triples: Array[float] = []
		var climbed := 0.0
		while climbed <= climb_m * Config.PIXELS_PER_METER and not _failed:
			generator.update(-climbed - 640.0, -climbed + 640.0, climbed / Config.PIXELS_PER_METER)
			for pickup in generator.pickups:
				if pickup.kind != PickupScript.Kind.GOLD_SCALE or seen.has(pickup.position):
					continue
				seen[pickup.position] = true
				var height_m: float = maxf(0.0, -pickup.position.y) / Config.PIXELS_PER_METER
				var wanted: int = Config.SCALE_VALUES[Biomes.biome_at(height_m)]
				wanted *= _look_factor(pickup.look)
				if pickup.look == PickupScript.Look.TRIPLE:
					triples.append(height_m)
					_check(height_m >= LevelGenerator.TRIPLE_MIN_HEIGHT,
							"a triple scale at only %d m" % int(height_m))
				if pickup.shining:
					shining += 1
					_check(height_m >= LevelGenerator.SHINING_MIN_HEIGHT,
							"a shining scale at only %d m" % int(height_m))
					_check(_has_perch(generator, pickup), "a shining scale out of reach at %d m" % int(height_m))
				_check(pickup.value == wanted,
						"a scale at %d m is worth %d, not %d" % [int(height_m), pickup.value, wanted])
			climbed += 640.0
		var least: int = int(climb_m / (LevelGenerator.SHINING_GAP.y * 2.0))
		_check(shining >= least, "only %d shining scales in %d m" % [shining, int(climb_m)])
		triples.sort()
		_check(triples.size() >= int(climb_m / (LevelGenerator.TRIPLE_GAP.y * 2.0)),
				"only %d triple scales in %d m" % [triples.size(), int(climb_m)])
		for i in range(1, triples.size()):
			# A metre of slack: a scale floats at a random height above its platform.
			_check(triples[i] - triples[i - 1] >= LevelGenerator.TRIPLE_GAP.x - 1.0,
					"two triple scales only %d m apart" % int(triples[i] - triples[i - 1]))

		var pooled: Node2D = generator.call("_spawn_pickup", PickupScript.Kind.GOLD_SCALE,
				Vector2.ZERO, Config.SCALE_VALUES.back(), PickupScript.Look.SHINING)
		pooled.collect()
		pooled.deactivate()
		pooled.setup(PickupScript.Kind.GOLD_SCALE, Vector2.ZERO)
		_check(pooled.value == 1 and pooled.look == PickupScript.Look.PLAIN and pooled.active and pooled.visible
				and pooled.scale == Vector2.ONE and pooled.modulate == Color.WHITE,
				"a pooled pickup was not reset")
		generator.queue_free()
		platforms.queue_free()
		pickups.queue_free()
		await _frames(2)


## A still, dry platform below the pickup from whose jump it can be reached.
func _has_perch(generator: Node, pickup: Node2D) -> bool:
	var jump_time: float = Config.JUMP_VELOCITY / Config.GRAVITY
	var apex: float = Config.JUMP_VELOCITY * jump_time * 0.5
	for platform in generator.platforms:
		if platform.kind != PlatformScript.Kind.ROCK and platform.kind != PlatformScript.Kind.LILY_PAD:
			continue
		var rise: float = platform.top_y() - pickup.position.y
		var side: float = absf(platform.position.x - pickup.position.x)
		side = minf(side, Config.WORLD_WIDTH - side)
		if rise > 0.0 and rise <= apex + PlayerScript.FEET_OFFSET + pickup.radius \
				and side <= platform.half_width + Config.MOVE_SPEED * jump_time:
			return true
	return false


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
	var height_before: int = GameState.height_m
	player.input_enabled = false
	player.position.y = camera.position.y + view_h * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)
	await _physics_frames(10)
	_check(_game.run_over, "falling below the screen should end the run")
	await _physics_frames(90)
	var game_over: CanvasLayer = _game.get_node("GameOver")
	_check(game_over.visible, "the game over screen should be visible")
	_check(GameState.best_height_m >= height_before, "the record should be saved at game over")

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
	_check(Steering.tilt_to_axis(0.0) == 0.0, "no tilt should not steer")
	_check(Steering.tilt_to_axis(0.1) == 0.0 and Steering.tilt_to_axis(-0.1) == 0.0,
			"tilt inside the dead zone should not steer")
	_check(Steering.tilt_to_axis(1.0) > 0.0, "tilting right should steer right")
	_check(Steering.tilt_to_axis(-1.0) < 0.0, "tilting left should steer left")
	var edge: float = Steering.tilt_to_axis(0.17)
	_check(edge > 0.0 and edge < 0.02, "the axis should not jump at the dead zone edge")
	_check(Steering.tilt_to_axis(20.0) == 1.0 and Steering.tilt_to_axis(-20.0) == -1.0,
			"the tilt axis should be clamped to -1 .. 1")
	var previous: float = -1.0
	for i in range(-100, 101):
		var axis: float = Steering.tilt_to_axis(float(i) * 0.1)
		_check(axis >= previous, "the tilt axis should be monotonic")
		previous = axis

	_check(PlayerScript.tilt_to_axis(1.0) == Steering.tilt_to_axis(1.0), "player and steering disagree")
	var low: float = Steering.tilt_to_axis(1.0, 0.5)
	var normal: float = Steering.tilt_to_axis(1.0, 1.0)
	var high: float = Steering.tilt_to_axis(1.0, 2.0)
	_check(low > 0.0 and normal > low and high > normal, "sensitivity should scale the tilt axis")
	_check(Steering.tilt_to_axis(20.0, 2.0) == 1.0, "the axis should stay clamped")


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


# --- Control modes ---------------------------------------------------------------

func _test_control_modes() -> void:
	print("[smoke] control modes")
	_fresh_state()
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_release_keys()
	_clear_level()
	var player: Node2D = _game.get_player()
	var buttons: CanvasLayer = player.get_node("Steering").get_child(0)
	var middle: float = Config.WORLD_WIDTH * 0.5

	for mode: int in Settings.ControlMode.values():
		Settings.set_value(&"control_mode", mode)
		var mode_name: String = Settings.ControlMode.keys()[mode]
		var is_buttons: bool = mode == Settings.ControlMode.BUTTONS
		await _frames(2)
		_check(buttons.visible == is_buttons, mode_name + ": wrong visibility of the arrow buttons")

		# Keys work in every mode.
		_centre_koi()
		Input.action_press("move_right")
		await _hold_koi(20)
		_release_keys()
		_check(player.position.x > middle + 30.0, mode_name + ": the keys should steer")

		var dx: float = await _finger_move(_screen_pos(middle + 250.0))
		# Tilt counts too: without a tilt sensor, as here, dragging must steer.
		if mode != Settings.ControlMode.BUTTONS:
			_check(dx > 30.0, mode_name + ": a finger should steer")
		else:
			_check(absf(dx) < 0.5, mode_name + ": a finger should not steer")
		if is_buttons:
			var right: float = await _finger_move(buttons.call("button_rect", 1).get_center())
			var left: float = await _finger_move(buttons.call("button_rect", -1).get_center())
			_check(right > 30.0 and left < -30.0, "the arrow buttons should steer")
		if _failed:
			return
	Settings.set_value(&"control_mode", Settings.ControlMode.AUTO)
	await _end_game()


func _centre_koi() -> void:
	var player: Node2D = _game.get_player()
	player.position.x = Config.WORLD_WIDTH * 0.5
	player.velocity = Vector2.ZERO


## Holds a finger at a screen position; returns how far the koi moved.
func _finger_move(at: Vector2) -> float:
	var player: Node2D = _game.get_player()
	_centre_koi()
	_push_touch(0, at, true)
	await _hold_koi(20)
	var moved: float = player.position.x - Config.WORLD_WIDTH * 0.5
	_push_touch(0, at, false)
	await _hold_koi(10)
	return moved


# --- Game speed and leaving a run --------------------------------------------------

func _test_game_speed_and_abandon() -> void:
	print("[smoke] game speed and leaving a run")
	_fresh_state()
	Settings.set_value(&"game_speed", 0.6)
	_check(is_equal_approx(Engine.time_scale, 1.0), "game speed must not apply outside a run")
	_start_game(load(GAME_SCENE))
	await _physics_frames(3)
	_check(is_equal_approx(Engine.time_scale, 0.6), "game speed 0.6 should apply during a run")
	Settings.set_value(&"game_speed", 0.8)
	_check(is_equal_approx(Engine.time_scale, 0.8), "a new game speed should apply at once")
	GameState.add_scales(3)
	GameState.set_height(12.0)
	await _end_game()
	_check(is_equal_approx(Engine.time_scale, 1.0), "leaving a run should restore normal speed")

	# The run was abandoned: scales and height are on disk, no leaderboard entry.
	GameState.total_scales = 0
	GameState.best_height_m = 0
	GameState.load_data()
	_check(GameState.total_scales == 3, "an abandoned run should keep its scales")
	_check(GameState.best_height_m == 12 and Progress.leaderboard().is_empty(),
			"an abandoned run keeps its height without a leaderboard entry")

	_start_game(load(GAME_SCENE))
	await _physics_frames(3)
	_drop_koi()
	if not await _wait_until(func() -> bool: return _game.run_over, "the run to end"):
		return
	_check(is_equal_approx(Engine.time_scale, 1.0), "game over should restore normal speed")
	var game_over: CanvasLayer = _game.get_node("GameOver")
	if not await _wait_until(func() -> bool: return game_over.visible, "the game over panel"):
		return
	await _end_game()
	_fresh_state()


# --- Best-height line and biomes ---------------------------------------------------

func _test_marker_and_biomes() -> void:
	print("[smoke] best marker and biomes")
	_fresh_state()
	_start_game(load(GAME_SCENE))
	_check(_game.get_node_or_null("World/BestMarker") == null, "no marker without a record")
	await _end_game()

	_fresh_state()
	GameState.best_height_m = 100
	_start_game(load(GAME_SCENE))
	var marker: Node2D = _game.get_node_or_null("World/BestMarker")
	_check(marker != null, "the best-height marker is missing")
	if _failed:
		return
	var start: Vector2 = _game.start_position
	_check(is_equal_approx(marker.position.y, start.y - 100.0 * Config.PIXELS_PER_METER),
			"the marker is not at the record height")

	var background: Node = _game.get_node("Background")
	var moods: Array[int] = []
	background.connect(&"mood_changed", func(biome: int, _blend: float) -> void: moods.append(biome))
	var generator: Node = _game.get_node("LevelGenerator")
	var hud: Node = _game.get_node("HUD")
	for biome in range(1, Biomes.NAMES.size()):
		var metres: float = Biomes.START_HEIGHTS[biome] + 5.0
		_teleport(metres)
		if not await _wait_until(func() -> bool: return GameState.height_m >= int(metres),
				"the height to follow"):
			return
		await _physics_frames(1)
		_check(_hud_count(hud, StringName("biome " + Biomes.NAMES[biome])) == 1,
				Biomes.NAMES[biome] + " was not announced")
		if not await _wait_until(func() -> bool: return not moods.is_empty() and moods.back() == biome,
				"the background to reach " + Biomes.NAMES[biome]):
			return
		_check(GameState.height_m >= int(Biomes.START_HEIGHTS[biome]), "the height did not follow")
		var start_y: float = generator.get("_start_y")
		for platform in generator.platforms:
			var height_m: float = maxf(0.0, start_y - platform.position.y) / Config.PIXELS_PER_METER
			_check(platform.get("_skin") == Biomes.skin_for(Biomes.biome_at(height_m)),
					"a platform at %d m has the wrong skin" % int(height_m))
		if _failed:
			return
	_check(Progress.is_unlocked(&"beat_best"), "passing the record should be reported")
	await _end_game()
	_test_platform_art()
	_fresh_state()


## Every kind has a picture in every skin, with and without high contrast.
func _test_platform_art() -> void:
	var packed: PackedScene = load(PLATFORM_SCENE)
	var platform: Node2D = packed.instantiate()
	add_child(platform)
	for contrast in [false, true]:
		Settings.set_value(&"high_contrast", contrast)
		for biome in Biomes.NAMES.size():
			var skin: String = PlatformScript.SKIN_NAMES[Biomes.skin_for(biome)]
			for kind: int in PlatformScript.Kind.values():
				platform.call("setup", kind, Vector2.ZERO, 0.0, biome)
				var texture: Texture2D = platform.get("_texture")
				_check(texture != null and texture.resource_path.get_file().begins_with(skin + "_")
						and texture.resource_path.ends_with("_hc.webp") == contrast,
						"wrong platform picture for %s in biome %d" % [PlatformScript.KIND_NAMES[kind], biome])
	platform.queue_free()


# --- Wet rock hint ------------------------------------------------------------------

func _test_slippery_hint() -> void:
	print("[smoke] wet rock hint")
	_fresh_state()
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_clear_level()
	var hud: Node = _game.get_node("HUD")
	if not await _land_on(PlatformScript.Kind.WET_ROCK):
		return
	_check(_game.get_player().is_slipping(), "a wet rock should make the koi slip")
	_check(_hud_count(hud, &"slippery") == 1, "the first wet rock should show the hint")
	_check(Progress.has_seen_hint(&"slippery"), "the hint should be remembered")

	hud.call("_show", {})
	if not await _land_on(PlatformScript.Kind.WET_ROCK):
		return
	_check(_hud_count(hud, &"slippery") == 0, "the hint was shown twice")
	await _end_game()

	# Also not in a later run, after loading the save again.
	Progress.load_data()
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_clear_level()
	if not await _land_on(PlatformScript.Kind.WET_ROCK):
		return
	_check(_hud_count(_game.get_node("HUD"), &"slippery") == 0, "the hint came back in a new run")
	await _end_game()


## Puts a platform under the falling koi and waits for the bounce.
func _land_on(kind: int) -> bool:
	var player: Node2D = _game.get_player()
	var generator: Node = _game.get_node("LevelGenerator")
	_clear_level()
	generator.call("_spawn_platform", kind, Vector2(player.position.x, player.feet_y() + 40.0), 0.0)
	player.velocity = Vector2(0.0, 100.0)
	return await _wait_until(func() -> bool: return player.velocity.y < -500.0, "the koi to land")


# --- Game over and name entry --------------------------------------------------------

func _test_game_over_entry() -> void:
	print("[smoke] name entry")
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)

	# A qualifying height asks for initials first.
	if not await _lose_run(80, 2):
		return
	var game_over: CanvasLayer = _game.get_node("GameOver")
	var entry: Node = game_over.get_node("%EntryHolder").get_node_or_null("NameEntry")
	var buttons: Control = game_over.get_node("%Buttons")
	_check(entry != null, "a qualifying height should ask for a name")
	if _failed:
		return
	_check(not buttons.visible, "the buttons should be hidden during name entry")
	await _frames(3)
	_check_panel_fits(game_over.get_node("Root/Center/Panel"), "name entry at text size 1.3")
	var height: int = GameState.height_m
	var ok_button: Button = entry.get("ok_button")
	var shown_at: int = entry.get("_shown_at")
	if Time.get_ticks_msec() - shown_at < 300:
		ok_button.pressed.emit()
		_check(Progress.leaderboard().is_empty(), "an early press should be ignored")
	if not await _wait_until(func() -> bool: return Time.get_ticks_msec() - shown_at >= 500,
			"the name entry to arm"):
		return
	ok_button.pressed.emit()
	_check(Progress.leaderboard().size() == 1, "OK should add exactly one entry")
	_check(int(Progress.leaderboard()[0]["height_m"]) == height, "the entry has the wrong height")
	_check(buttons.visible, "the buttons should appear after the name")
	await _frames(3)
	_check(get_viewport().gui_get_focus_owner() == game_over.get_node("%RestartButton"),
			"Try Again should have the focus")
	_check_panel_fits(game_over.get_node("Root/Center/Panel"), "game over at text size 1.3")
	await _end_game()
	_check(Progress.leaderboard().size() == 1, "leaving afterwards must not add a second entry")

	# A height of 0 is not asked for a name.
	_fresh_state()
	if not await _lose_run(0, 0):
		return
	game_over = _game.get_node("GameOver")
	_check(GameState.height_m == 0, "the run should have climbed nothing")
	_check(game_over.get_node("%EntryHolder").get_node_or_null("NameEntry") == null,
			"a height of 0 must not ask for a name")
	_check(game_over.get_node("%Buttons").visible, "the buttons should show at once")
	_check(game_over.get_node("%Achievements").visible
			== (game_over.get_node("%Unlocked").get_child_count() > 0),
			"the achievement section should only show with achievements")
	_check(get_viewport().gui_get_focus_owner() == game_over.get_node("%RestartButton"),
			"Try Again should have the focus")
	await _end_game()

	# Leaving during name entry still saves the result.
	_fresh_state()
	if not await _lose_run(70, 1):
		return
	_check(Progress.leaderboard().is_empty(), "nothing should be saved before the name")
	height = GameState.height_m
	await _end_game()
	Progress.load_data()
	_check(Progress.leaderboard().size() == 1 and int(Progress.leaderboard()[0]["height_m"]) == height,
			"a result was lost when leaving during name entry")
	_fresh_state()


## Plays a run that ends with this height and scales, up to the game over panel.
func _lose_run(height_m: int, scales: int) -> bool:
	_start_game(load(GAME_SCENE))
	var generator: Node = _game.get_node("LevelGenerator")
	for pickup in generator.pickups:
		pickup.deactivate()
	GameState.set_height(float(height_m))
	if scales > 0:
		GameState.add_scales(scales)
	_drop_koi()
	var game_over: CanvasLayer = _game.get_node("GameOver")
	return await _wait_until(func() -> bool: return game_over.visible, "the game over panel")


## Moves the koi below the screen, so the next step ends the run.
func _drop_koi() -> void:
	var player: Node2D = _game.get_player()
	var camera: Camera2D = _game.get_node("Camera2D")
	player.input_enabled = false
	player.position.y = camera.position.y + get_viewport().get_visible_rect().size.y * 0.5 + 300.0
	player.velocity = Vector2(0.0, 600.0)


# --- Game over with prizes ----------------------------------------------------------

func _test_game_over_prizes() -> void:
	print("[smoke] game over with prizes")
	for high in [false, true]:
		_fresh_state()
		Settings.set_value(&"text_scale", 1.3)
		# A full board, so that the table is as tall as it gets.
		for i in Progress.BOARD_SIZE:
			Progress.add_leaderboard_entry("ABC", i + 1, 0)
		# Just the river achievement, or all the places at once.
		var metres: float = Biomes.START_HEIGHTS.back() if high else Biomes.START_HEIGHTS[1]
		if not await _lose_run(int(metres), 0):
			return
		var game_over: CanvasLayer = _game.get_node("GameOver")
		var panel: Node = game_over.get_node("Root/Center/Panel")
		await _frames(3)
		_check_panel_fits(panel, "name entry with prizes")
		var entry: Node = game_over.get_node("%EntryHolder").get_node("NameEntry")
		var shown_at: int = entry.get("_shown_at")
		if not await _wait_until(func() -> bool: return Time.get_ticks_msec() - shown_at >= 500,
				"the name entry to arm"):
			return
		(entry.get("ok_button") as Button).pressed.emit()
		await _frames(3)
		var box: Node = game_over.get_node("%Unlocked")
		_check((game_over.get_node("%Achievements") as Control).visible and box.get_child_count() >= 1,
				"the achievements should be listed")
		var amounts: Array[Node] = box.find_children("Amount", "Label", true, false)
		_check(amounts.size() == box.get_child_count() and (amounts[0] as Label).text.begins_with("+"),
				"every achievement should show its prize")
		_check_results_fit(game_over, "game over with prizes at text size 1.3")
		await _end_game()
	_fresh_state()


# --- Many achievements at once ---------------------------------------------------

## A first run can unlock many at once: nothing about them during the run, and
## a results screen that lists all of them, scrolls and still fits.
func _test_many_achievements() -> void:
	print("[smoke] many achievements at once")
	const COUNT := 10
	for qualifies in [true, false]:
		_fresh_state()
		Settings.set_value(&"text_scale", 1.3)
		# The longest fish name, for the longest title of the panel.
		GameState.total_scales = Species.price_of(&"swordfish")
		_check(Progress.buy(&"swordfish") and Progress.equip(&"swordfish"), "could not get the fish")
		for i in Progress.BOARD_SIZE:
			Progress.add_leaderboard_entry("ABC", 9000 + i, 4)
		_start_game(load(GAME_SCENE))
		await _frames(2)
		_clear_level()
		var hud: Node = _game.get_node("HUD")
		var ids: Array[StringName] = []
		var on_unlocked := func(id: StringName) -> void: ids.append(id)
		Progress.achievement_unlocked.connect(on_unlocked)
		for achievement in Progress.all_achievements():
			if ids.size() == COUNT or Progress.is_unlocked(achievement["id"]):
				continue
			Progress.call("_unlock", achievement["id"])
		await _frames(3)
		_check_quiet_hud(hud, ids)

		GameState.set_height(9999.0 if qualifies else 10.0)
		_drop_koi()
		var game_over: CanvasLayer = _game.get_node("GameOver")
		if not await _wait_until(func() -> bool: return game_over.visible, "the game over panel"):
			return
		var section: Control = game_over.get_node("%Achievements")
		var entry: Node = game_over.get_node("%EntryHolder").get_node_or_null("NameEntry")
		_check((entry != null) == qualifies, "wrong name entry for the height")
		if entry != null:
			_check(not section.visible, "achievements must wait for the initials")
			var shown_at: int = entry.get("_shown_at")
			if not await _wait_until(func() -> bool: return Time.get_ticks_msec() - shown_at >= 500,
					"the name entry to arm"):
				return
			(entry.get("ok_button") as Button).pressed.emit()
		await _frames(4)
		Progress.achievement_unlocked.disconnect(on_unlocked)

		var box: Control = game_over.get_node("%Unlocked")
		_check(section.visible and box.get_child_count() == ids.size(),
				"expected %d rows, got %d" % [ids.size(), box.get_child_count()])
		var titles: Array[String] = []
		for row: Node in box.get_children():
			titles.append((row.get_node("Title") as Label).text)
			_check((row as Control).mouse_filter == Control.MOUSE_FILTER_PASS,
					"a row would block the drag that scrolls")
		var total := 0
		for achievement in Progress.all_achievements():
			if ids.has(achievement["id"]):
				total += int(achievement["reward"])
				_check(titles.has(str(achievement["title"])), "missing: " + str(achievement["title"]))
		var sum: Label = section.find_child("Total", true, false).find_child("Amount", true, false)
		_check(sum != null and sum.text == "+%d" % total, "the total is wrong")

		var scroll: ScrollContainer = game_over.get_node("%AchievementsScroll")
		_check(box.size.y > scroll.size.y + 1.0, "ten rows should scroll")
		_check(scroll.get_v_scroll_bar().visible, "the scrollbar should show")
		var first_row: Control = box.get_child(0)
		_check(scroll.size.y >= first_row.size.y, "not even one row is in view")
		scroll.scroll_vertical = int(box.size.y)
		await _frames(2)
		var last: Control = box.get_child(box.get_child_count() - 1)
		_check(last.get_global_rect().end.y <= scroll.get_global_rect().end.y + 1.0,
				"the last row cannot be reached")
		_check_results_fit(game_over, "game over with many achievements at text size 1.3")
		await _end_game()
	_fresh_state()


## No HUD label mentions an achievement during a run.
func _check_quiet_hud(hud: Node, ids: Array[StringName]) -> void:
	var titles: Array[String] = []
	for achievement in Progress.all_achievements():
		if ids.has(achievement["id"]):
			titles.append(str(achievement["title"]))
	for node: Node in hud.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree():
			continue
		_check(not label.text.contains("chievement"), "the HUD shows: " + label.text)
		for title in titles:
			_check(not label.text.contains(title), "the HUD names an achievement: " + label.text)


## The panel fits, and Try Again is on screen without scrolling.
func _check_results_fit(game_over: Node, what: String) -> void:
	_check_panel_fits(game_over.get_node("Root/Center/Panel"), what)
	var button: Control = game_over.get_node("%RestartButton")
	var rect: Rect2 = button.get_global_rect()
	_check(button.is_visible_in_tree() and rect.position.y >= 0.0 and rect.end.y <= SCREEN_SIZE.y,
			what + ": Try Again is off screen %s" % rect)


# --- Break reminder on screen -----------------------------------------------------------

func _test_break_reminder() -> void:
	print("[smoke] break reminder")
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)
	Settings.set_value(&"high_contrast", true)
	var wait: float = BreakReminder.SHOW_DELAY + 0.5
	GameState.break_clock.played = BreakClock.REMIND_SEC + 30.0
	if not await _lose_run(80, 2):
		return
	var game_over: CanvasLayer = _game.get_node("GameOver")
	var reminder: BreakReminder = game_over.get_node("BreakReminder")
	await get_tree().create_timer(wait).timeout
	_check(not reminder.is_open(), "the reminder must not cover the initials entry")
	var entry: Node = game_over.get_node("%EntryHolder").get_node("NameEntry")
	var shown_at: int = entry.get("_shown_at")
	if not await _wait_until(func() -> bool: return Time.get_ticks_msec() - shown_at >= 500,
			"the name entry to arm"):
		return
	(entry.get("ok_button") as Button).pressed.emit()
	_check(not reminder.is_open(), "the reminder should wait a moment")
	if not await _wait_until(func() -> bool: return reminder.is_open(), "the break reminder"):
		return
	var keep: Button = reminder.find_child("KeepButton", true, false)
	keep.pressed.emit()
	_check(reminder.is_open(), "a tap right away must not dismiss it")
	await _frames(3)
	_check(get_viewport().gui_get_focus_owner() == keep, "Keep playing should have the focus")
	_check_panel_fits(reminder.find_child("Panel", true, false), "break reminder")
	if not await _wait_until(reminder.is_armed, "the reminder to arm"):
		return
	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(not reminder.is_open() and game_over.visible, "back should only close the reminder")
	_check(get_viewport().gui_get_focus_owner() == game_over.get_node("%RestartButton"),
			"Try Again should have the focus again")
	reminder.offer()
	await get_tree().create_timer(wait).timeout
	_check(not reminder.is_open(), "it should not come back right away")
	await _end_game()

	# Switched off.
	Settings.set_value(&"break_reminder", false)
	GameState.break_clock.next_due = 0.0
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await get_tree().create_timer(wait).timeout
	var in_menu: BreakReminder = menu.get_node("BreakReminder")
	_check(not in_menu.is_open(), "the reminder was switched off")
	menu.queue_free()
	await _frames(2)

	# In the menu; "Take a break" closes it.
	Settings.set_value(&"break_reminder", true)
	menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	in_menu = menu.get_node("BreakReminder")
	if not await _wait_until(func() -> bool: return in_menu.is_open() and in_menu.is_armed(),
			"the reminder in the menu"):
		return
	(in_menu.find_child("BreakButton", true, false) as Button).pressed.emit()
	await _frames(2)
	_check(not in_menu.is_open(), "Take a break should close it")
	menu.queue_free()
	await _frames(2)
	_fresh_state()


# --- Music and places -----------------------------------------------------------------

func _test_music_places() -> void:
	print("[smoke] music places")
	_fresh_state()
	var theme: AudioStream = load(AudioManager.MUSIC_PATH)
	for path: String in AudioManager.LAYER_PATHS:
		_check(ResourceLoader.exists(path), "missing music layer: " + path)
		if _failed:
			return
		var layer: AudioStream = load(path)
		_check(absf(layer.get_length() - theme.get_length()) < 0.001,
				path.get_file() + " is not as long as the theme")

	var last: int = AudioManager.PLACE_LAYERS.size() - 1
	AudioManager.set_place(-5)
	_check(AudioManager.get_place() == 0, "set_place(-5) should give the first place")
	AudioManager.set_place(99)
	AudioManager.set_place(99)
	_check(AudioManager.get_place() == last, "set_place(99) should give the last place")

	AudioManager.stop_music()
	AudioManager.set_place(0)
	AudioManager.set_place(last)
	_check_layers(last, "with the music stopped")

	# While playing, layers fade and never more than the allowed number sound.
	var from := 0
	for place in AudioManager.PLACE_LAYERS.size():
		if _layers_above_zero(AudioManager.PLACE_LAYERS[place]) == AudioManager.MAX_AUDIBLE_LAYERS:
			from = place
			break
	AudioManager.stop_music()
	AudioManager.set_place(from)
	AudioManager.play_music()
	AudioManager.set_place(last)
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while AudioManager.is_processing():
		var gains: Array = []
		for i in AudioManager.LAYER_PATHS.size():
			gains.append(AudioManager.get_layer_gain(i))
		_check(_layers_above_zero(gains) <= AudioManager.MAX_AUDIBLE_LAYERS,
				"too many layers at once: %s" % [gains])
		if _failed or Time.get_ticks_msec() > deadline:
			break
		await get_tree().process_frame
	_check_layers(last, "after the fade")

	AudioManager.stop_music()
	AudioManager.play_music()
	_check(AudioManager.get_place() == last, "stop and play should keep the place")
	_check_layers(last, "after stop and play")

	_start_game(load(GAME_SCENE))
	await _frames(2)
	_check(AudioManager.get_place() == 0, "a new run should start at the first place")
	await _end_game()
	_fresh_state()


func _layers_above_zero(gains: Array) -> int:
	var count := 0
	for gain: float in gains:
		if gain > 0.0:
			count += 1
	return count


func _check_layers(place: int, what: String) -> void:
	for i in AudioManager.LAYER_PATHS.size():
		_check(is_equal_approx(AudioManager.get_layer_gain(i), AudioManager.PLACE_LAYERS[place][i]),
				"layer %d is wrong %s" % [i, what])


# --- Settings from the pause menu ------------------------------------------------------

func _test_pause_settings() -> void:
	print("[smoke] settings from the pause menu")
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)
	_start_game(load(GAME_SCENE))
	await _frames(2)
	var pause_menu: CanvasLayer = _game.get_node("PauseMenu")
	pause_menu.call("open")
	await _frames(3)
	_check_panel_fits(pause_menu.get_node("Root/Center/Panel"), "pause menu at text size 1.3")
	var settings_button: Button = pause_menu.get_node("%SettingsButton")
	settings_button.pressed.emit()
	var screen: Node = pause_menu.get_node_or_null("SettingsScreen")
	_check(screen != null and screen.call("is_open"), "the pause menu should open the settings")
	if _failed:
		return
	await _frames(2)

	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(not screen.call("is_open"), "back should close the settings")
	_check(pause_menu.call("is_open") and get_tree().paused, "back should leave the game paused")
	_check(get_viewport().gui_get_focus_owner() == settings_button,
			"the focus should return to the Settings button")
	_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not pause_menu.call("is_open") and not get_tree().paused, "the next back should resume")
	await _end_game()
	_fresh_state()


# --- Moving the progress to another device ----------------------------------------

func _test_transfer() -> void:
	print("[smoke] exporting and importing the progress")
	_fresh_state()
	_check(Transfer.PROGRESS_PATH == Progress.SAVE_PATH
			and Transfer.PROGRESS_BYTES == Progress.MAX_FILE_BYTES, "transfer.gd disagrees")
	_own_everything()
	var full: String = _snapshot()
	var exported: String = GameState.export_text()
	var found: Dictionary = Transfer.parse_export(exported.to_utf8_buffer())
	_check(not exported.is_empty() and not found.has("error"), "the export should be readable")
	_check(not exported.contains("high_contrast") and not exported.contains("sound_on"),
			"settings stay on the device")

	# Onto another device: a little progress there, its own settings.
	_fresh_state()
	Settings.set_value(&"high_contrast", true)
	GameState.best_height_m = 77
	GameState.total_scales = 12
	Progress.add_leaderboard_entry("OLD", 77, 1)
	GameState.save_data()
	var small: String = _snapshot()
	var small_file: String = FileAccess.get_file_as_string(Progress.SAVE_PATH)
	_check(not GameState.can_undo_import(), "nothing to undo yet")

	# Not during a run; exporting is fine.
	Progress.begin_run()
	_check(not GameState.import_progress(found) and _snapshot() == small, "no import during a run")
	_check(not GameState.export_text().is_empty(), "export during a run")
	Progress.set("_run_active", false)

	var announced: Array[StringName] = []
	var on_unlocked := func(id: StringName) -> void: announced.append(id)
	Progress.achievement_unlocked.connect(on_unlocked)
	_check(GameState.import_progress(found), "the import should work")
	Progress.achievement_unlocked.disconnect(on_unlocked)
	_check(announced.is_empty(), "nothing imported is announced")
	_check(_snapshot() == full, "imported: %s instead of %s" % [_snapshot(), full])
	_reload_autoloads()
	_check(_snapshot() == full and Settings.high_contrast, "the import was not saved")

	# Undo, also after a restart.
	_check(GameState.can_undo_import(), "an import can be undone")
	Progress.begin_run()
	_check(not GameState.undo_import() and _snapshot() == full, "no undo during a run")
	Progress.set("_run_active", false)
	_check(GameState.undo_import(), "the undo should work")
	_check(_snapshot() == small
			and FileAccess.get_file_as_string(Progress.SAVE_PATH) == small_file,
			"undo should give back exactly what was there")
	_check(not GameState.can_undo_import() and not GameState.undo_import(), "undo works once")

	_check_bad_files(exported)
	_check_failed_writes(found, small, full)
	_fresh_state()


func _own_everything() -> void:
	GameState.best_height_m = 900
	GameState.total_scales = 1000000
	GameState.save_data()
	for id in Species.ORDER:
		Progress.buy(id)
	for id in Species.SECRETS:
		Progress.unlock_secret(id)
	Progress.equip(&"salmon")
	Progress.begin_run()
	Progress.record(&"bounce", 30)
	GameState.start_run()
	GameState.set_height(200.0)
	Progress.end_run()
	Progress.mark_hint_seen(&"test_hint")
	Progress.add_leaderboard_entry("ABC", 900, 4)
	Progress.save_data()


## Everything an import is about, as one text.
func _snapshot() -> String:
	var seen: Array = Species.shop_ids().map(func(id: StringName) -> int:
		return Progress.seen_stage(id))
	return JSON.stringify([GameState.best_height_m, GameState.total_scales, Progress.balance(),
			Progress.owned_fish(), Progress.equipped_fish(), Progress.unlocked_count(),
			Progress.leaderboard(), Progress.last_name, Progress.has_seen_hint(&"test_hint"),
			seen])


func _check_bad_files(good: String) -> void:
	var data: Dictionary = JSON.parse_string(good)
	var files: Array = [
		["", Transfer.FOREIGN], ["{broken", Transfer.FOREIGN], ["[1, 2]", Transfer.FOREIGN],
		['{"format": 3}', Transfer.FOREIGN], [OLD_PROGRESS, Transfer.FOREIGN],
		[good.left(good.length() / 2), Transfer.FOREIGN],
		[good + " ".repeat(Transfer.MAX_BYTES), Transfer.TOO_LARGE],
	]
	var wrong: Array = [
		["format_version", 2, Transfer.NEWER], ["format_version", "1", Transfer.DAMAGED],
		["best_height_m", -1, Transfer.DAMAGED], ["total_scales", 1.0e12, Transfer.DAMAGED],
		["best_height_m", 1.5, Transfer.DAMAGED], ["progress", [], Transfer.DAMAGED],
		["spent", -3, Transfer.DAMAGED], ["owned", "ogon", Transfer.DAMAGED],
		["unlocked", [5], Transfer.DAMAGED], ["board", [{"name": "A"}], Transfer.DAMAGED],
		["life", {"bounce": "x"}, Transfer.DAMAGED],
	]
	for case: Array in wrong:
		var copy: Dictionary = data.duplicate(true)
		var target: Dictionary = copy if copy.has(case[0]) else copy["progress"]
		target[case[0]] = case[1]
		files.append([JSON.stringify(copy), case[2]])
	for file: Array in files:
		var found: Dictionary = Transfer.parse_export(str(file[0]).to_utf8_buffer())
		_check(found.get("error", "") == file[1],
				"%s for %s" % [found.get("error", "accepted"), str(file[0]).left(80)])
	data["extra"] = {"anything": true}
	data["progress"]["extra"] = 1
	var extra: Dictionary = Transfer.parse_export(JSON.stringify(data).to_utf8_buffer())
	_check(not extra.has("error") and not extra["progress"].has("extra"),
			"unknown extra fields are left out")


func _check_failed_writes(found: Dictionary, small: String, full: String) -> void:
	var progress_file: String = FileAccess.get_file_as_string(Progress.SAVE_PATH)
	# The second of the two files cannot be written.
	var blocked: String = Config.SAVE_PATH + Transfer.STAGED
	DirAccess.make_dir_absolute(blocked)
	_check(not GameState.import_progress(found) and _snapshot() == small
			and FileAccess.get_file_as_string(Progress.SAVE_PATH) == progress_file
			and not FileAccess.file_exists(Progress.SAVE_PATH + Transfer.STAGED)
			and not FileAccess.file_exists(Transfer.MARKER_PATH)
			and not GameState.can_undo_import(), "a failed import must change nothing")
	DirAccess.remove_absolute(blocked)
	var cfg_file: String = FileAccess.get_file_as_string(Config.SAVE_PATH)

	# The second rename fails: the first one is taken back.
	DirAccess.remove_absolute(Config.SAVE_PATH + ".bak")
	DirAccess.make_dir_absolute(Config.SAVE_PATH + ".bak")
	_check(not Transfer.swap({Progress.SAVE_PATH: "{}", Config.SAVE_PATH: "x\n"})
			and FileAccess.get_file_as_string(Progress.SAVE_PATH) == progress_file
			and FileAccess.get_file_as_string(Config.SAVE_PATH) == cfg_file
			and not FileAccess.file_exists(Transfer.MARKER_PATH), "a failed rename must roll back")
	DirAccess.remove_absolute(Config.SAVE_PATH + ".bak")

	# Killed before the marker: the staged files are dropped. After it: finished.
	var new_progress: String = JSON.stringify(found["progress"])
	var new_cfg: String = "[progress]\n\nbest_height_m=%d\ntotal_scales=%d\n" % [
			found["best_height_m"], found["total_scales"]]
	_write_text(Progress.SAVE_PATH + Transfer.STAGED, new_progress)
	Transfer.recover()
	_reload_autoloads()
	_check(_snapshot() == small and not FileAccess.file_exists(Progress.SAVE_PATH + Transfer.STAGED),
			"an import cut off before the marker must leave the old progress")
	_write_text(Progress.SAVE_PATH + Transfer.STAGED, new_progress)
	_write_text(Config.SAVE_PATH + Transfer.STAGED, new_cfg)
	_write_text(Transfer.MARKER_PATH, "import\n")
	Transfer.recover()
	_reload_autoloads()
	_check(_snapshot() == full and not FileAccess.file_exists(Transfer.MARKER_PATH),
			"an import cut off after the marker must be finished")


func _test_transfer_screens() -> void:
	print("[smoke] progress in the settings")
	_fresh_state()
	_own_everything()
	var path: String = "user://transfer_test.json"
	Settings.set_value(&"text_scale", 1.3)
	Settings.set_value(&"high_contrast", true)
	var menu: Node = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await _frames(3)
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	await _frames(3)
	var screen: Node = menu.get_node("SettingsScreen")
	var group: Node = screen.find_child("ProgressGroup", true, false)
	_check(group != null, "the settings should have the progress group")
	if group == null:
		return
	var undo: Button = group.get("undo_button")
	var import_button: Button = group.get("import_button")
	_check(not undo.visible and not import_button.disabled, "nothing to undo at first")
	_check_panel_fits(screen.find_child("Panel", true, false), "settings with progress")
	group.call("export_to", path)
	var status: Label = group.find_child("ProgressStatus", true, false)
	_check(status.text == "Progress saved.", "export said: " + status.text)
	# Closing the file window without a choice is not an error.
	(group.get("export_button") as Button).pressed.emit()
	await _frames(3)
	var dialog: FileDialog = group.get("_dialog")
	_check(dialog != null and dialog.visible, "Export should open a file window")
	if dialog != null:
		dialog.hide()
	await _frames(2)
	_check(not status.visible and screen.call("is_open"), "cancelling is not an error")

	# Change something, then bring the file back.
	Progress.add_leaderboard_entry("NEW", 5000, 4)
	var changed: String = _snapshot()
	group.call("import_from", path)
	await _frames(3)
	var confirm: Node = group.get("confirm")
	_check(confirm != null, "an import should ask first")
	if confirm == null:
		return
	var cancel: Button = confirm.find_child("CancelButton", true, false)
	_check(get_viewport().gui_get_focus_owner() == cancel, "the focus should be on Cancel")
	_check_panel_fits(confirm.find_child("Panel", true, false), "the import question")
	# Back closes the question only, and changes nothing.
	menu.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(group.get("confirm") == null and screen.call("is_open") and _snapshot() == changed,
			"back should only close the question")
	_check(get_viewport().gui_get_focus_owner() == import_button, "focus back on Import")

	group.call("import_from", path)
	await _frames(3)
	(group.get("confirm").find_child("ConfirmButton", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(_snapshot() != changed and undo.visible and status.text == "Progress imported.",
			"the import from the screen: " + status.text)
	undo.pressed.emit()
	await _frames(3)
	(group.get("confirm").find_child("ConfirmButton", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(_snapshot() == changed and not undo.visible, "undo from the screen")

	_write_text(path, "not a progress file")
	group.call("import_from", path)
	_check(group.get("confirm") == null and status.text == Transfer.FOREIGN,
			"a foreign file: " + status.text)
	Progress.begin_run()
	screen.call("close")
	screen.call("open")
	await _frames(2)
	_check(import_button.disabled, "no import during a run")
	Progress.set("_run_active", false)
	DirAccess.remove_absolute(path)
	menu.queue_free()
	await _frames(2)
	_fresh_state()


## Frees the game and waits until it is gone.
func _end_game() -> void:
	_game.queue_free()
	_game = null
	await _frames(2)


func _clear_level() -> void:
	var generator: Node = _game.get_node("LevelGenerator")
	for platform in generator.platforms:
		platform.deactivate()
	for pickup in generator.pickups:
		pickup.deactivate()


## Counts the koi's position as `metres` high and rebuilds the screen for it.
## Moving the start point avoids generating every platform on the way up.
func _teleport(metres: float) -> void:
	var player: Node2D = _game.get_player()
	var generator: Node = _game.get_node("LevelGenerator")
	var start := Vector2(Config.WORLD_WIDTH * 0.5, player.position.y + metres * Config.PIXELS_PER_METER)
	_game.start_position = start
	generator.set("_start_y", start.y)
	generator.set("_count", 100)
	generator.call("_recycle_all")
	generator.call("_spawn_platform", PlatformScript.Kind.ROCK,
			Vector2(player.position.x, player.position.y + 90.0), 0.0)
	generator.set("_next_y", player.position.y - 100.0)
	player.velocity = Vector2.ZERO


## Viewport position of a world X at the koi's height.
func _screen_pos(world_x: float) -> Vector2:
	var player: Node2D = _game.get_player()
	return player.get_canvas_transform() * Vector2(world_x, player.position.y)


## Presses or lifts a finger. Positions are already in viewport coordinates.
func _touch(index: int, world_x: float, pressed: bool) -> void:
	_push_touch(index, _screen_pos(world_x), pressed)


func _push_touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = at
	get_viewport().push_input(event, true)


func _action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	get_viewport().push_input(event)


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
	print("SMOKE TEST FAILED: " + message)
	_failed = true


## Waits for `condition`, checked every physics frame. Fails after WAIT_MSEC.
func _wait_until(condition: Callable, what: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			_fail("timed out waiting for " + what)
			return false
		await get_tree().physics_frame
	return true


# --- Back, B, reduced motion and battery ------------------------------------------

func _test_back_and_battery() -> void:
	print("[smoke] back button, B, reduced motion and battery")
	_fresh_state()
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await _frames(2)
	_check(not Power.running, "the menu should save battery")
	menu.queue_free()

	# Back with the initials showing confirms them; too soon is not the player's OK.
	for armed: bool in [false, true]:
		_fresh_state()
		Progress.last_name = "LOL"
		if not await _lose_run(80, 0):
			return
		var game_over: CanvasLayer = _game.get_node("GameOver")
		_check(not Power.running, "the results should save battery")
		var holder: Node = game_over.get_node("%EntryHolder")
		var entry: Node = holder.get_node("NameEntry")
		if armed and not await _wait_until(Callable(entry, "is_armed"), "the name entry to arm"):
			return
		_game.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
		_check(game_over.visible and holder.get_child_count() == 0
				and Progress.leaderboard().size() == 1, "back should confirm the initials and stay")
		_check(Progress.is_owned(&"sole") == armed, "only an armed entry is the player's OK")
		if not armed:
			_check(not game_over.can_cancel(), "B must not leave right after the results appear")
			_action(&"ui_cancel", true)
			_action(&"ui_cancel", false)
			await _frames(3)
			_check(game_over.visible, "an early B left the results")
			await _wait_until(Callable(game_over, "can_cancel"), "B to be ready on the results")
		await _end_game()

	# Pause: B resumes, and the frame cap follows.
	_fresh_state()
	_start_game(load(GAME_SCENE))
	await _frames(2)
	_check(Power.running, "a run should not be capped")
	var pause_menu: Node = _game.get_node("PauseMenu")
	pause_menu.open()
	_check(not Power.running, "pause should save battery")
	_action(&"ui_cancel", true)
	_action(&"ui_cancel", false)
	await _frames(2)
	_check(not pause_menu.is_open() and not get_tree().paused and Power.running, "B should resume")
	await _end_game()

	# Reduced motion: the Fish Pond preview stands still.
	Settings.set_value(&"reduced_motion", true)
	var shop: CanvasLayer = (load(SHOP_SCENE) as PackedScene).instantiate()
	add_child(shop)
	shop.call("open")
	await _frames(2)
	var art: Node2D = shop.find_child("Art", true, false)
	_check(art.visible and not art.get("auto_advance"), "the preview should stand still")
	shop.queue_free()

	# Back does not close the break reminder before it is armed.
	_fresh_state()
	GameState.break_clock.played = BreakClock.REMIND_SEC + 30.0
	menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var reminder: BreakReminder = menu.get_node("BreakReminder")
	if not await _wait_until(reminder.is_open, "the break reminder"):
		return
	# Armed again from now, however long the frames took.
	reminder.set("_shown_at", Time.get_ticks_msec())
	menu.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(reminder.is_open(), "back closed the reminder too soon")
	menu.queue_free()
	await _frames(2)
	_fresh_state()


# --- Credits ------------------------------------------------------------------------

func _test_credits() -> void:
	print("[smoke] credits")
	_fresh_state()
	Settings.set_value(&"text_scale", 1.3)
	Settings.set_value(&"high_contrast", true)
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await _frames(2)
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	await _frames(2)
	await _check_credits(menu.get_node("SettingsScreen"), menu)
	menu.queue_free()
	await _frames(2)

	_start_game(load(GAME_SCENE))
	await _frames(2)
	var pause_menu: Node = _game.get_node("PauseMenu")
	pause_menu.open()
	(pause_menu.get_node("%SettingsButton") as Button).pressed.emit()
	await _frames(2)
	await _check_credits(pause_menu.get_node("SettingsScreen"), _game)
	_check(pause_menu.is_open() and get_tree().paused, "the game should still be paused")
	await _end_game()
	_fresh_state()


## Opens the credits from open settings and closes them with the back button.
func _check_credits(settings: Node, scene: Node) -> void:
	var button: Button = settings.find_child("CreditsButton", true, false)
	var version: Label = settings.find_child("VersionLabel", true, false)
	_check(version.text.begins_with("Version %s" % ProjectSettings.get_setting(
			"application/config/version")), "the settings should show the version")
	_check(version.get_index() == version.get_parent().get_child_count() - 1,
			"the version should be the last line of the settings")
	button.pressed.emit()
	var credits: Node = settings.get_node_or_null("Credits")
	_check(credits != null and credits.is_open(), "the credits should open")
	if credits == null or not await _wait_until(Callable(credits, "is_complete"), "all of the credits"):
		return
	await _frames(3)
	var texts: PackedStringArray = []
	for label: Label in credits.find_child("List", true, false).get_children():
		texts.append(label.text)
	var all: String = "\n".join(texts)
	for wanted: String in ["Godot Engine contributors", "FreeType", "Open Sans", "Open Font License",
			"GNU GENERAL PUBLIC LICENSE", "Attribution-ShareAlike 4.0", "github.com/filobus97/koi-jump"]:
		_check(all.contains(wanted), "the credits lack " + wanted)
	_check_panel_fits(credits.find_child("Panel", true, false), "credits")
	scene.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(4)
	_check(not is_instance_valid(credits), "back should close and free the credits")
	_check(settings.is_open(), "back closed the settings too")
	_check(get_viewport().gui_get_focus_owner() == button, "Credits should have the focus again")
	settings.close()
	await _frames(2)


# --- Fish Pond: stages to discover and the pond ----------------------------------------

func _test_locked_stages() -> void:
	print("[smoke] stages to discover and the pond")
	_fresh_state()
	var shop: CanvasLayer = (load(SHOP_SCENE) as PackedScene).instantiate()
	add_child(shop)
	shop.call("open")
	await _frames(2)
	var art: Node2D = shop.find_child("Art", true, false)
	var blot: Control = shop.find_child("Blot", true, false)
	var next: Button = shop.find_child("NextStage", true, false)
	var stage_label: Label = shop.find_child("StageName", true, false)
	var description: Label = shop.find_child("Description", true, false)
	var metres: int = Config.EVOLUTION_HEIGHTS[1]

	# Not owned.
	_press_row(shop, &"tuna")
	_check(art.visible and not blot.visible, "the base form is always shown")
	next.pressed.emit()
	_check(not art.visible and blot.visible, "an unseen stage should be an ink blot")
	_check(stage_label.text == "???\nStage 2 of 5", "the locked stage reads " + stage_label.text)
	_check(description.text == "Get this fish, then reach %d m to see it." % metres,
			"unowned fish: " + description.text)
	_check(not ResourceLoader.has_cached(KoiArt.BODY_PATH % [1, "tuna"]),
			"a locked stage was loaded")

	# Owned, then seen. Another fish starts at its first stage.
	_press_row(shop, &"kohaku")
	_check(stage_label.text.ends_with("Stage 1 of 5") and art.visible, "a new fish starts at 1")
	next.pressed.emit()
	_check(description.text == "Reach %d m as the %s to see this form."
			% [metres, Species.short_name_of(&"kohaku").to_lower()], "owned fish: " + description.text)
	Progress.call("_mark_seen", &"kohaku", 1)
	(shop.find_child("PreviousStage", true, false) as Button).pressed.emit()
	next.pressed.emit()
	_check(art.visible and not blot.visible, "a seen stage should be shown")

	# The visit to the pond and back.
	var pond_button: Button = shop.find_child("PondButton", true, false)
	_check(pond_button.is_visible_in_tree(), "there should be a way to the pond")
	pond_button.pressed.emit()
	await _frames(3)
	var pond: Node = shop.get_node_or_null("PondView")
	_check(pond != null and pond.is_open(), "the pond should open")
	_check_panel_fits(shop.find_child("Panel", true, false), "the Fish Pond with the pond button")
	shop.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(4)
	_check(not is_instance_valid(pond), "back should close and free the pond")
	_check(shop.call("is_open"), "back closed the Fish Pond too")
	_check(get_viewport().gui_get_focus_owner() == pond_button, "focus should return")
	shop.queue_free()
	await _frames(2)
	_fresh_state()


# --- Fish Pond: pictures in the list ------------------------------------------------

func _test_pond_rows() -> void:
	print("[smoke] Fish Pond rows")
	for text_scale: float in [1.0, 1.3]:
		_fresh_state()
		Settings.set_value(&"text_scale", text_scale)
		GameState.total_scales = 100000
		var shop: CanvasLayer = (load(SHOP_SCENE) as PackedScene).instantiate()
		add_child(shop)
		shop.call("open")
		await _frames(4)
		_check_row_pictures(shop)
		var list: Control = shop.find_child("Scroll", true, false)
		var row: Button = shop.find_child("Fish_tuna", true, false)
		var wanted: float = row.size.y * (2.4 if text_scale == 1.0 else 1.5) \
				+ (list.find_child("FishHeading", true, false) as Control).size.y
		_check(list.size.y >= wanted, "only %d px of list at text size %.2f" % [list.size.y, text_scale])
		_check_panel_fits(shop.find_child("Panel", true, false), "the Fish Pond with pictures")

		# A tap on the picture selects its row.
		(list as ScrollContainer).ensure_control_visible(row)
		await _frames(2)
		var picture: Control = row.find_child("Picture", true, false)
		var at: Vector2 = picture.get_global_rect().get_center()
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = at
			click.global_position = at
			get_viewport().push_input(click, true)
			await _frames(1)
		_check(row.button_pressed, "a tap on the picture should select the row")

		# Order and state after buying and equipping.
		Progress.buy(&"tuna")
		Progress.equip(&"tuna")
		_press_row(shop, &"tuna")
		await _frames(2)
		_check((row.find_child("Amount", true, false) as Label).text == "Swimming"
				and row.accessibility_name.ends_with("Swimming"), "the row should say Swimming")
		var other: Button = shop.find_child("Fish_kohaku", true, false)
		_check((other.find_child("Amount", true, false) as Label).text == "Owned",
				"the other owned row should say Owned")
		_check_row_order(shop, &"kohaku", &"tuna")
		_check_row_pictures(shop)

		shop.call("close")
		_check((picture as TextureRect).texture == null, "pictures should go on closing")
		shop.queue_free()
		await _frames(2)
	_fresh_state()


## Every shown fish has its picture; a hidden one has the blot and none.
func _check_row_pictures(shop: Node) -> void:
	for id: StringName in Species.shop_ids():
		var row: Button = shop.find_child("Fish_%s" % id, true, false)
		var picture: TextureRect = row.find_child("Picture", true, false)
		var blot: Control = row.find_child("RowBlot", true, false)
		var hidden: bool = Species.is_mystery(id, Progress.owned_fish()) \
				or (Species.is_secret(id) and not Progress.is_owned(id))
		_check(blot.visible == hidden, "%s: wrong blot" % id)
		_check((picture.texture == null) == hidden, "%s: wrong picture" % id)
		if hidden:
			_check(not ResourceLoader.has_cached("res://assets/art/pond/portrait_%s.webp" % id),
					"%s: the hidden picture was loaded" % id)


func _finish() -> void:
	if _done:
		return
	_done = true
	_bot_enabled = false
	_release_keys()
	get_tree().paused = false
	# Free everything first: a game or a panel may still save when it leaves.
	_game = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	Engine.time_scale = 1.0
	_restore_saves()
	if not _failed:
		print("SMOKE TEST PASSED")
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
			push_error("Koi Jump test: could not restore " + path)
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


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_fail("cannot write " + path)
		return
	file.store_string(text)
	file.close()
