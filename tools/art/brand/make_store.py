"""Composes the Google Play feature graphic (1024x500) from the menu art.

Usage: python3 tools/art/brand/make_store.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "assets/art/brand"
OUT = ROOT / "docs/google-play/feature-graphic.png"
SIZE = (1024, 500)


def art(name: str, width: int) -> Image.Image:
    picture = Image.open(ART / f"{name}.webp").convert("RGBA")
    return picture.resize((width, round(picture.height * width / picture.width)),
                          Image.Resampling.LANCZOS)


def main() -> None:
    canvas = Image.new("RGBA", SIZE)
    sky = art("sky_wide", SIZE[0])
    canvas.alpha_composite(sky.crop((0, 60, SIZE[0], 60 + SIZE[1])))
    canvas.alpha_composite(art("dragon", 780), (320, 24))
    koi = art("koi_hero", 420)
    canvas.alpha_composite(koi, (590, 4))
    canvas.alpha_composite(art("title", 440), (24, 36))
    canvas.convert("RGB").save(OUT, optimize=True)


if __name__ == "__main__":
    main()
