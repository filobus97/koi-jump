#!/usr/bin/env python3
"""Paints the pictures of the pond view (scripts/ui/pond_view.gd) as SVG.

    python3 tools/art/pond/gen.py <svg dir>
    node tools/render_art.js <svg dir> assets/art/pond --webp

Everything is seen from above. water.svg repeats seamlessly in both directions.
The banks (stones, pads, lotus) are separate pictures; shadow.svg lies under a
swimmer.
"""
import math
import os
import random
import sys

INK = "#1d2422"
W, H = 720, 1024   # the water tile


def f(v):
    return "%.1f" % v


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


def blob(rng, cx, cy, rx, ry, rough=0.14, n=11, turn=0.0):
    pts = []
    for i in range(n):
        a = math.tau * i / n
        r = 1.0 + rng.uniform(-rough, rough)
        x, y = math.cos(a) * rx * r, math.sin(a) * ry * r
        pts.append((cx + x * math.cos(turn) - y * math.sin(turn),
                    cy + x * math.sin(turn) + y * math.cos(turn)))
    return smooth(pts)


def fill(d, color, opacity=1.0, flt=""):
    extra = ' filter="url(#%s)"' % flt if flt else ""
    return '<path d="%s" fill="%s" fill-opacity="%s"%s/>' % (d, color, opacity, extra)


def stroke(d, width, color=INK, opacity=1.0, flt="ink"):
    extra = ' filter="url(#%s)"' % flt if flt else ""
    return ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%s" '
            'stroke-linecap="round" stroke-linejoin="round"%s/>' % (d, color, width, opacity, extra))


def filt(name, body, w, h, pad=200):
    return ('<filter id="%s" filterUnits="userSpaceOnUse" x="%d" y="%d" width="%d" height="%d" '
            'color-interpolation-filters="sRGB">%s</filter>' % (name, -pad, -pad, w + 2 * pad, h + 2 * pad, body))


def svg(w, h, defs, body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
            '<defs>%s</defs>%s</svg>\n' % (w, h, w, h, "".join(defs), body))


def ink_filters(w, h):
    """Uneven brush edges (ink, soft) and a speckled wash (grain)."""
    out = []
    for name, freq, scale in (("ink", 0.07, 4), ("soft", 0.03, 12)):
        out.append(filt(name, '<feTurbulence type="fractalNoise" baseFrequency="%s" numOctaves="3" seed="7"/>'
                        '<feDisplacementMap in="SourceGraphic" scale="%s" xChannelSelector="R" yChannelSelector="G"/>'
                        % (freq, scale), w, h, 30))
    out.append(filt("grain", '<feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="3" result="n"/>'
                    '<feColorMatrix in="n" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0.9 0 0 0 -0.3" result="a"/>'
                    '<feComposite in="a" in2="SourceAlpha" operator="in" result="s"/>'
                    '<feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="s"/></feMerge>', w, h, 30))
    for name, dev in (("b2", 2), ("b7", 7)):
        out.append(filt(name, '<feGaussianBlur stdDeviation="%d"/>' % dev, w, h, 40))
    return out


# --- Water ---------------------------------------------------------------------

def wrapped(x, y, reach, draw):
    """draw(dx, dy) for every copy of a shape at (x, y) that touches the tile."""
    out = []
    for dx in (-W, 0, W):
        for dy in (-H, 0, H):
            if -reach < x + dx < W + reach and -reach < y + dy < H + reach:
                out.append(draw(dx, dy))
    return "".join(out)


def water():
    rng = random.Random(11)
    defs = [filt("deep", '<feGaussianBlur stdDeviation="46"/>', W, H),
            filt("mid", '<feGaussianBlur stdDeviation="14"/>', W, H),
            filt("low", '<feGaussianBlur stdDeviation="3"/>', W, H),
            '<filter id="wob" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" '
            'baseFrequency="%f %f" numOctaves="2" seed="5" stitchTiles="stitch"/></filter>' % (6.0 / W, 9.0 / H)]
    body = ['<rect width="%d" height="%d" fill="#86b0ac"/>' % (W, H)]

    def patches(count, rx, colors, opacity, flt, grid):
        out = []
        cols, rows = grid
        for i in range(count):
            x = (i % cols + rng.uniform(0.1, 0.9)) * W / cols
            y = (i // cols % rows + rng.uniform(0.1, 0.9)) * H / rows
            r = rng.uniform(*rx)
            color = colors[i % len(colors)]
            seed = rng.random()

            def one(dx, dy, x=x, y=y, r=r, color=color, seed=seed):
                return fill(blob(random.Random(seed), x + dx, y + dy, r, r * 0.66, 0.3), color, opacity)
            out.append(wrapped(x, y, r * 2 + 100, one))
        return '<g filter="url(#%s)">%s</g>' % (flt, "".join(out))

    # Depth: broad washes, then smaller ones.
    body.append(patches(18, (90, 190), ["#4f8486", "#b4cfc2", "#5d9191"], 0.62, "deep", (3, 6)))
    body.append(patches(24, (35, 90), ["#5a8b8b", "#a9c8bd"], 0.3, "mid", (4, 6)))
    # Pebbles far down.
    body.append(patches(70, (6, 17), ["#55706a", "#6d8478", "#a8b9a4", "#4d6a68"], 0.2, "low", (7, 10)))
    # Ripples: short dry brush arcs, light above and dark below.
    out = []
    for i in range(46):
        x = (i % 5 + rng.uniform(0.1, 0.9)) * W / 5
        y = (i // 5 + rng.uniform(0.1, 0.9)) * H / 10
        ln, sag, wd = rng.uniform(30, 90), rng.uniform(3, 9), rng.uniform(2.0, 4.0)

        def arc(dx, dy, x=x, y=y, ln=ln, sag=sag, wd=wd):
            top = "M%s %s q%s %s %s 0" % (f(x + dx - ln / 2), f(y + dy), f(ln / 2), f(-sag), f(ln))
            low = "M%s %s q%s %s %s 0" % (f(x + dx - ln / 3), f(y + dy + 5), f(ln / 3), f(-sag * 0.8), f(ln * 0.66))
            return stroke(top, f(wd), "#eef3e4", 0.42, "") + stroke(low, f(wd * 0.7), "#35605f", 0.22, "")
        out.append(wrapped(x, y, ln, arc))
    body.append("".join(out))
    # Paper grain that stitches at the edges.
    body.append('<rect width="%d" height="%d" filter="url(#wob)" opacity="0.09" style="mix-blend-mode:soft-light"/>' % (W, H))
    return svg(W, H, defs, "".join(body))


# --- Banks ---------------------------------------------------------------------

def stone(rng, cx, cy, rx, ry, base, light, turn=0.0):
    seed = rng.random()

    def path(dx=0.0, dy=0.0, k=1.0):
        return blob(random.Random(seed), cx + dx, cy + dy, rx * k, ry * k, 0.12, 9, turn)
    out = fill(path(12, 18, 1.1), "#1c3a3c", 0.45, "b7")
    out += stroke(path(0, 0, 1.14), 2.5, "#e3eee0", 0.45)   # water line round it
    out += '<g filter="url(#grain)">%s</g>' % fill(path(), base, 1.0, "ink")
    out += fill(path(-rx * 0.18, -ry * 0.22, 0.66), light, 0.75, "b7")
    for i in range(3):
        a = rng.uniform(0.4, 2.4)
        x, y = cx + math.cos(a) * rx * 0.55, cy + math.sin(a) * ry * 0.5
        out += stroke("M%s %s l%s %s" % (f(x), f(y), f(rng.uniform(-14, 14)), f(rng.uniform(4, 14))),
                      2.2, INK, 0.45)
    out += stroke(path(), 3.4, INK, 0.9) + stroke(path(2, 3, 0.97), 1.4, INK, 0.45, "soft")
    return out


def moss(rng, cx, cy, r):
    out = ""
    for i in range(22):
        out += fill(blob(rng, cx + rng.uniform(-r, r), cy + rng.uniform(-r, r) * 0.6, rng.uniform(4, 10),
                         rng.uniform(3, 8), 0.3, 6), rng.choice(["#4f7a45", "#3f6a48", "#73964f"]), 0.8, "ink")
    return out


def pad(rng, cx, cy, r, turn):
    """A lily pad with its notch at angle `turn`."""
    def path(dx=0.0, dy=0.0, k=1.0):
        pts = [(cx + dx, cy + dy)]
        for i in range(15):
            a = turn + 0.24 + (math.tau - 0.48) * i / 14
            q = r * k * (1.0 + 0.04 * math.sin(i * 2.3))
            pts.append((cx + dx + math.cos(a) * q, cy + dy + math.sin(a) * q * 0.92))
        rim = smooth(pts[1:], False)
        return rim + "L%s %s Z" % (f(cx + dx), f(cy + dy))
    out = fill(path(9, 15), "#1c3a3c", 0.4, "b7")
    out += '<g filter="url(#grain)">%s</g>' % fill(path(), "#5f9a6a", 1.0, "ink")
    out += fill(blob(rng, cx - r * 0.2, cy - r * 0.22, r * 0.58, r * 0.48), "#9cc27e", 0.6, "b7")
    out += fill(blob(rng, cx + r * 0.25, cy + r * 0.3, r * 0.55, r * 0.4), "#2f5f45", 0.45, "b7")
    for i in range(9):
        a = turn + 0.55 + (math.tau - 1.1) * i / 8
        out += stroke("M%s %s Q%s %s %s %s" % (f(cx), f(cy), f(cx + math.cos(a + 0.12) * r * 0.45),
                      f(cy + math.sin(a + 0.12) * r * 0.42), f(cx + math.cos(a) * r * 0.82),
                      f(cy + math.sin(a) * r * 0.76)), 1.8, "#cfe0ae", 0.65)
    out += stroke(path(), 2.8, "#1f3b2c", 0.95)
    return out


def lotus(rng, cx, cy, r):
    out = ""
    for ring, (count, size, turn, color) in enumerate(((9, 1.0, 0.0, "#e39aa6"), (7, 0.72, 0.3, "#efbcc0"),
                                                       (5, 0.45, 0.75, "#f7ddd6"))):
        for i in range(count):
            a = turn + math.tau * i / count + rng.uniform(-0.08, 0.08)
            ux, uy = math.cos(a), math.sin(a)
            n = r * size
            tip = (cx + ux * n, cy + uy * n)
            d = "M%s %s Q%s %s %s %s Q%s %s %s %s Z" % (
                f(cx), f(cy), f(cx + ux * n * 0.6 - uy * n * 0.38), f(cy + uy * n * 0.6 + ux * n * 0.38),
                f(tip[0]), f(tip[1]), f(cx + ux * n * 0.6 + uy * n * 0.38), f(cy + uy * n * 0.6 - ux * n * 0.38),
                f(cx), f(cy))
            if ring == 0:
                out += fill(d, "#1c3a3c", 0.18, "b7")
            out += fill(d, color, 1.0, "ink")
            out += stroke("M%s %s L%s %s" % (f(cx + ux * n * 0.45), f(cy + uy * n * 0.45), f(tip[0]), f(tip[1])),
                          f(n * 0.09), "#c25a70", 0.55, "ink")
            out += stroke(d, 1.8, "#7d2c40", 0.8)
    out += fill(blob(rng, cx, cy, r * 0.17, r * 0.17), "#e8b84a", 1.0, "ink")
    for i in range(7):
        a = math.tau * i / 7
        out += fill(blob(rng, cx + math.cos(a) * r * 0.12, cy + math.sin(a) * r * 0.12, 3.2, 3.2), "#8a5a14", 0.9)
    return out


def paw():
    """The paw of the cat mode button and of the corner it leaves by."""
    rng = random.Random(3)
    parts = [blob(rng, 48, 62, 24, 19, 0.06)]
    for x, y, rx, ry, turn in ((18, 40, 10, 13, -0.5), (36, 22, 10, 14, -0.15),
                               (60, 22, 10, 14, 0.15), (78, 40, 10, 13, 0.5)):
        parts.append(blob(rng, x, y, rx, ry, 0.05, 9, turn))
    body = "".join(stroke(d, 8, "#fff6e2", 1.0, "") for d in parts)
    body += "".join(fill(d, "#23211f", 1.0, "ink") for d in parts)
    body += fill(blob(rng, 43, 57, 11, 7), "#4a4640", 0.8, "b2")
    return svg(96, 96, ink_filters(96, 96), body)


def banks():
    """name -> picture. Stones lie against the left edge; the view mirrors them."""
    out = {}
    rng = random.Random(21)
    body = stone(rng, 34, 92, 74, 62, "#6b6f6e", "#c3c6b8", 0.3)
    body += stone(rng, 74, 196, 66, 54, "#59615f", "#a9b0a4", -0.4)
    body += stone(rng, 18, 268, 52, 46, "#73746c", "#cbc9b6")
    body += moss(rng, 46, 70, 34) + moss(rng, 36, 210, 22)
    body += stone(rng, 118, 262, 26, 20, "#59615f", "#a9b0a4", 0.5)
    out["stones_a"] = svg(200, 330, ink_filters(200, 330), body)

    rng = random.Random(34)
    body = stone(rng, 26, 88, 62, 72, "#545d5c", "#a3aca2", -0.2)
    body += stone(rng, 96, 112, 38, 30, "#6b6f6e", "#c3c6b8", 0.4)
    body += stone(rng, 40, 176, 50, 36, "#7a776a", "#d0ccb6")
    body += moss(rng, 34, 46, 26)
    for i in range(7):   # blades of sweet flag
        x, y = 46 + rng.uniform(-10, 10), 176 + rng.uniform(-8, 8)
        a, ln = -0.9 + i * 0.3, rng.uniform(62, 96)
        d = "M%s %s Q%s %s %s %s" % (f(x), f(y), f(x + math.cos(a) * ln * 0.6), f(y + math.sin(a - 0.3) * ln * 0.6),
                                     f(x + math.cos(a) * ln), f(y + math.sin(a) * ln))
        body += stroke(d, 7, "#24432f", 0.95) + stroke(d, 3.6, "#6f9455", 0.95)
    out["stones_b"] = svg(160, 240, ink_filters(160, 240), body)

    rng = random.Random(8)
    body = pad(rng, 92, 84, 62, 0.7) + pad(rng, 196, 120, 48, 3.6) + pad(rng, 112, 188, 40, 5.3)
    out["pads"] = svg(260, 250, ink_filters(260, 250), body)

    out["pad"] = svg(180, 180, ink_filters(180, 180), pad(random.Random(5), 86, 84, 72, 1.1))

    rng = random.Random(13)
    body = pad(rng, 84, 118, 62, 2.6) + lotus(rng, 120, 82, 58)
    out["lotus"] = svg(196, 200, ink_filters(196, 200), body)

    soft = ('<radialGradient id="s"><stop offset="0" stop-color="#0f2b30" stop-opacity="1"/>'
            '<stop offset="0.55" stop-color="#0f2b30" stop-opacity="0.75"/>'
            '<stop offset="1" stop-color="#0f2b30" stop-opacity="0"/></radialGradient>')
    out["shadow"] = svg(64, 128, [soft], '<ellipse cx="32" cy="64" rx="31" ry="63" fill="url(#s)"/>')
    return out


def main():
    target = sys.argv[1]
    os.makedirs(target, exist_ok=True)
    pictures = banks()
    pictures["water"] = water()
    pictures["paw"] = paw()
    for name, text in pictures.items():
        with open(os.path.join(target, name + ".svg"), "w", encoding="utf-8") as out:
            out.write(text)


if __name__ == "__main__":
    main()
