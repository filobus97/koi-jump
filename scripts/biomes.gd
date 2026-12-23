extends RefCounted
## The journey: which environment the koi is in at a given height.
##
## Use from any script with:
##     const Biomes := preload("res://scripts/biomes.gd")
##
## The koi starts in a pond, follows a river up a mountain, becomes a dragon at
## the summit, and then flies through the sky into ever deeper space.

enum Id { POND, RIVER, GORGE, SUMMIT, SKY, ORBIT, SOLAR, GALAXY, DEEP }

## Look of the platforms. The behaviour of each platform kind never changes.
enum Look { WATER, MOUNTAIN, SKY, SPACE }

## Names shown to the player, indexed by Id.
const NAMES: Array[String] = [
	"Quiet Pond",
	"Salmon River",
	"Waterfall Gorge",
	"Misty Summit",
	"Open Sky",
	"Edge of Space",
	"Solar System",
	"Galaxy",
	"Deep Space",
]

## Height in metres at which each biome starts, indexed by Id.
const START_HEIGHTS: Array[float] = [
	0.0, 40.0, 150.0, 400.0, 700.0, 900.0, 1100.0, 1350.0, 1550.0,
]

## A biome cross-fades into the next over this many metres before its end.
const BLEND_METERS := 25.0


## Biome (Id) at a height in metres.
static func biome_at(height_m: float) -> int:
	var found: int = 0
	for i in START_HEIGHTS.size():
		if height_m >= START_HEIGHTS[i]:
			found = i
	return found


## How far the next biome has faded in at a height: 0 = not at all, 1 = fully.
static func blend_at(height_m: float) -> float:
	var next: int = biome_at(height_m) + 1
	if next >= START_HEIGHTS.size():
		return 0.0
	var fade_start: float = START_HEIGHTS[next] - BLEND_METERS
	return smoothstep(0.0, 1.0, clampf((height_m - fade_start) / BLEND_METERS, 0.0, 1.0))


## Platform look (Look) used in a biome.
static func skin_for(biome: int) -> int:
	if biome <= Id.GORGE:
		return Look.WATER
	if biome == Id.SUMMIT:
		return Look.MOUNTAIN
	if biome == Id.SKY:
		return Look.SKY
	return Look.SPACE
