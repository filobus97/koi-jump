# Assets, licences and credits

## 1. Summary

- **Code**, including shaders and the scripts in `tools/`, is licensed under the
  GNU General Public License, version 3 or later (see [`LICENSE`](LICENSE)).
- **All art and audio currently in this repository** are original works created
  for this project by the Koi Jump contributors. They are licensed under
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), see
  [`assets/LICENSE`](assets/LICENSE). Credit them as "Koi Jump contributors" with a
  link to <https://github.com/filobus97/koi-jump>.
- **No third-party assets are included**, except the font and the Ko-fi button of the website. No characters, art or music from any
  existing game are used.

## 2. Current assets

| Asset | Location | How it was made | Licence | Author |
|---|---|---|---|---|
| Backgrounds and side walls | `assets/art/background/` | painted textures, sources in `tools/art/background/` | CC BY-SA 4.0 | Koi Jump contributors |
| Background animals and objects | `assets/art/wildlife/` | painted textures, sources in `tools/art/wildlife/` | CC BY-SA 4.0 | Koi Jump contributors |
| Koi and dragon in all colours, the other Fish Pond characters, all evolution stages, gold masks, effect pictures (the shader `koi.gdshader` is code) | `assets/art/koi/` | painted textures, sources in `tools/art/koi/` | CC BY-SA 4.0 | Koi Jump contributors |
| Water, stones, lily pads, lotus, shadow and paw of the pond view, and the small portraits of the Fish Pond list | `assets/art/pond/` | painted textures, sources in `tools/art/pond/` | CC BY-SA 4.0 | Koi Jump contributors |
| Platforms | `assets/art/platforms/` | painted textures, sources in `tools/art/platforms/` | CC BY-SA 4.0 | Koi Jump contributors |
| Pickups | `assets/art/pickups/` | painted textures, sources in `tools/art/pickups/` | CC BY-SA 4.0 | Koi Jump contributors |
| App icon (`icon.png`, Android launcher images), title and main menu art | `assets/art/brand/` | painted textures, sources in `tools/art/brand/` | CC BY-SA 4.0 | Koi Jump contributors |
| Panels, buttons, bars, switches, arrows, focus ring, medals and emblems | `assets/art/ui/` | painted textures, sources in `tools/art/ui/` | CC BY-SA 4.0 | Koi Jump contributors |
| Sound effects: `bounce.wav`, `spring.wav`, `charm.wav`, `scale.wav`, `crumble.wav`, `slip.wav`, `evolve.wav`, `game_over.wav`, `click.wav`, `pond_low.wav`, `pond_high.wav`, `pond_drop.wav` | `assets/audio/sfx/` | synthesised by `tools/generate_audio.py` | CC BY-SA 4.0 | Koi Jump contributors |
| Music: `waterfall_theme.wav` and the place layers `layer_water.wav`, `layer_air.wav`, `layer_space.wav`, `layer_deep.wav` | `assets/audio/music/` | synthesised by `tools/generate_audio.py` (original pentatonic piece) | CC BY-SA 4.0 | Koi Jump contributors |
| Website pictures | `site/img/` | scaled copies of the pictures above and screenshots of the game; the cat is painted by `tools/art/site/cat.py` | CC BY-SA 4.0 | Koi Jump contributors |
| Ko-fi button | `site/img/kofi-button.svg` | provided by Ko-fi for links to its pages | not covered by this project's licences | Ko-fi |
| Website font | Open Sans, `site/fonts/` (from the npm package `@fontsource/open-sans`) | [licence text](site/fonts/OpenSans-OFL.txt) | SIL Open Font License 1.1 | The Open Sans Project Authors |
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

- original work created by the contributor, licensed under **CC BY-SA 4.0**;
- works under **CC0 1.0** made by someone else;
- works under **CC BY 3.0**, **CC BY 4.0** or **CC BY-SA 4.0** (attribution
  required, see below).

Not accepted, under any circumstances:

- CC licences with NC (non-commercial) or ND (no derivatives);
- "free for personal use" or "free for non-commercial use" assets;
- ripped, extracted or otherwise copied assets from commercial games or apps;
- images that were AI-traced or otherwise derived from copyrighted work.

Rules for every new asset:

1. Add a row to the **Third-party assets** table below (for original work
   created for this project, add a row to the **Current assets** table instead).
2. For CC BY and CC BY-SA assets, keep the attribution in this file and add it to
   the game's Credits screen (`scripts/ui/credits_screen.gd`).
3. Commit the `.import` file Godot generates next to the asset.

### Third-party assets

| File | Title | Author | Source URL | Licence | Changes made |
|---|---|---|---|---|---|
| *none yet* | | | | | |

Template row (copy it, fill it in, and delete the *none yet* row):

| `path/to/file` | Title of the work | Author name | https://source.example/page | CC BY 4.0 | e.g. resized, recoloured |

## 4. Changing art and audio

- To replace the sound effects or music, overwrite the `.wav` files and keep
  their names. See [`assets/audio/README.md`](assets/audio/README.md).
- To change the art, see [`assets/art/README.md`](assets/art/README.md).
