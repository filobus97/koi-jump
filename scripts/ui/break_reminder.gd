extends "res://scripts/ui/overlay_screen.gd"
## A kind suggestion to pause, after a long sitting. The game over screen and
## the main menu call offer() at a natural stop; it appears a moment later.
## Back, Esc and "Keep playing" close it.

## "Take a break" was chosen; the owner leads the player to the main menu.
signal break_chosen

## Seconds before it appears, so that a quick "Try Again" is not interrupted.
const SHOW_DELAY := 0.8
## Presses sooner than this after appearing are ignored: they were meant for
## what was on screen before.
const ARM_MSEC := 700
const TEXT := "You have been climbing for %d minutes. The river will still be here after a short rest."

## Returns false while showing it would get in the way. Optional.
var can_show: Callable = Callable()

var _message: Label = null
var _break_button: Button = null
var _delay: Timer = null
var _shown_at: int = 0


func _ready() -> void:
	super()
	# Above the game over screen and the other menus.
	layer = 40
	_title.text = "Time for a break?"
	_title.theme_type_variation = &"HeaderLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_message = Label.new()
	_message.name = "Message"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(PANEL_WIDTH - 100.0, 0)
	_content.add_child(_message)

	_break_button = Button.new()
	_break_button.name = "BreakButton"
	_break_button.text = "Take a break"
	_break_button.custom_minimum_size = Vector2(420, 100)
	_break_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_break_button.pressed.connect(_on_break_pressed)
	_content.add_child(_break_button)
	_close_button.name = "KeepButton"
	_close_button.text = "Keep playing"

	_delay = Timer.new()
	_delay.one_shot = true
	_delay.timeout.connect(_on_delay_over)
	add_child(_delay)


## Show it shortly, if one is due and the setting is on.
func offer() -> void:
	if not is_open() and _wanted():
		_delay.start(SHOW_DELAY)


func is_armed() -> bool:
	return Time.get_ticks_msec() - _shown_at >= ARM_MSEC


func _wanted() -> bool:
	return Settings.break_reminder and GameState.break_clock.is_due() \
			and (not can_show.is_valid() or bool(can_show.call()))


func _on_delay_over() -> void:
	if not is_open() and _wanted():
		open()
		GameState.break_clock.shown()


func _refresh() -> void:
	_shown_at = Time.get_ticks_msec()
	# Read before shown() is called, so it is the time of this sitting.
	_message.text = TEXT % GameState.break_clock.minutes()


## Nothing closes it in the arming time, the Android back button included.
func close() -> void:
	if is_armed():
		super()


func _on_close_pressed() -> void:
	if is_armed():
		super()


func _on_break_pressed() -> void:
	if not is_armed():
		return
	AudioManager.play_sfx(&"click")
	close()
	break_chosen.emit()
