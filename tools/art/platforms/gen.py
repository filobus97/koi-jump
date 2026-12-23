#!/usr/bin/env python3
"""Paints the platform textures as SVG (ink-wash style).

    python3 tools/art/platforms/gen.py <svg dir>
    node tools/render_art.js <svg dir> assets/art/platforms --webp

Files are <skin>_<kind>.svg plus a heavy-outline <skin>_<kind>_hc.svg for high
contrast. Units are game pixels; the origin is the top centre of the landing
surface. MARGIN, TOP, HEIGHT, HALF and CUTS must match scripts/platform.gd.

Shape tells the kind in every skin: plain = solid mound, lily = thin disc with
a V notch, log = long capsule with red chevrons and speed strokes, crumbling =
four separate chunks, slippery = glossy bright blue with hanging drips.
"""
import math
import os
import random
import sys

SCALE = 3
MARGIN, TOP, HEIGHT = 16, -18, 70
HALF = {"rock": 62, "lily": 52, "log": 78, "crumble": 56, "wet": 62}
# Crack lines of the crumbling slab: x as a fraction of HALF, then (dx, y) points.
CUTS = [-0.5, 0.02, 0.5]
ZIG = [(0, -18), (-4, -2), (5, 8), (-5, 17), (3, 26), (0, 52)]
INK = "#1d1a19"
RIM = "#fff6e2"


def f(v):
    return "%.2f" % v


def smooth(pts, close=True, k=6.0):
    n = len(pts)
    d = "M%s %s " % (f(pts[0][0]), f(pts[0][1]))
    for i in range(n if close else n - 1):
        p0 = pts[(i - 1) % n] if close or i > 0 else pts[i]
        p1, p2 = pts[i], pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if close or i + 2 < n else p2
        d += "C%s %s %s %s %s %s " % (f(p1[0] + (p2[0] - p0[0]) / k), f(p1[1] + (p2[1] - p0[1]) / k),
                                      f(p2[0] - (p3[0] - p1[0]) / k), f(p2[1] - (p3[1] - p1[1]) / k),
                                      f(p2[0]), f(p2[1]))
    return d + ("Z" if close else "")


def angular(pts):
    return "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in pts) + " Z"


def stroke(d, width, color=INK, opacity=1.0, flt="ink"):
    return ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%s" '
            'stroke-linecap="round" stroke-linejoin="round"%s/>' % (d, color, width, opacity, ' filter="url(#%s)"' % flt if flt else ""))


def fill(d, color, opacity=1.0, flt=""):
    extra = ' filter="url(#%s)"' % flt if flt else ""
    return '<path d="%s" fill="%s" fill-opacity="%s"%s/>' % (d, color, opacity, extra)


def brush(d, width=2.6):
    """An ink contour in two passes of different weight."""
    return stroke(d, width, opacity=0.95) + stroke(d, width * 0.45, opacity=0.6, flt="rough")


def ellipse(cx, cy, rx, ry, color, opacity=1.0, flt="", extra=""):
    fl = ' filter="url(#%s)"' % flt if flt else ""
    return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" fill-opacity="%s"%s %s/>' % (
        f(cx), f(cy), f(rx), f(ry), color, opacity, fl, extra)


class Painter:
    """Collects clip paths and gradients for one picture."""

    def __init__(self):
        self.defs = []
        self.n = 0

    def grad(self, stops, x1=0, y1=0, x2=0, y2=28):
        self.n += 1
        body = "".join('<stop offset="%s" stop-color="%s"/>' % s for s in stops)
        self.defs.append('<linearGradient id="g%d" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>'
                         % (self.n, x1, y1, x2, y2, body))
        return "url(#g%d)" % self.n

    def body(self, d, paint, details=""):
        """A solid form: fill with grain, details clipped to it, ink contour."""
        self.n += 1
        self.defs.append('<clipPath id="c%d"><path d="%s"/></clipPath>' % (self.n, d))
        return ('<g filter="url(#grain)">%s<g clip-path="url(#c%d)">%s</g></g>' % (fill(d, paint), self.n, details)
                + brush(d))


FILTERS = """
<filter id="ink" x="-20%" y="-20%" width="140%" height="140%">
  <feTurbulence type="fractalNoise" baseFrequency="0.2" numOctaves="2" seed="7"/>
  <feDisplacementMap in="SourceGraphic" scale="2" xChannelSelector="R" yChannelSelector="G"/></filter>
<filter id="rough" x="-20%" y="-20%" width="140%" height="140%">
  <feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="23"/>
  <feDisplacementMap in="SourceGraphic" scale="5" xChannelSelector="R" yChannelSelector="G"/></filter>
<filter id="wash" x="-30%" y="-30%" width="160%" height="160%">
  <feTurbulence type="fractalNoise" baseFrequency="0.07" numOctaves="3" seed="9"/>
  <feDisplacementMap in="SourceGraphic" scale="8" xChannelSelector="R" yChannelSelector="G"/>
  <feGaussianBlur stdDeviation="0.7"/></filter>
<filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.2"/></filter>
<filter id="grain" x="-10%" y="-10%" width="120%" height="120%">
  <feTurbulence type="fractalNoise" baseFrequency="0.13" numOctaves="4" seed="3" result="n"/>
  <feColorMatrix in="n" type="matrix" values="0 0 0 0 0.2  0 0 0 0 0.16  0 0 0 0 0.12  0 0 0 1.3 -0.55" result="d"/>
  <feComposite in="d" in2="SourceAlpha" operator="in" result="c"/>
  <feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="c"/></feMerge></filter>
<filter id="rim" filterUnits="userSpaceOnUse" x="-120" y="-20" width="240" height="80">
  <feMorphology in="SourceAlpha" operator="dilate" radius="1.4" result="d"/>
  <feFlood flood-color="RIM" flood-opacity="0.95"/><feComposite in2="d" operator="in" result="c"/>
  <feMerge><feMergeNode in="c"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="hc" filterUnits="userSpaceOnUse" x="-120" y="-20" width="240" height="80">
  <feMorphology in="SourceAlpha" operator="dilate" radius="4" result="d2"/>
  <feFlood flood-color="#ffffff"/><feComposite in2="d2" operator="in" result="light"/>
  <feMorphology in="SourceAlpha" operator="dilate" radius="2.2" result="d1"/>
  <feFlood flood-color="#0c0a0a"/><feComposite in2="d1" operator="in" result="dark"/>
  <feMerge><feMergeNode in="light"/><feMergeNode in="dark"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
""".replace("RIM", RIM)


def mound(hw, depth, rng, jag):
    """Flat-topped solid form, tapering downwards: top at y = 0."""
    pts = [(-hw + 2, 1)]
    for i in range(1, 6):
        pts.append((-hw + 2 + (2 * hw - 4) * i / 6 + rng.uniform(-4, 4), rng.uniform(-2.5, 0.5)))
    pts += [(hw - 2, 1), (hw, 8 + rng.uniform(-1, 3))]
    for i, u in enumerate((0.8, 0.52, 0.2, -0.12, -0.45, -0.78)):
        d = depth * (1.0 - 0.45 * abs(u) ** 2) + rng.uniform(-jag, jag)
        pts.append((hw * u + rng.uniform(-4, 4), d))
    pts.append((-hw, 9 + rng.uniform(-1, 3)))
    return pts


def cloud(hw, top, depth, rng, bumps=6):
    """Flat-topped cloud with round lobes underneath, as a path."""
    d = "M%s 7 C%s %s %s %s %s %s " % (f(-hw), f(-hw), f(top - 1), f(-hw + 8), f(top), f(-hw + 16), f(top + 1))
    x = -hw + 16
    step = (2 * hw - 32) / 4
    for i in range(4):
        d += "Q%s %s %s %s " % (f(x + step / 2), f(top - rng.uniform(2.5, 5)), f(x + step), f(top + rng.uniform(0, 1.5)))
        x += step
    d += "C%s %s %s %s %s 8 " % (f(hw - 8), f(top), f(hw), f(top), f(hw))
    x = hw
    step = 2 * hw / bumps
    for i in range(bumps):
        low = depth * (1.0 - 0.35 * abs((i + 0.5) / bumps * 2 - 1) ** 2)
        end = (x - step, 8 if i == bumps - 1 else low * rng.uniform(0.62, 0.74))
        d += "C%s %s %s %s %s %s " % (f(x + 1), f(low + 3), f(x - step - 1), f(low + 3), f(end[0]), f(end[1]))
        x -= step
    return d + "Z"


def curl(x, y, r, side, color, width=1.3):
    """A spiral brush curl, as on painted clouds."""
    pts = []
    for i in range(22):
        a = math.pi * 0.5 + i * 0.36 * side
        rr = r * (1.0 - i / 26.0)
        pts.append((x + math.cos(a) * rr * 1.25, y + math.sin(a) * rr))
    return stroke(smooth(pts, False), width, color, 0.85)


def tufts(hw, rng, color, count):
    s = ""
    for _ in range(count):
        x = rng.uniform(-hw + 8, hw - 8)
        for k in (-1, 0, 1):
            s += stroke("M%s 1 q%s -4 %s %s" % (f(x + k * 2), f(k), f(k * 4), f(-rng.uniform(5, 9))), 1.5, color, 1.0)
    return s


def craters(p, hw, depth, rng, count, dark, light):
    s = ""
    for i in range(count):
        x = -hw * 0.7 + 1.4 * hw * (i + rng.uniform(0.2, 0.8)) / count
        y = rng.uniform(7, depth * 0.62)
        r = rng.uniform(3.5, 7.0)
        s += ellipse(x, y, r, r * 0.6, dark, 0.95, "ink")
        s += stroke("M%s %s q%s %s %s 0" % (f(x - r), f(y + 0.4), f(r), f(r * 1.1), f(2 * r)), 1.4, light, 0.9)
    return s


# --- Plain platforms -------------------------------------------------------------

def rock(skin, variant):
    p, rng, hw = Painter(), random.Random(10 + variant * 7), HALF["rock"]
    wash = ellipse(4, 29, hw * 0.85, 7, "#1d2a30", 0.22, "soft")
    if skin == "sky":
        d = cloud(hw, 0, 29 + variant, rng, 5 + variant % 2)
        g = p.grad((("0", "#fffdf6"), ("0.55", "#f2ecdf"), ("1", "#a9b8cc")), y2=33)
        det = ellipse(0, 30, hw, 9, "#8a9cbc", 0.55, "wash") + ellipse(-hw * 0.3, 5, hw * 0.5, 5, "#ffffff", 0.9, "wash")
        s = p.body(d, g, det)
        s += curl(-hw * 0.48 + variant * 8, 13, 8, 1, "#4d5d7c") + curl(hw * 0.4 - variant * 5, 16, 7, -1, "#4d5d7c")
        s += stroke("M%s 24 q14 4 30 1" % f(-10 + variant * 4), 1.4, "#4d5d7c", 0.7)
        return p, "", s
    pts = mound(hw, 31, rng, 2.5 if skin == "space" else 3.5)
    if skin == "space":
        d = smooth(pts, k=5.0)
        g = p.grad((("0", "#d2b595"), ("0.4", "#a1826a"), ("1", "#4f3b36")), y2=33)
        det = ellipse(-hw * 0.35, 4, hw * 0.55, 6, "#ecd6b4", 0.65, "wash") + ellipse(hw * 0.4, 28, hw * 0.6, 12, "#2c2030", 0.6, "wash")
        det += craters(p, hw, 30, rng, 3 + variant % 2, "#5a4038", "#e8cfa8")
        return p, "", p.body(d, g, det)
    d = angular(pts)
    if skin == "water":
        g = p.grad((("0", "#9aa7a3"), ("0.45", "#6e7a7a"), ("1", "#35403f")), y2=33)
    else:
        g = p.grad((("0", "#8f8580"), ("0.45", "#665d5e"), ("1", "#2f2a33")), y2=33)
    det = ellipse(-hw * 0.3, 9, hw * 0.4, 8, "#e6e2d2", 0.28, "wash") + ellipse(hw * 0.35, 24, hw * 0.55, 13, "#1c2224", 0.5, "wash")
    for i in range(4):
        x = -hw * 0.7 + hw * 0.45 * i + rng.uniform(-5, 9)
        det += stroke("M%s %s l%s %s l%s %s" % (f(x), f(rng.uniform(7, 11)), f(rng.uniform(3, 8)), f(rng.uniform(5, 9)),
                                                 f(rng.uniform(-3, 3)), f(rng.uniform(5, 10))), 2.0, INK, 0.6, "rough")
    if skin == "water":
        det += fill(smooth([(-hw, -6), (hw, -6), (hw, 5), (hw * 0.55, 3), (hw * 0.25, 9), (-hw * 0.1, 3),
                            (-hw * 0.5, 8 + variant * 2), (-hw * 0.75, 3), (-hw, 7)]), "#5d8a47", 0.97, "rough")
        det += ellipse(-hw * 0.45 + variant * 20, 1, 16, 3, "#a9c268", 0.8, "wash")
        s = p.body(d, g, det) + tufts(hw, rng, "#35562c", 2 + variant % 2)
    else:
        det += fill(smooth([(-hw - 4, -8), (hw + 4, -8), (hw + 4, 8), (hw * 0.6, 6), (hw * 0.45, 13), (hw * 0.2, 5),
                            (-hw * 0.15, 8), (-hw * 0.3, 15 - variant * 2), (-hw * 0.5, 6), (-hw - 4, 10)]), "#f8f6f0", 1.0, "rough")
        det += ellipse(0, 7, hw * 0.8, 2.6, "#a9bdd4", 0.6, "wash")
        s = p.body(d, g, det)
    return p, wash, s


# --- Lily pad family: a thin flat disc with a V notch ------------------------------

def disc(hw, cy, ry, pointed=False):
    """Outline of a disc with a V notch cut into its front right."""
    pts = []
    a0, a1 = math.radians(66), math.radians(38)
    n = 30
    for i in range(n + 1):
        a = a0 + (math.tau - (a0 - a1)) * i / n
        c, s = math.cos(a), math.sin(a)
        if pointed:
            s = math.copysign(abs(s) ** 1.5, s)
        pts.append((c * hw, cy + s * ry))
    pts.append((hw * 0.2, cy - 2.5))
    return angular(pts)


def lily(skin):
    p, hw = Painter(), HALF["lily"]
    wash = ellipse(4, 22, hw * 0.9, 6, "#1d2a30", 0.22, "soft")
    top = disc(hw, 8, 9.5, skin == "sky")
    under = disc(hw - 1, 12, 9.5, skin == "sky")
    centre = (hw * 0.2, 5.5)
    veins = ""
    for a in (100, 140, 180, 215, 255, 295, 340):
        x, y = math.cos(math.radians(a)) * hw * 0.88, 8 + math.sin(math.radians(a)) * 8
        veins += stroke("M%s %s Q%s %s %s %s" % (f(centre[0]), f(centre[1]), f(x * 0.5), f((centre[1] + y) * 0.5 - 1.5), f(x), f(y)),
                        1.3, "#2e5c3a" if skin == "water" else "#8a3522", 0.75)
    if skin == "water":
        s = p.body(under, "#2f5a3e")
        s += p.body(top, p.grad((("0", "#a7c96a"), ("0.6", "#5f9a5a"), ("1", "#3b7350")), x1=-20, x2=20, y2=18),
                    ellipse(-hw * 0.35, 5, hw * 0.4, 4, "#d8e79a", 0.6, "wash") + ellipse(hw * 0.55, 12, 18, 5, "#24513a", 0.6, "wash") + veins)
        s += ellipse(-hw * 0.5, 5, 2.6, 1.8, "#ffffff", 0.95)
    elif skin == "mountain":
        s = p.body(under, "#e8d3a8")
        rings = "".join(ellipse(centre[0], centre[1] + 2, r * 3.4, r * 0.62, "none", extra='stroke="%s" stroke-width="%s"' % c)
                        for r, c in ((5, ("#f0c58a", 2.4)), (9, ("#7e3320", 1.6)), (13, ("#f0c58a", 2.0))))
        s += p.body(top, p.grad((("0", "#e08a45"), ("0.55", "#b4532c"), ("1", "#7a3220")), x1=-20, x2=20, y2=18), rings + veins)
    elif skin == "sky":
        s = p.body(under, "#c8322b")
        det = fill("M%s 8 L%s -4 L%s 8 Z" % (f(-hw), f(centre[0]), f(hw)), "#fffaf0", 0.8)
        det += ellipse(-hw * 0.34, 8, 9, 5.5, "#d3382e", 1.0, "ink")
        det += stroke("M%s 8 L%s %s L%s 8" % (f(-hw), f(centre[0]), f(centre[1] - 1), f(hw)), 1.6, "#6b5a44", 0.85)
        det += stroke("M%s %s L%s 20" % (f(centre[0]), f(centre[1]), f(-hw * 0.12)), 1.4, "#6b5a44", 0.8)
        s += p.body(top, p.grad((("0", "#fbf1d8"), ("1", "#e3cfa0")), y2=18), det)
    else:
        s = p.body(under, "#8c6a2c")
        cells = ""
        for i in range(-6, 7):
            cells += stroke("M%s -3 L%s 20" % (f(i * 11 + 3), f(i * 11 - 3)), 1.4, "#e8b95a", 0.95)
        cells += stroke("M%s 8 L%s 8" % (f(-hw), f(hw)), 1.4, "#e8b95a", 0.95)
        cells += ellipse(-hw * 0.4, 4, hw * 0.35, 3.5, "#9fd0ff", 0.7, "wash")
        s += p.body(top, p.grad((("0", "#4a78c0"), ("0.6", "#2c4a8a"), ("1", "#1d2c5e")), x1=-20, x2=20, y2=18), cells)
        s += stroke(top, 2.0, "#f2d27a", 0.95)
    return p, wash, s


# --- Log family: a long capsule that moves -----------------------------------------

def capsule(hw, h, r):
    k = r * 0.55
    return ("M{a} 0 L{b} 0 C{c} 0 {hw} {e} {hw} {m} C{hw} {g} {c} {h} {b} {h} L{a} {h} "
            "C{d} {h} {n} {g} {n} {m} C{n} {e} {d} 0 {a} 0 Z").format(
        a=-hw + r, b=hw - r, c=hw - r + k, d=-(hw - r + k), hw=hw, n=-hw, h=h, m=h / 2, e=h * 0.2, g=h * 0.8)


def motion_marks():
    """Red chevrons pointing both ways: the sign of a moving platform."""
    s = ""
    for side in (-1, 1):
        for k in (0, 1):
            d = "M%s 6 L%s 13 L%s 20" % (f(side * (13 + k * 11)), f(side * (21 + k * 11)), f(side * (13 + k * 11)))
            s += stroke(d, 6.4, "#fff6e2") + stroke(d, 3.8, "#d23a2c")
    return s


def speed_strokes(hw):
    s = ""
    for side in (-1, 1):
        for y, a, b in ((5, 4, 13), (13, 6, 15), (21, 4, 11)):
            d = "M%s %s L%s %s" % (f(side * (hw + a)), y, f(side * (hw + b)), y)
            # No filter: it would hide a perfectly flat line.
            s += stroke(d, 3.8, "#fff6e2", 0.95, "") + stroke(d, 2.0, INK, 0.85, "")
    return s


def log(skin):
    p, rng, hw, h = Painter(), random.Random(31), HALF["log"], 26
    wash = ellipse(3, 31, hw * 0.9, 5, "#1d2a30", 0.22, "soft") + speed_strokes(hw)
    d = capsule(hw, h, 11)
    if skin in ("water", "mountain"):
        if skin == "water":
            g = p.grad((("0", "#c29560"), ("0.45", "#8a6038"), ("1", "#452c1b")), y2=26)
        else:
            g = p.grad((("0", "#9a6a55"), ("0.45", "#67413a"), ("1", "#2d1c20")), y2=26)
        det = ""
        for i in range(16):
            x, y = rng.uniform(-hw, hw - 30), 3 + i * 1.4 + rng.uniform(-1, 1)
            det += stroke("M%s %s q%s %s %s %s" % (f(x), f(y), f(14), f(rng.uniform(-2, 2)), f(rng.uniform(20, 44)), 0),
                          rng.uniform(0.9, 2.0), "#2a170c", 0.7, "rough")
        det += stroke("M%s 3 L%s 3" % (-hw + 12, hw - 20), 2.6, "#f0cf98", 0.8)
        if skin == "mountain":
            det += fill(smooth([(-hw, -5), (hw, -5), (hw, 4), (48, 3), (38, 8), (20, 2), (-30, 4), (-46, 9), (-60, 3), (-hw, 6)]),
                        "#f8f6f0", 1.0, "rough")
        s = p.body(d, g, det)
        s += p.body("M%s 13 a7 11 0 1 0 14 0 a7 11 0 1 0 -14 0 Z" % (hw - 14), "#e7c590",
                    ellipse(hw - 7, 13, 4, 7, "none", extra='stroke="#7a522c" stroke-width="1.4"')
                    + ellipse(hw - 7, 13, 1.4, 2.6, "#7a522c"))
    elif skin == "sky":
        g = p.grad((("0", "#fffdf6"), ("0.6", "#e9edf2"), ("1", "#8fa3c4")), y2=27)
        det = ellipse(0, 28, hw, 7, "#7f93ba", 0.6, "wash")
        for x in (-hw * 0.62, hw * 0.62):
            det += fill("M%s -3 h9 v32 h-9 Z" % f(x - 4.5), "#c99a52", 1.0, "ink")
            det += stroke("M%s -2 v30 M%s -2 v30" % (f(x - 4.5), f(x + 4.5)), 1.4, "#553a1c")
        s = p.body(cloud(hw, 1, 25, rng, 9), g, det)
        s += curl(-hw * 0.83, 12, 6, 1, "#4d5d7c") + curl(hw * 0.83, 12, 6, -1, "#4d5d7c")
    else:
        g = p.grad((("0", "#d6dbe2"), ("0.45", "#8d95a8"), ("1", "#3d4158")), y2=26)
        det = ""
        for x in range(-hw + 18, hw - 8, 14):
            if abs(x) > 42:
                det += fill("M%s 4 h11 v18 h-11 Z" % x, "#2d4c8e", 1.0, "ink")
                det += stroke("M%s 13 h11" % x, 1.0, "#9fc4f0", 0.9)
        det += stroke("M%s 3 L%s 3" % (-hw + 12, hw - 12), 2.4, "#ffffff", 0.85)
        s = p.body(d, g, det)
        for side in (-1, 1):
            s += p.body("M%s 4 h%s v18 h%s Z" % (side * (hw - 7), side * 7, -side * 7), "#e0ac48")
    return p, wash, s + motion_marks()


# --- Crumbling: four separate chunks --------------------------------------------

def crumble(skin):
    p, rng, hw = Painter(), random.Random(47), HALF["crumble"]
    looks = {
        "water": ((("0", "#e3d5ae"), ("0.5", "#bba77c"), ("1", "#6f5b3e")), "#4c3b24"),
        "mountain": ((("0", "#cbbcae"), ("0.5", "#9a8578"), ("1", "#54433f")), "#3a2a26"),
        "sky": ((("0", "#f4eef0"), ("0.5", "#cbc0d2"), ("1", "#857a9c")), "#4a4064"),
        "space": ((("0", "#b9786a"), ("0.5", "#84463f"), ("1", "#3f2026")), "#ffb347"),
    }
    stops, crack = looks[skin]
    xs = [-hw] + [c * hw for c in CUTS] + [hw]
    s = ""
    for i in range(4):
        def edge(k, gap):
            return [(xs[k] + dx + gap, y) for dx, y in ZIG[1:-1]]
        lx, rx = xs[i], xs[i + 1]
        top = rng.uniform(-2.0, 1.0)
        bottom = rng.uniform(21, 27)
        left = edge(i, 2.6) if i > 0 else [(lx + 1, 2), (lx - 1, 11), (lx + 4, 20)]
        right = edge(i + 1, -2.6) if i < 3 else [(rx - 1, 2), (rx + 1, 11), (rx - 4, 20)]
        lo = [pt for pt in left if 0 < pt[1] < bottom - 3]
        ro = [pt for pt in right if 0 < pt[1] < bottom - 3]
        pts = [(left[0][0], top + 1), ((lx + rx) / 2 + rng.uniform(-4, 4), top - rng.uniform(0, 2)), (right[0][0], top)]
        pts += ro + [(rx - 6, bottom - rng.uniform(1, 4)), ((lx + rx) / 2, bottom + rng.uniform(-1, 4)),
                     (lx + 6, bottom - rng.uniform(0, 3))] + lo[::-1]
        det = ellipse((lx + rx) / 2 - 3, 4, (rx - lx) * 0.35, 4, "#ffffff", 0.4, "wash")
        det += ellipse((lx + rx) / 2 + 5, 24, (rx - lx) * 0.6, 8, "#1c1418", 0.45, "wash")
        x0 = (lx + rx) / 2 + rng.uniform(-6, 6)
        line = "M%s %s l%s %s l%s %s l%s %s" % (f(x0), f(top - 1), f(rng.uniform(-6, -2)), f(8), f(rng.uniform(3, 8)), f(5),
                                               f(rng.uniform(-5, 0)), f(7))
        det += stroke(line, 2.2 if skin != "space" else 3.0, crack, 0.95, "rough")
        if skin == "mountain":
            det += fill(smooth([(lx - 4, -8), (rx + 4, -8), (rx + 4, 5), ((lx + rx) / 2, 3), (lx - 4, 7)]), "#f8f6f0", 1.0, "rough")
        d = smooth(pts, k=9.0) if skin == "sky" else angular(pts)
        s += p.body(d, p.grad(stops, y2=28), det)
    for x in (-hw * 0.5 + 3, 3, hw * 0.5 - 2):
        for y, r in ((33, 2.6), (41, 1.7)):
            x2 = x + rng.uniform(-4, 4)
            s += fill(angular([(x2 - r, y), (x2 + r * 0.6, y - r), (x2 + r, y + r * 0.7), (x2 - r * 0.4, y + r)]),
                      stops[1][1], 1.0) + stroke(angular([(x2 - r, y), (x2 + r * 0.6, y - r), (x2 + r, y + r * 0.7),
                                                          (x2 - r * 0.4, y + r)]), 1.1)
    return p, "", s


# --- Slippery: glossy bright blue, water film, drips -----------------------------

def drip(x, y, length, r):
    d = "M%s %s C%s %s %s %s %s %s A%s %s 0 1 1 %s %s C%s %s %s %s %s %s Z" % (
        f(x - 2.2), f(y), f(x - 1), f(y + length * 0.3), f(x - r), f(y + length * 0.6), f(x - r), f(y + length),
        r, r, f(x + r), f(y + length), f(x + r), f(y + length * 0.6), f(x + 1), f(y + length * 0.3), f(x + 2.2), f(y))
    return fill(d, "#62c8f6") + stroke(d, 1.5, "#0b3a70") + ellipse(x - r * 0.35, y + length, r * 0.3, r * 0.5, "#ffffff")


def wet(skin):
    p, rng, hw = Painter(), random.Random(61), HALF["wet"]
    g = p.grad((("0", "#8fe2ff"), ("0.3", "#2fb0f0"), ("0.7", "#1272cc"), ("1", "#0a3c86")), y2=30)
    wash = ellipse(3, 33, hw * 0.8, 5, "#1d2a50", 0.2, "soft")
    drips = drip(-hw * 0.55, 22, 16, 4.4) + drip(-hw * 0.04, 27, 17, 4.8) + drip(hw * 0.5, 23, 13, 4.0)
    if skin == "water":
        d = smooth([(-hw + 3, 2), (-hw * 0.4, -2), (hw * 0.4, -2), (hw - 3, 2), (hw, 11), (hw * 0.75, 25),
                    (hw * 0.25, 29), (-hw * 0.3, 30), (-hw * 0.75, 25), (-hw, 11)])
    elif skin == "mountain":
        d = angular([(-hw + 4, -1), (hw - 4, -1), (hw, 7), (hw * 0.82, 24), (hw * 0.55, 21), (hw * 0.32, 29),
                     (-hw * 0.1, 26), (-hw * 0.32, 32), (-hw * 0.62, 23), (-hw * 0.9, 25), (-hw, 7)])
        drips = "".join(fill("M%s %s L%s %s L%s %s Z" % (f(x - 4), y, f(x + 4), y, f(x + 0.5), y + n), "#9adcff")
                        + stroke("M%s %s L%s %s L%s %s Z" % (f(x - 4), y, f(x + 4), y, f(x + 0.5), y + n), 1.5, "#0b3a70")
                        for x, y, n in ((-hw * 0.62, 21, 17), (-hw * 0.32, 29, 14), (hw * 0.3, 27, 16), (hw * 0.7, 21, 12)))
    elif skin == "sky":
        d = cloud(hw, 0, 28, rng, 5)
    else:
        d = angular([(-hw + 6, -1), (hw * 0.2, -2), (hw - 8, 0), (hw, 10), (hw * 0.78, 22), (hw * 0.4, 30),
                     (-hw * 0.15, 27), (-hw * 0.5, 31), (-hw * 0.85, 22), (-hw, 9)])
    det = ellipse(hw * 0.3, 27, hw * 0.7, 9, "#062a66", 0.6, "wash")
    if skin in ("mountain", "space"):
        for a, b, c in ((-0.55, -0.2, -0.45), (0.05, 0.4, 0.15), (0.55, 0.85, 0.6)):
            det += fill(angular([(hw * a, -2), (hw * b, 12), (hw * c, 30)]), "#c8f2ff", 0.35)
            det += stroke("M%s -2 L%s 12 L%s 30" % (f(hw * a), f(hw * b), f(hw * c)), 1.2, "#eafaff", 0.75)
    if skin == "sky":
        det += curl(-hw * 0.45, 14, 8, 1, "#d4f3ff", 1.8) + curl(hw * 0.45, 16, 7, -1, "#d4f3ff", 1.8)
    s = drips + p.body(d, g, det)
    # The water film: a bright band along the top that spills over both ends.
    film = smooth([(-hw - 2, 9), (-hw + 4, -1), (-hw * 0.4, -3), (hw * 0.4, -3), (hw - 4, -1), (hw + 2, 10),
                   (hw - 4, 8), (hw - 8, 3), (hw * 0.3, 3), (0, 5), (-hw * 0.35, 3), (-hw + 8, 4), (-hw + 3, 10)])
    s += fill(film, "#d9f8ff", 0.95) + stroke(film, 1.3, "#0b3a70", 0.9)
    # Big hard-edged glints: the gloss.
    for x, w in ((-hw * 0.6, 13), (-hw * 0.2, 6), (hw * 0.36, 9)):
        s += fill("M%s 17 L%s 6 L%s 6 L%s 17 Z" % (f(x), f(x + 9), f(x + 9 + w * 0.6), f(x + w * 0.6)), "#ffffff", 0.85, "ink")
    s += ellipse(hw * 0.68, 9, 3, 2.4, "#ffffff")
    return p, wash, s


def document(painted, flt, hw):
    p, wash, solid = painted
    w = 2 * (hw + MARGIN)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">'
            '<defs>%s%s</defs>%s<g filter="url(#%s)">%s</g></svg>'
            % (w * SCALE, HEIGHT * SCALE, -hw - MARGIN, TOP, w, HEIGHT, FILTERS, "".join(p.defs), wash, flt, solid))


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for skin in ("water", "mountain", "sky", "space"):
        pictures = {"rock%d" % i: (rock(skin, i), HALF["rock"]) for i in range(3)}
        pictures.update({"lily": (lily(skin), HALF["lily"]), "log": (log(skin), HALF["log"]),
                         "crumble": (crumble(skin), HALF["crumble"]), "wet": (wet(skin), HALF["wet"])})
        for name, (painted, hw) in pictures.items():
            for suffix, flt in (("", "rim"), ("_hc", "hc")):
                with open(os.path.join(out, "%s_%s%s.svg" % (skin, name, suffix)), "w") as handle:
                    handle.write(document(painted, flt, hw))


if __name__ == "__main__":
    main()
