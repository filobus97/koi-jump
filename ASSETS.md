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
| Backgrounds and side walls | `assets/art/background/` | painted textures, sources in `tools/art/background/` | CC0 1.0 | Koi Jump contributors |
| Background animals and objects | `assets/art/wildlife/` | painted textures, sources in `tools/art/wildlife/` | CC0 1.0 | Koi Jump contributors |
| Koi and dragon in all colours, the other Fish Pond characters, all evolution stages, gold masks, effect pictures and the `koi.gdshader` shader | `assets/art/koi/` | painted textures, sources in `tools/art/koi/` | CC0 1.0 | Koi Jump contributors |
| Water, stones, lily pads, lotus and shadow of the pond view | `assets/art/pond/` | painted textures, sources in `tools/art/pond/` | CC0 1.0 | Koi Jump contributors |
| Platforms | `assets/art/platforms/` | painted textures, sources in `tools/art/platforms/` | CC0 1.0 | Koi Jump contributors |
| Pickups | `assets/art/pickups/` | painted textures, sources in `tools/art/pickups/` | CC0 1.0 | Koi Jump contributors |
| App icon (`icon.png`, Android launcher images), title and main menu art | `assets/art/brand/` | painted textures, sources in `tools/art/brand/` | CC0 1.0 | Koi Jump contributors |
| Panels, buttons, bars, switches, arrows, focus ring, medals and emblems | `assets/art/ui/` | painted textures, sources in `tools/art/ui/` | CC0 1.0 | Koi Jump contributors |
| Sound effects: `bounce.wav`, `spring.wav`, `charm.wav`, `scale.wav`, `crumble.wav`, `slip.wav`, `evolve.wav`, `game_over.wav`, `click.wav` | `assets/audio/sfx/` | synthesised by `tools/generate_audio.py` | CC0 1.0 | Koi Jump contributors |
| Music: `waterfall_theme.wav` and the place layers `layer_water.wav`, `layer_air.wav`, `layer_space.wav`, `layer_deep.wav` | `assets/audio/music/` | synthesised by `tools/generate_audio.py` (original pentatonic piece) | CC0 1.0 | Koi Jump contributors |
| Font | Godot's built-in default font (Open Sans) | ships with the engine; not stored in this repository | SIL Open Font License 1.1 | The Open Sans Project Authors |

### Engine in distributed builds

Exported builds include the Godot Engine (MIT License) and the third-party
components it contains. The game shows their copyright notices and licence texts
under Settings, About, Credits (read from the engine, plus the Open Sans notice,
which the engine's component list does not name). They are also listed on
<https://godotengine.org/license/> and in Godot's
[COPYRIGHT.txt](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt).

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

## 4. Changing art and audio

- To replace the sound effects or music, overwrite the `.wav` files and keep
  their names. See [`assets/audio/README.md`](assets/audio/README.md).
- To change the art, see [`assets/art/README.md`](assets/art/README.md).
