"""Hand-brushed "Koi Jump" lettering with a red seal, drawn stroke by stroke.

    python3 tools/art/brand/make_title.py
    node tools/render_art.js tools/art/brand/menu assets/art/brand --webp
"""
import math
import os
import random

import brush as b

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "menu")

# Pressure along a stroke.
DOWN = ((0, 0.92), (0.12, 1.0), (0.55, 0.78), (1, 0.7))
FLICK = ((0, 0.95), (0.2, 0.9), (0.65, 0.95), (1, 0.12))
SWELL = ((0, 0.25), (0.3, 0.75), (0.75, 1.0), (1, 0.55))
ROUND = ((0, 0.5), (0.2, 1.0), (0.6, 0.85), (1, 0.35))

# "Jump" is drawn below "Koi" and then moved up beside it: one wide line.
JUMP_OFFSET = (770, -392)

# (control points, width, pressure)
STROKES = [
    # K
    ([(118, 62), (124, 170), (112, 300), (98, 408)], 76, DOWN),
    ([(318, 58), (262, 132), (196, 196), (124, 252)], 56, FLICK),
    ([(178, 216), (228, 292), (292, 372), (392, 398)], 68, SWELL),
    # o
    ([(505, 184), (432, 214), (408, 300), (442, 376), (518, 392), (582, 340), (590, 260), (548, 200),
      (466, 192)], 56, ROUND),
    # i
    ([(682, 214), (692, 286), (676, 356), (694, 388), (738, 370)], 62, DOWN),
    # J
    ([(150, 478), (232, 466), (332, 444)], 46, ROUND),
    ([(256, 468), (262, 578), (248, 682), (196, 742), (126, 732), (98, 678)], 72, DOWN),
    # u
    ([(358, 566), (354, 652), (376, 716), (428, 716), (478, 666)], 52, ROUND),
    ([(486, 558), (482, 640), (484, 706), (516, 726), (540, 708)], 50, DOWN),
    # m
    ([(580, 564), (584, 640), (576, 728)], 52, DOWN),
    ([(586, 612), (634, 562), (672, 580), (678, 650), (672, 722)], 46, ((0, 0.4), (0.3, 0.8), (1, 1))),
    ([(678, 618), (724, 562), (766, 580), (770, 660), (778, 716), (808, 712)], 48,
     ((0, 0.4), (0.3, 0.8), (0.75, 1), (1, 0.5))),
    # p
    ([(848, 560), (846, 660), (840, 760), (832, 842)], 56, FLICK),
    ([(850, 604), (896, 560), (950, 578), (958, 640), (924, 700), (854, 702)], 48, ROUND),
]


_FIRST_J = 5
STROKES = [(pts if i < _FIRST_J else [(x + JUMP_OFFSET[0], y + JUMP_OFFSET[1]) for x, y in pts], w, p)
           for i, (pts, w, p) in enumerate(STROKES)]


def entry(pts, width, color, seed):
    """The slanted blob left where the brush first touches the paper."""
    x, y = pts[0]
    nx, ny = pts[1]
    a = math.atan2(ny - y, nx - x)
    return b.poly(b.blob(x + math.cos(a) * width * 0.14, y + math.sin(a) * width * 0.14, width * 0.48,
                         width * 0.54, seed + 30, 0.13, 10, a + 0.6), color)


def flying_white():
    """Thin gaps where a fast, half dry brush skips over the paper."""
    out = ""
    rnd = random.Random(8)
    for i, (pts, width, press) in enumerate(STROKES):
        s = b.Spine(pts)
        for _ in range(3):
            v = rnd.uniform(-0.34, 0.34) * width
            u0 = rnd.uniform(0.45, 0.7)
            line = [s.off(u0 + (0.97 - u0) * t / 12, v * b.interp(press, u0 + (0.97 - u0) * t / 12)) for t in range(13)]
            out += b.stroke(line, [(0, 0.3), (0.6, width * 0.035), (1, width * 0.06)], "#efe4cb",
                            rnd.uniform(0.45, 0.85), i)
    return out


def lettering(color, grow=0, seed=1):
    out = ""
    for i, (pts, width, press) in enumerate(STROKES):
        if grow:
            out += b.stroke(pts, [(t, v * width + grow) for t, v in press], color, 1.0, i,
                            extra='stroke="%s" stroke-width="%d" stroke-linejoin="round"' % (color, grow))
        else:
            out += b.dry(pts, width, color, 1.0, seed * 100 + i, 30, press=press, ragged=0.2, core=0.78)
            out += entry(pts, width * press[0][1], color, i)
    # The dot of the i: one dab of vermilion.
    dot = b.blob(694, 136, 40, 33, 5, 0.14, 11, -0.35)
    if grow:
        out += b.poly(dot, color, 1.0, 'stroke="%s" stroke-width="%d"' % (color, grow * 2))
    else:
        out += b.poly(dot, b.RED)
    return out


def seal(x, y, size):
    """A square seal stamp with a carved fish leaping over waves."""
    u = size / 100.0
    def p(pts):
        return [(x + a * u, y + c * u) for a, c in pts]
    face = b.catmull(p([(3, 6), (30, 2), (70, 4), (97, 3), (99, 34), (96, 70), (98, 96), (64, 99),
                        (30, 96), (4, 98), (2, 66), (4, 34)]), 8, closed=True)
    out = b.group(b.poly(face, "#bb2a22"), "edge")
    cut = "#f6ecd8"
    carve = b.stroke(p([(10, 11), (50, 9), (90, 11), (91, 50), (89, 89), (50, 91), (11, 89), (10, 50), (11, 14)]),
                     [(0, 3 * u), (0.5, 4 * u), (1, 3 * u)], cut, 1.0, 3)
    # Fish: curved body, forked tail, eye.
    carve += b.stroke(p([(70, 24), (48, 27), (34, 40), (36, 55), (52, 62)]),
                      [(0, 9 * u), (0.3, 21 * u), (1, 4 * u)], cut, 1.0, 4)
    carve += b.stroke(p([(52, 62), (68, 58), (78, 48)]), [(0, 5 * u), (1, 1)], cut, 1.0, 5)
    carve += b.stroke(p([(52, 62), (66, 68), (76, 66)]), [(0, 5 * u), (1, 1)], cut, 1.0, 6)
    carve += b.stroke(p([(46, 33), (60, 40), (64, 48)]), [(0, 5 * u), (1, 1)], cut, 1.0, 7)
    carve += b.circle(x + 62 * u, y + 25 * u, 2.6 * u, "#bb2a22")
    for k, yy in enumerate((74, 83)):
        carve += b.stroke(p([(18, yy), (32, yy - 6), (46, yy), (60, yy - 6), (74, yy), (84, yy - 5)]),
                          [(0, 2 * u), (0.5, 4 * u), (1, 2 * u)], cut, 1.0, 8 + k)
    out += b.group(carve, "fine")
    out += b.splatter(x + size * 0.5, y + size * 0.5, size * 0.45, 26, cut, 44, (0.6 * u, 1.8 * u), 0.6)
    return out


def title():
    paper = b.group(lettering("#fbf4e2", grow=26), "edge")
    body = b.group(b.group(lettering("#fbf4e2", grow=44), "cloud"), None, 0.55)
    body += paper
    body += b.group(lettering(b.INK), "ink")
    body += b.group(flying_white(), "fine")
    body += b.splatter(360, 440, 48, 7, b.INK, 61, (3, 9))
    body += b.splatter(1740, 370, 40, 6, b.INK, 62, (3, 8))
    body += seal(1760, 70, 124)
    return b.document(1366, 370, body, vb=(12, -10, 1920, 520))


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "title.svg"), "w") as out:
        out.write(title())


if __name__ == "__main__":
    main()
