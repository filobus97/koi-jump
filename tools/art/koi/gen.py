#!/usr/bin/env python3
"""Paints the koi and dragon textures as SVG (ink-wash style, seen from above).

    python3 tools/art/koi/gen.py <svg dir>
    node tools/render_art.js <svg dir> assets/art/koi --webp
    node tools/render_art.js <svg dir>/gold assets/art/koi    (PNG: must be lossless)

One file per stage and variant (koi_<stage>_<variant>) and one gold-leaf mask
per stage (gold_<stage>: red = light/dark of a scale, green = the gold amount
at which that scale appears). Units are game pixels, origin = koi centre.
The rectangles must match BODIES in scripts/koi_art.gd.
"""
import math
import os
import random
import sys

SCALE = 3
INK = "#1d1a19"

# x0, y0, width, height of each stage's texture.
RECTS = [
    (-40, -46, 80, 114),
    (-44, -46, 88, 136),
    (-58, -48, 116, 140),
    (-60, -68, 120, 180),
    (-68, -82, 136, 262),
]

# Patches: (x, y, rx, ry) as fractions of body half width / body length.
KOHAKU = [(-0.05, 0.09, 0.72, 0.085), (0.35, 0.38, 0.72, 0.135), (-0.45, 0.55, 0.55, 0.09), (0.15, 0.79, 0.6, 0.075)]

VARIANTS = {
    "kohaku": dict(base="#f8f2e4", shade="#c9bda6", patches=[("#cf3a2c", KOHAKU)],
                   fin="#f6efdf", fin_tip="#e8a08a", net="#8a7a66",
                   d_base="#dea23c", d_shade="#8a5a1c", d_belly="#f6dfa0", d_mane="#c8322b",
                   d_patch="#b83a22"),
    "showa": dict(base="#35302f", shade="#121010", patches=[
                      ("#cc3a2b", [(0.2, 0.14, 1.0, 0.11), (-0.5, 0.48, 0.9, 0.12), (0.3, 0.76, 0.8, 0.09)]),
                      ("#f3ecdc", [(-0.55, 0.28, 0.7, 0.08), (0.55, 0.60, 0.65, 0.09), (-0.1, 0.92, 0.7, 0.05)])],
                  fin="#e9e1d2", fin_tip="#3b3534", net="#000000",
                  d_base="#3d3836", d_shade="#0f0d0d", d_belly="#c9bfae", d_mane="#d23b2a",
                  d_patch="#b83226"),
    "asagi": dict(base="#7d9db2", shade="#3d5a70", patches=[
                      ("#dc7436", [(-1.0, 0.20, 0.55, 0.10), (1.0, 0.20, 0.55, 0.10), (-1.0, 0.50, 0.6, 0.14),
                                   (1.0, 0.50, 0.6, 0.14), (0.0, 0.05, 0.45, 0.04)])],
                  fin="#f0c59c", fin_tip="#d9662c", net="#eef4f6",
                  d_base="#4f8796", d_shade="#1f4552", d_belly="#c6e2dc", d_mane="#e07a34",
                  d_patch="#35647c"),
    "ogon": dict(base="#eec05a", shade="#a8741f", patches=[],
                 fin="#f7dc93", fin_tip="#e0a336", net="#8c5c10",
                 d_base="#f0c455", d_shade="#a26c18", d_belly="#fff0bd", d_mane="#f7e6b0",
                 d_patch="#e3a62f"),
    "tancho": dict(base="#f9f5ea", shade="#c6bfb0", patches=[("#c92f26", [(0.0, 0.16, 0.78, 0.085)])],
                   fin="#f8f4ea", fin_tip="#cfd3d0", net="#8a8478",
                   d_base="#ece6d8", d_shade="#948d80", d_belly="#fffaf0", d_mane="#c92f26",
                   d_patch="#d8d0bf"),
}

# Width along the body: (t, fraction of the maximum half width).
PROFILE = [(0.0, 0.0), (0.02, 0.36), (0.08, 0.68), (0.2, 0.93), (0.33, 1.0), (0.48, 0.9),
           (0.64, 0.68), (0.8, 0.44), (0.92, 0.27), (1.0, 0.22)]

# Carp stages: nose, tail base, half width, fin length, tail length, tail spread, whisker.
STAGES = [
    dict(top=-35, bottom=28, w=16.5, fin=18, tail=30, spread=17, whisker=7),
    dict(top=-36, bottom=28, w=17.5, fin=22, tail=50, spread=25, whisker=11),
    dict(top=-37, bottom=30, w=18, fin=30, tail=52, spread=30, whisker=30),
    dict(top=-40, bottom=42, w=19, fin=32, tail=58, spread=32, whisker=36),
]


def f(v):
    return "%.2f" % v


def path(points, close=True):
    """Smooth path (Catmull-Rom) through the points."""
    pts = list(points)
    n = len(pts)
    d = "M%s %s " % (f(pts[0][0]), f(pts[0][1]))
    count = n if close else n - 1
    for i in range(count):
        p0 = pts[(i - 1) % n] if close or i > 0 else pts[i]
        p1, p2 = pts[i], pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if close or i + 2 < n else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += "C%s %s %s %s %s %s " % (f(c1[0]), f(c1[1]), f(c2[0]), f(c2[1]), f(p2[0]), f(p2[1]))
    return d + ("Z" if close else "")


def brush(points, width, color=INK, opacity=0.9, taper=True, flt="ink"):
    """A stroke of varying width, like one pass of a brush."""
    left, right = [], []
    n = len(points)
    for i, p in enumerate(points):
        a = points[max(i - 1, 0)]
        b = points[min(i + 1, n - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length, dx / length
        u = i / max(n - 1, 1)
        w = width * (0.25 + 0.75 * math.sin(math.pi * min(0.08 + u * 0.87, 1.0)) ** 0.6) if taper else width
        left.append((p[0] + nx * w / 2, p[1] + ny * w / 2))
        right.append((p[0] - nx * w / 2, p[1] - ny * w / 2))
    fa = ' filter="url(#%s)"' % flt if flt else ""
    return '<path d="%s" fill="%s" fill-opacity="%s"%s/>' % (path(left + right[::-1]), color, opacity, fa)


def bez(p0, p1, p2, p3, n=16):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append(tuple(u ** 3 * p0[k] + 3 * u * u * t * p1[k] + 3 * u * t * t * p2[k] + t ** 3 * p3[k]
                         for k in (0, 1)))
    return out


def profile(t):
    for (t0, w0), (t1, w1) in zip(PROFILE, PROFILE[1:]):
        if t0 <= t <= t1:
            return w0 + (w1 - w0) * (t - t0) / (t1 - t0)
    return PROFILE[-1][1]


def outline(top, bottom, w):
    ts = [t for t, _ in PROFILE]
    left = [(-profile(t) * w, top + (bottom - top) * t) for t in ts]
    right = [(profile(t) * w, top + (bottom - top) * t) for t in ts[1:]]
    return left, right


def defs(extra=""):
    return """<defs>
<filter id="ink" x="-20%" y="-20%" width="140%" height="140%">
  <feTurbulence type="fractalNoise" baseFrequency="0.28" numOctaves="2" seed="7"/>
  <feDisplacementMap in="SourceGraphic" scale="1.3" xChannelSelector="R" yChannelSelector="G"/>
</filter>
<filter id="edge" x="-30%" y="-30%" width="160%" height="160%">
  <feTurbulence type="fractalNoise" baseFrequency="0.11" numOctaves="3" seed="11"/>
  <feDisplacementMap in="SourceGraphic" scale="5" xChannelSelector="R" yChannelSelector="G"/>
</filter>
<filter id="patch" x="-30%" y="-30%" width="160%" height="160%">
  <feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="5"/>
  <feDisplacementMap in="SourceGraphic" scale="4" xChannelSelector="R" yChannelSelector="G"/>
  <feGaussianBlur stdDeviation="0.25"/>
</filter>
<filter id="grain" x="-10%" y="-10%" width="120%" height="120%">
  <feTurbulence type="fractalNoise" baseFrequency="0.16" numOctaves="3" seed="3" result="n"/>
  <feColorMatrix in="n" type="matrix" values="0 0 0 0 0.25  0 0 0 0 0.2  0 0 0 0 0.16  0 0 0 0.9 -0.36" result="d"/>
  <feComposite in="d" in2="SourceAlpha" operator="in" result="c"/>
  <feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="c"/></feMerge>
</filter>
<filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.4"/></filter>
<filter id="blur1" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="0.9"/></filter>
""" + extra + "</defs>"


def svg(rect, body):
    x, y, w, h = rect
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">%s</svg>'
            % (w * SCALE, h * SCALE, x, y, w, h, body))


class Ids:
    n = 0

    @classmethod
    def new(cls):
        cls.n += 1
        return "i%d" % cls.n


def fan(base, angle, length, spread, v, rays=7, notch=0.0, tip=None, opacity=0.93):
    """A translucent fin: angle in degrees (90 = down), spread = half angle."""
    rng = random.Random(int(abs(base[0]) * 13 + base[1] * 7 + length))
    a0 = math.radians(angle)
    sp = math.radians(spread)
    edge = []
    steps = 24
    for i in range(steps + 1):
        u = i / steps
        a = a0 - sp + 2 * sp * u
        r = length * (0.80 + 0.2 * math.sin(math.pi * u) ** 0.5)
        r *= 1.0 - notch * math.exp(-((u - 0.5) / 0.16) ** 2)
        r *= 1.0 - 0.025 * (1.0 - abs(math.sin(math.pi * u * 4)))
        edge.append((base[0] + math.cos(a) * r, base[1] + math.sin(a) * r))
    side = (-math.sin(a0), math.cos(a0))
    pts = [(base[0] - side[0] * 3.5, base[1] - side[1] * 3.5)] + edge + [(base[0] + side[0] * 3.5, base[1] + side[1] * 3.5)]
    gid = Ids.new()
    tip = tip or v["fin_tip"]
    s = ('<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">'
         '<stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset="0.6" stop-color="%s" stop-opacity="%s"/>'
         '<stop offset="1" stop-color="%s" stop-opacity="0.8"/></radialGradient>'
         % (gid, f(base[0]), f(base[1]), f(length), v["fin"], opacity, v["fin"], opacity * 0.9, tip))
    s += '<path d="%s" fill="url(#%s)" filter="url(#ink)"/>' % (path(pts), gid)
    for i in range(rays):
        u = (i + 0.5) / rays
        a = a0 - sp + 2 * sp * u
        r = length * rng.uniform(0.68, 0.82) * (1.0 - notch * math.exp(-((u - 0.5) / 0.16) ** 2))
        end = (base[0] + math.cos(a) * r, base[1] + math.sin(a) * r)
        mid = (base[0] + math.cos(a - 0.12 * (u - 0.5)) * r * 0.55, base[1] + math.sin(a - 0.12 * (u - 0.5)) * r * 0.55)
        s += brush(bez(base, mid, mid, end, 8), 0.9, INK, 0.34)
    s += ('<path d="%s" fill="none" stroke="%s" stroke-width="1.25" stroke-opacity="0.82" stroke-linejoin="round" '
          'filter="url(#ink)"/>' % (path(pts), INK))
    return s


def stroke(points, widths, color=INK, opacity=0.93):
    """A contour whose width follows widths (spread evenly along the points)."""
    left, right = [], []
    n = len(points)
    for i, p in enumerate(points):
        a, b = points[max(i - 1, 0)], points[min(i + 1, n - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy) or 1.0
        u = i / max(n - 1, 1) * (len(widths) - 1)
        k = min(int(u), len(widths) - 2)
        w = widths[k] + (widths[k + 1] - widths[k]) * (u - k)
        nx, ny = -dy / length * w / 2, dx / length * w / 2
        left.append((p[0] + nx, p[1] + ny))
        right.append((p[0] - nx, p[1] - ny))
    return '<path d="%s" fill="%s" fill-opacity="%s" filter="url(#ink)"/>' % (poly(left + right[::-1]), color, opacity)


def poly(points):
    return "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in points) + " Z"


def flip(points):
    return [(-x, y) for x, y in points]


def quad(a, b, c, n=8):
    return [tuple((1 - t) ** 2 * a[k] + 2 * (1 - t) * t * b[k] + t * t * c[k] for k in (0, 1))
            for t in (i / n for i in range(n + 1))]


def tail_shape(kind, stalk, y, span, length):
    """Right half of a tail: the side edge from the stalk, then the trailing edge back to the middle."""
    at = lambda x, t: (x * span, y + t * length)
    s = (stalk, y)
    if kind == "forked":
        side = bez(s, (stalk + 1.0, y + length * 0.35), at(0.8, 0.55), at(1.0, 1.0), 14)
        trail = bez(at(1.0, 1.0), at(0.55, 0.87), at(0.22, 0.66), at(0.0, 0.54), 14)
    elif kind == "lunate":
        side = bez(s, at(0.4, 0.05), at(0.95, 0.5), at(1.0, 1.0), 16)
        trail = bez(at(1.0, 1.0), at(0.72, 0.66), at(0.35, 0.44), at(0.0, 0.44), 16)
    elif kind == "veil":
        side = bez(s, at(0.28, 0.26), at(0.92, 0.42), at(1.0, 0.8), 16)
        trail = quad(at(1.0, 0.8), at(0.95, 1.06), at(0.55, 0.95)) + quad(at(0.55, 0.95), at(0.3, 1.1), at(0.0, 0.93))[1:]
    elif kind == "flame":
        side = bez(s, at(0.35, 0.3), at(0.9, 0.35), at(1.0, 0.82), 14)
        trail = (quad(at(1.0, 0.82), at(0.6, 0.62), at(0.34, 0.6)) + quad(at(0.34, 0.6), at(0.5, 0.85), at(0.3, 0.98))[1:]
                 + quad(at(0.3, 0.98), at(0.18, 0.75), at(0.0, 1.0))[1:])
    else:  # a round fan
        side = bez(s, at(0.22, 0.3), at(0.9, 0.45), at(1.0, 0.76), 14)
        trail = bez(at(1.0, 0.76), at(0.85, 1.05), at(0.35, 1.02), at(0.0, 1.02), 14)
    return side, trail


def joined_tail(body, kind, span, length, join, colour, tip, width=(2.0, 1.7), rays=5, notch=0.0):
    """A tail that grows out of the body. body: the last points of the body's right
    edge, running down to the stalk. The wash fades in over them and each side gets
    one unbroken contour from the body to the tail tip."""
    stalk, y = body[-1]
    side, trail = tail_shape(kind, stalk, y, span, length)
    right = body[:-1] + side
    half = right + trail[1:]
    shape = poly(half + flip(half[::-1])[1:])
    y0 = body[0][1]
    end = max(p[1] for p in half)
    mark = (y - y0) / (end - y0)
    gid = Ids.new()
    s = ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="0" y1="%s" x2="0" y2="%s">'
         '<stop offset="0" stop-color="%s" stop-opacity="0"/><stop offset="%s" stop-color="%s" stop-opacity="1"/>'
         '<stop offset="%s" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
         % (gid, f(y0), f(end), join, f(mark), colour, f(mark + (1 - mark) * 0.45), colour, tip))
    s += '<path d="%s" fill="url(#%s)" filter="url(#ink)"/>' % (shape, gid)
    for i in range(rays):
        k = int(round((i + 0.5) / rays * 2 * (len(trail) - 1)))
        px, py = trail[k] if k < len(trail) else (-trail[2 * (len(trail) - 1) - k][0], trail[2 * (len(trail) - 1) - k][1])
        px, py = px * 0.82, y + (py - y) * 0.84
        s += brush(bez((px * 0.08, y + 1), (px * 0.3, y + (py - y) * 0.35), (px * 0.7, y + (py - y) * 0.7), (px, py), 8),
                   1.0, INK, 0.36)
    for sign, w in zip((-1, 1), width):
        s += stroke([(sign * x, yy) for x, yy in right], [w * 1.05, w, w * 0.9, w * 0.75])
        s += stroke([(sign * x, yy) for x, yy in trail], [w * 0.75, w * 0.7, w * 0.6])
    return s


def veil(y, span, length, colour, tip, opacity=0.8):
    """The wide back layer of a koi tail, under the body: one closed outline."""
    side, trail = tail_shape("veil", 3.0, y, span, length)
    half = side + trail[1:]
    pts = half + flip(half[::-1])[1:]
    gid = Ids.new()
    s = ('<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="0" cy="%s" r="%s">'
         '<stop offset="0" stop-color="%s"/><stop offset="0.6" stop-color="%s"/><stop offset="1" stop-color="%s"/>'
         '</radialGradient>' % (gid, f(y), f(length * 1.15), colour, colour, tip))
    s += '<path d="%s" fill="url(#%s)" fill-opacity="%s" filter="url(#ink)"/>' % (poly(pts), gid, opacity)
    for x in (-0.82, -0.56, -0.3, 0.3, 0.56, 0.82):
        s += brush(bez((x * 2, y + 2), (x * span * 0.35, y + length * 0.35), (x * span * 0.7, y + length * 0.6),
                       (x * span, y + length * 0.86), 8), 0.9, INK, 0.3)
    s += ('<path d="%s" fill="none" stroke="%s" stroke-width="1.3" stroke-opacity="0.85" stroke-linejoin="round" '
          'filter="url(#ink)"/>' % (poly(pts), INK))
    return s


def scale_net(top, bottom, w, color, opacity, step=4.6):
    s = '<g fill="none" stroke="%s" stroke-opacity="%s" stroke-width="0.65" stroke-linecap="round">' % (color, opacity)
    row = 0
    y = top + (bottom - top) * 0.24
    while y < bottom - 3:
        x = -w + (step * 0.6 if row % 2 else 0)
        while x <= w:
            s += '<path d="M%s %s q%s %s %s 0"/>' % (f(x - step * 0.55), f(y), f(step * 0.55), f(step * 0.85), f(step * 1.1))
            x += step * 1.2
        y += step * 0.82
        row += 1
    return s + "</g>"


def barbel(side, start, length, width, color, outline_w=0.0):
    """A whisker that leaves the snout and sweeps outwards, clear of the eyes."""
    x, y = start
    pts = bez((x, y), (x + side * length * 0.42, y - length * 0.22), (x + side * length * 0.95, y - length * 0.08),
              (x + side * length * 0.95, y + length * 0.46), 18)
    s = ""
    if outline_w:
        s += brush(pts, width + outline_w, INK, 0.9)
    return s + brush(pts, width, color, 0.95)


def antler(side, base, size, fill="#f1d58a"):
    x, y = base
    main = bez((x, y), (x + side * size * 0.45, y - size * 0.35), (x + side * size * 0.2, y - size * 0.7),
               (x + side * size * 0.55, y - size), 12)
    tine = bez(main[5], (main[5][0] + side * size * 0.35, main[5][1] - size * 0.05),
               (main[5][0] + side * size * 0.5, main[5][1] - size * 0.2),
               (main[5][0] + side * size * 0.52, main[5][1] - size * 0.45), 10)
    return horn(main, tine, size * 0.17, size * 0.12, fill)


def horn(main, tine, w1, w2, fill="#f1d58a"):
    """Two branches with one shared outline."""
    s = stroke(main, [w1 + 2.8, w1 + 2.4, w1 * 0.6 + 2.2], INK, 1.0)
    s += stroke(tine, [w2 + 2.6, w2 * 0.6 + 2.2], INK, 1.0)
    s += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(main[0][0]), f(main[0][1]), f(w1 / 2 + 1.3), INK)
    for pts in (main, tine):
        for point in (pts[-1],):
            s += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(point[0]), f(point[1]), f(w2 * 0.3 + 0.8), INK)
    s += stroke(main, [w1, w1 * 0.8, w1 * 0.6], fill, 1.0) + stroke(tine, [w2, w2 * 0.6], fill, 1.0)
    for pts, r in ((main, w2 * 0.3), (tine, w2 * 0.3)):
        s += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(pts[-1][0]), f(pts[-1][1]), f(r), fill)
    s += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(main[0][0]), f(main[0][1]), f(w1 / 2), fill)
    return s


def side_antler(side, half_width, eye_x, eye_y, eye_r):
    """Stage 3 antlers: paint before the body, which hides the root. They leave the
    head just behind the eyes and point out and forwards (smaller than a dragon's)."""
    y = eye_y + eye_r + 3.0
    x = max(half_width, eye_x + eye_r - 5.0)
    main = bez((side * (x - 5), y), (side * (x + 5), y + 1), (side * (x + 7), y - 6), (side * (x + 9), y - 15), 16)
    m = main[10]
    tine = bez(m, (m[0] + side * 3.5, m[1]), (m[0] + side * 5.5, m[1] - 1.5), (m[0] + side * 6.0, m[1] - 6), 10)
    return horn(main, tine, 4.3, 3.0)


def flame(x, y, dx, dy, width, color, line=0.9):
    """A tuft of mane: starts at (x, y) and sweeps to (x+dx, y+dy)."""
    length = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / length * width / 2, dx / length * width / 2
    tip = (x + dx, y + dy)
    d = ("M%s %s Q%s %s %s %s Q%s %s %s %s Z"
         % (f(x + nx), f(y + ny), f(x + dx * 0.35 + nx * 1.5), f(y + dy * 0.35 + ny * 1.5), f(tip[0]), f(tip[1]),
            f(x + dx * 0.55 - nx * 0.4), f(y + dy * 0.55 - ny * 0.4), f(x - nx), f(y - ny)))
    return ('<path d="%s" fill="%s" filter="url(#ink)"/>'
            '<path d="%s" fill="none" stroke="%s" stroke-opacity="0.75" stroke-width="%s" filter="url(#ink)"/>'
            % (d, color, d, INK, line))


def eye(x, y, r, iris):
    return ('<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="0.8"/>'
            '<circle cx="%s" cy="%s" r="%s" fill="%s"/><circle cx="%s" cy="%s" r="%s" fill="#fff"/>'
            % (f(x), f(y), f(r), iris, INK, f(x), f(y - r * 0.1), f(r * 0.64), INK,
               f(x - r * 0.3), f(y - r * 0.38), f(r * 0.27)))


def edge_points(width_at, top, bottom, t0, t1, n):
    return [(width_at(t), top + (bottom - top) * t) for t in (t0 + (t1 - t0) * i / n for i in range(n + 1))]


def carp(stage, name):
    v = VARIANTS[name]
    p = STAGES[stage]
    top, bottom, w = p["top"], p["bottom"], p["w"]
    length = bottom - top
    s = ""
    # Back layers: the wide veil of the tail, then side fins.
    if stage >= 1:
        s += veil(bottom - 4, p["spread"] * 1.12, p["tail"] * 1.04, v["fin"], v["fin_tip"], 0.78)
    for side in (-1, 1):
        y1 = top + length * 0.33
        base = (side * profile(0.33) * w * 0.82, y1)
        ang = 90 - side * 62
        if stage >= 2:
            s += fan((base[0], base[1] + 2), ang + side * -4, p["fin"] * 1.18, 40, v, 0, 0.0, opacity=0.62)
        s += fan(base, ang - side * 4, p["fin"] * (0.88 if stage >= 2 else 1.0), 29, v, 7)
        base2 = (side * profile(0.68) * w * 0.75, top + length * 0.68)
        s += fan(base2, 90 - side * 40, p["fin"] * 0.62, 24, v, 5)
    ex, ey = profile(0.17) * w * 0.72, top + length * 0.15
    er = 3.1 if stage < 3 else 3.4
    if stage == 3:
        for side in (-1, 1):
            s += side_antler(side, profile((ey + er + 3.0 - top) / length) * w, ex, ey, er)
    # Body.
    left, right = outline(top, bottom, w)
    shape = path(left + right[::-1])
    cid, gid = Ids.new(), Ids.new()
    s += '<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, shape)
    s += ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="0" x2="%s" y2="0">'
          '<stop offset="0" stop-color="%s"/><stop offset="0.24" stop-color="%s"/><stop offset="0.45" stop-color="%s"/>'
          '<stop offset="0.72" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
          % (gid, -w, w, v["shade"], v["base"], v["base"], v["base"], v["shade"]))
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/><g clip-path="url(#%s)">' % (shape, gid, cid)
    for color, spots in v["patches"]:
        for k, (px, t, rx, ry) in enumerate(spots):
            cx, cy = px * w, top + length * t
            rng = random.Random(k * 31 + stage)
            pts = []
            for i in range(10):
                a = math.tau * i / 10
                j = rng.uniform(0.72, 1.18)
                pts.append((cx + math.cos(a) * rx * w * j, cy + math.sin(a) * ry * length * j))
            s += '<path d="%s" fill="%s" filter="url(#patch)"/>' % (path(pts), color)
            s += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#000" opacity="0.14" filter="url(#soft)"/>' % (
                f(cx), f(cy + ry * length * 0.35), f(rx * w * 0.55), f(ry * length * 0.4))
    s += scale_net(top, bottom, w, v["net"], 0.6 if name == "asagi" else 0.3)
    # Side shading and a wet highlight.
    for side in (-1, 1):
        s += brush([(side * profile(t) * w * 0.97, top + length * t) for t in (0.1, 0.25, 0.4, 0.55, 0.7, 0.85)],
                   5.0, v["shade"], 0.6, flt="soft")
    s += brush([(-w * 0.45, top + length * t) for t in (0.2, 0.32, 0.44, 0.56)], 3.4, "#ffffff", 0.65, flt="blur1")
    s += "</g></g>"
    # Ridge, gills and head.
    s += brush([(0, top + length * t) for t in (0.36, 0.46, 0.56, 0.66, 0.76, 0.84)], 1.7, INK, 0.42)
    hy = top + length * 0.27
    for side in (-1, 1):
        s += brush(bez((side * w * 0.88, hy - 6), (side * w * 0.72, hy + 2), (side * w * 0.4, hy + 3),
                       (side * w * 0.12, hy + 1), 10), 1.3, INK, 0.5)
    # Contour down to the tail: heavy on one side, lighter on the other.
    width_at = lambda t: profile(t) * w
    upper = edge_points(width_at, top, bottom, 0.0, 0.84, 30)
    upper = upper[:1] + [(profile(0.008) * w * 1.3, top + length * 0.006)] + upper[1:]
    s += stroke(flip(upper), [1.8, 2.8, 2.8, 2.6, 2.4])
    s += stroke(upper, [1.8, 2.0, 2.0, 1.9, 1.8])
    # The tail grows out of the stalk.
    stalk = edge_points(width_at, top, bottom, 0.84, 1.0, 6)
    if stage == 0:
        s += joined_tail(stalk, "forked", 13.0, p["tail"] - 3, v["base"], v["fin"], v["fin_tip"], (2.4, 1.8), 6)
    else:
        s += joined_tail(stalk, "veil", p["spread"] * 0.7, p["tail"] * 0.76, v["base"], v["fin"], v["fin_tip"],
                         (2.4, 1.8), 6)
    for side in (-1, 1):
        nose = (side * 4.2, top + 2.5)
        if stage >= 3:
            s += barbel(side, nose, p["whisker"], 2.0, "#f1d58a", 2.2)
        else:
            s += barbel(side, nose, p["whisker"], 1.7 if stage < 2 else 2.0, INK)
        if stage >= 2:
            s += barbel(side, (side * 6.5, top + 4.0), p["whisker"] * 0.36, 1.2, INK)
    if stage == 3:
        mane = v["d_mane"]
        for side in (-1, 1):
            for k, (dy, dx) in enumerate(((0, 12), (6, 9), (12, 6))):
                s += flame(side * (w * 0.62), top + length * 0.22 + dy, side * dx, 13, 6.5, mane)
        for i in range(6):
            t = 0.44 + 0.085 * i
            size = 1.0 - 0.45 * i / 7
            s += flame(0, top + length * t - 4, (i % 2 * 2 - 1) * 2.0 * size, 11 * size, 4.6 * size, mane, 0.6)
            s += flame(0, top + length * t - 3, 0, 5 * size, 1.8 * size, "#f6dc92", 0.2)
    for side in (-1, 1):
        s += eye(side * ex, ey, er, "#f3e3b0" if name != "ogon" else "#fff6d8")
        s += '<circle cx="%s" cy="%s" r="0.8" fill="%s" opacity="0.8"/>' % (side * 2.6, top + 4, INK)
    return svg(RECTS[stage], defs() + s)


# --- The dragon ----------------------------------------------------------------

D_TOP, D_END = -26, 138


def dragon_w(y):
    t = min(max((y - D_TOP) / (D_END - D_TOP), 0.0), 1.0)
    return 16.8 * (1.0 - 0.74 * t ** 1.5) * (0.87 + 0.13 * math.sin(math.pi * min(t * 2.6, 1.0) * 0.75) / 1.0)


def limb(points, widths, colour):
    """A leg: overlapping tapered segments, all outlines first so joints merge."""
    under, over = "", ""
    for (a, b), (wa, wb) in zip(zip(points, points[1:]), zip(widths, widths[1:])):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length, dx / length
        pts = [(a[0] + nx * wa / 2, a[1] + ny * wa / 2), (b[0] + nx * wb / 2, b[1] + ny * wb / 2),
               (b[0] - nx * wb / 2, b[1] - ny * wb / 2), (a[0] - nx * wa / 2, a[1] - ny * wa / 2)]
        under += ('<path d="%s" fill="%s" stroke="%s" stroke-width="3.4" stroke-linejoin="round" filter="url(#ink)"/>'
                  % (poly(pts), INK, INK))
        over += '<path d="%s" fill="%s" filter="url(#ink)"/>' % (poly(pts), colour)
        for (x, y), r in ((a, wa / 2), (b, wb / 2)):
            under += '<circle cx="%s" cy="%s" r="%s" fill="%s" filter="url(#ink)"/>' % (f(x), f(y), f(r + 1.7), INK)
            over += '<circle cx="%s" cy="%s" r="%s" fill="%s" filter="url(#ink)"/>' % (f(x), f(y), f(r), colour)
    return under + over


def leg_points(side, y, size, w):
    hip = (side * w * 0.55, y)
    elbow = (side * (w + size * 0.62), y + size * 0.12)
    paw = (side * (w + size * 0.82), y + size * 0.82)
    return hip, elbow, paw


def leg(side, y, size, v, w):
    """Drawn before the body; w is the body's half width at y."""
    hip, elbow, paw = leg_points(side, y, size, w)
    s = flame(elbow[0], elbow[1], side * size * 0.5, size * 0.7, size * 0.34, v["d_mane"])
    for a in (40, 85, 130):
        r = math.radians(a)
        dx, dy = side * math.cos(r), math.sin(r)
        toe = bez(paw, (paw[0] + dx * size * 0.25, paw[1] + dy * size * 0.25),
                  (paw[0] + dx * size * 0.42, paw[1] + dy * size * 0.36),
                  (paw[0] + dx * size * 0.46 - side * size * 0.06, paw[1] + dy * size * 0.5), 8)
        tip = toe[-1]
        s += stroke(toe, [size * 0.24 + 2.4, size * 0.17 + 2.0], INK, 0.95)
        s += spike_claw(tip, (dx, dy), size)
        s += stroke(toe, [size * 0.24, size * 0.17], v["d_base"], 1.0)
    s += limb([hip, elbow, paw], [size * 0.66, size * 0.4, size * 0.34], v["d_base"])
    return s


def spike_claw(at, direction, size):
    x, y = at
    dx, dy = direction
    pts = [(x - dy * 1.5, y + dx * 1.5), (x + dx * size * 0.24, y + dy * size * 0.24), (x + dy * 1.5, y - dx * 1.5)]
    return '<path d="%s" fill="#fff4d4" stroke="%s" stroke-width="0.9" stroke-linejoin="round"/>' % (poly(pts), INK)


def shoulder(side, y, size, v, w):
    """Drawn after the body's contour: the thigh runs into the flank without a seam."""
    hip, elbow, _ = leg_points(side, y, size, w)
    a = (side * w * 0.7, y)
    b = ((hip[0] + elbow[0] * 2) / 3, (hip[1] + elbow[1] * 2) / 3)
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 0.5)
    return stroke([a, mid, b], [size * 0.36, size * 0.5, size * 0.4], v["d_base"], 1.0)


def dragon(name):
    v = VARIANTS[name]
    mane = v["d_mane"]
    s = ""
    legs = ((6, 21), (76, 18))
    for side in (-1, 1):
        for y, size in legs:
            s += leg(side, y, size, v, dragon_w(y))
    ys = [D_TOP + (D_END - D_TOP) * i / 24 for i in range(25)]
    left = [(-dragon_w(y), y) for y in ys]
    right = [(dragon_w(y), y) for y in ys]
    shape = path(left + right[::-1])
    # Spiky back ridge poking out of both sides.
    y = D_TOP + 10
    while y < D_END - 12:
        for side in (-1, 1):
            if all(abs(y - ly) > 9 for ly, _ in legs):
                s += flame(side * dragon_w(y) * 0.78, y, side * 6.5, 9.5, 5.0, mane, 0.7)
        y += 10.5
    cid, gid = Ids.new(), Ids.new()
    s += '<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, shape)
    s += ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="-17" y1="0" x2="17" y2="0">'
          '<stop offset="0" stop-color="%s"/><stop offset="0.28" stop-color="%s"/><stop offset="0.5" stop-color="%s"/>'
          '<stop offset="0.75" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
          % (gid, v["d_shade"], v["d_base"], v["d_base"], v["d_base"], v["d_shade"]))
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/><g clip-path="url(#%s)">' % (shape, gid, cid)
    for k, (yy, side) in enumerate(((4, -1), (38, 1), (70, -1), (102, 1))):
        s += '<ellipse cx="%s" cy="%s" rx="13" ry="13" fill="%s" filter="url(#edge)"/>' % (side * 6, yy, v["d_patch"])
    # Big scales.
    row, y = 0, D_TOP + 4
    while y < D_END:
        for i in range(-3, 4):
            x = i * 6.4 + (3.2 if row % 2 else 0)
            s += ('<path d="M%s %s q3.2 6 6.4 0" fill="none" stroke="%s" stroke-width="1.0" stroke-opacity="0.6"/>'
                  '<path d="M%s %s q2.2 3.4 4.4 0" fill="none" stroke="%s" stroke-width="0.8" stroke-opacity="0.55"/>'
                  % (f(x - 3.2), f(y), v["d_shade"], f(x - 2.2), f(y - 0.8), v["d_belly"]))
        y += 4.4
        row += 1
    # Pale belly plates seen at the edges.
    for side in (-1, 1):
        s += brush([(side * dragon_w(y) * 0.86, y) for y in ys], 4.2, v["d_belly"], 0.85, flt=None)
        y = D_TOP + 6
        while y < D_END - 4:
            s += '<path d="M%s %s l%s %s" stroke="%s" stroke-width="0.7" opacity="0.6"/>' % (
                f(side * dragon_w(y) * 0.68), f(y), f(side * dragon_w(y) * 0.4), f(1.8), v["d_shade"])
            y += 5.5
    s += "</g></g>"
    upper = [(dragon_w(y), y) for y in (D_TOP + (D_END - 18 - D_TOP) * i / 30 for i in range(31))]
    s += stroke(flip(upper), [2.8, 2.8, 2.6, 2.4])
    s += stroke(upper, [2.2, 2.2, 2.0, 1.9])
    tail = [(dragon_w(y), y) for y in (D_END - 18 + 18 * i / 6 for i in range(7))]
    s += joined_tail(tail, "flame", 19, 36, v["d_base"], mane, mane, (2.4, 1.9), 5)
    s += flame(0, D_END - 2, 0, 22, 4.5, "#f6dc92", 0.5)
    for side in (-1, 1):
        for y, size in legs:
            s += shoulder(side, y, size, v, dragon_w(y))
    # Flame ridge down the spine.
    y, i = D_TOP + 12, 0
    while y < D_END - 8:
        size = 1.0 - 0.55 * (y - D_TOP) / (D_END - D_TOP)
        s += flame(0, y, (i % 2 * 2 - 1) * 2.2 * size, 15 * size, 8.5 * size, mane, 0.8)
        s += flame(0, y + 1.5, 0, 7 * size, 3 * size, "#f6dc92", 0.3)
        y += 9.5 * size + 2
        i += 1
    # Mane swept back from the head.
    for side in (-1, 1):
        for bx, by, dx, dy, wd in ((13, -38, 22, 8, 10), (14, -31, 21, 19, 10), (10, -25, 15, 27, 10), (5, -22, 6, 28, 9)):
            s += flame(side * bx, by, side * dx, dy, wd, mane, 1.1)
            s += flame(side * (bx - 1), by + 1, side * dx * 0.55, dy * 0.55, wd * 0.35, "#f6dc92", 0.3)
    # Whiskers under the antlers and head.
    for side in (-1, 1):
        whisker = bez((side * 7, -61), (side * 40, -72), (side * 60, -42), (side * 45, -14), 16)
        whisker += bez((side * 45, -14), (side * 36, 3), (side * 49, 14), (side * 56, 3), 10)[1:]
        s += brush(whisker, 4.6, INK, 0.9) + brush(whisker, 2.8, "#f6dc92", 1.0)
    for side in (-1, 1):
        s += antler(side, (side * 8, -40), 36)
    # Head: round snout, heavy brows, wide cheeks.
    half = [(0, -69), (6.5, -68), (10, -63.5), (11.5, -57), (13.5, -50), (16, -43), (16.5, -36), (14, -30),
            (10, -23), (0, -19)]
    head = path(half + [(-x, y) for x, y in half[-2:0:-1]])
    gid = Ids.new()
    s += ('<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="0" cy="-46" r="28">'
          '<stop offset="0" stop-color="%s"/><stop offset="0.6" stop-color="%s"/><stop offset="1" stop-color="%s"/>'
          '</radialGradient>' % (gid, v["d_belly"], v["d_base"], v["d_shade"]))
    s += '<g filter="url(#grain)"><path d="%s" fill="url(#%s)"/></g>' % (head, gid)
    s += brush([(-x, y) for x, y in half], 2.7, INK, 0.95)
    s += brush(half, 2.1, INK, 0.9)
    s += brush([(0, -45), (0, -36), (0, -25)], 1.6, v["d_shade"], 0.7)
    for side in (-1, 1):
        s += brush(bez((side * 4, -47), (side * 7, -50), (side * 11, -50), (side * 14.5, -45), 10), 2.8, INK, 0.95)
        s += eye(side * 8.6, -42.5, 4.0, "#ffe27a")
        s += brush([(side * 8.6, -45.5), (side * 8.6, -42.5), (side * 8.6, -39.5)], 1.3, INK, 1.0)
        s += '<ellipse cx="%s" cy="-62" rx="2.6" ry="2.2" fill="%s"/><ellipse cx="%s" cy="-62.3" rx="1.1" ry="1" fill="%s"/>' % (
            side * 4, v["d_shade"], side * 4, INK)
        s += brush(bez((side * 4, -34), (side * 7, -29), (side * 5, -25), (side * 1, -23), 8), 1.1, INK, 0.5)
    # A flaming pearl on the brow.
    s += '<circle cx="0" cy="-53" r="3.2" fill="%s" stroke="%s" stroke-width="0.9"/>' % (mane, INK)
    s += '<circle cx="-1" cy="-54.1" r="1.1" fill="#fff"/>'
    return svg(RECTS[4], defs() + s)


# --- Gold leaf -----------------------------------------------------------------

def gold(stage):
    """Scales of gold leaf; green holds the gold amount at which each appears."""
    rng = random.Random(100 + stage)
    cells = []
    if stage < 4:
        p = STAGES[stage]
        top, bottom, w = p["top"], p["bottom"], p["w"]
        width_at = lambda y: profile((y - top) / (bottom - top)) * w
        y0, y1, step = top + (bottom - top) * 0.22, bottom - 3, 4.3
    else:
        width_at = dragon_w
        y0, y1, step = D_TOP + 6, D_END - 4, 4.4
    y, row = y0, 0
    while y < y1:
        x = -22.0 + (step * 0.55 if row % 2 else 0)
        while x <= 22:
            if abs(x) < width_at(y) - 1.6 and abs(x) > 1.0:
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
        d = "M%s %s q%s %s %s 0 q%s %s %s 0 Z" % (f(x - r), f(y - 1), f(r), f(r * 2.3), f(2 * r), f(-r), f(r * 0.7), f(-2 * r))
        s += '<path d="%s" fill="rgb(%d,%d,0)"/>' % (d, lum, g)
        s += '<path d="M%s %s q%s %s %s 0" fill="none" stroke="rgb(245,%d,0)" stroke-width="0.9"/>' % (
            f(x - r * 0.75), f(y + 0.4), f(r * 0.75), f(r * 1.5), f(1.5 * r), g)
    return svg(RECTS[stage], s)


# --- Effects shared by the koi and the splash ----------------------------------

def effects():
    out = {}
    # A drop of water.
    out["fx_droplet"] = svg((-8, -10, 16, 20), defs() +
        '<path d="M0 -8 C2 -4 6 0 6 3 C6 6.6 3.3 8.5 0 8.5 C-3.3 8.5 -6 6.6 -6 3 C-6 0 -2 -4 0 -8 Z" '
        'fill="#dff2f4" stroke="#1f5f86" stroke-width="1.5" filter="url(#ink)"/>'
        '<ellipse cx="-2.4" cy="2.4" rx="1.6" ry="2.6" fill="#fff"/>')
    # A brush ring left open, like an enso.
    ring = [(math.cos(a) * 52, math.sin(a) * 52) for a in [0.25 + i * 5.9 / 40 for i in range(41)]]
    inner = [(math.cos(a) * 45, math.sin(a) * 45) for a in [2.6 + i * 3.6 / 26 for i in range(27)]]
    out["fx_ripple"] = svg((-64, -64, 128, 128), defs() + brush(ring, 7.0, "#ffffff", 0.95, flt="edge")
                           + brush(inner, 2.6, "#ffffff", 0.6, flt="edge"))
    out["fx_glow"] = svg((-48, -48, 96, 96),
        '<radialGradient id="g"><stop offset="0" stop-color="#fff3c4" stop-opacity="0.95"/>'
        '<stop offset="0.55" stop-color="#f2d27a" stop-opacity="0.45"/><stop offset="1" stop-color="#d9a441" stop-opacity="0"/>'
        '</radialGradient><circle r="48" fill="url(#g)"/>')
    # Wind: three curling brush strokes round a circle.
    wind = ""
    for k in range(3):
        a0 = k * math.tau / 3
        pts = [(math.cos(a0 + i * 0.11) * (34 + i * 1.1), math.sin(a0 + i * 0.11) * (34 + i * 1.1)) for i in range(18)]
        wind += brush(pts, 8.0, "#1f5f66", 0.75, flt="edge") + brush(pts, 4.0, "#d8f4ef", 0.95, flt="edge")
    out["fx_wind"] = svg((-60, -60, 120, 120), defs() + wind)
    return out


def main():
    out = sys.argv[1]
    os.makedirs(os.path.join(out, "gold"), exist_ok=True)
    for name, data in effects().items():
        with open(os.path.join(out, name + ".svg"), "w") as handle:
            handle.write(data)
    for name in VARIANTS:
        for stage in range(5):
            data = dragon(name) if stage == 4 else carp(stage, name)
            with open(os.path.join(out, "koi_%d_%s.svg" % (stage, name)), "w") as handle:
                handle.write(data)
    for stage in range(5):
        with open(os.path.join(out, "gold", "gold_%d.svg" % stage), "w") as handle:
            handle.write(gold(stage))


if __name__ == "__main__":
    main()
