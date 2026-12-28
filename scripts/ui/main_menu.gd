extends Control
## Main menu: a painted scene (koi leaping up the fall towards a dragon), the
## brushed title, records, and the buttons that start a run or open a screen.
##
## The painting is built from layers in code so that it fits tall phones and
## wide windows, and so that a few of them can move gently.

const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const BreakReminder := preload("res://scripts/ui/break_reminder.gd")
const Power := preload("res://scripts/ui/power.gd")
const SecretReveal := preload("res://scripts/ui/secret_reveal.gd")

## This many presses of the sound button in a row, none further apart than the
## gap, do something more.
const SECRET_PRESSES := 10
const SECRET_GAP_MSEC := 2000

## The painting's textures are loaded when the menu is built, not preloaded: the
## script stays cached during a run and would keep them in memory.
const SKY := "res://assets/art/brand/sky.webp"
const SKY_WIDE := "res://assets/art/brand/sky_wide.webp"
const DRAGON := "res://assets/art/brand/dragon.webp"
const FALLS := "res://assets/art/brand/falls.webp"
const KOI := "res://assets/art/brand/koi_hero.webp"
const MIST := "res://assets/art/brand/mist.webp"
const STREAKS := "res://assets/art/brand/streaks.webp"
const PETAL := "res://assets/art/brand/petal.webp"

const LEADERBOARD_SCENE := "res://scenes/ui/leaderboard_screen.tscn"
const ACHIEVEMENTS_SCENE := "res://scenes/ui/achievements_screen.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_screen.tscn"
const SHOP_SCENE := "res://scenes/ui/shop_screen.tscn"

## Painting sizes in game units (the textures are larger).
const FALLS_SIZE := Vector2(720, 840)
const KOI_SIZE := Vector2(660, 780)
const DRAGON_SIZE := Vector2(800, 480)
const MIST_SIZE := Vector2(800, 180)
## Part of the falls painting where light threads run down (position, size).
const STREAK_AREA := Rect2(232, 210, 256, 470)
const STREAK_TILE := 512.0
const STREAK_SPEED := 190.0
const PETAL_COUNT := 12
const PETAL_SIZE := 30.0
## Widest the column of buttons gets.
const COLUMN_WIDTH := 656.0

@onready var _art: Control = %Art
@onready var _title: TextureRect = %Title
@onready var _menu: VBoxContainer = %Menu
@onready var _stats: PanelContainer = %Stats
@onready var _best_label: Label = %BestLabel
@onready var _balance_label: Label = %BalanceLabel
@onready var _hint_box: PanelContainer = %HintBox
@onready var _hint: Label = %Hint
@onready var _play_button: Button = %PlayButton
@onready var _shop_button: Button = %ShopButton
@onready var _leaderboard_button: Button = %LeaderboardButton
@onready var _achievements_button: Button = %AchievementsButton
@onready var _settings_button: Button = %SettingsButton
@onready var _sound_button: Button = %SoundButton
@onready var _quit_button: Button = %QuitButton

var _sky: TextureRect
var _sky_path := ""                     # the one sky that is loaded
var _dragon: TextureRect
var _falls: TextureRect
var _streak_clip: Control
var _streaks: TextureRect
var _koi: TextureRect
var _mists: Array[TextureRect] = []
var _petals: Array[TextureRect] = []
var _petal_data: Array[Vector3] = []   # fall speed, sway phase, spin speed

var _dragon_home := Vector2.ZERO
var _koi_home := Vector2.ZERO
var _mist_homes: Array[Vector2] = []
var _time: float = 0.0

var _overlays: Dictionary = {}         # scene path -> instance
var _opener: Button = null
var _reminder: BreakReminder = null
var _reveal: SecretReveal = null
var _sound_presses := 0
var _sound_pressed_at := 0

# Autoloads are looked up by path so the menu still works without them.
@onready var _settings: Node = get_node_or_null("/root/Settings")
@onready var _progress: Node = get_node_or_null("/root/Progress")


func _ready() -> void:
	Power.set_running(false)
	_build_art()
	_style()

	# Quitting makes no sense in a browser or on a phone.
	_quit_button.visible = not (OS.has_feature("web") or OS.has_feature("mobile"))

	_refresh_texts()
	GameState.sound_changed.connect(_on_sound_changed)
	GameState.progress_replaced.connect(_refresh_texts)
	if _settings != null:
		_settings.connect(&"changed", _on_setting_changed)

	_play_button.pressed.connect(_on_play_pressed)
	_sound_button.pressed.connect(_on_sound_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_setup_screen_button(_shop_button, SHOP_SCENE)
	_setup_screen_button(_leaderboard_button, LEADERBOARD_SCENE)
	_setup_screen_button(_achievements_button, ACHIEVEMENTS_SCENE)
	_setup_screen_button(_settings_button, SETTINGS_SCENE)

	resized.connect(_layout)
	_menu.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	_layout()

	_play_button.grab_focus()
	AudioManager.set_place(0)
	AudioManager.play_music()
	_add_reminder()


## Back in the menu is a natural stop to suggest a break.
func _add_reminder() -> void:
	_reminder = BreakReminder.new()
	_reminder.name = "BreakReminder"
	add_child(_reminder)
	_reminder.can_show = func() -> bool: return not _is_overlay_open()
	_reminder.closed.connect(_play_button.grab_focus)
	_reminder.closed.connect(_reset_sound_count)
	_reminder.offer()


func _process(delta: float) -> void:
	if _flag(&"reduced_motion"):
		return
	_time += delta
	_koi.position = _koi_home + Vector2(0.0, sin(_time * 1.3) * 10.0)
	_koi.rotation = sin(_time * 0.9) * 0.025
	_dragon.position = _dragon_home + Vector2(sin(_time * 0.21) * 14.0, sin(_time * 0.37) * 8.0)
	for i in _mists.size():
		_mists[i].position.x = _mist_homes[i].x + sin(_time * (0.11 + 0.04 * i) + i * 2.1) * 70.0
	_streaks.position.y = fmod(_time * STREAK_SPEED, STREAK_TILE) - STREAK_TILE
	_move_petals(delta)


func _notification(what: int) -> void:
	# Android back button. An open screen closes itself; otherwise leave.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _is_overlay_open():
		get_tree().quit()


# --- Painting -----------------------------------------------------------------

func _build_art() -> void:
	_sky = _picture(null, _art)   # _layout() picks the portrait or wide sky
	_falls = _picture(load(FALLS) as Texture2D, _art)
	_dragon = _picture(load(DRAGON) as Texture2D, _art)

	_streak_clip = Control.new()
	_streak_clip.clip_contents = true
	_streak_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_clip.size = STREAK_AREA.size
	_art.add_child(_streak_clip)
	_streaks = _picture(load(STREAKS) as Texture2D, _streak_clip)
	_streaks.stretch_mode = TextureRect.STRETCH_TILE
	_streaks.size = Vector2(STREAK_AREA.size.x, STREAK_AREA.size.y + STREAK_TILE)
	_streaks.position.y = -STREAK_TILE
	_streaks.modulate.a = 0.55
	_art.move_child(_dragon, _streak_clip.get_index())

	var mist := load(MIST) as Texture2D
	_mists.append(_picture(mist, _art))
	_koi = _picture(load(KOI) as Texture2D, _art)
	_mists.append(_picture(mist, _art))
	_mists.append(_picture(mist, _art))

	var random := RandomNumberGenerator.new()
	random.seed = 7
	var petal_texture := load(PETAL) as Texture2D
	for i in PETAL_COUNT:
		var petal := _picture(petal_texture, _art)
		petal.size = Vector2.ONE * PETAL_SIZE * random.randf_range(0.6, 1.1)
		petal.pivot_offset = petal.size * 0.5
		petal.rotation = random.randf() * TAU
		_petals.append(petal)
		_petal_data.append(Vector3(random.randf_range(35.0, 80.0), random.randf() * TAU,
				random.randf_range(-1.2, 1.2)))


## A texture stretched to whatever size the layout gives it.
func _picture(texture: Texture2D, parent: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _move_petals(delta: float) -> void:
	for i in _petals.size():
		var petal: TextureRect = _petals[i]
		var data: Vector3 = _petal_data[i]
		var pos: Vector2 = petal.position
		pos.y += data.x * delta
		pos.x += (sin(_time * 0.8 + data.y) * 30.0 - 14.0) * delta
		if pos.y > size.y:
			pos.y = -PETAL_SIZE * 2.0
			pos.x = fposmod(pos.x + size.x * 0.37, size.x)
		pos.x = fposmod(pos.x, size.x)
		petal.position = pos
		petal.rotation += data.z * delta


# --- Layout -------------------------------------------------------------------

## Places everything. Tall screens stack title, painting and buttons; wide ones
## give the painting the left side and the title and buttons the right side.
func _layout() -> void:
	var view: Vector2 = size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var safe: Vector2 = _safe_margins()
	var wide: bool = view.x > view.y

	var column: float = minf(COLUMN_WIDTH, view.x - 32.0)
	_menu.size = Vector2(column, 0.0)
	var menu_height: float = _menu.get_combined_minimum_size().y

	var title_width: float = minf(view.x - 16.0, 700.0)
	if wide:
		title_width = column + 80.0
	var title_size := Vector2(title_width, title_width * _title.texture.get_height() / _title.texture.get_width())

	var art_width: float = view.x
	var art_top: float
	var art_bottom: float
	if wide:
		art_width = view.x - column - 120.0
		var block: float = title_size.y + 24.0 + menu_height
		var top: float = maxf(safe.x + 12.0, (view.y - block) * 0.5)
		var column_x: float = view.x - column - 72.0
		_title.position = Vector2(column_x - 40.0, top)
		_menu.position = Vector2(column_x, top + title_size.y + 24.0)
		art_top = safe.x + 40.0
		art_bottom = view.y - safe.y - 20.0
	else:
		_title.position = Vector2((view.x - title_size.x) * 0.5, safe.x + 16.0)
		_menu.position = Vector2((view.x - column) * 0.5, view.y - safe.y - 18.0 - menu_height)
		art_top = _title.position.y + title_size.y
		art_bottom = _menu.position.y
	_title.size = title_size
	_menu.size = Vector2(column, menu_height)

	# Sky: cover the screen, keeping the bottom of the painting in view when wide.
	var sky_path: String = SKY_WIDE if wide else SKY
	if sky_path != _sky_path:
		_sky_path = sky_path
		_sky.texture = load(sky_path) as Texture2D
	var tex: Vector2 = _sky.texture.get_size()
	var cover: float = maxf(view.x / tex.x, view.y / tex.y)
	_sky.size = tex * cover
	_sky.position = Vector2((view.x - _sky.size.x) * 0.5, view.y - _sky.size.y)

	var space: float = art_bottom - art_top
	var middle: float = art_width * 0.5

	# Waterfall and cliffs stand on the bottom edge. In portrait they are a bit
	# wider than the screen so their soft side edges stay out of sight.
	var falls_width: float = minf(art_width * 1.05, view.y * FALLS_SIZE.x / FALLS_SIZE.y)
	if not wide:
		falls_width = maxf(view.x * 1.22, (view.y - art_top - 60.0) * FALLS_SIZE.x / FALLS_SIZE.y)
	var falls_scale: float = falls_width / FALLS_SIZE.x
	_falls.size = FALLS_SIZE * falls_scale
	_falls.position = Vector2(middle - _falls.size.x * 0.5, view.y - _falls.size.y)
	_streak_clip.scale = Vector2.ONE * falls_scale
	_streak_clip.position = _falls.position + STREAK_AREA.position * falls_scale

	var koi_height: float = clampf(space * (0.9 if wide else 1.18), 360.0, 1000.0 if wide else 700.0)
	_koi.size = KOI_SIZE * (koi_height / KOI_SIZE.y)
	_koi.pivot_offset = _koi.size * 0.5
	_koi_home = Vector2(middle - _koi.size.x * 0.43, (art_top + art_bottom - koi_height) * 0.5 + koi_height * 0.03)
	_koi.position = _koi_home

	var dragon_width: float = minf(art_width * (0.98 if wide else 1.04), 1100.0)
	_dragon.size = DRAGON_SIZE * (dragon_width / DRAGON_SIZE.x)
	_dragon_home = Vector2(middle - _dragon.size.x * 0.5, art_top + (20.0 if wide else -96.0))
	_dragon.position = _dragon_home

	var mist_width: float = art_width * 0.95
	var rows: Array[Vector2] = [Vector2(-0.45, 0.40), Vector2(-0.34, 0.83), Vector2(0.42, 0.92)]
	_mist_homes.clear()
	for i in _mists.size():
		_mists[i].size = MIST_SIZE * (mist_width / MIST_SIZE.x)
		var home := Vector2(art_width * rows[i].x, art_top + space * rows[i].y)
		_mist_homes.append(home)
		_mists[i].position = home

	for i in _petals.size():
		var data: Vector3 = _petal_data[i]
		_petals[i].position = Vector2(fposmod(data.y * 997.0, view.x), view.y * float(i) / float(PETAL_COUNT))


## Space to keep free at the top (x) and bottom (y) for notches and gesture bars.
func _safe_margins() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var window: Vector2i = DisplayServer.window_get_size()
	if window.y <= 0:
		return Vector2.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var unit: float = size.y / float(window.y)
	return Vector2(
			clampf(safe.position.y * unit, 0.0, 140.0),
			clampf((window.y - safe.end.y) * unit, 0.0, 100.0))


# --- Looks and texts ----------------------------------------------------------

func _style() -> void:
	# The shared theme follows text size and contrast; only the sizes that are
	# special to this screen are set here.
	theme = UITheme.make_theme()

	_play_button.add_theme_font_size_override("font_size", UITheme.scaled(58))
	for button: Button in [_shop_button, _leaderboard_button, _achievements_button,
			_settings_button, _sound_button, _quit_button]:
		button.add_theme_font_size_override("font_size", UITheme.scaled(29))

	var high: bool = _flag(&"high_contrast")
	_stats.theme_type_variation = &"Plaque"
	_hint_box.theme_type_variation = &"Plaque"
	_best_label.add_theme_font_size_override("font_size", UITheme.scaled(30))
	_balance_label.add_theme_font_size_override("font_size", UITheme.scaled(28))
	_balance_label.add_theme_color_override("font_color", UITheme.HC_INK if high else Palette.RED_DEEP)
	_hint.theme_type_variation = &"SmallLabel"
	_hint.add_theme_font_size_override("font_size", UITheme.scaled(23))

	# A calmer picture behind the controls when contrast or motion matter.
	var still: bool = _flag(&"reduced_motion")
	_art.modulate = Color(0.72, 0.72, 0.75) if high else Color.WHITE
	_dragon.modulate = Color(0.84, 0.91, 1.0, 0.45 if high else 0.68)
	for mist in _mists:
		mist.visible = not high
		mist.modulate.a = 0.8
	for petal in _petals:
		petal.visible = not (high or still)
	if still:
		_koi.rotation = 0.0
		_koi.position = _koi_home


func _refresh_texts() -> void:
	if GameState.best_height_m <= 0:
		_best_label.text = "No climbs yet"
	else:
		_best_label.text = "Highest %d m" % GameState.best_height_m

	var scales: int = GameState.total_scales
	if _progress != null:
		scales = _progress.call(&"balance")
	_balance_label.text = "%d golden scales" % scales if scales != 1 else "1 golden scale"

	_sound_button.text = "Sound: On" if GameState.sound_on else "Sound: Off"
	_hint.text = _control_hint()


func _control_hint() -> String:
	# Values of Settings.ControlMode: AUTO, TILT, DRAG, BUTTONS.
	var mode: int = 0 if _settings == null else int(_settings.get(&"control_mode"))
	# A phone browser has no tilt sensor, only the finger.
	var web_phone: bool = OS.has_feature("web_android") or OS.has_feature("web_ios")
	if web_phone and mode < 2:
		return "Drag to steer"
	if web_phone or OS.has_feature("mobile"):
		return ["Tilt or drag to steer", "Tilt to steer", "Drag to steer",
				"Hold the arrow buttons to steer"][clampi(mode, 0, 3)]
	return ["Arrows or A / D to steer, or drag  -  Esc pauses",
			"Arrows or A / D to steer  -  Esc pauses",
			"Drag or use A / D to steer  -  Esc pauses",
			"Arrow buttons or A / D to steer  -  Esc pauses"][clampi(mode, 0, 3)]


func _flag(key: StringName) -> bool:
	return _settings != null and bool(_settings.get(key))


func _on_setting_changed(_key: StringName) -> void:
	_style()
	_refresh_texts()
	_layout()


func _on_sound_changed(_sound_on: bool) -> void:
	_refresh_texts()


# --- Buttons and screens ------------------------------------------------------

func _on_play_pressed() -> void:
	_reset_sound_count()
	AudioManager.play_sfx(&"click")
	GameState.go_to_game()


func _on_sound_pressed() -> void:
	AudioManager.play_sfx(&"click")
	GameState.toggle_sound()
	_count_sound_press()


func _count_sound_press() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _sound_pressed_at > SECRET_GAP_MSEC:
		_sound_presses = 0
	_sound_pressed_at = now
	_sound_presses += 1
	if _sound_presses < SECRET_PRESSES:
		return
	_reset_sound_count()
	if _progress != null and bool(_progress.call(&"unlock_secret", &"bass")):
		_show_reveal()


func _reset_sound_count() -> void:
	_sound_presses = 0


func _show_reveal() -> void:
	_reveal = SecretReveal.new()
	_reveal.name = "SecretReveal"
	_reveal.setup(&"bass", "You dropped the bass!",
			"You pressed the sound button ten times in a row.")
	add_child(_reveal)
	_reveal.closed.connect(_on_reveal_closed)
	_reveal.open()
	AudioManager.play_sfx(&"evolve")


func _on_reveal_closed() -> void:
	_reveal.queue_free()
	_reveal = null
	_sound_button.grab_focus()
	_reminder.offer()


func _on_quit_pressed() -> void:
	_reset_sound_count()
	AudioManager.play_sfx(&"click")
	get_tree().quit()


func _setup_screen_button(button: Button, path: String) -> void:
	button.visible = ResourceLoader.exists(path)
	button.pressed.connect(_open_screen.bind(path, button))


func _open_screen(path: String, opener: Button) -> void:
	if _is_overlay_open():
		return
	_reset_sound_count()
	AudioManager.play_sfx(&"click")
	if not _overlays.has(path):
		var packed := load(path) as PackedScene
		if packed == null:
			return
		var screen: Node = packed.instantiate()
		add_child(screen)
		screen.connect(&"closed", _on_screen_closed)
		_overlays[path] = screen
	_opener = opener
	_overlays[path].call(&"open")


func _is_overlay_open() -> bool:
	for screen: Node in _overlays.values():
		if screen.call(&"is_open"):
			return true
	if _reveal != null and _reveal.is_open():
		return true
	return _reminder != null and _reminder.is_open()


func _on_screen_closed() -> void:
	_refresh_texts()
	if _opener != null:
		_opener.grab_focus()
	_reminder.offer()
