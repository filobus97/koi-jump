# Contributing to Koi Jump

Thank you for wanting to help! Koi Jump is a small, friendly open-source game
and every kind of contribution is welcome.

## Ways to contribute

- **Bug reports.** Open an issue with what you did, what you expected, what
  happened, your platform and the Godot version.
- **Gameplay tuning.** Feel-based changes (jump height, difficulty curve,
  evolution pacing) are very welcome. Explain the reasoning in your pull request.
- **Art.** Original or freely licensed art, see [ASSETS.md](ASSETS.md).
- **Audio.** Sound effects and music, see [ASSETS.md](ASSETS.md).
- **Translations.** Help make the game available in more languages.
- **Platform testing.** Run the game on Android and iOS devices (and any
  other device you have) and tell us what works and what does not.

## Getting set up

1. Install **Godot 4.7 or newer**, the standard (non-.NET) build.
2. Clone the repository and open `project.godot` in the Godot editor.
3. Press **F5** to run the game.
4. Read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) before changing gameplay
   code, and [docs/TESTING.md](docs/TESTING.md) before opening a pull request.

## Workflow

1. **Fork** the repository on GitHub and clone your fork.
2. **Create a branch** named `feature/short-name` for a new feature or
   `fix/short-name` for a bug fix.
3. Make **small, focused commits** with imperative messages, for example
   `Add wet rock slip sound` rather than `added stuff`.
4. **Open a pull request** against `main`. Describe what you changed, why you
   changed it and how you tested it. Link any related issues.
5. Wait for CI to pass and respond to review comments. Thank you!

## Coding style

We follow the [GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html), with these points emphasised:

- Indent with **tabs**.
- Use **snake_case** for functions and variables, and **PascalCase** for node
  names and class-like constants.
- Use **typed variables** (`var speed: float`) wherever practical.
- Start each script with **`##` doc comments** describing what it does.
- **Comment non-obvious logic**, but do not comment the obvious.
- Put **tunable numbers in named constants** rather than leaving magic numbers
  in the code.
- **Do not use `class_name`.** Use `preload` constants instead, as explained in
  [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
- **Art is generated**: change the script in `tools/art/<area>/` and render it
  again instead of editing the images (see
  [assets/art/README.md](assets/art/README.md)).

## Project rules

- **Gameplay constants** live in `scripts/config.gd`.
- **Colours** live in `scripts/palette.gd`.
- **Platforms and pickups are pooled.** `setup()` must fully reset all state,
  because an object may be reused from the pool.
- **Never hard-code the viewport size.** Use `get_viewport_rect().size`.

## Testing before a pull request

1. Run the game on desktop and play a few runs, including a game over and a
   restart.
2. Run the headless smoke test:

   ```bash
   godot --headless --path . --import
   godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn
   ```

3. Make sure **CI is green** on your pull request.

## Assets

Read [ASSETS.md](ASSETS.md) first. Only original work and assets under CC0,
CC BY (3.0 or 4.0) or CC BY-SA 4.0 are accepted. Every new asset needs a row in the credits tables.

## Files to commit and files never to commit

- **Do commit** the `.import` files that Godot generates next to new assets.
- **Never commit** `.godot/`, keystores (`*.keystore`, `*.jks`) or export
  credentials. The `.gitignore` already excludes them; check `git status`
  before you commit.

## Licensing of contributions

- Code is contributed under the **GNU GPL, version 3 or later**
  ([LICENSE](LICENSE)).
- Original assets are contributed under **CC BY-SA 4.0**
  ([assets/LICENSE](assets/LICENSE)).
- By contributing, you confirm that you have the right to submit your work
  under these licences.

## Code of conduct

Everyone taking part is expected to follow our
[Code of Conduct](CODE_OF_CONDUCT.md).
