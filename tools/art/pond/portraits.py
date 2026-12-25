#!/usr/bin/env python3
"""Makes the small side pictures of the Fish Pond list from the first forms.

    python3 tools/art/pond/portraits.py

Reads assets/art/koi/koi_0_<id>.webp (made by ../koi/) and writes
assets/art/pond/portrait_<id>.webp: the swimmer turned nose right, filling a
160x96 picture, with a firm ink line so that it reads when drawn small. Run it
again after the first forms change. Needs Pillow.
"""
import os

from PIL import Image, ImageChops, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
IDS = ["kohaku", "ogon", "asagi", "showa", "tancho", "salmon", "puffer", "tuna",
       "swordfish", "angler", "frog", "bass", "sole"]
WIDTH, HEIGHT = 160, 96
MARGIN = 4        # room for the line
SUPER = 3         # worked at this many times the size, for smooth edges
LINE = 2          # ink line outside the body, in final pixels
INK = (29, 26, 25)


def portrait(name):
    art = Image.open(os.path.join(ROOT, "assets/art/koi/koi_0_%s.webp" % name)).convert("RGBA")
    art = art.transpose(Image.Transpose.ROTATE_270)   # nose up -> nose right
    art = art.crop(art.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox())
    room_w, room_h = (WIDTH - 2 * MARGIN) * SUPER, (HEIGHT - 2 * MARGIN) * SUPER
    scale = min(room_w / art.width, room_h / art.height)
    art = art.resize((round(art.width * scale), round(art.height * scale)), Image.Resampling.LANCZOS)
    big = Image.new("RGBA", (WIDTH * SUPER, HEIGHT * SUPER))
    big.paste(art, ((big.width - art.width) // 2, (big.height - art.height) // 2))
    solid = big.getchannel("A").point(lambda a: 255 if a > 110 else 0)
    for _ in range(LINE * SUPER):
        solid = solid.filter(ImageFilter.MaxFilter(3))
    solid = solid.filter(ImageFilter.GaussianBlur(1.0))
    line = Image.new("RGBA", big.size, INK + (0,))
    line.putalpha(ImageChops.multiply(solid, Image.new("L", big.size, 235)))
    return Image.alpha_composite(line, big).resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS)


def main():
    for name in IDS:
        path = os.path.join(ROOT, "assets/art/pond/portrait_%s.webp" % name)
        portrait(name).save(path, "WEBP", quality=92, alpha_quality=100, method=6)


if __name__ == "__main__":
    main()
