extends RefCounted
## The optional marks for colour blindness (setting "color_marks"): a line on
## each platform whose pattern tells its kind, and a ring round each pickup.
##
## Drawn by code over the normal art, so there is no second set of pictures. The
## pattern carries the meaning; the colours only help. Each light stroke has a
## dark edge, so it stands out on light and dark places alike.

const EDGE_COLOR := Color("17110d")
const LINE_WIDTH := 5.0
const EDGE_WIDTH := 11.0
## Free space at each end of a platform.
const INSET := 8.0
const ARROW := Vector2(12.0, 10.0)
const WAVE_HEIGHT := 5.0
const WAVES := 3
const WAVE_POINTS := 24
## Space between a pickup's collection radius and its ring.
const RING_GAP := 7.0
const RING_WIDTH := 4.0
const RING_EDGE_WIDTH := 9.0

const SAFE_COLOR := Color.WHITE
const MOVING_COLOR := Color("f0e442")
const BREAKING_COLOR := Color("ffb000")
const SLIPPERY_COLOR := Color("a6e1ff")


## A plain line: ordinary and safe.
static func plain(half_width: float) -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(INSET - half_width, 0.0), Vector2(half_width - INSET, 0.0)])]


## An arrow to both sides: it moves.
static func arrows(half_width: float) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = plain(half_width)
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(side * (half_width - INSET), 0.0)
		lines.append(PackedVector2Array([tip + Vector2(-side * ARROW.x, -ARROW.y), tip,
				tip + Vector2(-side * ARROW.x, ARROW.y)]))
	return lines


## A line broken at the slab's gaps (fractions of the half width): it breaks.
static func dashes(half_width: float, cuts: Array[float]) -> Array[PackedVector2Array]:
	var stops: Array[float] = [-1.0]
	stops.append_array(cuts)
	stops.append(1.0)
	var lines: Array[PackedVector2Array] = []
	for i in stops.size() - 1:
		lines.append(PackedVector2Array([Vector2(stops[i] * half_width + INSET, 0.0),
				Vector2(stops[i + 1] * half_width - INSET, 0.0)]))
	return lines


## A wave: it is slippery.
static func wave(half_width: float) -> Array[PackedVector2Array]:
	var line := PackedVector2Array()
	for i in WAVE_POINTS + 1:
		var t: float = float(i) / WAVE_POINTS
		line.append(Vector2(lerpf(INSET - half_width, half_width - INSET, t),
				sin(t * TAU * WAVES) * WAVE_HEIGHT))
	return [line]


## Draws the lines on `item`, all dark edges first. Call it while it draws.
static func draw_lines(item: CanvasItem, lines: Array[PackedVector2Array], color: Color) -> void:
	for pass_number in 2:
		var width: float = EDGE_WIDTH if pass_number == 0 else LINE_WIDTH
		var paint: Color = EDGE_COLOR if pass_number == 0 else color
		for line in lines:
			item.draw_polyline(line, paint, width, true)
			for end: Vector2 in [line[0], line[line.size() - 1]]:
				item.draw_circle(end, width * 0.5, paint, true, -1.0, true)


## Draws the ring of a pickup with this collection radius.
static func draw_ring(item: CanvasItem, radius: float) -> void:
	for pass_number in 2:
		item.draw_circle(Vector2.ZERO, radius + RING_GAP,
				EDGE_COLOR if pass_number == 0 else SAFE_COLOR, false,
				RING_EDGE_WIDTH if pass_number == 0 else RING_WIDTH, true)
