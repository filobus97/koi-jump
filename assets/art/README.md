# Art

The pictures in these folders are painted textures in an ink-wash style. They
are made from SVG sources that the Python scripts in `tools/art/<area>/` write,
and rendered to PNG or WebP by `tools/render_art.js`. Everything is original
work, licensed under CC BY-SA 4.0.

| Area | Source script(s) in `tools/art/<area>/` | Shows |
|---|---|---|
| `background` | `make_art.py` | skies, scenery, side walls |
| `wildlife` | `generate.py` (uses `pond_to_summit.py` and `sky_to_deep.py`) | animals and objects in the background |
| `koi` | `gen.py` (koi colours), `species.py` (other Fish Pond characters) | koi and dragon stages, gold masks, effects |
| `pond` | `gen.py` | the pond view: repeating water, stones, lily pads, lotus, shadow, cat mode paw |
| `pond` | `portraits.py` (needs Pillow, reads `assets/art/koi/`) | small portraits `portrait_<id>.webp` for the Fish Pond list |
| `platforms` | `gen.py` | platforms, also high-contrast (`_hc`) versions |
| `pickups` | `gen.py` | lotus, wind charm, golden scale (single, rare triple, and shining with its rays), halo and sparkle |
| `brand` | `make_icons.py`, `make_scene.py`, `make_title.py` (shared `brush.py` and `koi.py`) | app icon, main menu, title |
| `site` | `cat.py` (uses the brush of `wildlife`) | the cat on the website, in `site/img/` |
| `ui` | `generate.py`, `meter_art.py` (evolution indicator) | panels, buttons, bars, switches, medal emblems |

## Changing a picture

You need Python 3, Node.js and Playwright with Chromium.

1. Edit the script in `tools/art/<area>/`. Do not edit the rendered image or a
   generated SVG, because the next run overwrites it.
2. Run the script, then render its SVG files. Some scripts take an output folder
   as an argument; the comment at the top of each script gives the exact
   commands. For example:

   ```bash
   python3 tools/art/ui/generate.py
   node tools/render_art.js tools/art/ui assets/art/ui
   ```

   The gold masks must stay lossless (`gold_<stage>.png`, and lossless WebP
   `gold_<stage>_<id>.webp` for the other characters), because the game reads
   their values as data.
3. Keep the file names. Some sizes must match constants in the game scripts; the
   source script says which.
4. Commit the sources and the rendered images together.

Only original, CC0, CC BY or CC BY-SA 4.0 art is accepted, and it must be listed in
[`ASSETS.md`](../../ASSETS.md).
