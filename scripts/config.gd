extends RefCounted
## Shared gameplay constants for Koi Jump.
##
## Use from any script with:
##     const Config := preload("res://scripts/config.gd")
## and then `Config.GRAVITY`, `Config.WORLD_WIDTH`, ...
##
## Units: pixels and seconds. The Y axis points DOWN (Godot 2D convention), so
## "up the waterfall" means a smaller / more negative Y.

# --- World -------------------------------------------------------------------

## Width of the playable column. The koi wraps around at x = 0 and x = WORLD_WIDTH.
## The viewport may be wider than this (stretch aspect "expand"); the camera is
## always centred on WORLD_WIDTH / 2 and the extra space is covered by side cliffs.
const WORLD_WIDTH := 720.0

## Design height of the viewport. The real height can be larger on tall phones,
## so gameplay code must ask the viewport for its actual size.
const DESIGN_HEIGHT := 1280.0

## How many pixels of climbing count as one metre of height.
const PIXELS_PER_METER := 100.0

# --- Koi physics -------------------------------------------------------------

## Downward acceleration, px/s^2.
const GRAVITY := 2200.0

## Upward speed given by a normal platform bounce, px/s.
## Jump apex = JUMP_VELOCITY^2 / (2 * GRAVITY) ~= 300 px.
const JUMP_VELOCITY := 1150.0

## Upward speed given by a lotus spring, px/s (apex ~= 820 px).
const SPRING_VELOCITY := 1900.0

## Largest vertical gap the generator may leave between two "safe" platforms.
## Kept well below the ~300 px jump apex so every layout is climbable.
const MAX_SAFE_GAP := 235.0

## Horizontal top speed (px/s) and how quickly the koi reaches it (px/s^2).
const MOVE_SPEED := 560.0
const MOVE_ACCEL := 4200.0

## After bouncing on a slippery wet rock the koi steers with this much weaker
## acceleration for SLIP_TIME seconds, so it keeps sliding sideways.
const SLIP_ACCEL := 650.0
const SLIP_TIME := 0.9

## Wind charm ("jetpack"): seconds of flight and upward speed while flying.
const CHARM_DURATION := 2.2
const CHARM_SPEED := 1500.0

# --- Progression (targets and how they were chosen: docs/BALANCE.md) ----------

## Heights (metres) at which the koi evolves, and the name of each stage.
## Stage 0 is the starting koi. The last stage, the dragon, is reached where the
## mountain ends and the sky begins (see biomes.gd).
const EVOLUTION_HEIGHTS: Array[int] = [0, 60, 180, 400, 700]
const EVOLUTION_NAMES: Array[String] = [
	"Koi",
	"Golden Koi",
	"Whiskered Koi",
	"Dragon Koi",
	"Dragon",
]

## Height (metres) at which the koi's body is fully covered in gold scales and
## at which the generator reaches maximum difficulty.
const FULL_GOLD_HEIGHT := 700.0
const MAX_DIFFICULTY_HEIGHT := 900.0

# --- Golden scales -----------------------------------------------------------

## What an ordinary golden scale is worth, by the place it lies in (index =
## Biomes.Id). Scales get rarer higher up (see level_generator.gd) but worth more.
const SCALE_VALUES: Array[int] = [1, 1, 2, 4, 6, 9, 12, 16, 20]

## A shining scale is worth this many ordinary ones of its place.
const SHINING_FACTOR := 5

## A triple scale is worth this many ordinary ones of its place.
const TRIPLE_FACTOR := 3

# --- Files -------------------------------------------------------------------

## Where the best height, golden scales and settings are stored.
const SAVE_PATH := "user://koi_jump.cfg"
