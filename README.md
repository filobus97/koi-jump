<p align="center">
  <img src="assets/art/brand/icon.png" alt="" width="96">
</p>

# Koi Jump

<p align="center">
  <a href="https://filobus97.github.io/koi-jump/">Website</a>
</p>
<p align="center">
  <a href="https://ko-fi.com/pippo97"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a>
</p>

Koi Jump is a calm, endless jumping game: steer a koi up a waterfall until it becomes a dragon.
Free, open source, no ads, no internet needed.

![A koi leaps in front of a waterfall, with a dragon behind it](docs/google-play/feature-graphic.png)

In East Asian legend, a koi that swims up the waterfall of the Dragon Gate becomes a dragon. Here the koi bounces from rock to rock by itself, and you steer it left and right.

## What it does

- **Nine places:** from the Quiet Pond to Deep Space, each with its own painted scenery and animals. The climb is different every time, can always be climbed, and gets harder up to 900 m.
- **Evolution:** the koi changes with the height and turns more golden on the way.

  | Height | Form |
  |---|---|
  | 0 m | Koi |
  | 60 m | Golden Koi |
  | 180 m | Whiskered Koi |
  | 400 m | Dragon Koi |
  | 700 m | Dragon |

- **Platforms:** rocks, lily pads that dip, floating logs that move, crumbling rocks that break after one bounce, and wet rocks that make steering slippery for a moment.
- **Pickups:** a lotus for a big bounce, a rare wind charm for a short flight, and golden scales.
- **Fish Pond:** golden scales buy other fish to play as. They look different and play the same. Scales are earned by playing and can't be bought ([how prices are set](docs/BALANCE.md)).
- **Your pond:** the fish you own swim together, and each one plays its own note when you poke it. **Cat mode** locks the screen and lets a cat chase them.
- **Achievements and leaderboard:** 48 achievements, and the five best heights on this device.
- **Moving your progress:** Settings can export it to one file and import it on another device, with an undo.
- **Break reminder:** after 20 minutes of play it suggests a pause, never during a run. You can turn it off in Settings.

## What it doesn't do

- No online leaderboard, no account and no sync between devices.
- No ads, no purchases, and nothing that can be unlocked with money.
- No download for iPhone, iPad or Mac. You can build those versions yourself (see [Building from source](#building-from-source)). Export and import of progress don't work on iPhone and iPad.
- English only.
- The climb can't be played with a screen reader (see [Accessibility](#accessibility)).
- The Windows program isn't code-signed, so Windows may warn about it.

## Download

These links always lead to the newest version. Older versions and test versions are on the [releases page](https://github.com/filobus97/koi-jump/releases).

| Platform | File | How to start it |
|---|---|---|
| Android | [`koi-jump-android.apk`](https://github.com/filobus97/koi-jump/releases/latest/download/koi-jump-android.apk) | Open it on the phone and allow *Install unknown apps* when asked |
| Windows (Intel or AMD) | [`koi-jump-windows.zip`](https://github.com/filobus97/koi-jump/releases/latest/download/koi-jump-windows.zip) | Unzip, start `koi-jump.exe`. If Windows warns: *More info → Run anyway* |
| Linux (Intel or AMD, 64-bit) | [`koi-jump-linux.zip`](https://github.com/filobus97/koi-jump/releases/latest/download/koi-jump-linux.zip) | Unzip, start `koi-jump.x86_64` |
| Your own website | [`koi-jump-web.zip`](https://github.com/filobus97/koi-jump/releases/latest/download/koi-jump-web.zip) | Needs a web server; it doesn't run by opening the file |

A newer version installs over the old one and keeps your progress. On Android, don't uninstall the old one first: that erases it.

Verify your download with the published [SHA-256 checksums](https://github.com/filobus97/koi-jump/releases/latest/download/SHA256SUMS.txt).

## Usage

The koi bounces by itself. Leave the screen on one side and you come back on the other. Falling below the screen ends the run.

| Device | Steer | Pause |
|---|---|---|
| Phone or tablet | Drag a finger or tilt the phone, or hold one of two large buttons (Settings → Controls) | Pause button or Android's back button |
| Keyboard and mouse | Left/Right arrows or A/D, or drag with the mouse | Esc or P |
| Gamepad | D-pad or left stick | Start |

## Privacy

Koi Jump has no telemetry, no tracking and no account. It makes no network requests. Progress stays on your device and in your phone's own backup, if that is on. Details: [PRIVACY.md](PRIVACY.md).

## Undoing changes

- **Android:** uninstalling the app removes the game and its progress. A copy may remain in your phone's own backup.
- **Windows and Linux:** delete the unzipped folder. Progress and settings are in `%APPDATA%\Godot\app_userdata\Koi Jump` on Windows and `~/.local/share/godot/app_userdata/Koi Jump` on Linux; delete that folder too to leave nothing behind.

## Accessibility

- **Steering:** tilt, drag, two large buttons, keyboard or gamepad, with adjustable tilt sensitivity.
- **Keyboard and gamepad:** menus work without touch or mouse. Arrows move, Enter or A confirms, Esc or B goes back.
- **Seeing:** high contrast, larger text, line patterns on platforms for color blindness, and a line that shows where the koi will land.
- **Motion, sound and time:** reduced motion, a game speed from 60% to 100%, separate volumes for music and effects, and vibration that can be turned off.

Known limitations: the game's drawings aren't described to screen readers, and it doesn't follow the system's text size or motion settings; set these in the game. What each option does and what hasn't been checked is in [docs/ACCESSIBILITY.md](docs/ACCESSIBILITY.md).

Found something that gets in your way? Please [open an issue](https://github.com/filobus97/koi-jump/issues).

## Building from source

1. Download Godot **4.7 or newer** (standard build) from <https://godotengine.org/download>.
2. Clone the repository:

   ```bash
   git clone https://github.com/filobus97/koi-jump.git
   ```

3. Open `project.godot` in Godot and press **F5** to play.

To make a build, install the export templates (*Editor → Manage Export Templates*), create the output folder and run the command for your platform:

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

Signing and store notes are in [docs/EXPORTING.md](docs/EXPORTING.md), tests in [docs/TESTING.md](docs/TESTING.md).

Dependencies:

- [Godot Engine](https://godotengine.org/): runs the game. Nothing else is needed to play or build it.
- Python 3, Node.js and Playwright: only to redraw the art or regenerate the sound ([assets/art/README.md](assets/art/README.md), `tools/generate_audio.py`).

### Project structure

```
project.godot        Project settings
export_presets.cfg   Export presets for all platforms
scenes/              Scenes (game, player, platform, pickup, background, wildlife, ui/, effects/)
scripts/             GDScript code (config.gd holds the gameplay constants)
assets/              Painted art (assets/art/) and generated audio (assets/audio/)
docs/                ARCHITECTURE.md, ACCESSIBILITY.md, BALANCE.md, EXPORTING.md, ROADMAP.md, TESTING.md, google-play/
site/                The website (plain HTML and CSS)
tools/               Art generators (tools/art/) and generate_audio.py
tests/               Headless smoke test and screenshot scene
.github/             CI and release workflows
```

## Releasing

Write the new version in `.github/release-version` and push it to `main`. GitHub Actions runs the tests, builds the Android, Windows, Linux and Web versions, and publishes them with checksums. A version with a hyphen, such as `v1.2.0-test.1`, becomes a pre-release: the download links above and on the website skip it. The website in `site/` is published after each stable release, and when only the website changes on `main`.

## Contributing

Issues and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). How the game works is described in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). To report a security problem, follow [SECURITY.md](SECURITY.md).

## Support

Koi Jump is free and open source. If you enjoy it, you can support me and this project on Ko-fi; it is entirely optional and never unlocks anything in the game.

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/pippo97)

## License

- **Code:** free software, released under the [GNU General Public License v3.0 or later](LICENSE).
- **Art, music and sounds:** original work, released under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) ([text](assets/LICENSE), [credits](ASSETS.md)).

The licence notices of the engine, its components and the font are in the game under Settings, About, Credits.
