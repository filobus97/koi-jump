# Art

All current art is a **placeholder drawn in code** with the colours in
`scripts/palette.gd`. No image files are needed to run the game.

| Thing | Drawn by |
|---|---|
| Koi / dragon | `scripts/player.gd` |
| Platforms | `scripts/platform.gd` |
| Pickups | `scripts/pickup.gd` |
| Parallax background (paper, sun, mountains, mist, waterfall) | `scripts/background.gd` |
| Side cliffs, paper grain, vignette | `scripts/foreground_overlay.gd` |
| Splash effect | `scripts/effects/splash.gd` |

The app icon is `icon.svg` in the project root.

## Swapping in real art

1. Drop PNG or SVG files into this folder (for example `assets/art/koi.png`).
2. Add `Sprite2D` (or `AnimatedSprite2D`) nodes to the matching scene.
3. Set `use_placeholder_art = false` on the scene's script (inspector or in the
   `.tscn`) so the code-drawn placeholder is skipped.
4. Record the file, author and licence in `ASSETS.md`.

Only original, CC0 or CC-BY art is accepted.
