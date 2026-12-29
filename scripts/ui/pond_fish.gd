extends RefCounted
## The picture of one swimmer in the pond view and in cat mode: a node with a
## soft shadow ("Shadow") under the painted fish in its first stage ("Art").
## Both nodes turn with the heading; the node itself only moves.

const KoiArt := preload("res://scripts/koi_art.gd")

## Farthest painted point of the first stage from its origin, in the pixels of a
## run, with the tail swinging and the frog kicking. A circle of this radius holds
## the swimmer at any heading. Measured on the pictures; the colours share "koi".
const REACH := {
	&"salmon": 59.4, &"puffer": 39.3, &"tuna": 61.8, &"swordfish": 66.7,
	&"angler": 60.2, &"frog": 71.1, &"bass": 51.9, &"sole": 42.5,
}
const KOI_REACH := 64.0
## The note (MIDI) of each swimmer, all from the theme's scale (D major pentatonic)
## so that they fit the music and each other: large ones low, small ones high.
const NOTES := {
	&"bass": 62, &"angler": 64, &"swordfish": 66, &"tuna": 69, &"salmon": 71,
	&"kohaku": 74, &"ogon": 76, &"asagi": 78, &"puffer": 81, &"frog": 83, &"sole": 86,
	&"showa": 88, &"tancho": 90,
}
const DEFAULT_NOTE := 74
## The notes the two recordings were made at; the nearer one is played.
const LOW_NOTE := 66
const HIGH_NOTE := 81


## The nodes for `id`, `size` times as large as in a run.
static func make(id: StringName, size: float, shadow_tex: Texture2D) -> Node2D:
	var node := Node2D.new()
	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = shadow_tex
	node.add_child(shadow)
	var art: Node2D = KoiArt.new()
	art.name = "Art"
	art.set("auto_advance", false)
	art.set("keep_all_stages", false)
	node.add_child(art)
	dress(node, id, size)
	return node


## Turns the nodes of make() into the swimmer `id`.
static func dress(node: Node2D, id: StringName, size: float) -> void:
	var shadow: Sprite2D = node.get_node("Shadow")
	var art: Node2D = node.get_node("Art")
	var rect: Rect2 = _rect(id)
	# The sole keeps close to the bottom, so its shadow hardly shows beside it.
	var low: bool = id == &"sole"
	shadow.position = Vector2(5.0, 8.0) if low else Vector2(18.0, 30.0)
	shadow.scale = Vector2(rect.size.x * size * 0.62 / shadow.texture.get_width(),
			rect.size.y * size * 0.9 / shadow.texture.get_height())
	shadow.modulate.a = 0.45 if low else 0.3
	art.scale = Vector2(size, size)
	art.modulate = Color(0.86, 0.9, 0.9) if low else Color.WHITE
	art.call("set_variant", id)


## The radius of the circle that holds all of `id` at `size`.
static func reach_of(id: StringName, size: float) -> float:
	return REACH.get(id, KOI_REACH) * size


## The sound of `id` when it is poked: [effect, pitch].
static func voice_of(id: StringName) -> Array:
	var note: int = NOTES.get(id, DEFAULT_NOTE)
	var low: bool = note - LOW_NOTE < HIGH_NOTE - note
	return [&"pond_low" if low else &"pond_high",
			pow(2.0, (note - (LOW_NOTE if low else HIGH_NOTE)) / 12.0)]


## Half the length of the picture of `id` at `size`.
static func radius_of(id: StringName, size: float) -> float:
	return _rect(id).size.y * size * 0.5


static func _rect(id: StringName) -> Rect2:
	var body: StringName = id if KoiArt.BODIES.has(id) else &"koi"
	return KoiArt.BODIES[body]["rects"][0]
