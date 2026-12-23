"""Paints one koi along a spine curve (head at u = 0, tail root at u = 1)."""
import math
import random

from brush import (GOLD, GOLD_LIGHT, INK, RED, RED_DEEP, VERMILION, WHITE, Spine, blob, catmull,
                   circle, dry, f, group, interp, path_d, poly, ribbon, stroke)

# Body half width along the spine, as a share of the largest one.
BODY = [(0.0, 0.30), (0.035, 0.56), (0.10, 0.80), (0.20, 0.96), (0.32, 1.0), (0.50, 0.88),
        (0.70, 0.60), (0.86, 0.34), (0.95, 0.24), (1.0, 0.22)]


def _fan(s, u, side, reach, sweep, spread, width, seed, uid, tint=WHITE, tip=VERMILION):
    """A ragged, translucent fin growing from the body edge, swept towards the tail."""
    rnd = random.Random(seed)
    pos, tan, nor = s.at(u)
    base = s.off(u, side * width * 0.75)
    base2 = s.off(u + 0.09, side * width * 0.6)

    def ray(angle, length):
        d = (tan[0] * math.cos(angle) + nor[0] * side * math.sin(angle),
             tan[1] * math.cos(angle) + nor[1] * side * math.sin(angle))
        return (base[0] + d[0] * length, base[1] + d[1] * length)

    tips = []
    n = 5
    for i in range(n):
        a = math.radians(sweep + spread * (0.5 - i / (n - 1)))
        tips.append(ray(a, reach * ((0.84, 0.97, 0.93, 0.83, 0.68)[i] + rnd.uniform(-0.04, 0.04))))
    outline = [base]
    for i, t in enumerate(tips):
        outline.append(t)
        if i + 1 < len(tips):
            nxt = tips[i + 1]
            mid = ((t[0] + nxt[0]) / 2, (t[1] + nxt[1]) / 2)
            outline.append((mid[0] * 0.86 + base[0] * 0.14, mid[1] * 0.86 + base[1] * 0.14))
    outline.append(base2)
    shape = catmull(outline, 10, closed=True)
    far = tips[1]
    gid = "fin%s" % uid
    out = ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">'
           '<stop offset="0" stop-color="%s"/><stop offset="0.45" stop-color="%s"/>'
           '<stop offset="1" stop-color="%s" stop-opacity="0.8"/></linearGradient>') % (
               gid, f(base[0]), f(base[1]), f(far[0]), f(far[1]), tint, tint, tip)
    out += group(poly(shape, "url(#%s)" % gid, 0.93), "edge")
    lines = ""
    for i, t in enumerate(tips):
        mid = ((base[0] + t[0]) / 2 + nor[0] * side * reach * 0.04,
               (base[1] + t[1]) / 2 + nor[1] * side * reach * 0.04)
        lines += stroke([base, mid, t], [(0, width * 0.09), (0.5, width * 0.04), (1, 1)], INK, 0.55, seed + i)
        half = tips[min(i + 1, n - 1)]
        q = ((t[0] + half[0]) / 2, (t[1] + half[1]) / 2)
        lines += stroke([base, ((base[0] + q[0]) / 2, (base[1] + q[1]) / 2), q],
                        [(0, 2), (0.6, width * 0.025), (1, 0.5)], INK, 0.3, seed + 20 + i)
    edge = stroke(catmull(outline[:3], 12), [(0, width * 0.1), (0.7, width * 0.055), (1, 2)], INK, 0.8, seed)
    return out + group(lines + edge, "fine")


def _tail(s, width, length, seed, uid, curl):
    """Two long flowing tail lobes beyond the end of the spine."""
    out = ""
    root, tan, nor = s.at(1.0)

    def p(a, b):
        return (root[0] + tan[0] * a * length + nor[0] * b * length,
                root[1] + tan[1] * a * length + nor[1] * b * length)

    for side, reach, k in ((1, 1.0, 0), (-1, 0.84, 1)):
        c = curl
        outer = [p(-0.12, side * 0.09), p(0.30, side * 0.36 + c * 0.1), p(0.66, side * 0.54 + c * 0.3),
                 p(reach * 1.02, side * 0.46 + c * 0.6)]
        inner = [p(reach * 0.80, side * 0.34 + c * 0.45), p(reach * 0.88, side * 0.19 + c * 0.5),
                 p(0.52, side * 0.11 + c * 0.2), p(0.56, side * 0.02 + c * 0.2), p(0.18, 0.0)]
        shape = catmull(outer + inner, 12, closed=True)
        gid = "tail%s%d" % (uid, k)
        far = outer[-1]
        out += ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">'
                '<stop offset="0" stop-color="%s"/><stop offset="0.3" stop-color="%s"/>'
                '<stop offset="0.62" stop-color="%s"/><stop offset="1" stop-color="%s" stop-opacity="0.75"/>'
                "</linearGradient>") % (gid, f(root[0]), f(root[1]), f(far[0]), f(far[1]),
                                        WHITE, WHITE, VERMILION, RED_DEEP)
        out += group(poly(shape, "url(#%s)" % gid, 0.95), "edge")
        lines = ""
        rnd = random.Random(seed + k)
        for i in range(9):
            t = i / 8
            end = p(reach * (0.55 + 0.42 * t + rnd.uniform(-0.06, 0.03)),
                    side * (0.02 + 0.45 * t) + c * (0.2 + 0.35 * t))
            mid = p(0.26, side * (0.0 + 0.24 * t) + c * 0.05)
            lines += stroke([p(0.0, side * 0.02), mid, end],
                            [(0, width * 0.05), (0.55, width * 0.035), (1, 0.5)], INK, 0.38, seed + i)
        lines += stroke(catmull(outer, 16), [(0, width * 0.2), (0.45, width * 0.12), (1, 2)], INK, 0.96, seed + 40 + k)
        lines += stroke(catmull(inner[:3], 16), [(0, 2), (0.5, width * 0.05), (1, 3)], INK, 0.7, seed + 50 + k)
        out += group(lines, "fine")
    return out


def paint(control, width, uid="k", tail=0.55, curl=0.12, seed=3, detail=True, line=1.0,
          halo=None, mirror=1):
    """SVG for a koi. `width` is the largest half width; `mirror` flips the belly side."""
    s = Spine(control)
    prof = [(u, v * width) for u, v in BODY]
    outline = [s.off(u / 100, interp(prof, u / 100)) for u in range(0, 101)]
    outline += [s.off(u / 100, -interp(prof, u / 100)) for u in range(100, -1, -1)]
    pos0, tan0, nor0 = s.at(0.0)
    nose = []
    for i in range(1, 8):
        a = math.pi * i / 8
        r = interp(prof, 0)
        nose.append((pos0[0] - tan0[0] * math.sin(a) * r * 0.9 - nor0[0] * math.cos(a) * r,
                     pos0[1] - tan0[1] * math.sin(a) * r * 0.9 - nor0[1] * math.cos(a) * r))
    outline = outline + nose

    def q(u, v):
        return s.off(u, v * interp(prof, u))

    L = s.total
    out = ""
    if halo:
        out += group(poly(outline, halo, 0.55, 'stroke="%s" stroke-width="%s"' % (halo, f(width * 0.55))), "soft")
    # Fins and tail behind the body.
    out += _fan(s, 0.27, 1 * mirror, width * 2.2, 66, 64, width, seed + 1, uid + "a")
    out += _fan(s, 0.27, -1 * mirror, width * 1.8, 64, 56, width, seed + 2, uid + "b")
    out += _fan(s, 0.66, 1 * mirror, width * 1.15, 44, 46, width * 0.7, seed + 3, uid + "c")
    out += _fan(s, 0.66, -1 * mirror, width * 0.95, 44, 40, width * 0.6, seed + 4, uid + "d")
    out += _tail(s, width, L * tail, seed + 5, uid, curl)
    # Body.
    clip = "clip%s" % uid
    out += '<clipPath id="%s"><path d="%s"/></clipPath>' % (clip, path_d(outline))
    out += group(poly(outline, WHITE), "fine")
    inner = ""
    # Belly and back shading.
    inner += group(poly(ribbon(s, [(0, width * 0.9), (0.4, width * 1.1), (1, width * 0.3)],
                               offset=-mirror * width * 0.85), "#c9bda4", 0.75), "soft")
    inner += group(poly(ribbon(s, [(0, width * 0.4), (0.4, width * 0.5), (1, width * 0.1)],
                               offset=mirror * width * 0.95), "#b9ad97", 0.5), "soft")
    # Red patches, in (u, across) space so they wrap the body.
    patches = [(0.10, -0.06, 0.06, 0.55, 7), (0.355, 0.30 * mirror, 0.135, 0.95, 12),
               (0.635, -0.22 * mirror, 0.105, 0.90, 23), (0.90, 0.35, 0.07, 0.8, 31)]
    for pu, pv, ru, rv, ps in patches:
        shape = [q(min(1.0, max(0.02, u)), v) for u, v in blob(pu, pv, ru, rv, ps + seed, 0.26, 11)]
        inner += group(poly(shape, RED, 0.97), "edge")
        core = [q(min(1.0, max(0.02, u)), v) for u, v in blob(pu - 0.01, pv + 0.12, ru * 0.6, rv * 0.5, ps + 1, 0.3, 9)]
        inner += group(poly(core, RED_DEEP, 0.55), "wash")
        hot = [q(min(1.0, max(0.02, u)), v) for u, v in blob(pu + 0.02, pv - 0.2, ru * 0.5, rv * 0.35, ps + 2, 0.3, 9)]
        inner += group(poly(hot, VERMILION, 0.8), "wash")
    if detail:
        scales = ""
        step_u, step_v = 0.052, 0.30
        row = 0
        u = 0.24
        while u < 0.9:
            for j in range(-3, 4):
                v = j * step_v + (step_v / 2 if row % 2 else 0)
                if abs(v) > 0.72:
                    continue
                arc = [q(u, v - step_v * 0.48), q(u + step_u * 0.55, v - step_v * 0.3),
                       q(u + step_u * 0.85, v), q(u + step_u * 0.55, v + step_v * 0.3), q(u, v + step_v * 0.48)]
                fade = 1.0 - abs(v) * 0.5
                scales += stroke(catmull(arc, 6), [(0, 0.5), (0.5, width * 0.04 * line), (1, 0.5)], INK,
                                 0.42 * fade, row * 9 + j)
            u += step_u
            row += 1
        inner += group(scales, "fine")
        # Gold glints along the back.
        for gu in (0.20, 0.50, 0.56, 0.78):
            inner += group(poly([q(a, b) for a, b in blob(gu, 0.55 * mirror, 0.025, 0.12, int(gu * 100), 0.3, 8)],
                                GOLD_LIGHT, 0.85), "fine")
    out += '<g clip-path="url(#%s)">%s</g>' % (clip, inner)
    # Contour: two brush strokes, heavy on the back, lighter on the belly.
    lw = width * 0.13 * line
    back = [q(u / 100, 1.02 * mirror) for u in range(0, 101, 4)]
    belly = [q(u / 100, -1.0 * mirror) for u in range(0, 101, 4)]
    nose_pts = [back[1], back[0]] + (nose if mirror < 0 else nose[::-1]) + [belly[0], belly[1]]
    con = stroke(back, [(0, lw * 0.9), (0.3, lw * 1.35), (0.75, lw * 0.6), (1, lw * 0.3)], INK, 1, seed, 0.14)
    con += stroke(belly, [(0, lw * 0.8), (0.3, lw * 0.6), (0.7, lw * 0.85), (1, lw * 0.3)], INK, 0.95, seed + 1, 0.14)
    con += stroke(catmull(nose_pts, 8), [(0, lw * 0.9), (0.5, lw), (1, lw * 0.8)], INK, 1, seed + 2)
    # Dorsal fin: a dry stroke along the middle of the back.
    mid = [q(u / 100, 0.02) for u in range(30, 74, 4)]
    con += dry(mid, width * 0.26, RED_DEEP, 0.9, seed + 8, 16,
               press=((0, 0.3), (0.25, 1), (1, 0.45)), ragged=0.3)
    con += stroke(mid, [(0, 1), (0.3, lw * 0.6), (1, 1)], INK, 0.85, seed + 9)
    # Gill covers.
    for side in (1, -1):
        gill = [q(0.14, side * 0.96), q(0.195, side * 0.62), q(0.205, side * 0.22)]
        con += stroke(catmull(gill, 12), [(0, lw * 0.8), (0.4, lw * 0.5), (1, 1)], INK, 0.9, seed + 3)
    out += group(con, "fine")
    # Face: two eyes seen from above, mouth and barbels.
    face = ""
    er = width * 0.13
    for side in (1, -1):
        ex, ey = q(0.085, side * 0.72)
        face += circle(ex, ey, er * 1.45, GOLD)
        face += circle(ex, ey, er * 1.45, "none", 1, 'stroke="%s" stroke-width="%s"' % (INK, f(er * 0.45)))
        face += circle(ex - tan0[0] * er * 0.2, ey - tan0[1] * er * 0.2, er * 0.95, INK)
        face += circle(ex - er * 0.35, ey - er * 0.35, er * 0.3, WHITE)
        r0 = interp(prof, 0)
        a = (pos0[0] + nor0[0] * side * r0 * 0.75, pos0[1] + nor0[1] * side * r0 * 0.75)
        b = (a[0] - tan0[0] * width * 0.55 + nor0[0] * side * width * 0.42,
             a[1] - tan0[1] * width * 0.55 + nor0[1] * side * width * 0.42)
        c = (a[0] - tan0[0] * width * 0.45 + nor0[0] * side * width * 1.02,
             a[1] - tan0[1] * width * 0.45 + nor0[1] * side * width * 1.02)
        face += stroke([a, b, c], [(0, width * 0.1 * line), (0.6, width * 0.06), (1, 1)], INK, 1, seed + 6)
    out += group(face, "fine")
    return out
