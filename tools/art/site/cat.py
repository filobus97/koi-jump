"""The calico cat of the website, painted with the same brush as the wildlife.

    python3 tools/art/site/cat.py
    node tools/render_art.js tools/art/site/cat.svg site/img --webp
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "wildlife"))
from brush import GOLD, INK, PINK, WHITE, Picture, _catmull, _d  # noqa: E402

FUR = "#f3e9d4"
SHADE = "#c9b79a"
ORANGE = "#d07a35"
BLACK = "#3a3531"


def coat(p, points):
    """Solid paper under a wash, so that the page does not shine through."""
    p.raw(f'<path d="{_d(_catmull(points, True))}" fill="{FUR}" filter="url(#dry)"/>')


def cat():
    p = Picture("cat", 240, 232, seed="koi cat")
    # Tail, curled up behind
    tail = [(176, 206), (208, 208), (226, 186), (220, 158), (204, 150)]
    p.stroke(tail, 24, INK, 0.95, (1.0, 0.7), 0.05)
    p.stroke(tail, 18, ORANGE, 1.0, (1.0, 0.7), 0.05)
    p.stroke([(221, 170), (217, 157), (204, 151)], 17, BLACK, 1.0, (0.9, 0.7), 0.05)
    # Body
    body = [(98, 112), (124, 100), (152, 112), (176, 142), (190, 180), (184, 214), (150, 222), (112, 222), (96, 200), (92, 150)]
    coat(p, body)
    p.shape(body, FUR, 4.0)
    p.wash([(146, 110), (170, 136), (182, 166), (166, 172), (146, 152), (138, 126)], ORANGE, 0.95)
    p.wash([(182, 176), (187, 204), (176, 215), (160, 204), (166, 184)], BLACK, 0.9)
    p.shade(body, SHADE, (0.2, 1), 0.0, 0.55)
    # Hind leg
    p.stroke([(142, 216), (134, 192), (150, 174), (170, 178)], 3.4)
    p.shape([(122, 212), (142, 207), (160, 213), (158, 223), (130, 225), (118, 221)], FUR, 3.2)
    # Standing front leg
    p.shape([(98, 142), (118, 144), (117, 180), (118, 214), (108, 224), (92, 222), (94, 208), (98, 180)], FUR, 3.4)
    p.stroke([(100, 217), (100, 223)], 1.8)
    p.stroke([(107, 217), (107, 223)], 1.8)
    # Paw reaching for the fish
    arm = [(112, 128), (92, 142), (66, 148), (42, 142), (24, 146), (20, 158), (32, 168), (60, 168), (90, 164), (114, 150)]
    coat(p, arm)
    p.shape(arm, FUR, 3.6)
    for x, y in ((25, 152), (31, 159)):
        p.stroke([(x - 5, y + 2), (x + 4, y)], 1.8)
    p.wash([(104, 126), (122, 122), (126, 146), (110, 154), (98, 146)], FUR, 1.0)
    # Head
    for ear, inner, fill in (
            ([(66, 58), (60, 16), (94, 34)], [(70, 48), (67, 27), (85, 37)], ORANGE),
            ([(116, 32), (146, 14), (146, 58)], [(125, 36), (140, 25), (140, 48)], BLACK)):
        p.raw('<path d="M{0[0]},{0[1]} L{1[0]},{1[1]} L{2[0]},{2[1]} Z" fill="{3}" filter="url(#dry)"/>'.format(*ear, fill))
        p.stroke([ear[0], ((ear[0][0] + ear[1][0]) / 2 - 1, (ear[0][1] + ear[1][1]) / 2), ear[1]], 4)
        p.stroke([ear[1], ((ear[1][0] + ear[2][0]) / 2, (ear[1][1] + ear[2][1]) / 2), ear[2]], 4)
        p.wash(inner, PINK, 0.9, smooth=False)
    head = [(62, 62), (76, 38), (104, 30), (134, 38), (149, 64), (146, 92), (126, 112), (100, 117), (74, 108), (60, 88)]
    coat(p, head)
    p.shape(head, FUR, 4.2)
    p.wash([(68, 52), (80, 37), (100, 33), (98, 54), (84, 66), (68, 68)], ORANGE, 0.95)
    p.wash([(112, 34), (134, 40), (146, 62), (142, 76), (124, 68), (112, 52)], BLACK, 0.92)
    # Face, looking down at the pond
    for x in (80, 117):
        p.ellipse(x, 76, 10.5, 11.5, INK, 1.0)
        p.ellipse(x, 76, 8.6, 9.6, "#e9c65c", 1.0)
        p.ellipse(x - 2, 79, 5.2, 6.8, INK, 1.0)
        p.dot(x - 4.2, 75.5, 2.1, WHITE)
    p.wash([(91, 90), (102, 90), (97, 97)], "#d97f86", 1.0, smooth=False)
    p.stroke([(97, 96), (95, 103), (86, 104)], 2.4)
    p.stroke([(97, 96), (100, 103), (109, 103)], 2.4)
    for a, b in (((70, 92), (42, 88)), ((70, 97), (43, 101)), ((128, 91), (160, 84)), ((128, 97), (161, 98))):
        p.stroke([a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 2), b], 1.8, "#fff8ea", 0.95)
    # Collar with a golden scale
    p.stroke([(80, 112), (102, 121), (128, 114)], 7, "#b3261e", 1.0, (0.8, 0.8), 0.05)
    p.ellipse(103, 125, 6.5, 7.5, INK, 1.0)
    p.ellipse(103, 125, 4.8, 5.8, GOLD, 1.0)
    return p


if __name__ == "__main__":
    picture = cat()
    picture.defs.append(
        '<filter id="rim" x="-5%" y="-5%" width="110%" height="110%">'
        '<feMorphology in="SourceAlpha" operator="dilate" radius="2"/><feGaussianBlur stdDeviation="0.5"/>'
        '<feComposite in2="SourceAlpha" operator="over" result="a"/>'
        '<feFlood flood-color="#fff7e6"/><feComposite in2="a" operator="in"/>'
        '<feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>')
    picture.body = ['<g filter="url(#rim)">'] + picture.body + ["</g>"]
    (HERE / "cat.svg").write_text(picture.svg(), encoding="utf-8")
