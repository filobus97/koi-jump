"""Writes the SVG sources of all wildlife textures next to this file.

    python3 tools/art/wildlife/generate.py
    node tools/render_art.js tools/art/wildlife assets/art/wildlife --webp

Everything faces right; the game mirrors sprites that travel left.
"""
import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import pond_to_summit  # noqa: E402
import sky_to_deep  # noqa: E402

OUT = os.path.dirname(os.path.abspath(__file__))

pictures = pond_to_summit.pictures() + sky_to_deep.pictures()
for p in pictures:
    with open(os.path.join(OUT, p.name + ".svg"), "w") as f:
        f.write(p.svg())
print(len(pictures), "svg files")
