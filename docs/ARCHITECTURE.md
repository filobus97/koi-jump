# Koi Jump – architecture

This document describes how the project is put together and the interfaces the
scripts use to talk to each other. Read it before changing gameplay code.

Engine: **Godot 4.3 or newer**, GDScript only, renderer `gl_compatibility`
(works on old phones, desktop and Web).

## Folder layout

```
project.godot            Project settings (autoloads, stretch mode, main scene)
export_presets.cfg       Export presets for every target platform
icon.svg                 App icon (original, CC0)
scenes/                  .tscn scenes (small; most behaviour lives in scripts)
  game.tscn              One run of the game
  player.tscn            The koi
  platform.tscn          One platform (pooled)
  pickup.tscn            One pickup (pooled)
  background.tscn        Ink-wash parallax backdrop
  foreground_overlay.tscn  Side cliffs, paper grain, vignette
  effects/splash.tscn    Splash burst
  ui/main_menu.tscn      Main scene
  ui/hud.tscn  ui/pause_menu.tscn  ui/game_over.tscn
scripts/                 .gd scripts, mirroring scenes/
  config.gd              Shared gameplay constants
  palette.gd             Shared colours
  autoload/game_state.gd     Autoload "GameState": score, save file, settings
  autoload/audio_manager.gd  Autoload "AudioManager": music and sound effects
assets/art/              Art (empty for now: all art is drawn in code)
assets/audio/            Generated CC0 sound effects and music (.wav)
tools/                   Helper scripts (audio generator)
tests/                   Headless smoke test used by CI
docs/                    Documentation
```

## Conventions

- **Coordinates.** Pixels, Y points down. Climbing = decreasing Y. The playable
  column is `0 <= x <= Config.WORLD_WIDTH` (720). The viewport is 720 x 1280 by
  design but uses stretch mode `canvas_items` with aspect `expand`, so the real
  viewport can be taller (phones) or wider (desktop windows). Never hard-code
  the viewport size: use `get_viewport_rect().size`. The camera is always
  centred on `x = WORLD_WIDTH / 2`.
- **No `class_name`.** Scripts refer to each other with
  `const Config := preload("res://scripts/config.gd")` style constants, and to
  nodes through plain `Node2D` / `Node` references (duck typing). This keeps the
  project loadable without the editor's global class cache.
- **Autoloads** `GameState` and `AudioManager` are available everywhere by name.
- **No physics engine.** The koi and platforms are plain `Node2D`s. `game.gd`
  moves the koi and does a swept "feet crossed the platform top while falling"
  test. This is cheap, deterministic and tunnelling-proof.
- **Placeholder art is drawn in code** with `_draw()` using `palette.gd`
  colours. To swap in real art, add a `Sprite2D` (or `AnimatedSprite2D`) child
  to the scene and make the script's `_draw()` return early (each drawing script
  exposes `@export var use_placeholder_art := true`).
- **Input actions** `move_left`, `move_right` and `pause` are registered in code
  by `GameState` at start-up (not stored in `project.godot`).

## Frame flow (`scripts/game.gd`, every physics frame)

1. `player.step(delta)` – input, gravity, horizontal wrap.
2. Pickup test against `generator.pickups` – lotus (spring), wind charm
   (flight), golden scale (score). Pickups go first because a lotus sits on
   top of a platform and must win over it.
3. Landing test against `generator.platforms` – on a hit: `player.bounce()`,
   `platform.on_bounced(player)`, splash effect, sound.
4. Camera follows the koi **upwards only**.
5. `GameState.set_height(...)` – updates score and evolution stage.
6. `generator.update(top_y, bottom_y, height_m)` – spawns platforms above the
   screen, recycles the ones that fell below it (object pool).
7. `background.set_scroll(camera_y, height_m)`.
8. If the koi is below the bottom of the screen: game over.

## Script interfaces

Everything listed here is relied on by another script. Private helpers start
with an underscore and are not listed.

### `scripts/config.gd` and `scripts/palette.gd`

Constants only; see the files.

### Autoload `GameState` (`scripts/autoload/game_state.gd`, extends `Node`)

```gdscript
signal score_changed(score: int)
signal scales_changed(scales: int)
signal stage_changed(stage: int)        # evolution stage went up
signal sound_changed(sound_on: bool)

# Current run
var score: int            # height_m + scales * Config.SCALE_SCORE
var height_m: int         # best height reached this run, metres
var scales: int           # golden scales collected this run
var stage: int            # evolution stage, index into Config.EVOLUTION_NAMES
var new_record: bool      # set by end_run()

# Persistent (saved to Config.SAVE_PATH with ConfigFile)
var high_score: int
var best_height_m: int
var total_scales: int     # lifetime golden scales
var sound_on: bool

func start_run() -> void                  # zero the run stats, emit signals
func set_height(meters: float) -> void    # only ever increases height_m
func add_scales(amount: int = 1) -> void
func end_run() -> void                    # updates high score + saves
func gold_amount() -> float               # 0..1, how golden the koi is
func stage_name(for_stage: int = -1) -> String   # -1 = current stage
func set_sound_on(on: bool) -> void       # mutes the Master bus, saves, emits
func toggle_sound() -> void
func go_to_game() -> void                 # unpause + change to scenes/game.tscn
func go_to_menu() -> void                 # unpause + change to scenes/ui/main_menu.tscn
```

### Autoload `AudioManager` (`scripts/autoload/audio_manager.gd`, extends `Node`)

```gdscript
func play_sfx(sfx_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void
func play_music() -> void     # idempotent: does not restart if already playing
func stop_music() -> void
```

Sound effect names (files `assets/audio/sfx/<name>.wav`):
`bounce`, `spring`, `charm`, `scale`, `crumble`, `slip`, `evolve`, `game_over`,
`click`. Music: `assets/audio/music/waterfall_theme.wav`. Streams are loaded at
run time with `load()` after `ResourceLoader.exists()`, so a missing file only
means silence. `process_mode` is `ALWAYS` so UI clicks work while paused.

Who plays what: `game.gd` → `bounce`, `spring`, `charm`, `scale`, `evolve`,
`game_over`; `platform.gd` → `crumble`, `slip`; UI scripts → `click`;
`main_menu.gd` and `game.gd` call `play_music()`.

### Player (`scenes/player.tscn`, root `Node2D` "Player", `scripts/player.gd`)

The node's origin is the centre of the koi's body.

```gdscript
const HALF_WIDTH := 28.0      # half of the collision width
const FEET_OFFSET := 30.0     # feet (tail) are at position.y + FEET_OFFSET

var velocity: Vector2
var prev_feet_y: float        # feet_y() before the last step(); used by the sweep test
var alive: bool
var input_enabled: bool       # false = ignore player input (used by tests / game over)

func reset(start_position: Vector2) -> void
func step(delta: float) -> void           # called by game.gd; NOT _physics_process
func feet_y() -> float
func is_falling() -> bool                 # velocity.y > 0 and no charm active
func bounce(strength: float = Config.JUMP_VELOCITY) -> void   # velocity.y = -strength
func apply_slip() -> void                 # weak steering for Config.SLIP_TIME
func start_charm(duration: float = Config.CHARM_DURATION) -> void
func is_charm_active() -> bool
func set_evolution(stage: int, gold: float) -> void   # redraws / plays a flash when stage rises
func die() -> void
static func tilt_to_axis(accel_x: float) -> float   # -1..1, with dead zone
```

Input, in priority order: keyboard (`move_left` / `move_right`), touch-drag
(the koi steers towards the finger's world X, clamped to the column; the newest
finger wins and all fingers are forgotten on pause or focus loss), tilt
(`Input.get_accelerometer().x`, mobile only). Touch is read in
`_unhandled_input` so taps on UI buttons do not steer the koi.

The Android back button is handled only by `game.gd` during a run: pause,
resume, or (once the game-over panel shows) main menu.

### Platform (`scenes/platform.tscn`, root `Node2D` "Platform", `scripts/platform.gd`)

The node's origin is the **top-centre of the landing surface**.

```gdscript
enum Kind { ROCK, LILY_PAD, LOG, CRUMBLING, WET_ROCK }

var kind: int
var half_width: float
var active: bool              # false = cannot be landed on (crumbled / pooled)

func setup(p_kind: int, p_position: Vector2, difficulty: float) -> void   # (re)initialise; difficulty 0..1
func top_y() -> float
func on_bounced(player: Node2D) -> void   # kind-specific reaction
func deactivate() -> void                 # hide + stop processing (back to the pool)
```

| Kind | Looks like | Behaviour |
|---|---|---|
| `ROCK` | grey ink rock | static |
| `LILY_PAD` | green pad | static, dips when bounced on |
| `LOG` | floating log | drifts left/right, faster with difficulty |
| `CRUMBLING` | cracked rock | breaks after one bounce |
| `WET_ROCK` | dark shiny rock | calls `player.apply_slip()` |

### Pickup (`scenes/pickup.tscn`, root `Node2D` "Pickup", `scripts/pickup.gd`)

```gdscript
enum Kind { LOTUS, WIND_CHARM, GOLD_SCALE }

var kind: int
var radius: float
var active: bool

func setup(p_kind: int, p_position: Vector2) -> void
func collect() -> void        # play the pickup animation; charm/scale then deactivate, lotus stays
func deactivate() -> void
```

### Level generator (`scripts/level_generator.gd`, extends `Node`)

```gdscript
var platforms: Array[Node2D]  # active platforms
var pickups: Array[Node2D]    # active pickups

func setup(platform_parent: Node2D, pickup_parent: Node2D) -> void
func reset(start_position: Vector2) -> void    # recycle everything, build the first screen
func update(top_y: float, bottom_y: float, height_m: float) -> void
func difficulty_for(height_m: float) -> float  # 0..1
```

Rules: the chain of non-crumbling platforms never has a vertical gap larger
than `Config.MAX_SAFE_GAP`, so the level is always climbable; crumbling
platforms are only ever extras. Lotus springs sit on static platforms.

### Background (`scenes/background.tscn`, root `CanvasLayer` layer -10, `scripts/background.gd`)

```gdscript
func set_scroll(camera_y: float, height_m: float) -> void
```

Draws paper, far/near mountains, mist bands and the waterfall with parallax.
Works on its own (main menu) with a slow idle drift.

### Foreground overlay (`scenes/foreground_overlay.tscn`, root `CanvasLayer` layer 5)

Covers everything outside the 720 px column with ink cliffs when the window is
wider than the column, and adds paper grain and a vignette. No API.

### Splash (`scenes/effects/splash.tscn`, root `Node2D`, `scripts/effects/splash.gd`)

```gdscript
func play(color: Color = Palette.WATER) -> void   # animate, then queue_free()
```

### UI

- `scenes/ui/main_menu.tscn` – root `Control`, `scripts/ui/main_menu.gd`. Play,
  sound toggle, quit (desktop only), high score.
- `scenes/ui/hud.tscn` – root `CanvasLayer` layer 10, `scripts/ui/hud.gd`.
  `signal pause_requested`. Shows score, scales, stage banner; listens to
  `GameState` signals.
- `scenes/ui/pause_menu.tscn` – root `CanvasLayer` layer 20,
  `process_mode = ALWAYS`, `scripts/ui/pause_menu.gd`. `func open() -> void`,
  `func close() -> void`, `func is_open() -> bool`. Sets `get_tree().paused`.
- `scenes/ui/game_over.tscn` – root `CanvasLayer` layer 20,
  `scripts/ui/game_over.gd`. `func show_results() -> void` reads `GameState`.
- `scripts/ui/ui_theme.gd` – `static func make_theme() -> Theme`.

## Swapping in real art and audio

See [`ASSETS.md`](../ASSETS.md). Sounds: replace the `.wav` files, keeping the
names. Art: add sprite nodes to the scenes and turn off `use_placeholder_art`.
