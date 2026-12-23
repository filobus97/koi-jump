#!/usr/bin/env python3
"""Paints the pickup textures as SVG (ink-wash style).

    python3 tools/art/pickups/gen.py <svg dir>
    node tools/render_art.js <svg dir> assets/art/pickups --webp

<name>.svg has a thin light rim, <name>_hc.svg a heavy dark and light outline.
Units are game pixels, origin = pickup centre. RECTS must match scripts/pickup.gd.
"""
import math
import os
import sys

SCALE = 3
INK = "#1d1a19"
# x0, y0, width, height
RECTS = {"lotus": (-38, -46, 76, 74), "charm": (-28, -32, 56, 68), "scale": (-26, -26, 52, 52),
         "sparkle": (-10, -10, 20, 20), "halo": (-40, -40, 80, 80),
         "scale_rich": (-38, -30, 76, 60), "scale_ornate": (-34, -34, 68, 68),
         "scale_shine": (-30, -30, 60, 60), "rays": (-50, -50, 100, 100)}

DEFS = """<defs>
<filter id="ink" x="-20%" y="-20%" width="140%" height="140%">
  <feTurbulence type="fractalNoise" baseFrequency="0.25" numOctaves="2" seed="4"/>
  <feDisplacementMap in="SourceGraphic" scale="1.2" xChannelSelector="R" yChannelSelector="G"/></filter>
<filter id="grain" x="-10%" y="-10%" width="120%" height="120%">
  <feTurbulence type="fractalNoise" baseFrequency="0.18" numOctaves="3" seed="3" result="n"/>
  <feColorMatrix in="n" type="matrix" values="0 0 0 0 0.3  0 0 0 0 0.15  0 0 0 0 0.1  0 0 0 1 -0.45" result="d"/>
  <feComposite in="d" in2="SourceAlpha" operator="in" result="c"/>
  <feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="c"/></feMerge></filter>
<filter id="rim" filterUnits="userSpaceOnUse" x="-55" y="-55" width="110" height="110">
  <feMorphology in="SourceAlpha" operator="dilate" radius="1.6" result="d"/>
  <feFlood flood-color="#fff8e4"/><feComposite in2="d" operator="in" result="c"/>
  <feMerge><feMergeNode in="c"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="hc" filterUnits="userSpaceOnUse" x="-55" y="-55" width="110" height="110">
  <feMorphology in="SourceAlpha" operator="dilate" radius="4" result="d2"/>
  <feFlood flood-color="#ffffff"/><feComposite in2="d2" operator="in" result="light"/>
  <feMorphology in="SourceAlpha" operator="dilate" radius="2.2" result="d1"/>
  <feFlood flood-color="#0c0a0a"/><feComposite in2="d1" operator="in" result="dark"/>
  <feMerge><feMergeNode in="light"/><feMergeNode in="dark"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<radialGradient id="petal" cx="0.5" cy="0.9" r="0.95">
  <stop offset="0" stop-color="#fff4ee"/><stop offset="0.5" stop-color="#f6b2bc"/><stop offset="1" stop-color="#d9476c"/></radialGradient>
<radialGradient id="leaf" cx="0.4" cy="0.3" r="0.8">
  <stop offset="0" stop-color="#a9cc68"/><stop offset="1" stop-color="#2f6a48"/></radialGradient>
<radialGradient id="red" cx="0.35" cy="0.3" r="0.85">
  <stop offset="0" stop-color="#f06a4a"/><stop offset="0.6" stop-color="#c8322b"/><stop offset="1" stop-color="#7c1614"/></radialGradient>
<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#fff0b0"/><stop offset="0.35" stop-color="#f4c94e"/>
  <stop offset="0.62" stop-color="#d9962c"/><stop offset="0.78" stop-color="#f8d972"/><stop offset="1" stop-color="#a5661a"/></linearGradient>
<linearGradient id="whitegold" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#ffffff"/><stop offset="0.4" stop-color="#fff8cf"/>
  <stop offset="0.7" stop-color="#ffe680"/><stop offset="1" stop-color="#f2bd3c"/></linearGradient>
</defs>"""


def shape(d, fill, width=1.8, ink=INK):
    return ('<path d="%s" fill="%s" filter="url(#grain)"/><path d="%s" fill="none" stroke="%s" stroke-width="%s" '
            'stroke-linejoin="round" stroke-linecap="round" filter="url(#ink)"/>' % (d, fill, d, ink, width))


def line(d, color, width, opacity=1.0):
    return ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%s" stroke-linecap="round"/>'
            % (d, color, width, opacity))


def lotus():
    # The leaf's base sits at y = 18.
    s = shape("M0 14 L14 6.5 C30 7 34 13 28 18 C18 26 -18 26 -28 18 C-36 11 -26 5 -10 6 Z", "url(#leaf)", 2.0)
    for x, y in ((-24, 12), (-18, 21), (0, 23), (19, 21), (26, 14)):
        s += line("M0 14 L%s %s" % (x, y), "#23533a", 1.1, 0.8)

    def petal(angle, length, half):
        d = ("M0 0 C%s %s %s %s 0 %s C%s %s %s %s 0 0 Z"
             % (half, -length * 0.2, half * 1.15, -length * 0.62, -length, -half * 1.15, -length * 0.62, -half, -length * 0.2))
        inner = line("M0 %s Q%s %s 0 %s" % (-length * 0.2, half * 0.2, -length * 0.55, -length * 0.82), "#b02a55", 0.9, 0.6)
        return '<g transform="translate(0 12) rotate(%s)">%s%s</g>' % (angle, shape(d, "url(#petal)", 1.5, "#6e1530"), inner)

    for a, n, w in ((-66, 33, 10), (66, 33, 10), (-32, 43, 11), (32, 43, 11), (0, 50, 11)):
        s += petal(a, n, w)
    for a, n, w in ((-48, 27, 9), (48, 27, 9), (-17, 29, 9), (17, 29, 9)):
        s += petal(a, n, w)
    s += shape("M-8 2 C-8 -5 8 -5 8 2 C8 10 -8 10 -8 2 Z", "url(#gold)", 1.3, "#6e3d0a")
    for x, y in ((-4, -1), (1, -2), (4, 1), (-2, 3), (2, 4)):
        s += '<circle cx="%s" cy="%s" r="1.1" fill="#8a4f0c"/>' % (x, y)
    return s


def charm():
    """A wind talisman: red lacquer disc, gold rim, teal swirl, silk tassel."""
    s = shape("M-4 14 C-7 22 -10 27 -9 33 L-5 29 L-2 34 L1 29 L5 33 L8 27 C8 22 6 19 4 14 Z", "url(#red)", 1.4)
    s += line("M-1 18 q-3 7 -3 12 M2 18 q2 6 2 11", "#f8d972", 0.9)
    s += shape("M-4 -17 C-9 -30 9 -30 4 -17 L2 -18 C5 -26 -5 -26 -2 -18 Z", "url(#gold)", 1.3)
    s += shape("M0 -19 C11 -19 19 -11 19 0 C19 11 11 19 0 19 C-11 19 -19 11 -19 0 C-19 -11 -11 -19 0 -19 Z", "url(#gold)", 2.2)
    s += shape("M0 -14.5 C8 -14.5 14.5 -8 14.5 0 C14.5 8 8 14.5 0 14.5 C-8 14.5 -14.5 8 -14.5 0 C-14.5 -8 -8 -14.5 0 -14.5 Z",
               "url(#red)", 1.3)
    for k in range(3):
        a = k * math.tau / 3
        pts = []
        for i in range(14):
            t = i / 13
            r, b = 1.5 + 9.5 * t, a + t * 3.6
            pts.append("%.2f %.2f" % (math.cos(b) * r, math.sin(b) * r))
        d = "M" + " L".join(pts)
        s += line(d, "#0f4a52", 4.6) + line(d, "#a8ece2", 2.4)
    s += '<circle r="2.6" fill="#fff3c0" stroke="#6e3d0a" stroke-width="0.8"/>'
    s += line("M-13 -9 C-9 -15 -2 -17 4 -16", "#fff", 1.6, 0.85)
    return s


def gold_scale():
    d = ("M0 20 C-7 14 -19 6 -19 -3 C-19 -10 -15 -13 -11 -12 C-11 -18 -5 -20 0 -18 C5 -20 11 -18 11 -12 "
         "C15 -13 19 -10 19 -3 C19 6 7 14 0 20 Z")
    s = shape(d, "url(#gold)", 2.4, "#4a2606")
    for r, w in ((13.5, 1.6), (8.5, 1.4), (4, 1.2)):
        s += line("M%s %s C%s %s %s %s %s %s" % (-r, 3, -r, -r, r, -r, r, 3), "#8a5410", w, 0.9)
        s += line("M%s %s C%s %s %s %s %s %s" % (-r + 1, 4.5, -r + 1, -r + 1.8, r - 1, -r + 1.8, r - 1, 4.5), "#fff6cc", w * 0.8, 0.95)
    for x in (-10, -4, 4, 10):
        s += line("M0 16 Q%s 8 %s -2" % (x * 0.5, x), "#8a5410", 0.8, 0.6)
    s += '<path d="M-12 -6 C-11 -12 -6 -15 -2 -14 C-7 -11 -9 -8 -12 -6 Z" fill="#fffdf0"/>'
    return s


SCALE_D = ("M0 20 C-7 14 -19 6 -19 -3 C-19 -10 -15 -13 -11 -12 C-11 -18 -5 -20 0 -18 C5 -20 11 -18 11 -12 "
           "C15 -13 19 -10 19 -3 C19 6 7 14 0 20 Z")


# The same scallop with a whole round top and a blunt foot, so it is never read as a heart.
ROUND_D = ("M0 19 C-5 19 -19 8 -19 -3 C-19 -10 -15 -13 -11 -12 C-10 -18 -6 -21 0 -21 C6 -21 10 -18 11 -12 "
           "C15 -13 19 -10 19 -3 C19 8 5 19 0 19 Z")


def small_scale(x, y, size, fill):
    """One scale of the pile: a light gap, a dark outline and two growth arcs."""
    body = '<path d="%s" fill="none" stroke="#fff6cc" stroke-width="7" stroke-linejoin="round"/>' % ROUND_D
    body += shape(ROUND_D, fill, 3.0, "#3a1d04")
    for r in (12.5, 6):
        body += line("M%s 4 C%s %s %s %s %s 4" % (-r, -r, -r, r, -r, r), "#8a5410", 2.4)
        body += line("M%s 6.5 C%s %s %s %s %s 6.5" % (1 - r, 1 - r, 2.5 - r, r - 1, 2.5 - r, r - 1), "#fff6cc", 1.6)
    return '<g transform="translate(%s %s) scale(%s)">%s</g>' % (x, y, size, body)


def scale_rich():
    """Worth more: a little pyramid of three scales, one behind and two in front."""
    return (small_scale(0, -11, 0.68, "#e3a836") + small_scale(-13, 8, 0.7, "url(#gold)")
            + small_scale(13, 8, 0.7, "url(#gold)"))


def scale_ornate():
    """Worth most: a golden scale on a scalloped red seal."""
    pts = [(math.cos(k * math.tau / 10 - math.pi / 2), math.sin(k * math.tau / 10 - math.pi / 2)) for k in range(11)]
    d = "M%.1f %.1f " % (pts[0][0] * 26, pts[0][1] * 26)
    for a, b in zip(pts, pts[1:]):
        mx, my = a[0] + b[0], a[1] + b[1]
        n = math.hypot(mx, my)
        d += "Q%.1f %.1f %.1f %.1f " % (mx / n * 35, my / n * 35, b[0] * 26, b[1] * 26)
    medal = shape(d + "Z", "url(#red)", 2.4, "#3d0b08")
    medal += '<circle r="23" fill="none" stroke="#f8d972" stroke-width="2.6"/>'
    return medal + small_scale(0, 0, 0.82, "url(#gold)")


def scale_shine():
    """The shining scale: the same scale, larger, white gold, with a whole round top."""
    s = shape(ROUND_D, "url(#whitegold)", 2.4, "#6e3d0a")
    for r in (14, 9, 4.5):
        s += line("M%s 3 C%s %s %s %s %s 3" % (-r, -r, -r, r, -r, r), "#c8861c", 1.5)
    for x in (-10, -4, 4, 10):
        s += line("M0 16 Q%s 9 %s 4" % (x * 0.5, x), "#c8861c", 0.9, 0.8)
    s += ('<circle cy="6" r="3" fill="#fffef8" stroke="#8a5410" stroke-width="1"/>'
          '<path d="M-13 -6 C-12 -13 -7 -17 -1 -18" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/>')
    return '<g transform="scale(1.3)">%s</g>' % s


def rays(edges=(("#fff8e4", 4.4),)):
    """Painted rays of light behind the shining scale; turned by the game.

    Their edges are strokes: a dilate filter would square off the slanted tips.
    """
    under, over = "", ""
    for k in range(16):
        long = k % 2 == 0
        tip, half = (46, 7.5) if long else (36, 5)
        d = "M16 %s Q28 %s %s 0 Q28 %s 16 %s Z" % (-half, -half * 0.35, tip, half * 0.35, half)
        turn = '<g transform="rotate(%s)">%%s</g>' % (k * 22.5)
        for color, width in edges:
            under += turn % ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linejoin="round"/>'
                             % (d, color, width))
        over += turn % shape(d, "#ffe27a" if long else "#fff6cc", 1.4, "#a5520e")
    return under + over


def sparkle():
    return ('<path d="M0 -9 C1 -2 2 -1 9 0 C2 1 1 2 0 9 C-1 2 -2 1 -9 0 C-2 -1 -1 -2 0 -9 Z" fill="#fffef2" '
            'stroke="#a5661a" stroke-width="0.9"/>')


def halo():
    """A soft ring of light that sets pickups apart from any background."""
    return ('<radialGradient id="h"><stop offset="0.3" stop-color="#fff3b8" stop-opacity="0.8"/>'
            '<stop offset="0.62" stop-color="#f2c850" stop-opacity="0.42"/>'
            '<stop offset="1" stop-color="#e0a028" stop-opacity="0"/></radialGradient><circle r="40" fill="url(#h)"/>')


def document(name, body, flt):
    x, y, w, h = RECTS[name]
    if flt:
        body = '<g filter="url(#%s)">%s</g>' % (flt, body)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">%s%s</svg>'
            % (w * SCALE, h * SCALE, x, y, w, h, DEFS, body))


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    files = {}
    for name, body in (("lotus", lotus()), ("charm", charm()), ("scale", gold_scale()),
                       ("scale_rich", scale_rich()), ("scale_ornate", scale_ornate()),
                       ("scale_shine", scale_shine())):
        files[name] = document(name, body, "rim")
        files[name + "_hc"] = document(name, body, "hc")
    files["rays"] = document("rays", rays(), "")
    files["rays_hc"] = document("rays", rays((("#ffffff", 8.4), ("#0c0a0a", 4.8))), "")
    files["sparkle"] = document("sparkle", sparkle(), "")
    files["halo"] = document("halo", halo(), "")
    for name, data in files.items():
        with open(os.path.join(out, name + ".svg"), "w") as handle:
            handle.write(data)


if __name__ == "__main__":
    main()
