extends RefCounted
## A line of text followed by the golden scale icon, for achievement prizes.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const ICON := preload("res://assets/art/ui/icon_scale.png")
const ICON_SIZE := 34.0


static func line(text: String, variation: StringName = &"SmallLabel") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Prize"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.name = "Amount"
	label.theme_type_variation = variation
	label.text = text
	row.add_child(label)
	var icon := TextureRect.new()
	icon.texture = ICON
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * UITheme.scaled(ICON_SIZE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	return row
