# Koi Jump

**A koi leaps up an endless waterfall and becomes a dragon.** An open-source endless vertical jumper made with Godot 4.

[![CI](https://github.com/filobus97/koi-jump/actions/workflows/ci.yml/badge.svg)](https://github.com/filobus97/koi-jump/actions/workflows/ci.yml)
[![License: GPL v3 or later](https://img.shields.io/badge/license-GPL--3.0--or--later-green.svg)](LICENSE)
[![Godot 4.7+](https://img.shields.io/badge/Godot-4.7%2B-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/)

## The legend

In East Asian legend, a koi that swims up the waterfall of the Dragon Gate
becomes a dragon. In Koi Jump you steer a koi up a never-ending waterfall,
bouncing from rock to rock. The higher you climb, the more golden the koi gets,
and it evolves along the way. The art is painted in an ink-wash style, with a
calm pentatonic soundtrack.

## Features

- **Nine places**, from the Quiet Pond to Deep Space. Each has its own painted
  sky, scenery and wildlife; the platforms take one of four looks (water,
  mountain, sky, space).
- **Platforms:** rocks (static), lily pads (static, they dip), floating logs
  (moving), crumbling rocks (break after one bounce) and slippery wet rocks
  (weak steering for a moment).
- **Pickups:** lotus spring (big bounce), rare wind charm (short flight) and
  golden scales (the currency of the Fish Pond).
- **How scales work:** low down scales are common and worth 1. Higher places
  have fewer of them, each worth more (up to 20). Now and then comes a triple
  scale, worth three ordinary ones, or a shining one, worth five, floating to the
  side of the path: fetching it is a choice. All counters show value.
- **Two numbers:** the height in metres is the result of a run (record and
  leaderboard); golden scales are only spent. The best height is saved on the
  device.
- **Evolution:** a small fish in the corner grows with the height, has a mark at
  each stage and becomes an undulating dragon at the last one.

  | Height | Form |
  |---|---|
  | 0 m | Koi |
  | 60 m | Golden Koi |
  | 180 m | Whiskered Koi |
  | 400 m | Dragon Koi |
  | 700 m | Dragon |

- **Fish Pond:** spend golden scales on who you swim as: the koi in four more
  colours, then a salmon, pufferfish, tuna, swordfish and anglerfish, and a
  mystery character. They only look different: same size and physics. Prices rise
  along the list ([docs/BALANCE.md](docs/BALANCE.md) explains the pacing).
  Stage names follow the fish ("Golden Salmon"). A later stage stays an ink
  blot until a run has reached it with that fish. "Visit your pond" shows the
  fish you own all swimming freely in one screen of water.
- **Cat mode:** a button in your pond turns it into a game for a cat: fish dart,
  hide and flee from paws while the screen is locked. A person leaves by holding
  the small paw and swiping it into the circle (or holding Esc / gamepad B).
- **Achievements:** 48 achievements, five of them secret, each with a prize in
  golden scales, shown with medals on the achievements screen. Nothing about
  them interrupts a run.
- **Results screen:** height, scales, every achievement unlocked in the run
  (medal, name, prize and total; the list scrolls) and the top five.
- A few Special fish are not for sale. They are found by playing.
- **Leaderboard:** the best five heights on this device. A qualifying run asks
  for three-character initials.
- **Move your progress:** Settings can export it to one file and import it on
  another device, with an undo. Not on iPhone and iPad.
- **Break reminder:** after 20 minutes of play in one sitting, a friendly
  suggestion to pause at the next game over or menu. It can be switched off.
- **Music** adds quiet layers as the koi climbs into the air and space.
- **Accessibility options:** control mode (Auto, Tilt, Drag or on-screen
  Buttons), tilt sensitivity and inversion, game speed, high contrast, color
  blindness marks, a landing line, reduced motion, text size, music and effects
  volume, and vibration on phones. See
  [docs/ACCESSIBILITY.md](docs/ACCESSIBILITY.md).
- Endless, procedurally generated and always climbable; difficulty rises with
  height and is at its maximum at 900 m.
- Targets and prices are explained in [docs/BALANCE.md](docs/BALANCE.md).
- Menus: main menu (Play, Fish Pond, Leaderboard, Achievements, Settings, Sound), pause menu
  (Resume, Restart, Sound, Settings, Main Menu), and game over with Try Again.
- Portrait 720x1280 design size that adapts to any screen shape.

## Controls

| Input | Controls |
|---|---|
| Desktop | Left/Right arrows or A/D to steer, Esc or P to pause, mouse click-drag also steers |
| Mobile | Auto mode (default): drag a finger, or tilt the phone. Settings can choose Tilt, Drag or Buttons. The Android back button pauses |
| Gamepad | D-pad or left stick to steer, Start to pause; A confirms; B goes back in menus, resumes from pause and leaves the results |

In **Buttons** mode (Settings → Steering → Controls) two large buttons appear in
the bottom corners. Hold the left or right one to steer that way.

The koi bounces automatically. The screen wraps horizontally. The camera only
moves up, and falling below the screen ends the run.

## Run it in Godot

1. Download Godot **4.7 or newer** (standard build) from <https://godotengine.org/download>.
2. Clone the repository:

   ```bash
   git clone https://github.com/filobus97/koi-jump.git
   ```

3. Open `project.godot` in the Godot project manager and press **F5**.

New here? **Test on desktop first**: [docs/TESTING.md](docs/TESTING.md) has a
full checklist and explains the headless smoke test.

## Build / export

Install the export templates first (*Editor → Manage Export Templates*), then
use *Project → Export…* or the command line. Presets live in
`export_presets.cfg`. Create the output folder first (for example
`mkdir -p build/linux`).

- **Linux** (x86_64): single-file build.
  `godot --headless --path . --export-release "Linux" build/linux/koi-jump.x86_64`
  (for ARM use `"Linux ARM64"` and `build/linux-arm64/koi-jump.arm64`).
- **Windows** (x86_64): single exe.
  `godot --headless --path . --export-release "Windows Desktop" build/windows/koi-jump.exe`
  (for ARM use `"Windows ARM64"` and `build/windows-arm64/koi-jump.exe`).
- **macOS** (universal, Apple Silicon + Intel): ad-hoc signed zip; unsigned apps need right-click → Open.
  `godot --headless --path . --export-release "macOS" build/macos/koi-jump.zip`
- **Android** (arm64-v8a, armeabi-v7a, x86_64): needs JDK 17, the Android SDK and a
  signing key (see [docs/EXPORTING.md](docs/EXPORTING.md)).
  `godot --headless --path . --export-release "Android" build/android/koi-jump.apk`
- **iOS** (arm64): needs a Mac with Xcode and your Apple team ID; exports an Xcode project.
  `godot --headless --path . --export-release "iOS" build/ios/koi-jump.ipa`
- **Web** (WebAssembly): serve `build/web` over HTTP, for example
  `python3 -m http.server`.
  `godot --headless --path . --export-release "Web" build/web/index.html`

Full instructions, signing and store notes: [docs/EXPORTING.md](docs/EXPORTING.md).

**Releases.** Write the new version in `.github/release-version` and push it to
`main`. GitHub Actions runs the tests, builds the Linux, Windows, Web and Android
versions, creates the tag and publishes them, with screenshots, as a GitHub Release.
*Run workflow* in the *Actions* tab or pushing a version tag does the same. A tag with a hyphen such as `v0.1.0-test.1` makes a pre-release
([how to install the APK](docs/EXPORTING.md#test-build-for-your-phone-no-tools-needed)).

## Project structure

```
project.godot        Project settings
export_presets.cfg   Export presets for all platforms
scenes/              Scenes (game, player, platform, pickup, background, wildlife, ui/, effects/)
scripts/             GDScript code (config.gd holds the gameplay constants)
assets/              Painted art (assets/art/) and generated audio (assets/audio/)
docs/                ARCHITECTURE.md, ACCESSIBILITY.md, BALANCE.md, EXPORTING.md, ROADMAP.md, TESTING.md, google-play/
tools/               Art generators (tools/art/) and generate_audio.py
tests/               Headless smoke test and screenshot scene
.github/             CI and release workflows
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how everything fits together.

## Art and audio

Everything is original and released under CC BY-SA 4.0 (see [ASSETS.md](ASSETS.md)). The
art is painted in an ink-wash style: scripts in `tools/art/<area>/` write SVG
sources, and `tools/render_art.js` renders them to images (see
[assets/art/README.md](assets/art/README.md)). All sound effects and music are
generated by a script.

Regenerate the audio (needs Python 3):

```bash
python3 tools/generate_audio.py
```

To change the art, see [assets/art/README.md](assets/art/README.md). To use your
own sounds, replace the `.wav` files keeping their names (details in
[ASSETS.md](ASSETS.md)).

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and the
[Code of Conduct](CODE_OF_CONDUCT.md). To report a security problem, follow
[SECURITY.md](SECURITY.md). The game collects no data:
[PRIVACY.md](PRIVACY.md).

Suggested GitHub topics: `godot`, `godot4`, `gdscript`, `endless-jumper`, `mobile-game`, `open-source`, `koi`.

## Status

Version **0.1.0**: playable but early. An earlier
Android test build has been played on a phone; more devices, the iOS build and
the current version still need real-world testing. Feedback and
contributions are very welcome. Planned work is listed in
[docs/ROADMAP.md](docs/ROADMAP.md).

## Licence

Copyright (C) 2026 Koi Jump contributors

- **Code:** free software under the [GNU General Public License](LICENSE), version 3
  or (at your option) any later version. It comes without any warranty.
- **Art, music and sounds:** [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
  ([text](assets/LICENSE)), unless noted otherwise in [ASSETS.md](ASSETS.md).

You may change, share and even sell the game, if you credit it and pass on the
source and the same rights.

The licence notices of the engine, its components and the font are in the game
under Settings, About, Credits.
