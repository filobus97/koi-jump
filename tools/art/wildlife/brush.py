"""Small sumi-e painting kit that writes SVG: washes, tapered ink strokes, glows.

Coordinates are game pixels. Every shape is deterministic (seeded per picture).
"""
import math
import random

INK = "#23211f"
INK_SOFT = "#4a4640"
PAPER = "#efe6d2"
WHITE = "#f7f1e6"
RED = "#c8322b"
RED_DEEP = "#8f1d1a"
GOLD = "#d9a441"
GOLD_LIGHT = "#f2d27a"
TEAL = "#2f8f8a"
TEAL_DEEP = "#1f5f66"
TEAL_LIGHT = "#8fc9c2"
LEAF = "#5f9a6a"
LEAF_DARK = "#3f7350"
WOOD = "#7a5a3c"
WOOD_DARK = "#563d27"
ROCK = "#6b6f6e"
ROCK_DARK = "#4b4f4e"
PINK = "#e9a0a8"
INDIGO = "#2b2f5c"
STAR = "#cfe3ff"

# Textures are rendered larger than game size so phones do not blur them.
SUPERSAMPLE = 1.5


def _catmull(points, closed, steps=10):
    n = len(points)
    if n < 3 and not closed:
        a, b = points[0], points[-1]
        return [(a[0] + (b[0] - a[0]) * i / steps, a[1] + (b[1] - a[1]) * i / steps)
                for i in range(steps + 1)]
    out = []
    count = n if closed else n - 1
    for i in range(count):
        p0 = points[(i - 1) % n] if closed or i > 0 else points[0]
        p1 = points[i]
        p2 = points[(i + 1) % n]
        p3 = points[(i + 2) % n] if closed or i + 2 < n else points[-1]
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t
                             + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                             + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t3) for k in (0, 1)))
    if not closed:
        out.append(points[-1])
    return out


def _d(points, closed=True):
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in points)
    return d + (" Z" if closed else "")


class Picture:
    def __init__(self, name, w, h, seed=None):
        self.name, self.w, self.h = name, w, h
        self.rng = random.Random(seed if seed is not None else name)
        self.body = []
        self.defs = []
        self._ids = 0

    def _new_id(self):
        self._ids += 1
        return f"g{self._ids}"

    def raw(self, svg):
        self.body.append(svg)

    def wash(self, points, color, opacity=0.9, edge=True, soft=0.0, smooth=True):
        """Watery filled shape. A second, offset pass gives a woodblock feel."""
        pts = _catmull(points, True) if smooth else points
        f = "url(#wet)" if edge else "url(#dry)"
        blur = f' style="filter:blur({soft}px)"' if soft else ""
        self.raw(f'<g{blur}><path d="{_d(pts)}" fill="{color}" fill-opacity="{opacity}" filter="{f}"/></g>')

    def shade(self, points, color, direction=(0, 1), a0=0.0, a1=0.6, smooth=True, edge=True):
        """Gradient wash, transparent to solid along `direction`."""
        gid = self._new_id()
        x, y = direction
        self.defs.append(
            f'<linearGradient id="{gid}" x1="{0.5 - x / 2}" y1="{0.5 - y / 2}" x2="{0.5 + x / 2}" y2="{0.5 + y / 2}">'
            f'<stop offset="0" stop-color="{color}" stop-opacity="{a0}"/>'
            f'<stop offset="1" stop-color="{color}" stop-opacity="{a1}"/></linearGradient>')
        pts = _catmull(points, True) if smooth else points
        self.raw(f'<path d="{_d(pts)}" fill="url(#{gid})" filter="url(#{"wet" if edge else "dry"})"/>')

    def stroke(self, points, width, color=INK, opacity=0.95, taper=(0.15, 0.1), jitter=0.22):
        """Brush stroke: thin at both ends, uneven in the middle."""
        pts = _catmull(points, False, 14)
        n = len(pts)
        left, right = [], []
        phase = self.rng.random() * 6.28
        for i, (x, y) in enumerate(pts):
            t = i / max(n - 1, 1)
            a = pts[max(i - 1, 0)]
            b = pts[min(i + 1, n - 1)]
            dx, dy = b[0] - a[0], b[1] - a[1]
            length = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / length, dx / length
            body = math.sin(math.pi * (0.04 + 0.92 * t)) ** 0.7
            ends = taper[0] + (taper[1] - taper[0]) * t
            prof = ends + (1 - ends) * body
            w = width * 0.5 * prof * (1 + jitter * math.sin(phase + t * 11))
            left.append((x + nx * w, y + ny * w))
            right.append((x - nx * w, y - ny * w))
        self.raw(f'<path d="{_d(left + right[::-1])}" fill="{color}" fill-opacity="{opacity}" filter="url(#dry)"/>')

    def shape(self, points, color, line=2.6, ink=INK, opacity=0.95, ink_opacity=0.9):
        """Wash plus a broken brush contour (two strokes, a small gap left open)."""
        self.wash(points, color, opacity)
        n = len(points)
        start = self.rng.randrange(n)
        ring = [points[(start + i) % n] for i in range(n + 1)]
        half = max(n // 2, 1)
        self.stroke(ring[:half + 2], line * 1.25, ink, ink_opacity)
        self.stroke(ring[half + 1:], line * 0.8, ink, ink_opacity * 0.85)

    def ellipse(self, cx, cy, rx, ry, color, opacity=0.9, angle=0, soft=0.0):
        a = math.radians(angle)
        pts = []
        for i in range(24):
            t = i / 24 * 6.2832
            x, y = math.cos(t) * rx, math.sin(t) * ry
            pts.append((cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)))
        self.wash(pts, color, opacity, soft=soft, smooth=False)

    def dot(self, x, y, r, color=INK, opacity=1.0):
        self.raw(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{color}" fill-opacity="{opacity}"/>')

    def eye(self, x, y, r=2.6):
        self.dot(x, y, r, INK)
        self.dot(x + r * 0.35, y - r * 0.35, r * 0.35, WHITE)

    def glow(self, cx, cy, rx, ry, color, opacity=0.5):
        gid = self._new_id()
        self.defs.append(
            f'<radialGradient id="{gid}"><stop offset="0" stop-color="{color}" stop-opacity="{opacity}"/>'
            f'<stop offset="0.45" stop-color="{color}" stop-opacity="{opacity * 0.45}"/>'
            f'<stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>')
        self.raw(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="url(#{gid})"/>')

    def star(self, x, y, r, color=STAR, opacity=1.0):
        s = r * 0.22
        pts = [(x, y - r), (x + s, y - s), (x + r, y), (x + s, y + s),
               (x, y + r), (x - s, y + s), (x - r, y), (x - s, y - s)]
        self.raw(f'<path d="{_d(pts)}" fill="{color}" fill-opacity="{opacity}"/>')

    def svg(self):
        w, h = self.w, self.h
        seed = self.rng.randrange(1000)
        filters = (
            f'<filter id="wet" x="-15%" y="-15%" width="130%" height="130%" color-interpolation-filters="sRGB">'
            f'<feTurbulence type="fractalNoise" baseFrequency="0.07" numOctaves="3" seed="{seed}" result="n"/>'
            f'<feDisplacementMap in="SourceGraphic" in2="n" scale="4" xChannelSelector="R" yChannelSelector="G" result="d"/>'
            f'<feTurbulence type="fractalNoise" baseFrequency="0.3" numOctaves="3" seed="{seed + 7}" result="g"/>'
            f'<feColorMatrix in="g" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -0.75 1.33" result="m"/>'
            f'<feComposite in="d" in2="m" operator="in"/></filter>'
            f'<filter id="dry" x="-15%" y="-15%" width="130%" height="130%">'
            f'<feTurbulence type="fractalNoise" baseFrequency="0.25" numOctaves="2" seed="{seed + 3}" result="n"/>'
            f'<feDisplacementMap in="SourceGraphic" in2="n" scale="1.8" xChannelSelector="R" yChannelSelector="G"/></filter>')
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{round(w * SUPERSAMPLE)}" height="{round(h * SUPERSAMPLE)}" '
                f'viewBox="0 0 {w} {h}"><defs>{filters}{"".join(self.defs)}</defs>{"".join(self.body)}</svg>')
