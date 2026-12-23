extends TextureRect
## A painted medal with an emblem on it (achievements screen and results).

const MEDAL := preload("res://assets/art/ui/medal.png")
const LOCKED := preload("res://assets/art/ui/medal_locked.png")
const EMBLEM_PATH := "res://assets/art/ui/emblem_%s.png"
const FALLBACK := &"trophy"
## Emblem position on the medal, as fractions of the medal.
const EMBLEM_RECT := Rect2(0.25, 0.17, 0.5, 0.45)

var _emblem: TextureRect = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_minimum_size = Vector2(84, 96)


## `icon` is the emblem name; unknown names get the trophy.
func show_medal(icon: StringName, locked: bool) -> void:
	texture = LOCKED if locked else MEDAL
	if _emblem == null:
		_emblem = TextureRect.new()
		_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_emblem.anchor_left = EMBLEM_RECT.position.x
		_emblem.anchor_top = EMBLEM_RECT.position.y
		_emblem.anchor_right = EMBLEM_RECT.end.x
		_emblem.anchor_bottom = EMBLEM_RECT.end.y
		add_child(_emblem)
	var path: String = EMBLEM_PATH % icon
	if not ResourceLoader.exists(path):
		path = EMBLEM_PATH % FALLBACK
	_emblem.texture = load(path)
	_emblem.modulate = Color(0.55, 0.55, 0.55) if locked else Color.WHITE
