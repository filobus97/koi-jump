#!/usr/bin/env python3
"""Paints the textures of the evolution meter as SVG.

    python3 tools/art/ui/meter_art.py
    node tools/render_art.js tools/art/ui/meter assets/art/ui --webp

Each texture is a column of cells; scripts/ui/evolution_meter.gd maps them onto
strip meshes. Sizes are in design units, SCALE pixels each. Body, fin and mane
cells are near white, so the meter can colour them.
"""
import math
import os
import random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "meter")
SCALE = 3
INK = "#23211f"

# Outline of the fish body in its 80x36 cell: x, top y, bottom y.
FISH = [(16, 16.2, 19.8), (22, 15.4, 20.6), (30, 10.8, 24.6), (40, 7.6, 27.6),
        (50, 7.0, 28.4), (60, 7.2, 28.6), (68, 9.0, 27.4), (74, 11.8, 25.0),
        (77.5, 15.0, 22.4), (78.6, 18.4, 19.8)]

# Outline of the dragon body in its 232x50 cell (centre line y = 25).
DRAGON = [(24, 23.6, 26.4), (40, 21.8, 28.4), (70, 18.2, 31.4), (105, 17.0, 33.0),
          (140, 16.2, 33.2), (165, 16.8, 32.6), (180, 18.2, 31.8), (190, 18.4, 31.4)]


def spline(points, steps=8):
    """Catmull-Rom through the points."""
    out = []
    n = len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = (points[max(i - 1, 0)], points[i], points[i + 1],
                          points[min(i + 2, n - 1)])
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                    + (3 * b - a - 3 * c + d) * t ** 3)
                             for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(tuple(points[-1]))
    return out


def poly(points, fill, extra=""):
    d = " ".join("%.2f,%.2f" % p for p in points)
    return '<polygon points="%s" fill="%s" %s/>' % (d, fill, extra)


def path(d, fill, extra=""):
    return '<path d="%s" fill="%s" %s/>' % (d, fill, extra)


def stroke(points, widths, color=INK, steps=10, extra=""):
    """A brush stroke: a filled shape whose width follows `widths`."""
    line = spline(points, steps)
    left, right = [], []
    for i, (x, y) in enumerate(line):
        a = line[max(i - 1, 0)]
        b = line[min(i + 1, len(line) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length, dx / length
        q = i / (len(line) - 1) * (len(widths) - 1)
        j = min(int(q), len(widths) - 2)
        w = (widths[j] + (widths[j + 1] - widths[j]) * (q - j)) * 0.5
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    cap = '<circle cx="%.2f" cy="%.2f" r="%.2f" fill="%s" %s/>'
    ends = "".join(cap % (p[0], p[1], w * 0.5, color, extra)
                   for p, w in ((line[0], widths[0]), (line[-1], widths[-1])))
    return poly(left + right[::-1], color, extra) + ends


def outline(table):
    """Top and bottom edges of a body as point lists."""
    top = spline([(x, t) for x, t, _ in table])
    bottom = spline([(x, b) for x, _, b in table])
    return top, bottom


def body_wash(table, ident, seed):
    """A near-white wash with a darker back and pale belly, clipped to the body."""
    top, bottom = outline(table)
    shape = top + bottom[::-1]
    rnd = random.Random(seed)
    x0, x1 = table[0][0], table[-1][0]
    ys = [t for _, t, _ in table] + [b for _, _, b in table]
    y0, y1 = min(ys), max(ys)
    s = ['<clipPath id="%s">%s</clipPath>' % (ident, poly(shape, "#000"))]
    s.append(poly(shape, "url(#volume)"))
    s.append('<g clip-path="url(#%s)">' % ident)
    for _ in range(int((x1 - x0) / 4)):
        s.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" opacity="%.2f" '
                 'filter="url(#soft)"/>' % (rnd.uniform(x0, x1), rnd.uniform(y0, y1),
                                            rnd.uniform(3, 8), rnd.uniform(1.5, 3.5),
                                            rnd.choice(["#8a8378", "#ffffff"]),
                                            rnd.uniform(0.12, 0.3)))
    s.append("</g>")
    return "".join(s)


def brush(content):
    return '<g filter="url(#brush)">%s</g>' % content


def fin(d, rays, seed):
    """A translucent fin: a washed shape with a few pale and dark rays."""
    s = [path(d, "#ffffff", 'opacity="0.95"')]
    for ray in rays:
        s.append(stroke(ray, [1.1, 0.7, 0.2], "#8d877c", extra='opacity="0.75"'))
    return brush("".join(s))


# --- Fish ---------------------------------------------------------------------------

TAIL = "M20,16.6 C13,14.5 9,6 0.8,3.5 C4,9 6.5,13.5 8.5,18 C6.5,22.5 4,27 0.8,32.5 C9,30 13,21.5 20,19.4 Z"
BACK_FIN = "M67,9.5 C62,0 52,-0.5 40,2 C46,5 47,7 46,10 Z"
PECTORAL = "M61,23 C58,30 53,34 46,33.5 C50,30 52,26 54,22 Z"


def fish_body():
    return body_wash(FISH, "fishclip", 3)


def fish_fins():
    return (fin(TAIL, [[(18, 17), (11, 13), (4, 6.5)], [(18, 18), (10, 18), (7, 18)],
                       [(18, 19), (11, 23), (4, 29.5)]], 1)
            + fin(PECTORAL, [[(58, 25), (53, 30), (49, 32.6)]], 4)
            + fin(BACK_FIN, [[(54, 8), (50, 4.6), (44, 3)], [(61, 7), (57, 3.4), (51, 1.8)]], 2))


def fish_ink():
    top, bottom = outline(FISH)
    s = [
        # Back: one loaded stroke; belly: a light, broken one.
        stroke([(x, t) for x, t, _ in FISH], [0.9, 1.6, 2.6, 2.9, 2.2, 1.6, 1.4]),
        stroke([(x, b) for x, _, b in FISH], [0.8, 1.1, 1.4, 1.7, 1.6, 1.3]),
        # Tail and back fin edges.
        stroke([(17, 15.8), (11, 11), (6, 6), (0.8, 3.5)], [1.7, 1.4, 0.5]),
        stroke([(0.8, 3.5), (5.5, 11), (8.5, 18), (5.5, 25), (1.2, 32)], [0.4, 1.0, 1.3, 1.0, 0.4]),
        stroke([(1.2, 32.4), (7, 29), (12, 23), (18, 19.8)], [0.5, 1.2, 1.3]),
        stroke([(67, 9), (61, 1.8), (51, 0.9), (40, 2)], [1.7, 1.3, 0.4]),
        # A few scales behind the gill.
        stroke([(55, 12), (52.5, 14.5), (55, 17)], [0.3, 1.0, 0.3], extra='opacity="0.6"'),
        stroke([(51, 16), (48.5, 18.5), (51, 21)], [0.3, 1.0, 0.3], extra='opacity="0.6"'),
        stroke([(55.5, 20), (53, 22.5), (55.5, 25)], [0.3, 1.0, 0.3], extra='opacity="0.6"'),
        # Pectoral fin over the body.
        stroke([(61, 23), (57, 30), (51, 33.5), (46, 33.6)], [1.9, 1.4, 0.5]),
        stroke([(46, 33.6), (50.5, 29.5), (54.5, 23)], [0.4, 0.9, 1.0]),
        # Gill, mouth, two short barbels.
        stroke([(63, 9.5), (59.6, 14), (59.6, 20), (62, 25)], [0.4, 1.5, 1.5, 0.4]),
        stroke([(78.2, 20), (75.5, 20.6), (73.8, 22)], [1.4, 1.1, 0.4]),
        stroke([(75.5, 22), (76.5, 25), (75, 28)], [1.2, 0.8, 0.3]),
        # Eye.
        '<circle cx="69.5" cy="15.4" r="4.3" fill="%s"/>' % INK,
        '<circle cx="69.5" cy="15.4" r="2.9" fill="#fffaf0"/>',
        '<circle cx="70.3" cy="15.6" r="1.9" fill="#100f0e"/>',
    ]
    return brush("".join(s))


def fish_patch():
    """One patch blob: flat top, ragged soft lower edge. Cell 40x20."""
    d = ("M0,0 L40,0 C38,4 39,9 33,12 C30,17 24,14 19,18 C14,21 11,15 7,13.5 "
         "C2,12 4,6 0,0 Z")
    return ('<g filter="url(#ragged)">%s%s</g>' %
            (path(d, "#ffffff"),
             path("M6,0 L34,0 C32,7 25,8 19,11 C12,12 9,6 6,0 Z", "#d8d2c8", 'filter="url(#soft)"')))


# Features that grow on the fish near the end; cells are 48x40, anchored in code.
def grow_mane():
    """Anchor (38, 30): where the flames leave the neck."""
    flames = ["M40,30 C32,24 28,14 14,10 C22,19 20,22 24,31 Z",
              "M32,31 C24,27 18,21 4,21 C13,27 13,30 19,33 Z",
              "M42,29 C38,20 36,10 26,3 C29,13 30,20 33,30 Z"]
    ink = [stroke([(40, 29), (31, 20), (23, 13), (14, 10)], [1.6, 1.2, 0.3]),
           stroke([(30, 29), (20, 23), (13, 21), (4, 21)], [1.5, 1.1, 0.3]),
           stroke([(41, 27), (37, 16), (32, 8), (26, 3)], [1.6, 1.1, 0.3])]
    return brush("".join(path(d, "#ffffff") for d in flames)) + brush("".join(ink))


def grow_antler():
    """Anchor (36, 34): the root of the antlers."""
    return brush(stroke([(36, 34), (31, 24), (24, 17), (13, 13)], [4.4, 3.2, 2.4, 0.8])
                 + stroke([(28, 21), (27, 13), (22, 5)], [2.6, 2.0, 0.6])
                 + stroke([(20, 15.5), (16, 19), (10, 20)], [2.0, 1.4, 0.4]))


def grow_whisker():
    """Anchor (16, 18): the nose."""
    return brush(stroke([(16, 18), (27, 17), (30, 9), (22, 6), (8, 8), (2, 3)],
                        [2.4, 2.0, 1.8, 1.4, 1.1, 0.4])
                 + stroke([(14, 21), (21, 26), (16, 31), (6, 30), (1, 35)],
                          [1.9, 1.5, 1.2, 0.9, 0.3]))


# --- Dragon -------------------------------------------------------------------------

SKULL = ("M188,19 C192,13.5 199,13 204,15.5 C208,13 212,15 213,18.5 C217,20 221,19.5 223,17 "
         "C228,15.5 231,19 229.5,23 C227,25.5 219,25.5 211,26.5 L205,28.5 C212,30.5 219,30 225,29.5 "
         "C224,34.5 214,36.5 205,35.5 C197,35 192,33 188,31 Z")
LEGS = [(74, 29), (158, 30.5)]


def leg(x, y, color, widths_add=0.0):
    w = widths_add
    s = stroke([(x, y - 3), (x - 5, y + 5), (x - 1, y + 10), (x + 4, y + 12.5)],
               [6.5 + w, 4 + w, 3 + w, 2.4 + w], color)
    return s


def dragon_body():
    s = [body_wash(DRAGON, "dragonclip", 11)]
    s.append(brush(path(SKULL, "url(#volume)")))
    for x, y in LEGS:
        s.append(brush(leg(x, y, "#e4dfd4")))
    return "".join(s)


def dragon_mane():
    s = []
    # Ridge of small flames along the back.
    top = spline([(x, t) for x, t, _ in DRAGON], 40)
    for x in range(44, 176, 13):
        y = min(top, key=lambda p: abs(p[0] - x))[1]
        h = 4.0 + 4.0 * min(1.0, (x - 30) / 100.0)
        s.append(path("M%d,%.1f Q%d,%.1f %d,%.1f Q%d,%.1f %d,%.1f Z" %
                      (x + 8, y + 2, x + 2, y - h * 0.5, x - 6, y - h,
                       x - 1, y - h * 0.2, x - 3, y + 2), "#ffffff"))
    # Mane streaming back from the head, and a beard.
    for d in ["M196,18 C188,8 178,9 164,3 C171,11 170,13 176,19 Z",
              "M192,21 C182,14 172,17 156,13 C166,20 168,23 180,25 Z",
              "M192,30 C184,34 178,39 162,40 C173,42 184,42 198,34 Z",
              "M202,35 C200,40 194,45 185,46 C196,49 207,43 211,35 Z"]:
        s.append(path(d, "#ffffff"))
    # Tail tuft.
    for d in ["M30,24 C22,22 16,13 2,10 C10,18 10,21 14,25 Z",
              "M30,25 C20,23 12,26 0,23 C8,30 16,29 30,27 Z",
              "M30,26 C22,28 18,37 6,42 C18,41 24,36 34,27 Z"]:
        s.append(path(d, "#ffffff"))
    return brush("".join(s))


def dragon_ink():
    s = []
    # Body contour and belly plates.
    s.append(stroke([(x, t) for x, t, _ in DRAGON], [1.2, 2.2, 3.0, 3.0, 2.4]))
    s.append(stroke([(x, b) for x, _, b in DRAGON], [1.0, 1.6, 2.0, 2.0, 1.6]))
    bottom = spline([(x, b) for x, _, b in DRAGON], 40)
    top = spline([(x, t) for x, t, _ in DRAGON], 40)
    for x in range(46, 186, 9):
        yb = min(bottom, key=lambda p: abs(p[0] - x))[1]
        yt = min(top, key=lambda p: abs(p[0] - x))[1]
        h = yb - yt
        # Scale arcs on the flank.
        s.append(stroke([(x - 1, yt + h * 0.28), (x + 3, yt + h * 0.48), (x - 1, yt + h * 0.68)],
                        [0.3, 1.2, 0.3], extra='opacity="0.7"'))
    s.append(stroke([(50, 26.4), (100, 27.6), (150, 27.4), (188, 27)], [0.3, 0.9, 1.0, 0.5],
                    extra='opacity="0.6"'))
    # Ridge and mane edges.
    for x in range(44, 176, 13):
        y = min(top, key=lambda p: abs(p[0] - x))[1]
        h = 4.0 + 4.0 * min(1.0, (x - 30) / 100.0)
        s.append(stroke([(x + 8, y + 1), (x + 2, y - h * 0.6), (x - 6, y - h)], [1.5, 1.0, 0.3]))
    s += [
        stroke([(195, 17), (187, 10), (177, 8), (164, 3)], [1.7, 1.2, 0.3]),
        stroke([(191, 21), (181, 16.5), (170, 16), (156, 13)], [1.7, 1.2, 0.3]),
        stroke([(192, 30.5), (182, 36), (174, 40), (162, 40)], [1.6, 1.1, 0.3]),
        stroke([(203, 36), (199, 42), (192, 45.5), (185, 46)], [1.5, 1.0, 0.3]),
        stroke([(28, 23), (20, 18), (12, 12), (2, 10)], [1.8, 1.2, 0.3]),
        stroke([(28, 25.5), (18, 24.5), (10, 25), (0.8, 23)], [1.4, 1.0, 0.3]),
        stroke([(32, 27), (22, 32), (16, 39), (6, 42)], [1.8, 1.2, 0.3]),
    ]
    # Legs with three claws.
    for x, y in LEGS:
        s.append(stroke([(x + 2.5, y + 1), (x - 2, y + 5), (x + 1, y + 8.5), (x + 5, y + 10.5)],
                        [1.0, 1.3, 1.4, 1.0]))
        s.append(stroke([(x - 4, y - 1), (x - 8.5, y + 5.5), (x - 3, y + 11.5), (x + 3, y + 14)],
                        [1.4, 2.2, 1.8, 1.0]))
        for tip in [(x + 11, y + 10), (x + 11, y + 15), (x + 5, y + 18)]:
            s.append(stroke([(x + 3.5, y + 12.5), ((x + 3.5 + tip[0]) / 2 + 1, (y + 12.5 + tip[1]) / 2 - 0.5), tip],
                            [2.2, 1.6, 0.3]))
    # Head: brow, snout, open jaws, teeth.
    s += [
        stroke([(188, 19.5), (193, 14), (200, 13.4), (204, 15.8)], [1.6, 2.4, 2.0]),
        stroke([(203.5, 15.8), (208, 13.6), (212.5, 16), (213.5, 18.8), (218, 20), (222.5, 18)],
               [2.0, 2.6, 2.0, 1.6, 1.6]),
        stroke([(222, 18), (227, 16), (230.5, 19.5), (229.5, 23.2)], [1.6, 2.6, 2.2, 1.6]),
        stroke([(229.5, 23.2), (222, 25.6), (212, 26.4), (204, 28.4)], [1.7, 1.6, 1.9, 1.0]),
        stroke([(204, 28.4), (212, 30.6), (220, 30.2), (225.5, 29.4)], [1.0, 1.4, 1.4, 1.2]),
        stroke([(225.5, 29.4), (221, 34.5), (211, 36.3), (199, 35), (189, 31)], [1.6, 2.2, 2.4, 1.6, 0.8]),
        poly([(206, 28.4), (213, 26.6), (227, 24.6), (224, 29.6), (214, 30.4)], "#7c1f1b"),
        poly([(218, 25.6), (220, 29), (222.4, 25.2)], "#fffaf0"),
        poly([(212, 30.4), (214, 27.6), (216, 30.4)], "#fffaf0"),
        # Nostril and cheek.
        stroke([(225, 20.5), (227, 19.6), (227.6, 21.6)], [0.6, 1.5, 0.6]),
        stroke([(194, 21), (192.5, 26), (196, 31.5)], [0.4, 1.4, 0.4]),
        # Eye under a heavy brow.
        '<ellipse cx="204" cy="20.6" rx="4.6" ry="4" fill="%s"/>' % INK,
        '<ellipse cx="204.2" cy="20.8" rx="3.3" ry="2.8" fill="#fffaf0"/>',
        '<circle cx="205" cy="21" r="1.9" fill="#100f0e"/>',
        stroke([(197.5, 18), (204, 15.8), (210.5, 19.4)], [0.6, 2.8, 0.8]),
        # Antlers.
        stroke([(199, 15), (192, 8), (184, 5), (174, 6.5)], [3.8, 3.0, 2.2, 0.6]),
        stroke([(189, 7), (187, 3.5), (181, 1.2)], [2.4, 1.8, 0.5]),
        # Long whiskers.
        stroke([(224, 18), (231, 13), (226, 6), (214, 6.5), (204, 3), (196, 4.5)],
               [2.4, 2.0, 1.7, 1.4, 1.0, 0.4]),
        stroke([(222, 34), (226, 40), (219, 45), (208, 45.5), (199, 49)], [1.8, 1.4, 1.1, 0.8, 0.3]),
    ]
    return brush("".join(s))


# --- Track, marks and glint ----------------------------------------------------------

def track():
    """A dry brush line, cell 200x8."""
    return ('<g filter="url(#ragged)">%s%s</g>' %
            (stroke([(2, 4.4), (50, 3.6), (100, 4.3), (150, 3.7), (198, 4)], [3.4, 2.4, 2.8, 2.2, 1.4], "#fff"),
             stroke([(8, 6), (60, 5.4), (90, 6)], [0.4, 0.9, 0.3], "#fff", extra='opacity="0.6"')))


DIAMOND = "M8,1.2 C10,4.5 11.5,6 14.8,8 C11.5,10 10,11.5 8,14.8 C6,11.5 4.5,10 1.2,8 C4.5,6 6,4.5 8,1.2 Z"


def mark_fill():
    return brush(path(DIAMOND, "#fff"))


def mark_edge():
    return brush(path(DIAMOND, "none", 'stroke="#fff" stroke-width="2.1" stroke-linejoin="round"'))


def glint():
    d = "M12,0 Q13.5,10 24,12 Q13.5,14 12,24 Q10.5,14 0,12 Q10.5,10 12,0 Z"
    return brush(path(d, "#fff"))


DEFS = """<defs>
<filter id="brush" x="-10%" y="-20%" width="120%" height="140%" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency="0.16" numOctaves="2" seed="7" result="n"/>
<feDisplacementMap in="SourceGraphic" in2="n" scale="1.1" xChannelSelector="R" yChannelSelector="G"/>
</filter>
<filter id="ragged" x="-20%" y="-40%" width="140%" height="180%">
<feTurbulence type="fractalNoise" baseFrequency="0.22" numOctaves="3" seed="3" result="n"/>
<feDisplacementMap in="SourceGraphic" in2="n" scale="3.2" xChannelSelector="R" yChannelSelector="G"/>
</filter>
<filter id="soft" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="1.3"/></filter>
<linearGradient id="volume" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="#c9c2b6"/><stop offset="0.3" stop-color="#eeeae2"/>
<stop offset="0.62" stop-color="#ffffff"/><stop offset="1" stop-color="#e6e0d5"/>
</linearGradient>
</defs>"""


def write(name, width, cells):
    """One texture: the cells stacked. `cells` are (height, content, x offset)."""
    y = 0
    body = []
    for height, content in cells:
        body.append('<svg x="0" y="%d" width="%d" height="%d" overflow="hidden">%s</svg>'
                    % (y, width, height, content))
        y += height
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s%s</svg>'
           % (width * SCALE, y * SCALE, width, y, DEFS, "".join(body)))
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(svg)


def main():
    os.makedirs(OUT, exist_ok=True)
    write("meter_fish", 80, [(36, fish_body()), (36, fish_fins()), (36, fish_ink())])
    write("meter_dragon", 232, [(50, dragon_body()), (50, dragon_mane()), (50, dragon_ink())])

    def at(x, y, content):
        return '<g transform="translate(%d %d)">%s</g>' % (x, y, content)

    # 200x72: three feature cells of 48x40, the patch, the track and the marks.
    write("meter_parts", 200, [
        (40, grow_mane() + at(48, 0, grow_antler()) + at(96, 0, grow_whisker())
         + at(150, 4, fish_patch())),
        (8, track()),
        (24, mark_fill() + at(18, 0, mark_edge()) + at(40, 0, glint())),
    ])


if __name__ == "__main__":
    main()
