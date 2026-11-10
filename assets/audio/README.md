# Audio

Every sound here is original. They are generated procedurally by
[`tools/generate_audio.py`](../../tools/generate_audio.py) and dedicated to the
public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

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
| `music/waterfall_theme.wav` | background music (seamless ~37 s loop) |

## Regenerate

```
python3 tools/generate_audio.py
```

Only the Python standard library is needed. The output is deterministic, so
re-running reproduces identical files.

## Replace a sound

Drop a recorded file in with the **same file name** (`.wav` recommended). Only
use original, CC0 or CC-BY audio, and record the author and licence in
[`ASSETS.md`](../../ASSETS.md).

Godot creates `.import` files next to the audio the first time the project is
opened.
