extends "res://scripts/ui/overlay_screen.gd"
## The Fish Pond: a preview of the selected swimmer in all five stages, the
## catalogue in two groups ("Fish", then "Special"; see Species.pond_order), and
## one button to buy or swim. Golden scales only. The mystery character stays
## hidden until it is bought; a Special one is not for sale and shows as "???"
## until it is owned. A later stage stays an ink blot until a run has reached it
## with that fish.

const Palette := preload("res://scripts/palette.gd")
const Species := preload("res://scripts/species.gd")
const KoiArt := preload("res://scripts/koi_art.gd")
const RippleTex := preload("res://assets/art/koi/fx_ripple.webp")
const Config := preload("res://scripts/config.gd")

const PondView := preload("res://scripts/ui/pond_view.gd")
const Prize := preload("res://scripts/ui/prize.gd")

## Small side view of a swimmer's first form, nose right.
const PORTRAIT_PATH := "res://assets/art/pond/portrait_%s.webp"
const PICTURE_SIZE := Vector2(110, 66)
## Paper edge round the picture, so it reads on any row look.
const CARD_EDGE := 4.0
const PREVIEW_HEIGHT := 260.0
## The preview gives way down to this before the list gets too short.
const PREVIEW_MIN_HEIGHT := 150.0
const PREVIEW_MARGIN := 12.0
const PREVIEW_MAX_SCALE := 2.2
## Gold shown per stage, as at the height where the stage starts.
const PREVIEW_GOLD: Array[float] = [0.0, 0.12, 0.3, 0.6, 1.0]
const STAGE_BUTTON_HEIGHT := 92.0
## Row height at the normal and at the largest text size.
const ROW_HEIGHT := 116.0
const ROW_HEIGHT_LARGE := 128.0
const ROW_GAP := 8.0
const FISH_HEADING := "Fish"
const ROW_FONT := 30
const STATE_FONT := 26
## Rows in view that are always kept, whatever the text size.
const LIST_MIN_ROWS := 1.5
const LIST_MAX_HEIGHT := 640.0
## A second tap sooner than this does not count, so a double tap cannot buy.
const CONFIRM_ARM_MSEC := 350
## Seconds the mystery takes to appear (not with reduced motion).
const REVEAL_TIME := 0.8
## The ink blot: x, y (from the centre of the preview) and radius of each drop.
const BLOT: Array[Vector3] = [
	Vector3(0, 0, 84), Vector3(-58, -34, 44), Vector3(52, -46, 36), Vector3(62, 34, 48),
	Vector3(-44, 52, 40), Vector3(-116, 8, 14), Vector3(112, -18, 10), Vector3(16, -104, 9),
	Vector3(128, 62, 7), Vector3(-92, -78, 8),
]

var _selected: StringName = Species.DEFAULT
var _stage := 0
## True after the first tap on "Buy".
var _confirming := false
var _confirm_at := 0

var _balance: Label = null
var _preview: Control = null
var _art: Node2D = null
var _blot: Control = null
var _previous_button: Button = null
var _next_button: Button = null
var _stage_label: Label = null
var _description: Label = null
var _buy_button: Button = null
var _pond_button: Button = null
## The visit to the pond, only there while it is open.
var _pond: PondView = null
var _scroll: ScrollContainer = null
var _rows: Dictionary = {}   # id -> Button
## id -> the widgets inside its row.
var _parts: Dictionary = {}
var _row_box: VBoxContainer = null
## The labels above the two groups. They take neither touches nor focus.
var _fish_heading: Label = null
var _special_heading: Label = null
## True until the list has been laid out again after rows changed places.
var _reordered := false
var _reveal: Tween = null


func _ready() -> void:
	super()
	_title.text = "Fish Pond"
	_build()
	Progress.balance_changed.connect(_on_balance_changed)
	var panel: Control = _root.find_child("Panel", true, false)
	panel.minimum_size_changed.connect(_fit_list, CONNECT_DEFERRED)
	get_viewport().size_changed.connect(_fit_list, CONNECT_DEFERRED)


func open() -> void:
	super()
	_fit_list.call_deferred()
	(_rows[_selected] as Button).grab_focus()
	# The list has no size yet, so scroll to the row again after the layout.
	_show_selected_row.call_deferred()


func close() -> void:
	_confirming = false
	# The Android back button reaches both screens; only the pond closes.
	if _pond != null:
		return
	_end_reveal()
	if _art != null:
		_art.set("auto_advance", false)
	# The pictures are only kept while the screen is open.
	for parts: Dictionary in _parts.values():
		(parts["picture"] as TextureRect).texture = null
	super()


# --- Building ---------------------------------------------------------------------

func _build() -> void:
	_content.add_theme_constant_override("separation", 10)

	_balance = _text(_content, "Balance", &"")

	_preview = Control.new()
	_preview.name = "Preview"
	_preview.custom_minimum_size = Vector2(0, PREVIEW_HEIGHT)
	_preview.clip_contents = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.draw.connect(_draw_water)
	_preview.resized.connect(_place_art)
	_content.add_child(_preview)
	_art = KoiArt.new()
	_art.name = "Art"
	_art.set("auto_advance", false)
	_art.set("keep_all_stages", false)
	_preview.add_child(_art)
	_build_blot()

	var stages := HBoxContainer.new()
	stages.add_theme_constant_override("separation", 10)
	_content.add_child(stages)
	_previous_button = _stage_button(stages, "PreviousStage", "<", -1)
	_stage_label = _text(stages, "StageName", &"SmallLabel")
	_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_button = _stage_button(stages, "NextStage", ">", 1)

	_description = _text(_content, "Description", &"SmallLabel")

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.custom_minimum_size = Vector2(0, ROW_HEIGHT * LIST_MIN_ROWS)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	# A small finger movement still counts as a tap, a larger one scrolls.
	_scroll.scroll_deadzone = 12
	_content.add_child(_scroll)
	# Emitted when the scroll range is up to date, not on scrolling.
	_scroll.get_v_scroll_bar().changed.connect(_show_selected_row, CONNECT_DEFERRED)

	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(ROW_GAP))
	_scroll.add_child(rows)
	_row_box = rows
	rows.sort_children.connect(_on_rows_sorted, CONNECT_DEFERRED)
	_fish_heading = _heading(rows, "FishHeading", FISH_HEADING)
	_special_heading = _heading(rows, "SpecialHeading", Species.SPECIAL_NAME)
	var group := ButtonGroup.new()
	for id in Species.shop_ids():
		var row := Button.new()
		row.name = "Fish_%s" % id
		row.toggle_mode = true
		row.button_group = group
		# PASS lets a drag on the row scroll the list.
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.pressed.connect(_on_row_pressed.bind(id))
		row.focus_entered.connect(_reveal_heading.bind(id), CONNECT_DEFERRED)
		rows.add_child(row)
		_rows[id] = row
		_parts[id] = _build_row(row)

	_buy_button = Button.new()
	_buy_button.name = "BuyButton"
	_buy_button.custom_minimum_size = Vector2(420, 96)
	_buy_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_buy_button.pressed.connect(_on_buy_pressed)
	_content.add_child(_buy_button)
	_build_pond_button()


func _heading(parent: Control, node_name: String, text: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## Picture on the left, name above price or state on the right. Nothing in the
## row takes the touch, so a tap selects and a drag scrolls.
func _build_row(row: Button) -> Dictionary:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 20)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 24.0
	line.offset_right = -16.0
	row.add_child(line)

	var card := Control.new()
	card.name = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = PICTURE_SIZE + Vector2.ONE * CARD_EDGE * 2.0
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.draw.connect(_draw_card.bind(card))
	line.add_child(card)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = Vector2.ONE * CARD_EDGE
	picture.size = PICTURE_SIZE
	card.add_child(picture)
	var blot := Control.new()
	blot.name = "RowBlot"
	blot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blot.draw.connect(_draw_row_blot.bind(blot))
	card.add_child(blot)
	var mark := Label.new()
	mark.name = "RowMark"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blot.add_child(mark)

	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	var title := Label.new()
	title.name = "RowName"
	title.clip_text = true
	words.add_child(title)
	var state: HBoxContainer = Prize.line("")
	words.add_child(state)

	var parts := {"card": card, "picture": picture, "blot": blot, "mark": mark,
			"name": title, "state": state.get_node("Amount"), "icon": state.get_child(1)}
	row.draw.connect(_colour_row.bind(row, parts))
	return parts


## Light text on the dark look of a selected or held row.
func _colour_row(row: Button, parts: Dictionary) -> void:
	var dark: bool = row.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	var high: bool = UITheme.high_contrast()
	var colour: Color = Color.BLACK if high else Palette.INK
	if dark:
		colour = Color.WHITE if high else Palette.PAPER
	for label: Label in [parts["name"], parts["state"]]:
		if not label.has_theme_color_override("font_color") \
				or label.get_theme_color("font_color") != colour:
			label.add_theme_color_override("font_color", colour)


func _draw_card(card: Control) -> void:
	var box := StyleBoxFlat.new()
	var high: bool = UITheme.high_contrast()
	box.bg_color = Color.WHITE if high else Palette.PAPER
	box.border_color = Color.BLACK if high else Palette.INK
	box.set_border_width_all(3 if high else 2)
	box.set_corner_radius_all(12)
	card.draw_style_box(box, Rect2(Vector2.ZERO, card.size))


## The preview's ink blot, small.
func _draw_row_blot(blot: Control) -> void:
	var color: Color = Color.BLACK if UITheme.high_contrast() else Palette.INK
	var centre: Vector2 = blot.size * 0.5
	for drop: Vector3 in BLOT.slice(0, 5):
		blot.draw_circle(centre + Vector2(drop.x, drop.y) * 0.34, drop.z * 0.34, color)


## Name, price or state and picture of one row. A hidden swimmer gets the blot,
## and its picture is not loaded.
func _fill_row(id: StringName) -> void:
	var row: Button = _rows[id]
	var parts: Dictionary = _parts[id]
	var secret: bool = _is_locked_secret(id)
	var hidden: bool = _is_hidden(id)
	var shown_name: String = "Mystery" if hidden else Species.name_of(id)
	if secret:
		shown_name = "???"
	var state: String = "%d" % Species.price_of(id)
	var spoken: String = "%d scales" % Species.price_of(id)
	var for_sale: bool = not Progress.is_owned(id)
	if Progress.equipped_fish() == id:
		state = "Swimming"
		spoken = state
	elif not for_sale:
		state = "Owned"
		spoken = state
	(parts["name"] as Label).text = shown_name
	(parts["state"] as Label).text = "" if secret else state
	# Without a second line, the "???" sits in the middle of the row.
	((parts["state"] as Label).get_parent() as Control).visible = not secret
	(parts["icon"] as Control).visible = for_sale and not secret
	row.accessibility_name = "???" if secret else "%s - %s" % [shown_name, spoken]

	(parts["blot"] as Control).visible = hidden
	(parts["mark"] as Label).text = "???" if secret else "?"
	var picture: TextureRect = parts["picture"]
	picture.visible = not hidden
	if hidden:
		picture.texture = null
	elif picture.texture == null:
		picture.texture = load(PORTRAIT_PATH % id) as Texture2D


## Sizes that follow the text size setting, which may have changed.
func _style_rows() -> void:
	var height: float = _row_height()
	var high: bool = UITheme.high_contrast()
	for id: StringName in _rows:
		var row: Button = _rows[id]
		var parts: Dictionary = _parts[id]
		row.custom_minimum_size = Vector2(0, height)
		(parts["name"] as Label).add_theme_font_size_override("font_size", UITheme.scaled(ROW_FONT))
		(parts["state"] as Label).add_theme_font_size_override("font_size", UITheme.scaled(STATE_FONT))
		(parts["mark"] as Label).add_theme_font_size_override("font_size", UITheme.scaled(STATE_FONT))
		(parts["mark"] as Label).add_theme_color_override("font_color",
				Color.WHITE if high else Palette.PAPER)
		(parts["icon"] as Control).custom_minimum_size = Vector2.ONE * UITheme.scaled(Prize.ICON_SIZE)
		(parts["card"] as Control).queue_redraw()
		(parts["blot"] as Control).queue_redraw()
		row.queue_redraw()


func _row_height() -> float:
	return roundf(remap(UITheme.text_scale(), 1.0, 1.3, ROW_HEIGHT, ROW_HEIGHT_LARGE))


## The top heading comes on top of the rows, so it costs none of them.
func _list_min_height() -> float:
	return ceilf(_row_height() * LIST_MIN_ROWS + ROW_GAP + _heading_height())


func _heading_height() -> float:
	return _fish_heading.get_combined_minimum_size().y + ROW_GAP


## Back and "Visit your pond" share the bottom line, so the list keeps its room.
func _build_pond_button() -> void:
	var box: Node = _close_button.get_parent()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(line)
	box.remove_child(_close_button)
	line.add_child(_close_button)
	_close_button.custom_minimum_size.x = 180.0
	_pond_button = Button.new()
	_pond_button.name = "PondButton"
	_pond_button.text = "Visit your pond"
	_pond_button.custom_minimum_size = Vector2(340, 96)
	_pond_button.pressed.connect(_on_pond_pressed)
	line.add_child(_pond_button)


## An ink blot with a question mark, over the water.
func _build_blot() -> void:
	_blot = Control.new()
	_blot.name = "Blot"
	_blot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blot.draw.connect(_draw_blot)
	_blot.visible = false
	_preview.add_child(_blot)
	var mark := Label.new()
	mark.name = "Mark"
	mark.text = "?"
	mark.theme_type_variation = &"BigLabel"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blot.add_child(mark)


func _text(parent: Control, node_name: String, variation: StringName) -> Label:
	var label := Label.new()
	label.name = node_name
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _stage_button(parent: Control, node_name: String, text: String, step: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(96, STAGE_BUTTON_HEIGHT)
	button.pressed.connect(_on_stage_pressed.bind(step))
	parent.add_child(button)
	return button


# --- Showing ----------------------------------------------------------------------

## Called on every open(): starts at the fish that is swimming.
func _refresh() -> void:
	_selected = Progress.equipped_fish()
	_stage = 0
	_confirming = false
	_end_reveal()
	# The text size may have changed since the last time.
	_style_rows()
	var mark: Label = _blot.get_node("Mark")
	mark.add_theme_color_override("font_color", Color.WHITE if UITheme.high_contrast() else Palette.PAPER)
	_art.set("auto_advance", not UITheme.reduced_motion())
	_pond_button.add_theme_font_size_override("font_size", UITheme.scaled(ROW_FONT))
	_update()
	_preview.queue_redraw()
	_blot.queue_redraw()


## The highest stage a run has reached with this fish; 0 is the base form.
func _seen_stage(id: StringName) -> int:
	return Progress.seen_stage(id)


func _how_to_see(id: StringName) -> String:
	var metres: int = Config.EVOLUTION_HEIGHTS[_stage]
	if not Progress.is_owned(id):
		return "Get this fish, then reach %d m to see it." % metres
	return "Reach %d m as the %s to see this form." % [metres, Species.short_name_of(id).to_lower()]


func _is_hidden(id: StringName) -> bool:
	return Species.is_mystery(id, Progress.owned_fish()) or _is_locked_secret(id)


func _is_locked_secret(id: StringName) -> bool:
	return Species.is_secret(id) and not Progress.is_owned(id)


func _update() -> void:
	_balance.text = "You have %s" % _scales_text(Progress.balance())
	_order_rows()

	for id: StringName in _rows:
		_fill_row(id)
		(_rows[id] as Button).set_pressed_no_signal(id == _selected)

	var hidden: bool = _is_hidden(_selected)
	var unseen: bool = not hidden and _stage > _seen_stage(_selected)
	_art.visible = not hidden and not unseen
	_blot.visible = hidden or unseen or (_reveal != null and _reveal.is_running())
	_previous_button.visible = not hidden
	_next_button.visible = not hidden
	if hidden:
		# Nothing of the character is loaded or written down.
		var secret: bool = _is_locked_secret(_selected)
		_stage_label.text = "???" if secret else "Mystery"
		_description.text = "Found by playing, not bought." if secret else "???"
		(_blot.get_node("Mark") as Label).text = "???" if secret else "?"
	else:
		if not unseen:
			_art.call("set_variant", _selected)
			_art.call("set_evolution", _stage, PREVIEW_GOLD[_stage])
			# Drawn once even when it stands still.
			_art.call("advance", 0.0)
			_place_art()
		(_blot.get_node("Mark") as Label).text = "?"
		_stage_label.text = "%s\nStage %d of %d" % [
				"???" if unseen else Species.stage_name(_selected, _stage),
				_stage + 1, KoiArt.STAGE_COUNT]
		_previous_button.disabled = _stage <= 0
		_next_button.disabled = _stage >= KoiArt.STAGE_COUNT - 1
		_description.text = _how_to_see(_selected) if unseen else Species.description_of(_selected)
	_update_buy_button()
	_link_focus()


func _update_buy_button() -> void:
	var price: int = Species.price_of(_selected)
	_buy_button.disabled = false
	if _is_locked_secret(_selected):
		_buy_button.text = "Not for sale"
		_buy_button.disabled = true
	elif Progress.equipped_fish() == _selected:
		_buy_button.text = "Swimming now"
		_buy_button.disabled = true
	elif Progress.is_owned(_selected):
		_buy_button.text = "Swim as this"
	elif price > Progress.balance():
		_buy_button.text = "Needs %d scales" % price
		_buy_button.disabled = true
	elif _confirming:
		_buy_button.text = "Tap again to buy"
	else:
		_buy_button.text = "Buy, %d scales" % price


func _scales_text(count: int) -> String:
	return "1 golden scale" if count == 1 else "%d golden scales" % count


## Centres the current stage in the water and makes it as large as fits.
func _place_art() -> void:
	var area: Vector2 = _preview.size
	if area.x <= 0.0 or area.y <= 0.0:
		return
	# The koi colours share one body shape; every other variant has its own.
	var body: StringName = _selected if KoiArt.BODIES.has(_selected) else &"koi"
	var rect: Rect2 = KoiArt.BODIES[body]["rects"][_stage]
	var fit: float = minf((area.x - PREVIEW_MARGIN * 2.0) / rect.size.x,
			(area.y - PREVIEW_MARGIN * 2.0) / rect.size.y)
	fit = minf(fit, PREVIEW_MAX_SCALE)
	_art.scale = Vector2(fit, fit)
	_art.position = area * 0.5 - rect.get_center() * fit


## A small patch of water with two still ripples.
func _draw_water() -> void:
	var box := StyleBoxFlat.new()
	var high: bool = UITheme.high_contrast()
	box.bg_color = Color.WHITE if high else Palette.WATER
	box.border_color = Color.BLACK if high else Palette.TEAL_DEEP
	box.set_border_width_all(4)
	box.set_corner_radius_all(24)
	_preview.draw_style_box(box, Rect2(Vector2.ZERO, _preview.size))
	if high:
		return
	for place: Vector3 in [Vector3(0.2, 0.3, 150.0), Vector3(0.78, 0.72, 200.0)]:
		var size := Vector2(place.z, place.z * RippleTex.get_height() / float(RippleTex.get_width()))
		var at := Vector2(_preview.size.x * place.x, _preview.size.y * place.y)
		_preview.draw_texture_rect(RippleTex, Rect2(at - size * 0.5, size), false,
				Color(Palette.TEAL_DEEP, 0.35))


func _draw_blot() -> void:
	var color: Color = Color.BLACK if UITheme.high_contrast() else Palette.INK
	var centre: Vector2 = _blot.size * 0.5
	for drop in BLOT:
		_blot.draw_circle(centre + Vector2(drop.x, drop.y), drop.z, color)


## The blot fades away and the new character comes through.
func _start_reveal() -> void:
	_end_reveal()
	if UITheme.reduced_motion():
		return
	_art.modulate.a = 0.0
	_blot.visible = true
	_reveal = create_tween().set_parallel(true)
	_reveal.tween_property(_blot, "modulate:a", 0.0, REVEAL_TIME)
	_reveal.tween_property(_art, "modulate:a", 1.0, REVEAL_TIME)
	_reveal.chain().tween_callback(_blot.hide)


func _end_reveal() -> void:
	if _reveal != null:
		_reveal.kill()
		_reveal = null
	if _blot != null:
		_blot.modulate.a = 1.0
		_art.modulate.a = 1.0


## Gives the list the height that is left, so the panel fits the screen. When
## that is too little, the preview gets smaller rather than the rows.
func _fit_list() -> void:
	if not visible:
		return
	var panel: Control = _root.find_child("Panel", true, false)
	var room: float = minf(_root.get_viewport_rect().size.y, MAX_HEIGHT) - 8.0
	var shared: float = room - panel.get_combined_minimum_size().y \
			+ _scroll.custom_minimum_size.y + _preview.custom_minimum_size.y
	# About 2.5 rows at normal text size, fewer as the text grows.
	var rows: float = remap(UITheme.text_scale(), 1.0, 1.3, 2.5, LIST_MIN_ROWS)
	var wanted: float = _row_height() * rows + ROW_GAP * floorf(rows) + _heading_height()
	var preview: float = clampf(floorf(shared - wanted), PREVIEW_MIN_HEIGHT, PREVIEW_HEIGHT)
	var height: float = clampf(floorf(shared - preview), _list_min_height(), LIST_MAX_HEIGHT)
	if absf(preview - _preview.custom_minimum_size.y) >= 1.0:
		_preview.custom_minimum_size.y = preview
	if absf(height - _scroll.custom_minimum_size.y) >= 1.0:
		_scroll.custom_minimum_size.y = height


## Puts the headings and rows in the order of Species.pond_order(). Moving a row
## keeps its focus; only the focus links need to follow.
func _order_rows() -> void:
	var nodes: Array[Control] = [_fish_heading]
	for id in Species.pond_order(Progress.owned_fish()):
		if Species.is_secret(id) and not nodes.has(_special_heading):
			nodes.append(_special_heading)
		nodes.append(_rows[id])
	for i in nodes.size():
		if nodes[i].get_index() != i:
			_row_box.move_child(nodes[i], i)
			_reordered = true


func _on_rows_sorted() -> void:
	if _reordered:
		_reordered = false
		_show_selected_row()


## The list changes height with the texts above it; keep the selected row in view.
func _show_selected_row() -> void:
	if visible:
		_reveal_heading(_selected)
		_scroll.ensure_control_visible(_rows[_selected])


## The first row of a group brings its heading into view with it.
func _reveal_heading(id: StringName) -> void:
	if not visible:
		return
	var row: Button = _rows[id]
	var before: Node = _row_box.get_child(maxi(row.get_index() - 1, 0))
	if before == _fish_heading or before == _special_heading:
		_scroll.ensure_control_visible(before as Control)
		_scroll.ensure_control_visible(row)


## Up and down walk through the list, the main button and Back.
func _link_focus() -> void:
	var list: Array[Button] = []
	for id in Species.pond_order(Progress.owned_fish()):
		list.append(_rows[id])
	var selected: Button = _rows[_selected]
	var top: Control = _previous_button if _previous_button.visible else _buy_button
	for i in list.size():
		var row: Button = list[i]
		var above: Control = top if i == 0 else list[i - 1]
		var below: Control = _buy_button if i + 1 == list.size() else list[i + 1]
		row.focus_neighbor_top = row.get_path_to(above)
		row.focus_neighbor_bottom = row.get_path_to(below)
		row.focus_neighbor_right = row.get_path_to(_buy_button)
	# A disabled stage button can still hold the focus, so the path never breaks.
	for button: Button in [_previous_button, _next_button]:
		button.focus_neighbor_bottom = button.get_path_to(selected)
	_buy_button.focus_neighbor_top = _buy_button.get_path_to(selected)
	_buy_button.focus_neighbor_bottom = _buy_button.get_path_to(_close_button)
	_close_button.focus_neighbor_top = _close_button.get_path_to(_buy_button)
	_close_button.focus_neighbor_right = _close_button.get_path_to(_pond_button)
	_pond_button.focus_neighbor_left = _pond_button.get_path_to(_close_button)
	_pond_button.focus_neighbor_top = _pond_button.get_path_to(_buy_button)


# --- Actions ----------------------------------------------------------------------

func _on_row_pressed(id: StringName) -> void:
	AudioManager.play_sfx(&"click")
	if id != _selected:
		_stage = 0
	_selected = id
	_confirming = false
	_end_reveal()
	_update()


func _on_stage_pressed(step: int) -> void:
	AudioManager.play_sfx(&"click")
	_stage = clampi(_stage + step, 0, KoiArt.STAGE_COUNT - 1)
	_end_reveal()
	_update()


func _on_buy_pressed() -> void:
	if _is_locked_secret(_selected):
		return
	if Progress.is_owned(_selected):
		AudioManager.play_sfx(&"click")
		Progress.equip(_selected)
	elif not _confirming:
		AudioManager.play_sfx(&"click")
		_confirming = true
		_confirm_at = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - _confirm_at < CONFIRM_ARM_MSEC:
		return
	else:
		_confirming = false
		var was_hidden: bool = _is_hidden(_selected)
		if Progress.buy(_selected):
			AudioManager.play_sfx(&"scale")
			Progress.equip(_selected)
			if was_hidden:
				_stage = 0
				_start_reveal()
	_update()


func _on_pond_pressed() -> void:
	if _pond != null:
		return
	AudioManager.play_sfx(&"click")
	_pond = PondView.new()
	_pond.name = "PondView"
	add_child(_pond)
	_pond.closed.connect(_on_pond_closed)
	_pond.open()


func _on_pond_closed() -> void:
	_pond.queue_free()
	# Kept until after this frame's back press has been handled.
	_forget_pond.call_deferred()


func _forget_pond() -> void:
	_pond = null
	if visible:
		_pond_button.grab_focus()


func _on_focus_changed(control: Control) -> void:
	if _pond == null:
		super(control)


func _on_balance_changed(_value: int) -> void:
	if visible:
		_update()
