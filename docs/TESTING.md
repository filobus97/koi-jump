# Testing Koi Jump

Test on desktop first: it is the fastest way to see changes, and almost
everything except tilt steering works there.

## 1. Run it

1. Install Godot 4.7 or newer (standard build).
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
- [ ] Wet rock: glossy blue; steering is weak for a moment and the koi drips. The
      "Slippery!" hint appears the first time only.
- [ ] Platforms look different in the lower biomes, on the summit, in the sky and
      in space.

**Pickups**

- [ ] Lotus spring: big bounce.
- [ ] Wind charm (rare): short flight.
- [ ] Golden scale: the counter goes up by its value (1 low down, more higher
      up). A shining scale lies off the path, is worth five times as much and
      sounds higher.

**Progress**

- [ ] Evolution at 60 m, 180 m, 400 m and 700 m (Koi → Golden Koi → Whiskered Koi
      → Dragon Koi → Dragon), with a short line and sound.
      Tip: temporarily lower `EVOLUTION_HEIGHTS` in `scripts/config.gd`, for example
      to `[0, 10, 20, 30, 40]`, to see every stage within a minute. Revert it afterwards.
- [ ] Biomes change at 40, 150, 400, 700, 900, 1100, 1350 and 1550 m
      (`scripts/biomes.gd`), with a short line under the
      stats that covers no platforms.
- [ ] The HUD shows only the height, the scales and the evolution fish, which
      grows, glints at each stage and becomes an undulating dragon (still with
      reduced motion).
- [ ] No achievement notice appears during a run. The results screen lists all of
      the run with prizes (the list scrolls by finger after three rows), and the
      Fish Pond balance includes the prizes.
- [ ] A line marks your best height (above 20 m).

**Your pond** (Fish Pond, "Visit your pond"; try it on a real phone)

- [ ] All owned fish swim in one screen, never under the title or buttons and never
      cut off; they cross, visit every part and do not hug the edges.
- [ ] Each visit starts differently, also with every fish owned.
- [ ] A tap on a fish makes it dart, plays its own soft note and shows its
      name; open water gives a small drop; untouched, the pond is quiet. Left and right pick a fish, up and down
      move between pond and buttons. No sound with effects off or after Back.

**Cat mode** (your pond, button "Cat mode"; try it on a real phone)

- [ ] The note comes first; "Not now" and Back return to the pond.
- [ ] Locked: only fish, water and a pale paw. Taps and several fingers only
      make ripples; Android back does nothing; the screen stays on.
- [ ] Hold the paw until the circle shows and swipe into it: it unlocks. A tap,
      a short hold, a lifted finger or a wild swipe does not. Holding Esc or B works.
- [ ] Fish leave and return; the screen is never empty for more than a moment.
- [ ] Paws are heard as in the pond (notes, drops), never as a rattle with many paws
      at once; untouched, it is quiet.
- [ ] After leaving the app and coming back it is still locked. No break reminder
      appears from time spent in cat mode.

**Fish Pond**

- [ ] A stage not yet reached with a fish is an ink blot that says how to see it;
      after reaching it in a run it shows. "Visit your pond" opens and returns.
- [ ] Restart or Main Menu from pause keeps a new best height (no leaderboard entry).
- [ ] In menus, pause and results the screen can sleep; during a run it stays on.
- [ ] Settings, About, Credits: scrolls by finger, keys and gamepad; Back returns.

- [ ] The list has two headings. "Fish": owned first, then the rest from cheap to
      dear. "Special": found ones, then the locked "???" rows. Buying re-sorts
      only the fish; keys and gamepad skip the headings. Every row says its price, "Owned" or
      "Swimming". Each row has a small picture (hidden ones an ink blot); a drag on
      a row or picture scrolls the list, a tap selects.
- [ ] The arrows show all five stages of the selected fish before buying.
- [ ] Buying needs two taps; a quick double tap does not buy. Too few scales:
      the button is off and says how many are needed.
- [ ] The last entry stays hidden (no name, picture or stages) until bought,
      then appears with a short reveal (none with reduced motion).
- [ ] Special fish: ten quick presses of the menu Sound button give the bass (fewer,
      or a pause over 2 s, do not); its bounce sounds lower. Confirming the
      initials LOL after a top five run gives the sole. Both open a reveal that
      says why; over the results, Back closes only the reveal. Before that their Fish Pond rows read "???".
- [ ] Landing line (Settings, off at first): sits under the fish, does not tilt or
      grow, and switches at once from the pause menu.
- [ ] Play, Play again and Restart show a short loading screen (0.5 s, longer on slow
      phones). Then the first jump starts from the rock at normal speed. Leaving the
      app while it loads ends in the pause menu.
- [ ] Color blindness marks (Settings, off at first): straight line, arrows, dashes and
      wave tell the platforms apart, also with the phone set to greyscale; pickups
      have a ring. They switch at once from the pause menu.
- [ ] The next run, the banner, game over and leaderboard use the chosen fish.

**Menus and saving**

- [ ] Pause with Esc or P and with the HUD button; resume works.
- [ ] Game over screen shows results; **Try Again** restarts a run.
- [ ] A top five height asks for three initials, then shows the table.
- [ ] After 20 minutes of play the break reminder appears at game over or in the
      menu, never during a run or over the initials. "Keep playing" and "Take a
      break" work with touch, keyboard, gamepad and back. (To try it, lower
      `REMIND_SEC` in `scripts/ui/break_clock.gd` and revert afterwards.) It
      stays away when switched off, and 5 minutes in the background reset it.
- [ ] Leaderboard, Achievements and Settings open and close with mouse, keyboard
      and gamepad; Esc closes them.
- [ ] Every setting applies at once: controls, game speed, high contrast, reduced
      motion, text size, volumes (see [ACCESSIBILITY.md](ACCESSIBILITY.md)).
- [ ] Sound on/off, settings, best height, leaderboard, achievements, owned and
      equipped fish persist after restarting the game.

**Progress file** (Settings, Progress; not shown on iOS)

- [ ] Phone to computer: Export on Android (save to Downloads or Drive), copy the
      file, Import on desktop. The question shows both sides with Cancel focused;
      after Replace the menu, Fish Pond, achievements and leaderboard match.
- [ ] Computer to phone: the same in the other direction.
- [ ] Closing the file window (also with Android's back button) shows no error
      and leaves the settings open; back on the question closes only the question.
- [ ] Undo import brings back the old progress, also after restarting the game.
- [ ] A photo or an edited, cut-off file gives a message and changes nothing.
- [ ] Web, in Chrome, Firefox and Safari: Export downloads the file, Import opens
      the browser's file picker (mouse, touch, keyboard and gamepad).
- [ ] From the pause menu: Import is disabled, Export works.

The save files are `koi_jump.cfg` (best height, scales, sound, the current sitting), `progress.json` with its
backup `progress.json.bak` (achievements, leaderboard, fish and scales spent)
and `settings.json`:

| OS | Folder |
|---|---|
| Linux | `~/.local/share/godot/app_userdata/Koi Jump/` |
| Windows | `%APPDATA%\Godot\app_userdata\Koi Jump\` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Koi Jump/` |

Delete them to reset everything.
- [ ] Android backup, best on a spare phone: with the phone's backup on, run
      `adb shell bmgr backupnow org.koijump.game`, uninstall, install again: the
      progress is back.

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

This tests the game without a window and is what CI runs on every push:

```bash
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn
```

It covers scripts and scenes, height and evolution, settings, progress, old
saves, prizes, scale values and placement, the break reminder, the evolution meter, music places, the
leaderboard, the menu screens, the HUD news line, a bot that climbs, pause, game over
and name entry, every control mode, game speed, biomes and platform skins, and
the Fish Pond (catalogue, buying, saving, damaged files and the run as a fish).

It prints `SMOKE TEST PASSED` and exits with code 0 on success. Any
`SCRIPT ERROR`, `Parse Error` or `Failed to load script` in the output also
counts as a failure in CI. It fails by itself after 210 seconds.

**Screenshots.** `tests/screenshots.tscn` saves PNG pictures of the menu (also
wide), all nine biomes, the news line, the wet rock hint, pause, settings
(also high contrast with large text), achievements, leaderboard, name entry,
game over, the HUD at three heights, the evolution meter, the break reminder,
all platforms and pickups, the evolution stages, tall and wide
windows, the Fish Pond, play as other fish and every fish in every stage, the secrets, the landing line, results with many
achievements, ordinary, triple and shining scales, and the scales of every place. It needs a renderer, so do not use `--headless`; on a server run it
under xvfb with a large virtual screen. The files go to `$SCREENSHOT_DIR`
(default `user://screenshots`), and it prints `SCREENSHOTS DONE` on success:

```bash
SCREENSHOT_DIR="$PWD/screenshots" xvfb-run -a -s "-screen 0 1280x1600x24" \
  godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 720x1280 res://tests/screenshots.tscn
```

Both scripts back up your save files, run on empty or sample data and put the
files back. If a run is killed by force, the files can be left with test data,
so copy saves you care about first.

## 5. Then test on mobile

Android: [one-click deploy](EXPORTING.md#android) over USB. iOS: export and run
from Xcode ([instructions](EXPORTING.md#ios)).

On a device, check:

- [ ] Tilt direction is correct and the sensitivity feels right (Settings → Tilt sensitivity; the constants are in `scripts/steering.gd`).
- [ ] Touch-drag steers the koi; the "Buttons" control mode shows two large arrows.
- [ ] Notch / safe area: HUD is not hidden under cutouts.
- [ ] Android back button pauses the game and closes an open screen first.
- [ ] Switching to another app pauses the game (or at least does not crash it).
- [ ] The game keeps a steady 60 fps, including on older phones.
- [ ] Portrait orientation stays locked.
