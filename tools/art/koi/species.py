#!/usr/bin/env python3
"""Paints the other playable characters (salmon, puffer, tuna, swordfish, angler
and frog) in the same ink-wash style as the koi, seen from above, nose up.

    python3 tools/art/koi/species.py <svg dir>
    node tools/render_art.js <svg dir> assets/art/koi --webp
    node tools/render_art.js <svg dir>/gold <png dir>
    python3 tools/art/koi/species.py --gold <png dir> assets/art/koi

The last step stores the gold masks as lossless WebP (needs Pillow).
Files: koi_<stage>_<id>.webp and gold_<stage>_<id>.webp.
The koi textures come from gen.py and are not touched here.
The rectangles must match BODIES in scripts/koi_art.gd.
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
from gen import INK, Ids, antler, barbel, bez, brush, defs, eye, f, fan, flame, leg, path, svg  # noqa: E402

GOLD_FIN = "#e7b64a"
CREAM = "#f6dc92"

# x0, y0, width, height of each stage's texture.
RECTS = {
    "salmon": [(-38, -52, 76, 114), (-40, -53, 80, 126), (-50, -55, 100, 132), (-54, -66, 108, 156),
               (-68, -86, 136, 266)],
    "puffer": [(-42, -42, 84, 88), (-46, -44, 92, 96), (-52, -46, 104, 100), (-54, -66, 108, 132),
               (-68, -82, 136, 232)],
    "tuna": [(-42, -46, 84, 112), (-50, -48, 100, 126), (-54, -50, 108, 132), (-58, -64, 116, 160),
             (-68, -82, 136, 262)],
    "swordfish": [(-40, -78, 80, 144), (-50, -82, 100, 160), (-52, -84, 104, 166), (-56, -92, 112, 188),
                  (-68, -116, 136, 296)],
    "angler": [(-42, -62, 84, 108), (-46, -66, 92, 120), (-52, -70, 104, 126), (-56, -80, 112, 146),
               (-68, -100, 136, 280)],
    "frog": [(-42, -40, 84, 92), (-44, -42, 88, 98), (-52, -44, 104, 102), (-54, -62, 108, 124),
             (-76, -84, 152, 174)],
}

# top, bottom, half width of the four carp-like stages.
DIMS = {
    "salmon": [(-38, 28, 14.5), (-39, 29, 15.0), (-40, 30, 15.5), (-41, 38, 16.0)],
    "puffer": [(-30, 22, 23.0), (-31, 23, 23.5), (-31, 24, 24.0), (-33, 29, 24.0)],
    "tuna": [(-36, 30, 18.5), (-37, 31, 19.0), (-38, 32, 19.5), (-40, 40, 20.0)],
    "swordfish": [(-33, 30, 11.5), (-34, 31, 12.0), (-35, 32, 12.5), (-37, 40, 13.0)],
    "angler": [(-31, 26, 23.0), (-32, 27, 23.5), (-33, 28, 24.0), (-35, 34, 24.0)],
}
FIN_GROWTH = [1.0, 1.32, 1.46, 1.55]

PROFILES = {
    "salmon": [(0, 0), (0.04, 0.22), (0.12, 0.5), (0.25, 0.84), (0.4, 1.0), (0.55, 0.93), (0.7, 0.72),
               (0.84, 0.46), (0.94, 0.3), (1, 0.3)],
    "puffer": [(0, 0), (0.03, 0.36), (0.1, 0.66), (0.22, 0.89), (0.4, 1.0), (0.56, 0.99), (0.7, 0.86),
               (0.82, 0.62), (0.92, 0.38), (1, 0.24)],
    "tuna": [(0, 0), (0.04, 0.32), (0.12, 0.68), (0.24, 0.95), (0.36, 1.0), (0.5, 0.9), (0.65, 0.63),
             (0.8, 0.34), (0.92, 0.16), (1, 0.15)],
    "swordfish": [(0, 0.16), (0.05, 0.34), (0.14, 0.66), (0.26, 0.92), (0.4, 1.0), (0.55, 0.87),
                  (0.7, 0.6), (0.84, 0.35), (0.94, 0.2), (1, 0.2)],
    "angler": [(0, 0), (0.02, 0.55), (0.07, 0.82), (0.18, 1.0), (0.3, 0.98), (0.45, 0.74), (0.62, 0.5),
               (0.8, 0.33), (0.92, 0.24), (1, 0.22)],
}

# shade: edge of the body; flank; band; back: along the spine.
COLOURS = {
    "salmon": dict(shade="#8d9aa2", flank="#e6e6e2", band="#ee8f88", back="#5b7f86", fin="#a9b9bd",
                   fin_tip="#44585f", mane="#e06a5c", limb="#8fa4aa"),
    "puffer": dict(shade="#f2ead0", flank="#f4ecd2", band="#d9ad45", back="#b98a2c", fin="#f0d58c",
                   fin_tip="#c4852a", mane="#d9762c", limb="#dcb04c"),
    "tuna": dict(shade="#aab8c4", flank="#e3e9ee", band="#3b6c9c", back="#17324f", fin="#53779b",
                 fin_tip="#1d3552", mane="#2e5f92", limb="#476f97"),
    "swordfish": dict(shade="#8aa3c2", flank="#a9bfd8", band="#2f5590", back="#132a52", fin="#3b5f94",
                      fin_tip="#14284a", mane="#3f7fc0", limb="#365a8c"),
    "angler": dict(shade="#2a1a27", flank="#5c3f55", band="#70506a", back="#42293a", fin="#7a5a72",
                   fin_tip="#3b2338", mane="#8a4f9a", limb="#5d4055"),
    "frog": dict(shade="#3f6b32", flank="#6fa83e", band="#8cc24a", back="#5f9a36", fin="#b7d870",
                 fin_tip="#7fae45", mane="#d9462f", limb="#77ae40"),
}
FINLET = "#f6c21f"


def width_of(name, t):
    prof = PROFILES[name]
    for (t0, w0), (t1, w1) in zip(prof, prof[1:]):
        if t0 <= t <= t1:
            return w0 + (w1 - w0) * (t - t0) / (t1 - t0)
    return prof[-1][1] if t > 0 else 0.0


def body_outline(name, top, bottom, w):
    ts = []
    for (t0, _), (t1, _) in zip(PROFILES[name], PROFILES[name][1:]):
        ts += [t0, (t0 + t1) / 2]
    ts.append(1.0)
    left = [(-width_of(name, t) * w, top + (bottom - top) * t) for t in ts]
    right = [(width_of(name, t) * w, top + (bottom - top) * t) for t in ts[1:]]
    return left, right


def poly(points):
    return "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in points) + " Z"


def mirror(points, side):
    return [(side * x, y) for x, y in points]


def shape_of(d, fill, stroke_width=0.0, extra=""):
    line = ' stroke="%s" stroke-width="%s" stroke-linejoin="round"' % (INK, stroke_width) if stroke_width else ""
    return '<path d="%s" fill="%s"%s%s filter="url(#ink)"/>' % (d, fill, line, extra)


def gradient(colours, x0, x1):
    """A left-to-right wash mirrored about the middle: [(offset, colour), ...]."""
    gid = Ids.new()
    ramp = colours + [(1.0 - o, col) for o, col in colours[::-1]]
    return gid, ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="0" x2="%s" y2="0">%s</linearGradient>'
                 % (gid, f(x0), f(x1), "".join('<stop offset="%s" stop-color="%s"/>' % (f(o), c) for o, c in ramp)))


def blade(points, base, tip, colour, tip_colour, rays=(), line=1.4, opacity=0.96):
    """A stiff fin: a filled outline with a colour wash, rays and an ink edge."""
    gid = Ids.new()
    s = ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">'
         '<stop offset="0" stop-color="%s"/><stop offset="0.45" stop-color="%s"/><stop offset="1" stop-color="%s"/>'
         '</linearGradient>' % (gid, f(base[0]), f(base[1]), f(tip[0]), f(tip[1]), colour, colour, tip_colour))
    s += '<path d="%s" fill="url(#%s)" fill-opacity="%s" filter="url(#ink)"/>' % (poly(points), gid, opacity)
    for end in rays:
        mid = ((base[0] + end[0]) / 2, (base[1] + end[1]) / 2 - 1.0)
        s += brush(bez(base, mid, mid, end, 8), 0.8, INK, 0.4)
    s += brush(points + [points[0]], line, INK, 0.82, taper=False)
    return s


def sickle(side, root_y, root_x, out, back, chord, colour, tip, line=1.3):
    """A swept-back pointed fin starting at (side * root_x, root_y)."""
    x, y = root_x, root_y
    lead = bez((x, y), (x + out * 0.6, y), (x + out * 0.95, y + back * 0.45), (x + out, y + back), 12)
    trail = bez((x + out, y + back), (x + out * 0.66, y + back * 0.55), (x + out * 0.3, y + chord * 0.85),
                (x - 1.0, y + chord), 12)
    pts = mirror(lead + trail[1:], side)
    return blade(pts, (side * x, y + chord * 0.4), (side * (x + out), y + back), colour, tip,
                 [(side * (x + out * k), y + back * k + chord * (1 - k) * 0.4) for k in (0.5, 0.75)], line)


def forked_tail(y0, span, length, neck, colour, tip, notch=0.42):
    side_edge = bez((neck, y0), (neck + 1.5, y0 + length * 0.4), (span * 0.8, y0 + length * 0.55),
                    (span, y0 + length), 14)
    inner = bez((span, y0 + length), (span * 0.55, y0 + length * 0.86), (span * 0.22, y0 + length * 0.66),
                (0, y0 + length * notch + 2), 12)
    half = side_edge + inner[1:]
    pts = half + mirror(half[::-1], -1)[1:]
    rays = [(x, y0 + length * k) for x, k in ((-span * 0.7, 0.82), (-span * 0.35, 0.66), (span * 0.35, 0.66),
                                             (span * 0.7, 0.82))]
    return blade(pts, (0, y0), (0, y0 + length), colour, tip, rays, 1.4)


def lunate_tail(y0, span, length, neck, colour, tip):
    """A thin crescent: wide, with pointed tips trailing behind."""
    outer = bez((neck, y0), (span * 0.55, y0 + length * 0.12), (span * 0.95, y0 + length * 0.55),
                (span, y0 + length), 14)
    inner = bez((span, y0 + length), (span * 0.72, y0 + length * 0.68), (span * 0.35, y0 + length * 0.44),
                (0, y0 + length * 0.42), 14)
    half = outer + inner[1:]
    pts = half + mirror(half[::-1], -1)[1:]
    return blade(pts, (0, y0), (span, y0 + length), colour, tip,
                 [(-span * 0.7, y0 + length * 0.6), (span * 0.7, y0 + length * 0.6)], 1.6)


def finlet(side, x, y, size, colour=FINLET):
    pts = [(side * x, y - size * 0.45), (side * (x + size * 1.05), y + size * 0.75),
           (side * (x - size * 0.1), y + size * 0.55)]
    return ('<path d="%s" fill="%s" stroke="%s" stroke-width="0.9" stroke-linejoin="round" filter="url(#ink)"/>'
            % (poly(pts), colour, INK))


def spike(x, y, nx, ny, length, width, fill="#fbf1cf"):
    n = math.hypot(nx, ny) or 1.0
    nx, ny = nx / n, ny / n
    pts = [(x - ny * width / 2 - nx, y + nx * width / 2 - ny), (x + nx * length, y + ny * length),
           (x + ny * width / 2 - nx, y - nx * width / 2 - ny)]
    return ('<path d="%s" fill="%s" stroke="%s" stroke-width="0.9" stroke-linejoin="round"/>'
            % (poly(pts), fill, INK))


def tooth(x, y, dx, dy, width=3.0):
    length = math.hypot(dx, dy)
    nx, ny = dx / length, dy / length
    pts = [(x - ny * width / 2, y + nx * width / 2), (x + dx, y + dy), (x + ny * width / 2, y - nx * width / 2)]
    return '<path d="%s" fill="#fffbea" stroke="%s" stroke-width="0.55" stroke-linejoin="round"/>' % (poly(pts), INK)


def lantern(start, bend, end, r=4.6):
    """The anglerfish's light on its stalk."""
    pts = bez(start, bend, (end[0] + 3, end[1] - 9), end, 20)
    gid = Ids.new()
    s = ('<radialGradient id="%s"><stop offset="0" stop-color="#f4ffb0" stop-opacity="0.95"/>'
         '<stop offset="0.45" stop-color="#9ff0c8" stop-opacity="0.48"/>'
         '<stop offset="1" stop-color="#7fe0d0" stop-opacity="0"/></radialGradient>'
         '<circle cx="%s" cy="%s" r="%s" fill="url(#%s)"/>' % (gid, f(end[0]), f(end[1]), f(r * 2.4), gid))
    s += brush(pts, 3.6, INK, 0.95, taper=False) + brush(pts, 1.8, "#a9788e", 1.0, taper=False)
    s += '<circle cx="%s" cy="%s" r="%s" fill="#eaff8e" stroke="%s" stroke-width="1.1"/>' % (
        f(end[0]), f(end[1]), f(r), INK)
    s += '<circle cx="%s" cy="%s" r="%s" fill="#fff"/>' % (f(end[0] - r * 0.2), f(end[1] - r * 0.25), f(r * 0.45))
    return s


def bill(base_y, length, half):
    """The swordfish's sword."""
    tip = (0, base_y - length)
    pts = [(-half, base_y), (-half * 0.45, base_y - length * 0.5), (-0.55, tip[1]), (0.55, tip[1]),
           (half * 0.45, base_y - length * 0.5), (half, base_y)]
    s = shape_of(poly(pts), "#3a5c8c", 1.5)
    return s + brush([(-0.4, base_y - length * k) for k in (0.1, 0.35, 0.6, 0.85)], 1.1, "#cfe0f2", 0.85, flt=None)


def dots(rng, count, x_half, y0, y1, r0, r1, colour, opacity):
    s = ""
    for _ in range(count):
        s += '<circle cx="%s" cy="%s" r="%s" fill="%s" opacity="%s" filter="url(#ink)"/>' % (
            f(rng.uniform(-x_half, x_half)), f(rng.uniform(y0, y1)), f(rng.uniform(r0, r1)), colour, opacity)
    return s


def blotch(x, y, rx, ry, colour, opacity=0.85):
    return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" opacity="%s" filter="url(#patch)"/>' % (
        f(x), f(y), f(rx), f(ry), colour, opacity)


def skin(name, top, bottom, w, shape):
    """The colour washes and markings, clipped to the body."""
    c = COLOURS[name]
    length = bottom - top
    rng = random.Random(len(name) * 97 + int(length))
    cid = Ids.new()
    stops = {"salmon": (0.1, 0.34, 0.6), "tuna": (0.08, 0.2, 0.38), "swordfish": (0.03, 0.16, 0.36),
             "puffer": (0.06, 0.2, 0.42), "angler": (0.05, 0.2, 0.42)}[name]
    gid, grad = gradient([(0.0, c["shade"]), (stops[0], c["flank"]), (stops[1], c["band"]), (stops[2], c["back"])],
                         -w, w)
    s = '<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, shape) + grad
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/><g clip-path="url(#%s)">' % (shape, gid, cid)
    if name == "salmon":
        s += dots(rng, 34, w * 0.5, top + length * 0.2, bottom - 4, 0.6, 1.5, "#12191c", 0.92)
    elif name == "puffer":
        for x, t, r in ((0, 0.34, 6.0), (-10, 0.55, 4.6), (10, 0.55, 4.6), (0, 0.76, 4.4)):
            s += blotch(x, top + length * t, r, r * 0.85, "#5c3d22")
        s += dots(rng, 26, w * 0.68, top + length * 0.18, bottom - 6, 0.7, 1.5, "#4a301c", 0.8)
        # The pale belly showing round the edge.
        s += '<path d="%s" fill="none" stroke="#fdf6e0" stroke-width="8" filter="url(#blur1)"/>' % shape
    elif name in ("tuna", "swordfish"):
        k, colour = (0.66, "#f4f8fb") if name == "tuna" else (0.62, "#d8e8fa")
        for side in (-1, 1):
            s += brush([(side * width_of(name, t) * w * k, top + length * t) for t in (0.14, 0.3, 0.46, 0.62, 0.76)],
                       1.5, colour, 0.88, flt="blur1")
    else:
        s += dots(rng, 12, w * 0.7, top + length * 0.1, bottom, 2.0, 4.4, "#22121f", 0.75)
        s += dots(rng, 30, w * 0.8, top + length * 0.1, bottom, 0.5, 1.2, "#b9929e", 0.75)
    if name != "puffer":
        # A few brush scales so it shares the koi's surface.
        s += '<g fill="none" stroke="#ffffff" stroke-opacity="0.2" stroke-width="0.6">'
        row, y = 0, top + length * 0.3
        while y < bottom - 3:
            x = -w + (2.8 if row % 2 else 0)
            while x <= w:
                s += '<path d="M%s %s q2.5 3.6 5 0"/>' % (f(x - 2.5), f(y))
                x += 5.6
            y += 3.9
            row += 1
        s += "</g>"
    s += brush([(-w * 0.42, top + length * t) for t in (0.2, 0.32, 0.44, 0.56)], 3.0, "#ffffff", 0.5, flt="blur1")
    return s + "</g></g>"


def fins_under(name, stage, top, bottom, w, grow):
    """Tail and side fins, painted below the body."""
    c = COLOURS[name]
    length = bottom - top
    tip = GOLD_FIN if stage >= 1 else c["fin_tip"]
    s = ""
    at = lambda t: top + length * t
    wat = lambda t: width_of(name, t) * w
    if name == "salmon":
        s += forked_tail(bottom - 4, 15.0 * grow ** 0.8, 23.0 * grow, wat(1.0) * 0.8, c["fin"], tip)
        for side in (-1, 1):
            s += sickle(side, at(0.28), wat(0.28) * 0.8, 11.0 * grow, 15.0 * grow, 9.0, c["fin"], tip)
            s += sickle(side, at(0.64), wat(0.64) * 0.75, 6.5 * grow, 10.0 * grow, 6.0, c["fin"], tip)
    elif name == "puffer":
        v = dict(fin=c["fin"], fin_tip=tip)
        s += fan((0, bottom - 4), 90, 14.0 * grow ** 1.25, 38, v, 6, 0.0)
        for side in (-1, 1):
            base = (side * wat(0.48) * 0.92, at(0.48))
            s += fan(base, 90 - side * 72, 13.0 * grow ** 1.4, 36, v, 6)
    elif name == "tuna":
        s += lunate_tail(bottom - 4, 22.0 * grow ** 0.85, 19.0 * grow ** 1.1, 3.0, c["fin"], tip)
        for side in (-1, 1):
            s += sickle(side, at(0.3), wat(0.3) * 0.85, 13.0 * grow, 24.0 * grow, 10.0, c["fin"], tip)
            s += sickle(side, at(0.6), wat(0.6) * 0.8, 7.0 * grow, 14.0 * grow, 8.0, "#e8ae18", "#fbd84a")
    elif name == "swordfish":
        s += lunate_tail(bottom - 4, 21.0 * grow ** 0.9, 22.0 * grow, 2.4, c["fin"], tip)
        for side in (-1, 1):
            s += sickle(side, at(0.34), wat(0.34) * 0.85, 17.0 * grow, 27.0 * grow, 8.0, c["fin"], tip)
    else:
        v = dict(fin=c["fin"], fin_tip=tip)
        s += fan((0, bottom - 5), 90, 18.0 * grow ** 1.3, 36, v, 6, 0.0)
        for side in (-1, 1):
            base = (side * wat(0.42) * 0.82, at(0.42))
            s += fan(base, 90 - side * 66, 18.0 * grow ** 1.15, 33, v, 5, 0.22)
    return s


def carp(name, stage):
    """Stages 0-3 of a fish species."""
    c = COLOURS[name]
    top, bottom, w = DIMS[name][stage]
    length = bottom - top
    at = lambda t: top + length * t
    wat = lambda t: width_of(name, t) * w
    grow = FIN_GROWTH[stage]
    s = fins_under(name, stage, top, bottom, w, grow)

    if name == "puffer":
        # Spines all round the edge.
        for side in (-1, 1):
            for i in range(10):
                t = 0.08 + i * 0.087
                if 0.4 < t < 0.56:
                    continue
                slope = (width_of(name, t + 0.03) - width_of(name, t - 0.03)) * w / (0.06 * length)
                s += spike(side * wat(t) * 0.97, at(t), side, -slope, 7.0, 5.0)
    if name == "angler":
        # Ragged skin flaps along the sides.
        for side in (-1, 1):
            for t, size in ((0.14, 7.0), (0.25, 8.5), (0.36, 7.5), (0.6, 6.0), (0.72, 5.0)):
                s += flame(side * wat(t) * 0.85, at(t), side * size * 1.15, size * 0.7, 5.0, c["limb"], 0.9)
    if stage == 3:
        for side in (-1, 1):
            for dy, dx in ((0, 13), (6, 10), (12, 7)):
                s += flame(side * wat(0.26) * 0.8, at(0.26) + dy, side * dx, 14, 6.5, c["mane"])

    left, right = body_outline(name, top, bottom, w)
    shape = path(left + right[::-1])
    s += skin(name, top, bottom, w, shape)
    if name != "puffer":
        s += brush([(0, at(t)) for t in (0.4, 0.52, 0.64, 0.76, 0.88, 0.96)], 1.5, INK, 0.45)
        hy = at(0.3)
        for side in (-1, 1):
            gill = wat(0.27)
            s += brush(bez((side * gill * 0.9, hy - 6), (side * gill * 0.75, hy + 2), (side * gill * 0.45, hy + 3),
                           (side * gill * 0.16, hy + 1), 10), 1.3, INK, 0.55)
    # Contour: heavy on one side, lighter on the other.
    s += brush(left, 2.8, INK, 0.94)
    s += brush(right, 2.0, INK, 0.85)

    # Head, markings and fins on top.
    if name == "salmon":
        # The hooked jaw: a snout that ends in a curled knob.
        hook = [(-5.2, top + 9), (-3.4, top + 1), (-2.0, top - 5), (1.0, top - 7.5), (4.2, top - 5.5),
                (2.0, top - 4.2), (3.0, top + 1), (5.2, top + 9)]
        s += shape_of(poly(hook), "#5b7f86")
        s += brush(hook, 1.8, INK, 0.95, taper=False)
        s += brush([(-2.6, top + 2), (0.4, top - 1.5), (2.8, top + 1.6)], 1.2, INK, 0.8)
        eyes = (wat(0.15) * 0.78, at(0.15), 2.8, "#f0e6c0")
        s += sickle(1, at(0.46), 0.3, 3.4, 11.0 * grow, 9.0, c["fin"], c["fin_tip"], 1.0)
        s += blade([(-1.3, at(0.8)), (0.2, at(0.8) + 7), (1.3, at(0.8) + 1)], (0, at(0.8)), (0, at(0.8) + 7),
                   c["fin_tip"], c["fin_tip"], line=0.9)
    elif name == "puffer":
        eyes = (w * 0.72, at(0.19), 6.4, "#f7d65a")
        s += brush(bez((-3.6, top + 3.2), (-1.5, top + 1.4), (1.5, top + 1.4), (3.6, top + 3.2), 8), 2.2, INK, 0.9)
        for t, xs in ((0.34, (-13, 13)), (0.47, (-6, 6)), (0.66, (-12, 0, 12)), (0.84, (-5, 5))):
            for x in xs:
                s += spike(x, at(t), x * 0.02, 1.0, 4.6, 3.2)
    elif name == "tuna":
        eyes = (wat(0.15) * 0.76, at(0.15), 3.3, "#e8eef2")
        s += sickle(1, at(0.38), 0.2, 3.8, 14.0 * grow, 10.0, c["fin"], c["fin_tip"], 1.0)
        for k, t in enumerate((0.66, 0.75, 0.84, 0.92)):
            for side in (-1, 1):
                s += finlet(side, wat(t) * 0.8, at(t), 5.8 - k * 0.55)
        for side in (-1, 1):
            # The keel on the tail stalk.
            s += brush([(side * 1.6, at(0.9)), (side * 4.4, at(0.98)), (side * 1.4, at(1.0))], 1.4, INK, 0.9)
    elif name == "swordfish":
        eyes = (wat(0.17) * 0.8, at(0.17), 3.4, "#d5e6f6")
        s += bill(top + 4, 36.0 + 3.0 * stage, 3.4)
        # The tall back fin, leaning over to one side.
        lean = 1.0 + 0.16 * stage
        lead = bez((0, at(0.22)), (11 * lean, at(0.2)), (21 * lean, at(0.36)), (22 * lean, at(0.62) + 3 * stage), 14)
        trail = bez(lead[-1], (16 * lean, at(0.45)), (8 * lean, at(0.42)), (0, at(0.55)), 12)
        s += blade(lead + trail[1:], (0, at(0.36)), lead[-1], "#1f3f70", GOLD_FIN if stage else "#4a78b4",
                   [(15 * lean, at(0.4)), (19 * lean, at(0.5))], 1.6)
        s += brush(lead, 1.3, "#8fc0f0", 0.95, flt=None)
    else:
        eyes = (w * 0.42, at(0.2), 3.2, "#d8e86a")
        # The wide mouth, open a little, full of teeth.
        jaw = bez((-w * 0.9, at(0.14)), (-w * 0.62, top - 2), (w * 0.62, top - 2), (w * 0.9, at(0.14)), 24)
        low = bez((-w * 0.9, at(0.14)), (-w * 0.45, at(0.1)), (w * 0.45, at(0.1)), (w * 0.9, at(0.14)), 24)
        s += shape_of(poly(jaw + low[::-1]), "#1c0b14") + brush(jaw, 2.0, INK, 0.95)
        for i in range(2, 23, 3):
            x, y = jaw[i]
            s += tooth(x, y + 0.8, x * 0.05, -7.5 if i % 2 == 0 else -5.8, 5.0)
        for i in (5, 9, 13, 17):
            x, y = jaw[i]
            s += tooth(x, y + 0.6, -x * 0.03, 5.0, 3.6)
        s += brush(low, 1.6, "#a9848f", 0.9)

    # Whiskers.
    if stage >= 2:
        for side in (-1, 1):
            nose = {"salmon": (side * 3, top + 4), "puffer": (side * 7, top + 4), "tuna": (side * 5, top + 4),
                    "swordfish": (side * 3, top + 2), "angler": (side * w * 0.82, at(0.1))}[name]
            reach = 27.0 if name != "puffer" else 30.0
            if stage >= 3:
                s += barbel(side, nose, reach + 8, 2.3, "#f1d58a", 1.8)
            else:
                s += barbel(side, nose, reach, 2.0, INK)
    ex, ey, er, iris = eyes
    for side in (-1, 1):
        s += eye(side * ex, ey, er, iris)

    if stage == 3:
        for i in range(6):
            t = 0.42 + 0.09 * i
            size = 1.0 - 0.45 * i / 6
            sway = (i % 2 * 2 - 1) * 2.0 * size
            if name == "swordfish" and i < 2:
                continue
            s += flame(0, at(t) - 4, sway, 10 * size, 4.4 * size, c["mane"], 0.6)
            s += flame(0, at(t) - 3, 0, 4.5 * size, 1.6 * size, CREAM, 0.2)
        ax, ay = {"salmon": (4.5, 16), "puffer": (5.0, 15), "tuna": (5.5, 17), "swordfish": (4.5, 15),
                  "angler": (11.0, 19)}[name]
        for side in (-1, 1):
            s += antler(side, (side * ax, top + ay), 27)
    if name == "angler":
        start = (0, at(0.24))
        s += lantern(start, (-6, top - 14), (8 + stage, top - 18 - stage * 2.5), 4.6 + 0.3 * stage)
    return svg(RECTS[name][stage], defs() + s)


# --- The frog -------------------------------------------------------------------

# Right half of the frog's body, from the snout to the rump.
FROG_BODY = [(0, -31), (8, -30), (15, -26), (20, -18), (20.5, -9), (16, -1), (12, 7), (13.5, 14), (12, 22), (7, 26),
             (0, 27)]
FROG_GROW = [1.0, 1.03, 1.06, 1.08]


def frog_limb(points, widths, colour):
    """A leg: overlapping tapered segments, all outlines first so joints merge."""
    under, over = "", ""
    for (a, b), (wa, wb) in zip(zip(points, points[1:]), zip(widths, widths[1:])):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length, dx / length
        pts = [(a[0] + nx * wa / 2, a[1] + ny * wa / 2), (b[0] + nx * wb / 2, b[1] + ny * wb / 2),
               (b[0] - nx * wb / 2, b[1] - ny * wb / 2), (a[0] - nx * wa / 2, a[1] - ny * wa / 2)]
        for sink, pad, fill in (("under", 1.7, INK), ("over", 0.0, colour)):
            part = shape_of(poly(pts), fill)
            if pad:
                part = shape_of(poly(pts), INK, pad * 2)
            for (x, y), r in ((a, wa / 2), (b, wb / 2)):
                part += '<circle cx="%s" cy="%s" r="%s" fill="%s" filter="url(#ink)"/>' % (f(x), f(y), f(r + pad), fill)
            if sink == "under":
                under += part
            else:
                over += part
    return under + over


def webbed_foot(at, angle, spread, length, toes, web, colour, claws=False):
    """Toes with round pads (or claws) joined by a web. Angle in degrees, 90 = down."""
    angles = [math.radians(angle - spread + 2 * spread * i / (toes - 1)) for i in range(toes)]
    tips = [(at[0] + math.cos(a) * length * (0.86 if i in (0, toes - 1) else 1.0),
             at[1] + math.sin(a) * length * (0.86 if i in (0, toes - 1) else 1.0)) for i, a in enumerate(angles)]
    edge = [at, tips[0]]
    for a, b in zip(tips, tips[1:]):
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        edge += [(at[0] + (mx - at[0]) * 0.74, at[1] + (my - at[1]) * 0.74), b]
    s = shape_of(poly(edge), web, 1.2)
    for tip in tips:
        s += brush([at, tip], 4.0, INK, 0.95, taper=False) + brush([at, tip], 2.0, colour, 1.0, taper=False)
        if claws:
            dx, dy = tip[0] - at[0], tip[1] - at[1]
            n = math.hypot(dx, dy)
            s += spike(tip[0], tip[1], dx / n, dy / n, 5.5, 3.2)
        else:
            s += '<circle cx="%s" cy="%s" r="2.2" fill="%s" stroke="%s" stroke-width="1.1"/>' % (
                f(tip[0]), f(tip[1]), colour, INK)
    return s


def frog_legs(stage, colour, web, claws=False):
    grow = [1.0, 1.1, 1.18, 1.22][stage]
    s = ""
    for side in (-1, 1):
        m = lambda x, y: (side * x, y)
        # Hind leg, folded: hip, knee out and forward, heel back in, long foot out.
        s += webbed_foot(m(23, 32), 90 - side * 58, 40, 15 * grow, 4, web, colour, claws)
        s += frog_limb([m(8, 18), m(32, 7), m(23, 32)], [11.0, 6.5, 4.4], colour)
        # Front leg with its hand turned forward.
        s += webbed_foot(m(27, -5), 270 + side * 28, 46, 9.5 * grow, 4, web, colour, claws)
        s += frog_limb([m(14, -6), m(26, 4), m(27, -5)], [8.5, 6.0, 4.4], colour)
        s += brush([m(14, 14), m(22, 11), m(29, 8)], 1.8, COLOURS["frog"]["shade"], 0.85)
    return s


def frog_body(half, seed, stage):
    c = COLOURS["frog"]
    pts = half + [(-x, y) for x, y in half[-2:0:-1]]
    shape = path(pts)
    cid = Ids.new()
    wide = max(x for x, _ in half)
    gid, grad = gradient([(0.0, c["shade"]), (0.1, c["flank"]), (0.26, c["band"]), (0.44, c["back"])], -wide, wide)
    top, bottom = half[0][1], half[-1][1]
    s = '<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, shape) + grad
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/><g clip-path="url(#%s)">' % (shape, gid, cid)
    rng = random.Random(seed)
    for x, t, rx, ry in ((-9, 0.34, 4.6, 6.0), (10, 0.46, 4.0, 5.0), (-5, 0.64, 3.6, 4.4), (7, 0.74, 4.6, 4.0),
                         (-12, 0.82, 3.6, 3.6), (13, 0.22, 3.0, 3.4)):
        s += blotch(x, top + (bottom - top) * t, rx, ry, "#24451f", 0.9)
    s += dots(rng, 22, wide * 0.75, top + 14, bottom - 2, 0.6, 1.3, "#1f3a1b", 0.8)
    stripe = GOLD_FIN if stage >= 1 else "#cfe58a"
    for side in (-1, 1):
        ridge = [(side * wide * k, top + (bottom - top) * t)
                 for k, t in ((0.56, 0.26), (0.5, 0.42), (0.4, 0.58), (0.36, 0.74), (0.2, 0.92))]
        s += brush(ridge, 3.4 if stage else 2.6, stripe, 0.95)
    s += brush([(0, top + (bottom - top) * t) for t in (0.08, 0.3, 0.5, 0.7)], 2.2, "#cfe58a", 0.7)
    s += brush([(-wide * 0.62, y) for y in (-22, -12, -2, 8)], 3.0, "#ffffff", 0.45, flt="blur1")
    s += "</g></g>"
    s += brush([(-x, y) for x, y in half], 2.8, INK, 0.95)
    s += brush(half, 2.1, INK, 0.88)
    return s


def frog_eye(x, y, r, side):
    """A bulging eye: a green dome standing out of the head, golden iris, wide pupil."""
    c = COLOURS["frog"]
    s = '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="1.8" filter="url(#ink)"/>' % (
        f(x), f(y), f(r), c["band"], INK)
    ix, iy = x + side * r * 0.08, y - r * 0.1
    s += '<circle cx="%s" cy="%s" r="%s" fill="#ffd84a" stroke="%s" stroke-width="0.9"/>' % (f(ix), f(iy), f(r * 0.7), INK)
    s += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % (f(ix), f(iy), f(r * 0.52), f(r * 0.34), INK)
    s += '<circle cx="%s" cy="%s" r="%s" fill="#fff"/>' % (f(ix - r * 0.24), f(iy - r * 0.26), f(r * 0.19))
    s += brush(bez((x - r * 0.9, y - r * 0.35), (x - r * 0.5, y - r * 1.15), (x + r * 0.5, y - r * 1.15),
                   (x + r * 0.9, y - r * 0.35), 10), 1.8, INK, 0.9)
    return s


def frog_face(top):
    s = brush(bez((-13, top + 6.5), (-7, top + 1.5), (7, top + 1.5), (13, top + 6.5), 14), 1.5, INK, 0.8)
    for side in (-1, 1):
        s += '<circle cx="%s" cy="%s" r="1.0" fill="%s"/>' % (side * 3.2, top + 5.5, INK)
        s += '<circle cx="%s" cy="%s" r="3.2" fill="#ef8a6a" opacity="0.6" filter="url(#blur1)"/>' % (side * 15, top + 15)
    return s


def frog(stage):
    c = COLOURS["frog"]
    k = FROG_GROW[stage]
    half = [(x * k, y * k) for x, y in FROG_BODY]
    web = GOLD_FIN if stage >= 1 else c["fin"]
    s = frog_legs(stage, c["limb"], web)
    if stage == 3:
        for side in (-1, 1):
            for x, y, dx, dy in ((15, -16, 16, 9), (15, -8, 13, 14), (12, 0, 9, 16)):
                s += flame(side * x, y, side * dx, dy, 7, c["mane"])
    s += frog_body(half, 11, stage)
    s += frog_face(-31 * k)
    if stage >= 2:
        for side in (-1, 1):
            if stage >= 3:
                s += barbel(side, (side * 8, -30 * k), 36, 2.3, "#f1d58a", 1.8)
            else:
                s += barbel(side, (side * 8, -30 * k), 30, 2.0, INK)
    if stage == 3:
        for i in range(5):
            size = 1.0 - 0.1 * i
            s += flame(0, -10 + 7.5 * i, (i % 2 * 2 - 1) * 2.0, 11 * size, 4.6 * size, c["mane"], 0.6)
            s += flame(0, -9 + 7.5 * i, 0, 5 * size, 1.8 * size, CREAM, 0.2)
        for side in (-1, 1):
            s += antler(side, (side * 6, -18), 29)
    for side in (-1, 1):
        s += frog_eye(side * 15.0 * k, -22.5 * k, 8.4, side)
    return svg(RECTS["frog"][stage], defs() + s)


# The frog dragon: a great frog with a wide head, a mane and clawed webbed feet.
FROG_DRAGON = [(0, -46), (13, -45), (24, -40), (30, -29), (26, -16), (19, -6), (18, 6), (19, 20), (15, 34), (8, 41),
               (0, 43)]


def frog_dragon():
    c = COLOURS["frog"]
    mane = c["mane"]
    s = ""
    # A spray of mane behind the rump (no tail).
    for dx, dy, wd in ((-17, 20, 9), (17, 19, 9), (-7, 30, 9), (8, 29, 9), (0, 35, 9)):
        s += flame(dx * 0.3, 36, dx, dy, wd, mane, 1.1)
        s += flame(dx * 0.3, 37, dx * 0.5, dy * 0.5, wd * 0.35, CREAM, 0.3)
    for side in (-1, 1):
        m = lambda x, y: (side * x, y)
        s += flame(side * 40, 14, side * 13, 16, 9, mane)
        s += webbed_foot(m(34, 57), 90 - side * 52, 46, 22, 4, GOLD_FIN, c["limb"], True)
        s += frog_limb([m(12, 26), m(46, 12), m(34, 57)], [21.0, 13.0, 8.0], c["limb"])
        s += flame(side * 41, 3, side * 13, 12, 8, mane)
        s += webbed_foot(m(49, -13), 270 + side * 56, 50, 16, 4, GOLD_FIN, c["limb"], True)
        s += frog_limb([m(20, -3), m(44, 7), m(49, -13)], [14.0, 10.0, 7.0], c["limb"])
    for side in (-1, 1):
        for x, y, dx, dy, wd in ((24, -34, 16, 4, 10), (23, -24, 17, 15, 11), (19, -14, 13, 24, 11),
                                 (15, -4, 9, 28, 10)):
            s += flame(side * x, y, side * dx, dy, wd, mane, 1.1)
            s += flame(side * (x - 1), y + 1, side * dx * 0.55, dy * 0.55, wd * 0.35, CREAM, 0.3)
    s += frog_body(FROG_DRAGON, 23, 4)
    s += frog_face(-46)
    for side in (-1, 1):
        whisker = bez((side * 11, -43), (side * 36, -72), (side * 62, -58), (side * 57, -38), 16)
        whisker += bez((side * 57, -38), (side * 54, -26), (side * 44, -34), (side * 49, -40), 10)[1:]
        s += brush(whisker, 4.4, INK, 0.9) + brush(whisker, 2.6, CREAM, 1.0)
    for i in range(5):
        size = 1.0 - 0.1 * i
        s += flame(0, -16 + 11 * i, (i % 2 * 2 - 1) * 2.4, 17 * size, 8.5 * size, mane, 0.8)
        s += flame(0, -14.5 + 11 * i, 0, 8 * size, 3 * size, CREAM, 0.3)
    for side in (-1, 1):
        s += antler(side, (side * 8, -30), 40)
    for side in (-1, 1):
        s += frog_eye(side * 23, -33, 12.0, side)
        s += brush(bez((side * 9, -36), (side * 14, -50), (side * 27, -51), (side * 37, -40), 10), 4.0, INK, 0.95)
        s += flame(side * 33, -39, side * 14, -1, 6, mane, 0.8)
    s += '<circle cx="0" cy="-31" r="4.0" fill="%s" stroke="%s" stroke-width="0.9"/>' % (mane, INK)
    s += '<circle cx="-1.2" cy="-32.4" r="1.3" fill="#fff"/>'
    return svg(RECTS["frog"][4], defs() + s)


def frog_width(stage, y):
    half = FROG_DRAGON if stage == 4 else [(x * FROG_GROW[stage], y * FROG_GROW[stage]) for x, y in FROG_BODY]
    for (x0, y0), (x1, y1) in zip(half, half[1:]):
        if y0 <= y <= y1 and y1 > y0:
            return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return 0.0


# --- The dragons ----------------------------------------------------------------

D_TOP = -26
D_END = {"salmon": 138, "puffer": 108, "tuna": 138, "swordfish": 138, "angler": 138}

# Right half of each dragon's head, from the snout to the neck.
HEADS = {
    "salmon": [(0, -72), (3.5, -70), (5, -63), (9, -55), (14, -45), (15, -36), (12, -28), (8, -22), (0, -19)],
    "puffer": [(0, -62), (9, -60.5), (16, -55), (21, -45), (20, -34), (14, -26), (8, -22), (0, -19)],
    "tuna": [(0, -68), (6, -65), (12, -57), (17, -46), (17, -36), (13, -27), (8, -22), (0, -19)],
    "swordfish": [(0, -68), (4, -65), (9, -57), (14, -46), (14, -35), (11, -27), (7, -22), (0, -19)],
    "angler": [(0, -62), (12, -61), (20, -55), (23, -44), (19, -33), (12, -26), (8, -22), (0, -19)],
}


def dragon_width(name, y):
    end = D_END[name]
    t = min(max((y - D_TOP) / (end - D_TOP), 0.0), 1.0)
    base = 12.6 * (1.0 - 0.72 * t ** 1.4) * (0.9 + 0.1 * math.sin(math.pi * min(t * 3, 1.0)))
    if name == "puffer":
        return base * 0.95 + 16.0 * math.exp(-((y - 16) / 30.0) ** 2)
    if name == "tuna":
        return base * (1.0 + 0.42 * math.exp(-((y - 8) / 34.0) ** 2)) * (1.0 - 0.3 * t * t)
    return base * {"salmon": 0.98, "swordfish": 0.9, "angler": 1.05}[name]


def dragon_tail(name):
    c = COLOURS[name]
    end = D_END[name]
    s = ""
    if name == "salmon":
        for dx in (-9, 9):
            s += flame(0, end - 8, dx * 1.4, 26, 8, c["mane"], 1.0)
        s += forked_tail(end - 6, 24, 36, 3.0, c["fin"], c["mane"], 0.3)
    elif name == "puffer":
        v = dict(fin=c["fin"], fin_tip=c["mane"])
        s += fan((0, end - 6), 90, 30, 44, v, 8, 0.0)
    elif name in ("tuna", "swordfish"):
        s += lunate_tail(end - 8, 32 if name == "tuna" else 30, 32, 3.0, c["fin"], c["fin_tip"])
        if name == "tuna":
            s += flame(0, end - 4, 0, 24, 7, c["mane"], 1.0)
    else:
        v = dict(fin=c["fin"], fin_tip=c["mane"])
        s += fan((0, end - 6), 90, 32, 34, v, 7, 0.0)
        for dx, dy in ((-16, 26), (16, 24), (0, 36)):
            s += flame(dx * 0.1, end - 8, dx, dy, 7, c["mane"], 1.0)
    return s


def dragon(name):
    c = COLOURS[name]
    end = D_END[name]
    mane = c["mane"]
    width = lambda y: dragon_width(name, y)
    legs = dict(d_mane=mane, d_base=c["limb"])
    s = dragon_tail(name)
    for side in (-1, 1):
        # leg() hangs from the koi dragon's width; shift it out to this body.
        for y, size in ((6, 21), (76 if name != "puffer" else 62, 18)):
            shift = max(width(y) - 12.0, 0.0) * 0.7
            s += '<g transform="translate(%s 0)">%s</g>' % (f(side * shift), leg(side, y, size, legs))
    ys = [D_TOP + (end - D_TOP) * i / 24 for i in range(25)]
    left = [(-width(y), y) for y in ys]
    right = [(width(y), y) for y in ys]
    shape = path(left + right[::-1])
    y = D_TOP + 10
    while y < end - 8:
        for side in (-1, 1):
            if name == "puffer":
                s += spike(side * width(y) * 0.92, y, side, 0.35, 9.0, 6.0)
            elif name == "tuna" and y > 62:
                s += finlet(side, width(y) * 0.8, y, 8.0)
            else:
                s += flame(side * width(y) * 0.75, y, side * 6.5, 9.5, 5.0, mane, 0.7)
        y += 10.5
    if name == "angler":
        for side in (-1, 1):
            for y in (8, 32, 56, 90):
                s += flame(side * width(y) * 0.8, y, side * 11, 7, 6.0, c["limb"], 0.9)

    cid = Ids.new()
    half = max(width(y) for y in ys)
    gid, grad = gradient([(0.0, c["shade"]), (0.09, c["flank"]), (0.2, c["band"]), (0.36, c["back"])], -half, half)
    s += '<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, shape) + grad
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/><g clip-path="url(#%s)">' % (shape, gid, cid)
    rng = random.Random(len(name))
    row, y = 0, D_TOP + 4
    while y < end:
        for i in range(-4, 5):
            x = i * 6.4 + (3.2 if row % 2 else 0)
            s += '<path d="M%s %s q3.2 6 6.4 0" fill="none" stroke="%s" stroke-width="0.9" stroke-opacity="0.45"/>' % (
                f(x - 3.2), f(y), INK)
        y += 4.4
        row += 1
    if name == "salmon":
        s += dots(rng, 90, 6.5, D_TOP, end, 0.8, 1.8, "#12191c", 0.95)
    elif name == "puffer":
        for x, yy, r in ((-9, 4, 6), (9, 20, 6), (-6, 38, 5), (4, 58, 4)):
            s += blotch(x, yy, r, r, "#5c3d22")
        s += dots(rng, 40, 16, D_TOP, 70, 0.8, 1.6, "#4a301c", 0.8)
        s += '<path d="%s" fill="none" stroke="#fdf6e0" stroke-width="9" filter="url(#blur1)"/>' % shape
    elif name == "angler":
        s += dots(rng, 70, 11, D_TOP, end, 0.6, 1.8, "#b9929e", 0.75)
    else:
        for side in (-1, 1):
            s += brush([(side * width(y) * 0.66, y) for y in ys[1:-1]], 1.8, "#eaf2fb", 0.9, flt="blur1")
    s += "</g></g>"
    s += brush(left, 2.8, INK, 0.95)
    s += brush(right, 2.1, INK, 0.85)

    # Spine: each species keeps its own.
    if name == "swordfish":
        lead = bez((0, -12), (14, -8), (30, 14), (34, 48), 16)
        trail = bez((34, 48), (22, 24), (12, 26), (2, 52), 14)
        s += blade(lead + trail[1:], (0, 12), (34, 48), "#1f3f70", "#5a92d0", [(20, 12), (27, 28)], 1.7)
        s += brush(lead, 1.8, "#8fc0f0", 0.95, flt=None)
    y, i = (62 if name == "swordfish" else D_TOP + 14), 0
    while y < end - 8:
        size = 1.0 - 0.55 * (y - D_TOP) / (end - D_TOP)
        if name == "puffer":
            for x in (-7, 7) if i % 2 else (0,):
                s += spike(x, y, 0.0, 1.0, 7.0 * size + 1.0, 4.0)
        else:
            s += flame(0, y, (i % 2 * 2 - 1) * 2.2 * size, 13 * size, 6.5 * size, mane, 0.8)
            s += flame(0, y + 1.5, 0, 6 * size, 2.4 * size, CREAM, 0.3)
        y += 10.5 * size + 3
        i += 1

    # Mane swept back from the head.
    spread = {"salmon": 0.9, "puffer": 1.12, "tuna": 1.0, "swordfish": 0.9, "angler": 1.08}[name]
    for side in (-1, 1):
        for bx, by, dx, dy, wd in ((13, -38, 21, 8, 10), (14, -31, 20, 19, 10), (10, -25, 14, 26, 10),
                                   (5, -22, 6, 27, 9)):
            s += flame(side * bx * spread, by, side * dx, dy, wd, mane, 1.1)
            s += flame(side * (bx - 1) * spread, by + 1, side * dx * 0.55, dy * 0.55, wd * 0.35, CREAM, 0.3)
    for side in (-1, 1):
        s += antler(side, (side * 9, -40), 34)
    if name == "swordfish":
        s += bill(-61, 50, 4.6)

    half_head = HEADS[name]
    head = path(half_head + [(-x, y) for x, y in half_head[-2:0:-1]])
    gid = Ids.new()
    s += ('<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="0" cy="-44" r="27">'
          '<stop offset="0" stop-color="%s"/><stop offset="0.62" stop-color="%s"/><stop offset="1" stop-color="%s"/>'
          '</radialGradient>' % (gid, c["band"], c["back"], c["flank"] if name != "angler" else c["shade"]))
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/></g>' % (head, gid)
    s += brush([(-x, y) for x, y in half_head], 2.8, INK, 0.95)
    s += brush(half_head, 2.2, INK, 0.9)
    ex, ey, er = dict(salmon=(9.0, -42, 4.0), puffer=(15.0, -46, 6.4), tuna=(10.5, -42, 4.3),
                      swordfish=(9.0, -44, 4.4), angler=(10.0, -44, 3.8))[name]
    if name == "salmon":
        hook = [(-5, -66), (-3.4, -74), (-1.6, -80), (1.6, -82), (5, -79.5), (2.4, -78), (3.4, -73), (5, -66)]
        s += shape_of(poly(hook), "#5b7f86") + brush(hook, 2.0, INK, 0.95, taper=False)
        s += dots(random.Random(5), 14, 8, -55, -28, 0.7, 1.3, "#12191c", 0.9)
    elif name == "puffer":
        s += brush(bez((-4.5, -57), (-1.5, -60), (1.5, -60), (4.5, -57), 8), 2.6, INK, 0.95)
        for x, y in ((-12, -56), (12, -56), (-21, -40), (21, -40)):
            s += spike(x, y, x, y + 42, 7.0, 4.5)
        s += dots(random.Random(9), 10, 9, -38, -26, 0.8, 1.7, "#4a301c", 0.85)
    elif name == "angler":
        jaw = bez((-20, -50), (-15, -66), (15, -66), (20, -50), 24)
        low = bez((-20, -50), (-10, -55), (10, -55), (20, -50), 24)
        s += shape_of(poly(jaw + low[::-1]), "#1c0b14") + brush(jaw, 2.2, INK, 0.95)
        for i in range(2, 23, 3):
            x, y = jaw[i]
            s += tooth(x, y + 0.8, x * 0.07, -8.5 if i % 2 == 0 else -6.6, 5.2)
        for i in (5, 9, 13, 17):
            x, y = jaw[i]
            s += tooth(x, y + 0.6, 0.0, 5.4, 3.8)
        s += brush(low, 1.8, "#a9848f", 0.9)
    elif name == "tuna":
        for side in (-1, 1):
            s += brush(bez((side * 3, -63), (side * 10, -56), (side * 13, -48), (side * 14, -36), 10), 2.0,
                       "#e3e9ee", 0.9)
    for side in (-1, 1):
        s += brush(bez((side * 2, ey - 2), (side * (ex - 3), ey - er - 6), (side * (ex + 3), ey - er - 4),
                       (side * (ex + er + 2), ey + 1), 10), 3.0, INK, 0.95)
        s += eye(side * ex, ey, er, "#ffe27a")
        s += brush([(side * ex, ey - 3), (side * ex, ey), (side * ex, ey + 3)], 1.3, INK, 1.0)
        nose = dict(salmon=(4, -62), puffer=(9, -57), tuna=(7, -61), swordfish=(5, -60), angler=(19, -50))[name]
        whisker = bez((side * nose[0], nose[1]), (side * 46, nose[1] - 14), (side * 60, -34), (side * 42, -10), 16)
        whisker += bez((side * 42, -10), (side * 32, 4), (side * 46, 16), (side * 54, 5), 10)[1:]
        s += brush(whisker, 4.2, INK, 0.9) + brush(whisker, 2.4, CREAM, 1.0)
    if name == "angler":
        s += lantern((0, -38), (-8, -82), (11, -84), 6.2)
    elif name != "puffer":
        s += '<circle cx="0" cy="-50" r="3.0" fill="%s" stroke="%s" stroke-width="0.9"/>' % (mane, INK)
        s += '<circle cx="-0.9" cy="-51" r="1.0" fill="#fff"/>'
    return svg(RECTS[name][4], defs() + s)


# --- Gold leaf ------------------------------------------------------------------

def gold(name, stage):
    """Like gen.gold(), inside this character's own outline."""
    rng = random.Random(100 + stage + len(name) * 7)
    if name == "frog":
        width_at = lambda y: frog_width(stage, y)
        y0, y1, step = (-8, 24, 4.3) if stage < 4 else (-18, 40, 4.4)
    elif stage < 4:
        top, bottom, w = DIMS[name][stage]
        width_at = lambda y: width_of(name, (y - top) / (bottom - top)) * w
        y0, y1, step = top + (bottom - top) * 0.3, bottom - 3, 4.3
    else:
        width_at = lambda y: dragon_width(name, y)
        y0, y1, step = D_TOP + 6, D_END[name] - 4, 4.4
    cells = []
    y, row = y0, 0
    while y < y1:
        x = -30.0 + (step * 0.55 if row % 2 else 0)
        while x <= 30:
            if abs(x) < width_at(y) - 2.0 and abs(x) > 1.0:
                cells.append((x, y))
            x += step * 1.1
        y += step * 0.85
        row += 1
    order = list(range(len(cells)))
    rng.shuffle(order)
    s = ""
    for k, i in enumerate(order):
        x, y = cells[i]
        g = 6 + int(244 * k / len(order))
        r = step * 0.62
        lum = rng.randint(70, 190)
        d = "M%s %s q%s %s %s 0 q%s %s %s 0 Z" % (f(x - r), f(y - 1), f(r), f(r * 2.3), f(2 * r), f(-r), f(r * 0.7),
                                                 f(-2 * r))
        s += '<path d="%s" fill="rgb(%d,%d,0)"/>' % (d, lum, g)
        s += '<path d="M%s %s q%s %s %s 0" fill="none" stroke="rgb(245,%d,0)" stroke-width="0.9"/>' % (
            f(x - r * 0.75), f(y + 0.4), f(r * 0.75), f(r * 1.5), f(1.5 * r), g)
    return svg(RECTS[name][stage], s)


def pack_gold(source, target):
    """PNG gold masks to lossless WebP, at 2 texels per game pixel."""
    from PIL import Image
    for file in sorted(os.listdir(source)):
        if file.startswith("gold_") and file.endswith(".png"):
            image = Image.open(os.path.join(source, file)).convert("RGBA")
            size = (image.width * 2 // 3, image.height * 2 // 3)
            image = image.resize(size, Image.NEAREST)
            image.save(os.path.join(target, file[:-4] + ".webp"), lossless=True, quality=100, method=6)


def paint(name, stage):
    if name == "frog":
        return frog_dragon() if stage == 4 else frog(stage)
    return dragon(name) if stage == 4 else carp(name, stage)


def main():
    if sys.argv[1] == "--gold":
        pack_gold(sys.argv[2], sys.argv[3])
        return
    out = sys.argv[1]
    os.makedirs(os.path.join(out, "gold"), exist_ok=True)
    for name in RECTS:
        for stage in range(5):
            data = paint(name, stage)
            with open(os.path.join(out, "koi_%d_%s.svg" % (stage, name)), "w") as handle:
                handle.write(data)
            with open(os.path.join(out, "gold", "gold_%d_%s.svg" % (stage, name)), "w") as handle:
                handle.write(gold(name, stage))


if __name__ == "__main__":
    main()
