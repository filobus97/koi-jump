# Testing Koi Jump

Test on desktop first: it is the fastest way to see changes, and almost
everything except tilt steering works there.

## 1. Run it

1. Install Godot 4.3 or newer (standard build).
2. `git clone https://github.com/filobus97/koi-jump.git`
3. Open `project.godot` in the Godot project manager. The first import takes a
   few seconds.
4. Press **F5** (Run Project).

## 2. Desktop checklist

**Controls and movement**

- [ ] Left/Right arrows and A/D steer the koi.
- [ ] Mouse click-drag steers too (touch emulation: the koi moves towards the pointer).
- [ ] Leaving the left edge re-enters on the right, and vice versa (horizontal wrap).
- [ ] The koi bounces automatically on every platform.
- [ ] The camera only moves up. Falling below the bottom of the screen ends the run.

**Platforms**

- [ ] Rock: static.
- [ ] Lily pad: static and dips when landed on.
- [ ] Floating log: drifts sideways.
- [ ] Crumbling rock: breaks after one bounce.
- [ ] Wet rock: steering is weak for a moment afterwards.

**Pickups**

- [ ] Lotus spring: big bounce.
- [ ] Wind charm (rare): short flight.
- [ ] Golden scale: +25 score each, scale counter goes up.

**Progress and score**

- [ ] Evolution at 100 m, 300 m, 600 m and 1000 m (Koi → Golden Koi → Whiskered Koi
      → Dragon Koi → Dragon), with a banner and sound.
      Tip: temporarily lower `EVOLUTION_HEIGHTS` in `scripts/config.gd`, for example
      to `[0, 10, 20, 30, 40]`, to see every stage within a minute. Revert it afterwards.
- [ ] Score = metres climbed + 25 x golden scales.

**Menus and saving**

- [ ] Pause with Esc or P and with the HUD button; resume works.
- [ ] Game over screen shows results; **Try Again** restarts a run.
- [ ] Sound on/off toggle works and persists after restarting the game.
- [ ] High score persists after restarting the game.

The save file is `koi_jump.cfg`:

| OS | Location |
|---|---|
| Linux | `~/.local/share/godot/app_userdata/Koi Jump/koi_jump.cfg` |
| Windows | `%APPDATA%\Godot\app_userdata\Koi Jump\koi_jump.cfg` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Koi Jump/koi_jump.cfg` |

Delete it to reset the high score and settings.

**Resolution independence**

- [ ] Resize the window tall and narrow: the playfield grows upward, nothing is cut off.
- [ ] Resize it wide: ink cliffs cover the sides beyond the 720 px column.
- [ ] Try phone aspect ratios with *Project Settings → Display → Window → Size →
      Window Width/Height Override*, or from the command line:

```bash
godot --path . --resolution 540x1170
```

## 3. Running a single scene and debugging

Press **F6** to run the scene open in the editor (for example
`scenes/ui/game_over.tscn`). There is no physics engine in this project, so
*Debug → Visible Collision Shapes* shows nothing; ignore it.

While the game runs, open *Debugger → Monitors* (object count, node count) and
the **Remote** scene tree. Play for a few minutes: the node count should stay
flat (platforms and pickups are pooled and reused). A steadily rising count
means something is leaking.

## 4. Headless smoke test

This plays the game without a window and is what CI runs on every push:

```bash
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn
```

It prints `SMOKE TEST PASSED` and exits with code 0 on success. Any
`SCRIPT ERROR`, `Parse Error` or `Failed to load script` in the output also
counts as a failure in CI.

**Screenshots.** `tests/screenshots.tscn` saves PNG pictures of the menu, a run,
all platforms and pickups, the evolution stages, the pause and game over panels
and tall and wide windows, to review the art and layout. It needs a renderer, so
do not use `--headless`; on a server run it under xvfb with a large virtual
screen. The files go to `$SCREENSHOT_DIR` (default `user://screenshots`), and it
prints `SCREENSHOTS DONE` on success:

```bash
SCREENSHOT_DIR="$PWD/screenshots" xvfb-run -a -s "-screen 0 1280x1600x24" \
  godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 720x1280 res://tests/screenshots.tscn
```

## 5. Then test on mobile

Android: [one-click deploy](EXPORTING.md#android) over USB. iOS: export and run
from Xcode ([instructions](EXPORTING.md#ios)).

On a device, check:

- [ ] Tilt direction is correct and the sensitivity feels right (tune the constant in `scripts/player.gd`).
- [ ] Touch-drag steers the koi.
- [ ] Notch / safe area: HUD is not hidden under cutouts.
- [ ] Android back button pauses the game.
- [ ] Switching to another app pauses the game (or at least does not crash it).
- [ ] The game keeps a steady 60 fps, including on older phones.
- [ ] Portrait orientation stays locked.
