"""Writes the app icon sources (1024 units = the 108 dp adaptive icon canvas).

    python3 tools/art/brand/make_icons.py
    node tools/render_art.js tools/art/brand/icons assets/art/brand

The koi stays inside the central safe circle (diameter 626 of 1024).
"""
import math
import os

import brush as b
import koi

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "icons")
S = 1024


def background():
    body = '<rect width="1024" height="1024" fill="url(#night)"/>'
    body += b.group(b.poly(b.blob(250, 190, 330, 210, 5), "#34508a", 0.55)
                    + b.poly(b.blob(850, 840, 360, 260, 8), "#0c1128", 0.75)
                    + b.poly(b.blob(180, 830, 280, 200, 12), "#1f5f66", 0.6), "soft")
    # Vermilion sun with a dry brush rim.
    cx, cy, r = 548, 450, 286
    body += b.group(b.circle(cx, cy, r + 30, b.VERMILION, 0.45), "soft")
    body += b.group(b.circle(cx, cy, r, "url(#sun)"), "edge")
    ring = [(cx + (r + 4) * math.cos(a), cy + (r + 4) * math.sin(a))
            for a in [math.radians(d) for d in range(110, 420, 14)]]
    body += b.group(b.dry(ring, 40, "#f0663f", 0.9, 4, 18, ragged=0.35, core=0.3), "fine")
    # Waves along the lower edge.
    for i, (y, col, foam, seed) in enumerate(((790, "#1d5a68", 0.75, 3), (875, "#123a4d", 0.6, 9))):
        pts = [(-60, y + 40), (130, y - 30), (300, y + 34), (500, y + 66), (690, y + 20),
               (870, y - 45), (1090, y + 10)]
        crest = b.catmull(pts, 16)
        body += b.group(b.poly(crest + [(1100, 1100), (-70, 1100)], col, 0.97), "edge")
        body += b.group(b.dry(pts, 34, b.PAPER, foam, seed, 16, ragged=0.3, core=0.35), "fine")
    body += b.splatter(215, 790, 90, 14, b.PAPER, 3, (4, 13))
    body += b.splatter(820, 735, 90, 16, b.PAPER, 8, (4, 14))
    body += b.grain(0, 0, S, S, 0.16)
    defs = ('<linearGradient id="night" x1="0" y1="0" x2="0.3" y2="1">'
            '<stop offset="0" stop-color="#2a3a6b"/><stop offset="1" stop-color="#131a35"/></linearGradient>'
            '<radialGradient id="sun" cx="0.42" cy="0.36" r="0.75">'
            '<stop offset="0" stop-color="#f4713f"/><stop offset="0.6" stop-color="#d93d2a"/>'
            '<stop offset="1" stop-color="#a5231d"/></radialGradient>')
    return body, defs


def coil(control):
    """A golden brush stroke with scales, back flames and a tail tuft: a dragon's coil."""
    s = b.Spine(control)
    width = [(0, 6), (0.18, 58), (0.55, 68), (0.82, 46), (1, 18)]
    out = ""
    # Flames along the outer edge.
    for i in range(9):
        u = 0.14 + i * 0.087
        half = b.interp(width, u) * 0.5
        out += b.stroke([s.off(u, -half * 0.7), s.off(u + 0.035, -half - 20), s.off(u + 0.09, -half - 34)],
                        [(0, 22), (1, 1)], "#f0a23a", 1.0, i)
    out += b.stroke(s, width, b.GOLD, 1.0, 12)
    out += b.stroke([s.off(u / 20, b.interp(width, u / 20) * 0.24) for u in range(1, 20)],
                    [(0, 2), (0.5, 17), (1, 3)], b.GOLD_LIGHT, 1.0, 13)
    for i in range(13):
        u = 0.13 + i * 0.062
        half = b.interp(width, u) * 0.5
        arc = [s.off(u, half * 0.1), s.off(u + 0.028, -half * 0.3), s.off(u, -half * 0.72)]
        out += b.stroke(b.catmull(arc, 8), [(0, 2), (0.5, 7), (1, 2)], "#8a4a14", 0.85, i)
    # Tail tuft.
    for pts, w in (([(742, 478), (756, 430), (736, 392), (748, 356)], 24),
                   ([(744, 488), (780, 456), (782, 418), (808, 396)], 20),
                   ([(736, 486), (712, 448), (714, 420)], 15)):
        out += b.stroke(pts, [(0, w), (0.5, w * 0.7), (1, 1)], b.GOLD_LIGHT, 1.0, w)
    return b.group(out, "fine")


def foreground():
    # A gold brush sweep behind the koi: the dragon it will become.
    sweep = [(322, 548), (318, 668), (400, 752), (522, 768), (652, 722), (732, 628), (742, 470)]
    body = coil(sweep)
    spine = [(642, 322), (556, 336), (472, 394), (434, 482), (446, 560), (508, 612)]
    body += koi.paint(spine, 90, uid="i", tail=0.44, curl=0.16, seed=3, line=1.3, halo="#3a0d12", mirror=-1)
    body += b.splatter(338, 330, 60, 9, b.PAPER, 17, (5, 14))
    body += b.splatter(690, 640, 55, 8, b.PAPER, 23, (4, 12))
    return '<g transform="translate(512 500) scale(0.93) translate(-512 -500)">%s</g>' % body, ""


def write(name, size, parts, view=None, rounded=False):
    body = "".join(p[0] for p in parts)
    defs = "".join(p[1] for p in parts)
    view = view or (0, 0, S, S)
    if rounded:
        x, y, w, h = view
        defs += '<clipPath id="round"><rect x="%s" y="%s" width="%s" height="%s" rx="%s"/></clipPath>' % (
            x, y, w, h, w * 0.22)
        body = '<g clip-path="url(#round)">%s</g>' % body
    with open(os.path.join(OUT, name + ".svg"), "w") as out:
        out.write(b.document(size, size, body, defs=defs, vb=view))


def main():
    os.makedirs(OUT, exist_ok=True)
    back, front = background(), foreground()
    # Legacy and desktop icons show the middle of the adaptive canvas.
    crop = (132, 132, 760, 760)
    write("icon", 512, [back, front], crop, rounded=True)
    write("android_main", 192, [back, front], crop, rounded=True)
    write("android_foreground", 432, [front])
    write("android_background", 432, [back])


if __name__ == "__main__":
    main()
