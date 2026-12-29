extends CanvasLayer
## Covers the start of a run: loads the game scene, waits until it runs smoothly
## and goes away. Shown for MIN_TIME at least and as long as a slow phone needs.
##
## game_state.gd makes one for each run. The tree stays paused until the scene
## changes, so that a run left from the pause menu does not go on underneath.

const Palette := preload("res://scripts/palette.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

const PORTRAIT_PATH := "res://assets/art/pond/portrait_%s.webp"
const PORTRAIT_SIZE := 220.0
## Seconds in real time.
const MIN_TIME := 0.5
const FADE_TIME := 0.12
## Whatever happens, the screen is gone after this.
const MAX_TIME := 10.0
## Frames for the screen to be drawn before the work begins.
const DRAWN_FRAMES := 2

enum Step { SHOW, LOAD, SETTLE, FADE }

var _path: String
var _step: int = Step.SHOW
var _frames := 0
var _shown_usec := 0
var _fade_usec := 0
var _root := Control.new()
var _portrait := TextureRect.new()


func _init(path: String = "") -> void:
	_path = path
	name = "LoadingScreen"
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_shown_usec = Time.get_ticks_usec()
	var high: bool = UITheme.high_contrast()
	_root.theme = UITheme.make_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	# Neither bright nor black: it comes between a dark menu and a light pond.
	var water := ColorRect.new()
	water.color = Color.BLACK if high else Palette.TEAL_DEEP
	water.set_anchors_preset(Control.PRESET_FULL_RECT)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(water)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	var picture: String = PORTRAIT_PATH % Progress.equipped_fish()
	if ResourceLoader.exists(picture):
		_portrait.texture = load(picture)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	_portrait.pivot_offset = _portrait.custom_minimum_size * 0.5
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_portrait)
	var label := Label.new()
	label.text = "Loading"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.WHITE if high else Palette.PAPER)
	box.add_child(label)


func _process(_delta: float) -> void:
	var shown: float = _seconds_since(_shown_usec)
	if not UITheme.reduced_motion():
		_portrait.rotation = sin(shown * 5.0) * 0.08
	if shown >= MAX_TIME:
		_finish()
		return
	match _step:
		Step.SHOW:
			_frames += 1
			if _frames >= DRAWN_FRAMES:
				ResourceLoader.load_threaded_request(_path)
				_step = Step.LOAD
		Step.LOAD:
			if ResourceLoader.load_threaded_get_status(_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_change_scene()
		Step.SETTLE:
			var scene: Node = get_tree().current_scene
			if scene == null or scene.scene_file_path != _path:
				return
			if get_tree().paused:
				_finish()  # the app was left: its pause menu must be seen
			elif scene.get("settled") == true and shown >= MIN_TIME:
				_step = Step.FADE
				_fade_usec = Time.get_ticks_usec()
		Step.FADE:
			var t: float = _seconds_since(_fade_usec) / FADE_TIME
			if t >= 1.0 or UITheme.reduced_motion():
				_finish()
			else:
				_root.modulate.a = 1.0 - t


func _change_scene() -> void:
	_step = Step.SETTLE
	var packed := ResourceLoader.load_threaded_get(_path) as PackedScene
	get_tree().paused = false
	if packed == null or get_tree().change_scene_to_packed(packed) != OK:
		get_tree().change_scene_to_file(_path)


func _finish() -> void:
	if _step < Step.SETTLE:
		get_tree().paused = false
	queue_free()


func _seconds_since(usec: int) -> float:
	return (Time.get_ticks_usec() - usec) / 1000000.0
