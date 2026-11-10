# Assets, licences and credits

## 1. Summary

- **Code** is licensed under the MIT License (see [`LICENSE`](LICENSE)).
- **All art and audio currently in this repository** are original works created
  for this project by the Koi Jump contributors. They are dedicated to the
  public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- **No third-party assets are included.** No characters, art or music from any
  existing game are used.

## 2. Current assets

| Asset | Location | How it was made | Licence | Author |
|---|---|---|---|---|
| Koi / dragon character (all evolution stages) | drawn in code: `scripts/player.gd` | procedural shapes | CC0 1.0 | Koi Jump contributors |
| Platforms (rock, lily pad, log, crumbling rock, wet rock) | `scripts/platform.gd` | procedural shapes | CC0 1.0 | Koi Jump contributors |
| Pickups (lotus spring, wind charm, golden scale) | `scripts/pickup.gd` | procedural shapes | CC0 1.0 | Koi Jump contributors |
| Background (paper, mountains, mist, waterfall) | `scripts/background.gd` | procedural shapes | CC0 1.0 | Koi Jump contributors |
| Foreground overlay (side cliffs, paper grain, vignette) | `scripts/foreground_overlay.gd` | procedural shapes | CC0 1.0 | Koi Jump contributors |
| Splash effect | `scripts/effects/splash.gd` | procedural shapes | CC0 1.0 | Koi Jump contributors |
| App icon | `icon.svg` | hand-written SVG | CC0 1.0 | Koi Jump contributors |
| Sound effects: `bounce.wav`, `spring.wav`, `charm.wav`, `scale.wav`, `crumble.wav`, `slip.wav`, `evolve.wav`, `game_over.wav`, `click.wav` | `assets/audio/sfx/` | synthesised by `tools/generate_audio.py` | CC0 1.0 | Koi Jump contributors |
| Music: `waterfall_theme.wav` | `assets/audio/music/` | synthesised by `tools/generate_audio.py` (original pentatonic piece) | CC0 1.0 | Koi Jump contributors |
| Font | Godot's built-in default font (Open Sans) | ships with the engine; not stored in this repository | SIL Open Font License 1.1 | The Open Sans Project Authors |

## 3. Adding or replacing assets

Only the following may be added to the repository:

- original work created by the contributor, dedicated under **CC0 1.0**;
- works under **CC0 1.0** made by someone else;
- works under **CC-BY 3.0** or **CC-BY 4.0** (attribution required, see below).

Not accepted, under any circumstances:

- CC-NC (non-commercial), CC-ND (no derivatives) or CC-BY-SA (share-alike) licences;
- "free for personal use" or "free for non-commercial use" assets;
- ripped, extracted or otherwise copied assets from commercial games or apps;
- images that were AI-traced or otherwise derived from copyrighted work.

Rules for every new asset:

1. Add a row to the **Third-party assets** table below (for original CC0 work
   created for this project, add a row to the **Current assets** table instead).
2. For CC-BY assets, keep the attribution in this file. If an in-game credits
   screen exists, add the attribution there too.
3. Commit the `.import` file Godot generates next to the asset.

### Third-party assets

| File | Title | Author | Source URL | Licence | Changes made |
|---|---|---|---|---|---|
| *none yet* | | | | | |

Template row (copy it, fill it in, and delete the *none yet* row):

| `path/to/file` | Title of the work | Author name | https://source.example/page | CC-BY 4.0 | e.g. resized, recoloured |

## 4. Swapping placeholder art and audio

- To replace the sound effects or music, overwrite the `.wav` files and keep
  their names. See [`assets/audio/README.md`](assets/audio/README.md).
- To replace the art, see [`assets/art/README.md`](assets/art/README.md) and
  the "Swapping in real art and audio" section of
  [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
