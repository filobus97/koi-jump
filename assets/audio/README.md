# Audio

Every sound here is original. They are generated procedurally by
[`tools/generate_audio.py`](../../tools/generate_audio.py) and licensed
under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

| File | Used for |
|---|---|
| `sfx/bounce.wav` | landing on a platform (soft water "plip") |
| `sfx/spring.wav` | lotus spring |
| `sfx/charm.wav` | wind charm pickup (flight) |
| `sfx/scale.wav` | golden scale pickup |
| `sfx/crumble.wav` | crumbling rock breaking |
| `sfx/slip.wav` | landing on a wet rock |
| `sfx/evolve.wav` | evolution to the next stage |
| `sfx/game_over.wav` | the koi falls |
| `sfx/click.wav` | UI buttons |
| `sfx/plop.wav` | pond and cat mode: a touch on the water (bubble "bloop") |
| `sfx/swish.wav` | pond and cat mode: a fish darting off |
| `sfx/bubbles.wav` | pond and cat mode: a few soft bubbles, the quietest |
| `sfx/splash.wav` | pond and cat mode: a small fish breaking the surface |
| `music/waterfall_theme.wav` | background music (seamless ~37 s loop) |
| `music/layer_water.wav` | soft flute and water drops: Quiet Pond to Misty Summit |
| `music/layer_air.wav` | wind and airy pad: Gorge to Edge of Space |
| `music/layer_space.wav` | glassy bells and slow pad: Edge of Space to Deep Space |
| `music/layer_deep.wav` | low drone: Deep Space (8-bit, half the size) |

## How the sound follows the place

The tune and tempo are the same everywhere. `AudioManager.set_place(biome)`
changes three things:

- **Layers.** All layers play silently along with the theme and are faded in and
  out over 4 seconds. No more than two are audible at once. The mix per place is
  `PLACE_LAYERS` in
  [`audio_manager.gd`](../../scripts/autoload/audio_manager.gd).
- **Effect pitch.** Bounce, crumble and slip shift by at most 5.5%. Tonal effects
  (chimes and jingles) never shift, so they stay in tune with the music.
- **Effect space.** A light reverb from Misty Summit upwards, plus a gentle
  low-pass in Deep Space. Not on the web, which has no bus effects there.

A layer must have the same length (808500 samples) and sample rate (22050 Hz) as
the theme, or they drift apart. Use mono PCM WAV, and only the notes D E F# A B.
The game sets the loop points itself.

## Regenerate

```
python3 tools/generate_audio.py
```

Only the Python standard library is needed. The output is deterministic, so
re-running reproduces identical files.

## Replace a sound

Drop a recorded file in with the **same file name** (`.wav` recommended). Only
use original, CC0, CC BY or CC BY-SA 4.0 audio, and record the author and licence in
[`ASSETS.md`](../../ASSETS.md).

Godot creates `.import` files next to the audio the first time the project is
opened.
