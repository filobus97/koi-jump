# Koi Jump

**A koi leaps up an endless waterfall and becomes a dragon.** An open-source endless vertical jumper made with Godot 4.

[![CI](https://github.com/filobus97/koi-jump/actions/workflows/ci.yml/badge.svg)](https://github.com/filobus97/koi-jump/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Godot 4.3+](https://img.shields.io/badge/Godot-4.3%2B-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/)

> There are no screenshots yet: all art is simple placeholder shapes drawn in code.

## The legend

In East Asian legend, a koi that swims up the waterfall of the Dragon Gate
becomes a dragon. In Koi Jump you steer a koi up a never-ending waterfall,
bouncing from rock to rock. The higher you climb, the more golden scales the
koi gains, and it visibly evolves along the way. Painted in an ink-wash on paper
style with a calm pentatonic soundtrack.

## Features

- **Five platform kinds:** rocks (static), lily pads (static, they dip), floating
  logs (moving), crumbling rocks (break after one bounce) and slippery wet rocks
  (weak steering for a moment).
- **Pickups:** lotus spring (big bounce), rare wind charm (short flight) and
  golden scales (+25 score each).
- **Scoring:** score = metres climbed + 25 x golden scales. The high score is
  saved locally.
- **Evolution:**

  | Height | Form |
  |---|---|
  | 0 m | Koi |
  | 100 m | Golden Koi |
  | 300 m | Whiskered Koi |
  | 600 m | Dragon Koi |
  | 1000 m | Dragon |

- Endless, procedurally generated and always climbable; difficulty rises with height.
- Menus: main menu, pause, game over with restart, sound on/off.
- Portrait 720x1280 design size that adapts to any screen shape; parallax mist
  and mountains.
- Runs on Android, iOS, Linux, Windows, macOS and the Web, on ARM and x86.

## Controls

| Input | Controls |
|---|---|
| Desktop | Left/Right arrows or A/D to steer, Esc or P to pause, mouse click-drag also steers |
| Mobile | Tilt the device (accelerometer) or drag a finger; the Android back button pauses |
| Gamepad | D-pad or left stick to steer, Start to pause |

The koi bounces automatically. The screen wraps horizontally. The camera only
moves up, and falling below the screen ends the run.

## Run it in Godot

1. Download Godot **4.3 or newer** (standard build) from <https://godotengine.org/download>.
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
`export_presets.cfg`. Create the output folder first (`mkdir -p build/linux`).

- **Linux** (x86_64 and arm64): single-file build.
  `godot --headless --path . --export-release "Linux" build/linux/koi-jump.x86_64`
  (use `"Linux ARM64"` for ARM).
- **Windows** (x86_64 and arm64): single exe.
  `godot --headless --path . --export-release "Windows Desktop" build/windows/koi-jump.exe`
  (use `"Windows ARM64"` for ARM).
- **macOS** (universal, Apple Silicon + Intel): ad-hoc signed zip; unsigned apps need right-click → Open.
  `godot --headless --path . --export-release "macOS" build/macos/koi-jump.zip`
- **Android** (arm64-v8a, armeabi-v7a, x86_64): needs JDK 17 and the Android SDK.
  `godot --headless --path . --export-release "Android" build/android/koi-jump.apk`
- **iOS** (arm64): needs a Mac with Xcode and your Apple team ID; exports an Xcode project.
  `godot --headless --path . --export-release "iOS" build/ios/koi-jump.ipa`
- **Web** (WebAssembly): serve `build/web` over HTTP, for example
  `python3 -m http.server`.
  `godot --headless --path . --export-release "Web" build/web/index.html`

Full instructions, signing and store notes: [docs/EXPORTING.md](docs/EXPORTING.md).

**Releases.** Pushing a version tag builds the Linux, Windows, Web and Android
(test APK) versions with GitHub Actions and attaches them, with screenshots, to a
GitHub Release; a tag with a hyphen such as `v0.1.0-test.1` makes a pre-release
([how to install the APK](docs/EXPORTING.md#test-build-for-your-phone-no-tools-needed)):

```bash
git tag v0.1.0 && git push origin v0.1.0
```

## Project structure

```
project.godot        Project settings
export_presets.cfg   Export presets for all platforms
scenes/              Scenes (game, player, platform, pickup, background, ui/, effects/)
scripts/             GDScript code (config.gd holds the gameplay constants)
assets/              Generated audio, and art (empty: art is drawn in code)
docs/                ARCHITECTURE.md, EXPORTING.md, TESTING.md, FIRST_COMMIT.md
tools/               generate_audio.py
tests/               Headless smoke test used by CI
.github/             CI and release workflows
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how everything fits together.

## Art and audio

Everything is original and released under CC0: the art is drawn in code as
placeholder shapes, and all audio is generated by a script. See
[ASSETS.md](ASSETS.md).

Regenerate the audio (needs Python 3):

```bash
python3 tools/generate_audio.py
```

To use real art, add a `Sprite2D` or `AnimatedSprite2D` to a scene and turn off
that script's `use_placeholder_art`; to use your own sounds, replace the `.wav`
files keeping their names (details in ASSETS.md and the architecture doc).

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and the
[Code of Conduct](CODE_OF_CONDUCT.md). Maintainers setting up the repository can
follow [docs/FIRST_COMMIT.md](docs/FIRST_COMMIT.md).

Suggested GitHub topics: `godot`, `godot4`, `gdscript`, `endless-jumper`, `mobile-game`, `open-source`, `koi`.

## Status

Version **0.1.0**: playable but early. The art is placeholder, and the game has
not been tested on real devices yet; the Android test APK built by the release
workflow, the other mobile builds and tilt steering still need real-world
testing. Feedback and contributions are very welcome.

## Licence

Code: [MIT](LICENSE). Assets: CC0 unless noted otherwise in [ASSETS.md](ASSETS.md).
