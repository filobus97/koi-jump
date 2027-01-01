# Koi Jump – architecture

This document describes how the project is put together and the interfaces the
scripts use to talk to each other. Read it before changing gameplay code.

Engine: **Godot 4.7 or newer**, GDScript only, renderer `gl_compatibility`
(works on old phones, desktop and Web).

## Folder layout

```
project.godot            Project settings (autoloads, stretch mode, main scene, app icon)
export_presets.cfg       Export presets for every target platform
scenes/                  .tscn scenes (small; most behaviour lives in scripts)
  game.tscn              One run of the game
  player.tscn            The koi
  platform.tscn          One platform (pooled)
  pickup.tscn            One pickup (pooled)
  background.tscn        Painted backdrop, one set of pictures per biome
  wildlife.tscn          Animals and objects in the background
  foreground_overlay.tscn  Painted side walls, paper grain, vignette
  effects/splash.tscn    Splash
  ui/main_menu.tscn      Main scene
  ui/hud.tscn  ui/pause_menu.tscn  ui/game_over.tscn
  ui/leaderboard_screen.tscn  ui/achievements_screen.tscn  ui/settings_screen.tscn
  ui/shop_screen.tscn    The Fish Pond
  ui/touch_buttons.tscn  On-screen left / right buttons
scripts/                 .gd scripts, mirroring scenes/
  config.gd              Shared gameplay constants
  palette.gd             Shared colours
  biomes.gd              The nine biomes, by height
  steering.gd            All steering input (keys, touch, tilt, buttons)
  koi_art.gd             The painted koi
  wildlife.gd            Spawner for the creatures in wildlife.tscn
  achievements.gd        Achievement definitions (data only)
  species.gd             Fish Pond catalogue (data only)
  game.gd  player.gd  platform.gd  pickup.gd  level_generator.gd
  background.gd  foreground_overlay.gd
  color_marks.gd         Optional line patterns and rings for colour blindness
  effects/               splash.gd, best_marker.gd (record line)
  ui/                    Menus, HUD, overlay screens, name entry, medal, touch buttons, ui_theme.gd
  autoload/game_state.gd     Autoload "GameState": height, save file, input actions
  autoload/settings.gd       Autoload "Settings": comfort and accessibility options
  autoload/progress.gd       Autoload "Progress": achievements, top five, hints, owned fish
  autoload/audio_manager.gd  Autoload "AudioManager": music and sound effects
assets/art/              Painted art, one folder per area (see assets/art/README.md)
assets/audio/            Generated sound effects and music (.wav)
tools/                   Not part of the Godot project (tools/.gdignore)
  art/<area>/            Python scripts that write the SVG sources of the art
  render_art.js          Renders SVG to PNG or WebP (Node.js and Playwright)
  generate_audio.py      Writes the sound effects and music
site/                    The website, not part of the Godot project (site/.gdignore)
tests/                   Headless smoke test and screenshot scene (used by CI and releases)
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
- **Autoloads**, in this order (`project.godot`): `Settings`, `GameState`,
  `Progress`, `AudioManager`. They are available everywhere by name.
- **No physics engine.** The koi and platforms are plain `Node2D`s. `game.gd`
  moves the koi and does a swept "feet crossed the platform top while falling"
  test. This is cheap, deterministic and tunnelling-proof.
- **Art is painted.** Scripts load the textures in `assets/art/<area>/` by name
  (`preload()` or `load()`). The names and sizes that must match a script are
  listed in the generator and in the script's comments, for example `BODIES` in
  `koi_art.gd` and `MARGIN`, `ART_TOP`, `ART_HEIGHT` and `CUTS` in `platform.gd`.
- **Input actions** `move_left`, `move_right` and `pause` (keys, joypad button,
  left stick) are registered in code by `GameState` at start-up, together with
  joypad A (`ui_accept`) and B (`ui_cancel`). They are not stored in `project.godot`.

## Frame flow (`scripts/game.gd`, every physics frame)

`GameState.go_to_game()` shows `ui/loading_screen.gd`, which loads this scene and
stays at least 0.5 s. A run begins only after a few quickly drawn frames
(`SETTLE_*`) and once that screen is gone, so that loading cannot swallow the first
jump. After any hiccup the engine catches up at most 3
steps in one frame (`max_physics_steps_per_frame`); the rest of the time is dropped.

1. `player.step(delta)` – steering (`steering.gd`), gravity, horizontal wrap.
   Crossing the column edge is counted with `Progress.record(&"wrap")`.
2. Pickup test against `generator.pickups` – lotus (spring), wind charm
   (flight), golden scale (currency: `pickup.value` is added to `GameState` and
   `Progress`; a shining one sounds a fifth higher). Pickups go first: a lotus that fires this
   frame skips the platform test, so it wins over a platform under it.
3. Landing test against `generator.platforms`, only while the koi is alive and
   falling – on a hit: `player.bounce()`, `platform.on_bounced(player)`, splash
   effect, sound.
4. Camera follows the koi **upwards only**.
5. `GameState.set_height(...)` updates height and evolution stage, then
   `player.set_evolution(...)` updates the picture.
6. `generator.update(top_y, bottom_y, height_m)` – spawns platforms above the
   screen and recycles the ones that fell below it (object pool).
7. `background.set_scroll(...)` and `wildlife.set_scroll(...)`. Height, biome and
   record events go to `Progress.record(...)`.
8. If the koi is more than `FALL_MARGIN` (80 px) below the bottom of the screen,
   `_end_run()` saves the run. After `GAME_OVER_DELAY` (0.5 s) the game-over
   panel is shown.

## Script interfaces

Everything listed here is relied on by another script. Private helpers start
with an underscore and are not listed.

### `scripts/config.gd` and `scripts/palette.gd`

Constants only; see the files (targets are explained in `BALANCE.md`). In
`config.gd`: `EVOLUTION_HEIGHTS` is `[0, 60, 180, 400, 700]` m with
`EVOLUTION_NAMES` (Koi, Golden Koi, Whiskered Koi, Dragon Koi, Dragon);
`FULL_GOLD_HEIGHT` is 700 m and `MAX_DIFFICULTY_HEIGHT` is 900 m.

### `scripts/biomes.gd`

```gdscript
enum Id { POND, RIVER, GORGE, SUMMIT, SKY, ORBIT, SOLAR, GALAXY, DEEP }
enum Look { WATER, MOUNTAIN, SKY, SPACE }    # platform look
const NAMES: Array[String]                   # shown to the player, indexed by Id
const START_HEIGHTS: Array[float]            # 0, 40, 150, 400, 700, 900, 1100, 1350, 1550 m
const BLEND_METERS := 25.0                   # cross-fade length before the next biome

static func biome_at(height_m: float) -> int
static func blend_at(height_m: float) -> float   # 0..1, how far the next biome has faded in
static func skin_for(biome: int) -> int          # Look for a biome
```

### Autoload `GameState` (`scripts/autoload/game_state.gd`, extends `Node`)

```gdscript
signal height_changed(height_m: int)
signal scales_changed(scales: int)
signal stage_changed(stage: int)        # evolution stage went up
signal sound_changed(sound_on: bool)

# Current run
var height_m: int         # best height reached this run, metres
var scales: int           # golden scales collected this run
var stage: int            # evolution stage, index into Config.EVOLUTION_NAMES
var new_record: bool      # set by end_run()

# Persistent (saved to Config.SAVE_PATH with ConfigFile)
var best_height_m: int
var total_scales: int     # lifetime golden scales
var sound_on: bool
var break_clock: BreakClock   # play time of this sitting (ui/break_clock.gd)

func start_run() -> void                  # zero the run stats, emit signals
func set_height(meters: float) -> void    # only ever increases height_m
func add_scales(amount: int = 1) -> void
func end_run() -> void                    # updates the best height + saves
func gold_amount() -> float               # 0..1, how golden the koi is
func stage_name(for_stage: int = -1, fish: StringName = &"") -> String
                                          # -1 = current stage, &"" = equipped fish
func set_sound_on(on: bool) -> void       # mutes the Master bus, saves, emits
func toggle_sound() -> void
func save_if_unsaved() -> void            # saves only if something is not on disk
func reset_progress() -> void             # zeroes best height and total scales, locks secrets
func go_to_game() -> void                 # unpause + change to scenes/game.tscn
func go_to_menu() -> void                 # unpause + change to scenes/ui/main_menu.tscn
```

### Saving (`scripts/safe_file.gd`)

`koi_jump.cfg`, `progress.json` and `settings.json` are all read and written by
this helper.

- **Write:** text to `<file>.tmp`, read back and compared; then the old file, if
  valid, is renamed over `<file>.bak` and the `.tmp` to the file. On failure the
  good copies stay, a warning is printed and the data stays marked unsaved, so
  the next save or app pause tries again.
- **Read:** the file, else a valid `.tmp`, else the `.bak`. Valid means a JSON
  object; for the cfg: it parses, has no `(` (which could create objects), has
  `progress/total_scales` and `progress/best_height_m` and ends with a line end.
- **Newer versions:** unknown keys, sections, achievement ids, stats, fish and
  leaderboard fields are written back; the game shows the koi for an unknown
  fish, and `version` is never lowered.
- **Running run:** every save (also the one when the app is paused) writes its
  height as the best height if higher, so a killed app keeps the record. A run
  left from the pause menu keeps that height too, with no "New record!" and no
  leaderboard entry.
- `tests/smoke_test.gd` holds the three files as 0.1.0 wrote them. They must
  always load.

### Export and import (`scripts/transfer.gd`, `scripts/ui/progress_group.gd`)

- **File:** `koi-jump-progress-YYYY-MM-DD.json` with `format`
  (`koi-jump-progress`), `format_version` (1), `game_version`, `date`,
  `best_height_m`, `total_scales` and `progress` (the fields of `progress.json`
  that this version knows). No settings, no sound switch, no sitting.
- **Import:** only the JSON parser sees the file, never `ConfigFile`. At most
  256 KB, and every field is checked; anything wrong, or a newer
  `format_version`, refuses the whole file. Unknown fields are dropped. It
  replaces, never merges. No checksum: the leaderboard is local.
- **Swap:** `GameState.import_progress()` writes each new file as `*.import`,
  then the marker `user://import.commit`, then renames them into place.
  `Transfer.recover()` at start-up drops the staged files without a marker and
  finishes the renames with one. A failed write or rename keeps the old files.
- **Undo:** `user://import_undo.json` holds the replaced height, scale count and
  `progress.json` text, until it is used or the next import.
- **After either:** `Progress.reload()` reads without evaluating achievements,
  and `GameState.progress_replaced` refreshes the menu. Not during a run.
- **File window:** Android (system picker, a `content://` address) and Windows,
  macOS and Linux use `DisplayServer` or `FileDialog`. The web downloads the
  file and picks one with an `<input type="file">`. iOS has no file window in
  Godot 4.7, so the buttons are not shown.

### Autoload `Settings` (`scripts/autoload/settings.gd`, extends `Node`)

Stored as JSON in `user://settings.json`. Every value is checked on load; see
Saving below.

```gdscript
signal changed(key: StringName)           # emitted after a value changed

enum ControlMode { AUTO, TILT, DRAG, BUTTONS }
const DEFAULTS: Dictionary                # key -> default value
const RANGES: Dictionary                  # number keys -> Vector2(min, max)
const TEXT_SCALES: Array[float]           # [1.0, 1.15, 1.3]
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

# Keys: control_mode, tilt_sensitivity, invert_tilt, game_speed, music_volume,
# sfx_volume, vibration, high_contrast, reduced_motion, text_scale,
# break_reminder, landing_line, color_marks

func set_value(key: StringName, value: Variant) -> void   # validates, clamps, saves, emits
func reset_to_defaults() -> void
func vibrate(duration_ms: int) -> void    # only on phones, and only if vibration is on
```

The `Music` and `SFX` audio buses are created by `Settings` on start-up.

### Autoload `Progress` (`scripts/autoload/progress.gd`, extends `Node`)

Stored as JSON in `user://progress.json` (see Saving below). Holds achievements, the top five, hints already seen,
the golden scales spent, the owned fish, the equipped one and `seen`: the highest
stage each fish has reached in a run (derived once from the leaderboard and, for
the koi, the best height; cleared by a progress reset). Leaderboard rows
are ordered by height; rows without a valid height are dropped. On load, unknown ids
have no effect, the equipped fish must be owned, the koi is always owned and `spent`
is never more than the scales collected plus achievement prizes (not cut for a
file with ids this version does not know). So after `GameState.reset_progress()` the
fish stay and new scales count again from the next start.

```gdscript
signal achievement_unlocked(id: StringName)
signal stage_seen(id: StringName, stage: int)   # a run reached a new stage
func seen_stage(id: StringName) -> int          # 0 = only the base form
signal balance_changed(balance: int)
signal fish_changed(id: StringName)       # the equipped fish changed

func begin_run() -> void                  # called by game.gd at the start of a run
func end_run() -> void                    # counts the run if the koi gained height; saves
func record(event: StringName, amount: int = 1) -> void   # &"height" takes metres reached
func all_achievements() -> Array[Dictionary]
func is_unlocked(id: StringName) -> bool
func progress_of(id: StringName) -> int
func leaderboard() -> Array[Dictionary]   # {name, height_m, stage, fish}, highest first
func qualifies(height_m: int) -> bool
func add_leaderboard_entry(initials: String, height_m: int, stage: int,
        fish: StringName = &"") -> int    # rank, or -1; &"" = equipped fish
func sanitize_name(raw: String) -> String # up to 3 of A-Z, 0-9, space; blank becomes "KOI"
func has_seen_hint(id: StringName) -> bool
func mark_hint_seen(id: StringName) -> void
func achievement_bonus() -> int           # prizes of the unlocked achievements
func balance() -> int                     # collected + prizes - spent
func owned_fish() -> Array[StringName]    # in shop order, always with the koi
func is_owned(id: StringName) -> bool
func equipped_fish() -> StringName
func buy(id: StringName) -> bool          # pays and owns, saved in one write
func equip(id: StringName) -> bool        # owned fish only
```

`record()` accepts the counters listed in `STATS` in `scripts/achievements.gd`.
The achievements are defined as rows in the same file, with a `reward` in golden
scales. Prizes are derived from what is unlocked, never stored, and do not count
as collected scales. The three shop counters
are read from the owned fish.
Fish in `Species.SECRETS` ("Special" to players, `Species.SPECIAL_NAME`) are listed after `ORDER`, cannot be bought, count for
no achievement and are added with `unlock_secret(id)`. `spend(amount)` takes scales without giving anything
and is not used by any screen.

### Fish catalogue (`scripts/species.gd`)

`ORDER` lists the ids from cheap to dear (prices must strictly rise) and
`ENTRIES` holds name, short name, price and description. Static helpers:
`name_of`, `short_name_of`, `price_of`, `description_of`, `stage_name(id, stage)`,
`article_for(word)`, `mystery_id()`, `is_mystery(id, owned)` and
`pond_order(owned)`, the only source of the Fish Pond order: fish (owned, then for
sale), then the Special ones (found, then locked). The list puts the headings
"Fish" and "Special" above the two groups.

The **last** entry of `ORDER` is the mystery character: until it is owned, the
shop shows no name, picture, description or stages. To add one, append it with a
higher price, add it to `MYSTERY_IDS` (secret achievement) and add its art to
`koi_art.gd`; the previous last entry then shows openly. `FIVE_FISH` is fixed.

### Autoload `AudioManager` (`scripts/autoload/audio_manager.gd`, extends `Node`)

```gdscript
func play_sfx(sfx_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void
func play_music() -> void     # idempotent: does not restart if already playing
func stop_music() -> void
func set_place(biome: int) -> void        # index of Biomes: music layers and effects
func get_place() -> int
func get_layer_gain(index: int) -> float  # 0..1
```

Sound effect names (files `assets/audio/sfx/<name>.wav`):
`bounce`, `spring`, `charm`, `scale`, `crumble`, `slip`, `evolve`, `game_over`,
`click`, `pond_low`, `pond_high`, `pond_drop`.
Music: `assets/audio/music/waterfall_theme.wav`. Streams are loaded at
run time after `ResourceLoader.exists()`, so a missing file only means silence.
`process_mode` is `ALWAYS` so UI clicks work while paused.

Who plays what: `game.gd` → `bounce`, `spring`, `charm`, `scale`, `evolve`,
`game_over`, and `click` for the Android back button; `platform.gd` → `crumble`,
`slip`; `pond_view.gd` and `cat_mode.gd` → `pond_low` or `pond_high` for
a poked fish (`PondFish.voice_of()`: one note of the theme's scale each) and
`pond_drop` for open water; UI scripts → `click`; `main_menu.gd` and `game.gd` call `play_music()`
and `set_place()` (0 in menus and at the start of a run, then each new place).
Effects `spring`, `crumble`, `evolve` and `game_over` also vibrate (see `Settings.vibrate`).

### Player (`scenes/player.tscn`, root `Node2D` "Player", `scripts/player.gd`)

The node's origin is the centre of the koi's body. Child nodes: `Art`
(`koi_art.gd`, the picture) and `Steering` (`steering.gd`, created in `_ready`).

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
func is_slipping() -> bool
func start_charm(duration: float = Config.CHARM_DURATION) -> void
func is_charm_active() -> bool
func set_evolution(stage: int, gold: float) -> void   # plays a flash when the stage rises
func die() -> void
static func tilt_to_axis(accel_x: float) -> float     # see steering.gd
```

The steering axis comes from `steering.gd`. Keyboard and gamepad always count
first. Then the control mode in `Settings` decides the rest: **Auto** uses touch
drag, then tilt on phones; **Tilt** uses the accelerometer only (phones);
**Drag** uses touch only; **Buttons** uses the two on-screen buttons. Mouse
drag steers too, because the project emulates touch from the mouse. Touch is
read in `_unhandled_input`, so taps on UI buttons do not steer the koi. A
finger steers the koi towards its world X; the newest finger wins. All fingers
are forgotten on pause or focus loss.

The Android back button is handled only by `game.gd` during a run: pause,
resume, or (once the game-over panel shows) main menu; with the initials showing,
the first press confirms them. Where an overlay opens another one (credits, pond),
the lower one ignores `close()` until the upper one is gone.

### Steering (`scripts/steering.gd`, child `Steering` of the player)

```gdscript
func read_axis(koi_x: float) -> float     # -1 (left) .. 1 (right) for a koi at world X koi_x
func clear() -> void                      # forgets all fingers and button presses
static func tilt_to_axis(accel_x: float, sensitivity: float = 1.0) -> float
```

It creates the on-screen buttons (`touch_buttons.tscn`) and shows them only in
Buttons mode, and only while the koi can steer.

### Koi picture (`scripts/koi_art.gd`, child `Art` of the player)

The body is one texture on a small mesh, bent by `assets/art/koi/koi.gdshader`.
Textures are `koi_<stage>_<variant>.webp` (variant `kohaku` by default) and the
gold masks `gold_<stage>.png`. `VARIANTS` must hold every id of `species.gd`.
The koi colours share the `&"koi"` entry of `BODIES` (texture rectangles and
shader values per stage); every other character has its own entry and gold masks
`gold_<stage>_<id>.webp`. The shop preview and the screenshots read `BODIES`.

```gdscript
func set_evolution(stage: int, gold: float) -> void   # stage 0..4, gold 0..1
func set_motion(velocity: Vector2) -> void            # leans and stretches with the movement
func play_bounce() -> void
func play_flash() -> void
func set_slipping(on: bool) -> void
func set_charm(on: bool) -> void
func set_wrap_offset(x: float) -> void                # second copy at the column edge
func reset() -> void
func advance(delta: float) -> void                    # the player sets auto_advance = false and calls this
```

### Platform (`scenes/platform.tscn`, root `Node2D` "Platform", `scripts/platform.gd`)

The node's origin is the **top-centre of the landing surface**.

```gdscript
enum Kind { ROCK, LILY_PAD, LOG, CRUMBLING, WET_ROCK }

var kind: int
var half_width: float
var active: bool              # false = cannot be landed on (crumbled / pooled)

func setup(p_kind: int, p_position: Vector2, difficulty: float, biome: int = 0) -> void
                              # (re)initialise; difficulty 0..1; biome is a Biomes.Id
func top_y() -> float
func on_bounced(player: Node2D) -> void   # kind-specific reaction
func deactivate() -> void                 # hide + stop processing (back to the pool)
```

Each platform is painted in one of four skins (water, mountain, sky, space),
chosen by the biome at its height. The shape tells the kind in every skin.

| Kind | Looks like | Behaviour |
|---|---|---|
| `ROCK` | rock (three variants) | static |
| `LILY_PAD` | lily pad | static, dips when bounced on |
| `LOG` | log with red chevrons | drifts left/right, faster with difficulty |
| `CRUMBLING` | slab in four chunks | breaks after one bounce, the chunks fall and fade |
| `WET_ROCK` | glossy wet rock with drips | calls `player.apply_slip()` |

### Pickup (`scenes/pickup.tscn`, root `Node2D` "Pickup", `scripts/pickup.gd`)

```gdscript
enum Kind { LOTUS, WIND_CHARM, GOLD_SCALE }
enum Look { PLAIN, TRIPLE, SHINING }

var kind: int
var radius: float
var active: bool
var value: int               # golden scales it is worth (Config.SCALE_VALUES)
var look: int                # Look: a triple or shining one is worth more

func setup(p_kind: int, p_position: Vector2, p_value: int = 1, p_look: int = Look.PLAIN) -> void
func collect() -> void        # play the pickup animation; wind charms and scales then deactivate, lotus stays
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
func set_seed(seed_value: int) -> void         # fixed seed, used by the screenshot scene
```

Rules: the chain of non-crumbling platforms never has a vertical gap larger
than `Config.MAX_SAFE_GAP`, so the level is always climbable; crumbling
platforms are only ever extras. Lotus springs sit on static platforms. Each
platform takes its skin from the biome at its own height.

### Background (`scenes/background.tscn`, root `CanvasLayer` layer -10, `scripts/background.gd`)

```gdscript
signal mood_changed(biome: int, blend: float)
func set_scroll(camera_y: float, height_m: float) -> void
func show_biome(height_m: float) -> void       # menus: shows that height's scenery and drifts
```

Per biome it draws a sky wash, a large vista painting, side props and accents
(ripples, spray, snow, stars), with parallax. Near the end of a biome the next
one fades in. It joins the group `koi_background`.

### Wildlife (`scenes/wildlife.tscn`, root `CanvasLayer` layer -9, `scripts/wildlife.gd`)

```gdscript
func set_scroll(camera_y: float, height_m: float) -> void
func show_biome(height_m: float) -> void       # menus: the pond drifts slowly
```

`SPECIES` in the script says which creatures appear in which biome. Actors are
pooled, so nothing is created during play. With reduced motion, lively
creatures are left out.

### Foreground overlay (`scenes/foreground_overlay.tscn`, root `CanvasLayer` layer 5)

Painted side walls beside the play column, a vignette and paper grain. The walls
change with the biome; they read it from the `koi_background` group. No API.

### Splash (`scenes/effects/splash.tscn`, root `Node2D`, `scripts/effects/splash.gd`)

```gdscript
func play(color: Color = Palette.WATER) -> void   # animate, then queue_free() after 0.45 s
```

Painted droplets and a ripple, from `assets/art/koi/`.

### Best-height line (`scripts/effects/best_marker.gd`)

```gdscript
func setup(metres: int) -> void   # the caller sets the position
```

A brushed line across the column at the record height. `game.gd` adds it when
the record is above 20 m. Decoration only.

### UI

- `scenes/ui/main_menu.tscn` – root `Control`, `scripts/ui/main_menu.gd`. Play,
  Fish Pond, Leaderboard, Achievements, Settings, Sound and Quit (desktop only). Shows the
  best height and the golden scale balance.
- `scenes/ui/hud.tscn` – root `CanvasLayer` layer 10, `scripts/ui/hud.gd`.
  `signal pause_requested`, `show_hint(id, text)`, `show_biome(biome_name)`.
  Shows height, scales, the evolution meter and a pause button; listens to
  `GameState` signals. A new place, an evolution and the wet rock hint are one
  short line of outlined text under the stats; the newest replaces the older
  one, but a hint is not cut. Achievements are not announced during a run.
- `scenes/ui/pause_menu.tscn` – root `CanvasLayer` layer 20,
  `process_mode = ALWAYS`, `scripts/ui/pause_menu.gd`. `func open() -> void`,
  `func close() -> void`, `func is_open() -> bool`. Sets `get_tree().paused`.
  Resume, Restart, Sound, Settings and Main Menu.
- `scenes/ui/game_over.tscn` – root `CanvasLayer` layer 20,
  `scripts/ui/game_over.gd`. `func show_results() -> void` reads `GameState`.
  Asks for initials when the height makes the top five, then shows the table,
  all achievements unlocked this run (medal, name, prize, total; scrolls after
  three rows), Try Again and Main Menu. When space is short it drops lines,
  shortens the list and finally hides the table.
- `scripts/ui/overlay_screen.gd` – base class of the full-screen screens:
  `open()`, `close()`, `is_open()` and `signal closed`. Its four subclasses,
  `shop_screen.tscn` (the Fish Pond),
  `leaderboard_screen.tscn` (`static func build_table(entries, highlight, detailed)`),
  `achievements_screen.tscn` and `settings_screen.tscn`, are `CanvasLayer`s at
  layer 30 with `process_mode = ALWAYS`.
- `scripts/ui/credits_screen.gd` – overlay (created in code, freed on closing),
  opened from Settings: the licence notices, added over a few frames.
- `scripts/ui/confirm_screen.gd` – overlay that asks before an import or undo,
  with the focus on Cancel.
- `scripts/ui/power.gd` – `static func set_running(on)`: 60 frames per second at
  most and the screen may sleep, except during a run. Called by the main menu,
  the game and the pause menu. `hold_screen(on)` keeps the screen on for cat mode.
- The Fish Pond shows a stage above `Progress.seen_stage(id)` as an ink blot
  without loading its picture, and opens `pond_view.gd` ("Visit your pond").
- `scripts/ui/pond_view.gd` – one screen of water, between title and buttons, with
  all owned swimmers. Each swims anywhere in it, turns away from the edges and is
  never cut off (`PondFish.reach_of`); they cross at a steady depth, shadows in a
  layer below all of them, and only idle ones drift apart. Random places on every
  visit; smaller with many. `scripts/ui/pond_fish.gd` builds one swimmer's nodes
  and holds each one's reach and voice pitch.
  The pond and cat mode emit `sounded(sfx)` for every sound they ask for.
- `scripts/ui/cat_mode.gd` – child of the pond: the note, then the locked game.
  It takes all input while locked (touches by finger index, mouse events are only
  swallowed because the project turns the mouse into a touch), so the pond's
  `close()` does nothing then. It holds the screen on (`power.gd`) and pauses the
  break clock (`GameState.pause_break_clock()` / `resume_break_clock()`).
- A Fish Pond row is one button with a small picture
  (`assets/art/pond/portrait_<id>.webp`, loaded while the screen is open) or, for a
  hidden swimmer, an ink blot; its `accessibility_name` says name and state.
- `scripts/ui/secret_reveal.gd` – overlay (created in code) that shows a found
  secret and why, over the main menu or the results:
  `setup(id, headline, reason)`, then `open()`.
- `scripts/ui/name_entry.gd` – `VBoxContainer` for three initials:
  `setup(initial)`, `initials()` and `signal confirmed(initials)`.
- `scripts/ui/medal.gd` – `TextureRect`: `show_medal(icon, locked)`.
- `scripts/ui/evolution_meter.gd` – `Control`: `set_height(height_m, animate)`,
  `set_fish(id)`; `progress`, `is_dragon()`, `is_glinting()`. Drawn from triangle
  lists at up to 30 fps; still with reduced motion.
- `scripts/ui/break_clock.gd` – `RefCounted` owned by `GameState`: counts play
  time from the monotonic clock. 20 minutes make a reminder due; 5 minutes away
  start a new sitting.
- `scripts/ui/break_reminder.gd` – overlay (layer 40): `offer()` shows it shortly
  if due and `Settings.break_reminder` is on; `signal break_chosen`. Offered by
  `game_over.gd` (after the initials) and `main_menu.gd`.
- `scripts/ui/prize.gd` – `static func line(text, variation)`: text and the scale
  icon.
- `scenes/ui/touch_buttons.tscn` – root `CanvasLayer` layer 9,
  `scripts/ui/touch_buttons.gd`: `get_axis()`, `clear()`, `set_enabled(on)`.
- `scripts/ui/ui_theme.gd` – `static func make_theme() -> Theme`, plus
  `scaled(size)` for sizes that must be overridden. The theme is refilled in
  place when high contrast or text size changes.

## Changing art and audio

Audio: replace the `.wav` files, keeping the names (see [`ASSETS.md`](../ASSETS.md)).

Art: edit the generator script in `tools/art/<area>/`, render it again and keep
the file names and the sizes the scripts expect. See
[`assets/art/README.md`](../assets/art/README.md).
