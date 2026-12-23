extends "res://scripts/ui/overlay_screen.gd"
## The small reveal of a hidden swimmer, shown in the main menu once it has been
## unlocked. "Swim as ..." equips it; "Close", Back and Esc just close. The
## owner creates it only then, so nothing of the character is loaded before.

const Species := preload("res://scripts/species.gd")
const KoiArt := preload("res://scripts/koi_art.gd")

## Presses sooner than this after appearing are ignored: they belong to the fast
## pressing that opened it.
const ARM_MSEC := 600
const ART_HEIGHT := 260.0
const ART_MARGIN := 16.0
const ART_MAX_SCALE := 2.6
const FADE_IN := 0.3

var _id: StringName = Species.DEFAULT
var _headline := ""
var _art_area: Control = null
var _art: Node2D = null
var _swim_button: Button = null
var _shown_at := 0


## Which swimmer to show under which title; set before the node is added.
func setup(id: StringName, headline: String) -> void:
	_id = id
	_headline = headline


func _ready() -> void:
	super()
	var who: String = Species.name_of(_id).to_lower()
	_title.text = _headline
	_title.theme_type_variation = &"HeaderLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(PANEL_WIDTH - 100.0, 0)

	_art_area = Control.new()
	_art_area.name = "ArtArea"
	_art_area.custom_minimum_size = Vector2(0, ART_HEIGHT)
	_art_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_area.resized.connect(_place_art)
	_content.add_child(_art_area)
	_art = KoiArt.new()
	_art.name = "Art"
	_art.set("auto_advance", false)
	_art.call("set_variant", _id)
	_art_area.add_child(_art)

	var message := Label.new()
	message.name = "Message"
	message.text = "It now swims in your Fish Pond."
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size = Vector2(PANEL_WIDTH - 100.0, 0)
	_content.add_child(message)

	_swim_button = Button.new()
	_swim_button.name = "SwimButton"
	_swim_button.text = "Swim as the %s" % who
	_swim_button.custom_minimum_size = Vector2(420, 100)
	_swim_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swim_button.pressed.connect(_on_swim_pressed)
	_content.add_child(_swim_button)
	_close_button.name = "CloseButton"
	_close_button.text = "Close"


func is_armed() -> bool:
	return Time.get_ticks_msec() - _shown_at >= ARM_MSEC


func open() -> void:
	super()
	_swim_button.grab_focus()


## Also covers the Android back button, which closes without a button press.
func close() -> void:
	if not is_armed():
		return
	_art.set("auto_advance", false)
	super()


func _refresh() -> void:
	_shown_at = Time.get_ticks_msec()
	var still: bool = UITheme.reduced_motion()
	_art.set("auto_advance", not still)
	_place_art()
	if not still:
		_art_area.modulate.a = 0.0
		create_tween().tween_property(_art_area, "modulate:a", 1.0, FADE_IN)


func _place_art() -> void:
	var area: Vector2 = _art_area.size
	if area.x <= 0.0 or area.y <= 0.0:
		return
	var body: StringName = _id if KoiArt.BODIES.has(_id) else &"koi"
	var rect: Rect2 = KoiArt.BODIES[body]["rects"][0]
	var fit: float = minf((area.x - ART_MARGIN * 2.0) / rect.size.x,
			(area.y - ART_MARGIN * 2.0) / rect.size.y)
	fit = minf(fit, ART_MAX_SCALE)
	_art.scale = Vector2(fit, fit)
	_art.position = area * 0.5 - rect.get_center() * fit


func _on_close_pressed() -> void:
	if is_armed():
		super()


func _on_swim_pressed() -> void:
	if not is_armed():
		return
	AudioManager.play_sfx(&"click")
	Progress.equip(_id)
	close()
