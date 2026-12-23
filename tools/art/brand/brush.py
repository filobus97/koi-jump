"""Small brush-painting toolkit used to build the brand artwork as SVG.

Shapes are drawn along smooth splines, with varying width, dry-brush bristles and
filters that roughen the edges like ink on paper.
"""
import math
import random

INK = "#1b1917"
PAPER = "#efe6d2"
WHITE = "#fbf6ea"
RED = "#c8322b"
RED_DEEP = "#8f1d1a"
VERMILION = "#e0462c"
GOLD = "#d9a441"
GOLD_LIGHT = "#f2d27a"
TEAL = "#2f8f8a"
TEAL_DEEP = "#1f5f66"
TEAL_LIGHT = "#8fc9c2"
INDIGO = "#1c2340"


def f(v):
    return "%.1f" % v


def catmull(points, samples=24, closed=False):
    """Smooth curve through the control points."""
    p = list(points)
    if closed:
        p = [p[-1]] + p + [p[0], p[1]]
    else:
        p = [p[0]] + p + [p[-1]]
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for s in range(samples):
            t = s / samples
            t2, t3 = t * t, t * t * t
            out.append(tuple(
                0.5 * (2 * p1[k] + (-p0[k] + p2[k]) * t
                       + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                       + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3)
                for k in (0, 1)))
    if not closed:
        out.append(tuple(points[-1]))
    return out


class Spine:
    """A sampled curve with arc length, so points can be given as (u, across)."""

    def __init__(self, control, samples=40):
        self.pts = catmull(control, samples)
        self.len = [0.0]
        for a, b in zip(self.pts, self.pts[1:]):
            self.len.append(self.len[-1] + math.dist(a, b))
        self.total = self.len[-1]

    def at(self, u):
        """Position, unit tangent and unit normal at u (0..1, may overshoot)."""
        d = u * self.total
        n = len(self.pts)
        lo, hi = 0, n - 2
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if self.len[mid] <= d:
                lo = mid
            else:
                hi = mid - 1
        a, b = self.pts[lo], self.pts[lo + 1]
        seg = math.dist(a, b) or 1e-6
        k = (d - self.len[lo]) / seg
        pos = (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)
        # Average the direction over a window so normals do not jitter.
        i0, i1 = max(0, lo - 6), min(n - 1, lo + 7)
        dx, dy = self.pts[i1][0] - self.pts[i0][0], self.pts[i1][1] - self.pts[i0][1]
        m = math.hypot(dx, dy) or 1e-6
        t = (dx / m, dy / m)
        return pos, t, (-t[1], t[0])

    def off(self, u, v):
        pos, _, nor = self.at(u)
        return (pos[0] + nor[0] * v, pos[1] + nor[1] * v)


def poly(points, fill, opacity=1.0, extra=""):
    d = "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in points) + "Z"
    return '<path d="%s" fill="%s" fill-opacity="%.3f" %s/>' % (d, fill, opacity, extra)


def path_d(points, closed=True):
    d = "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in points)
    return d + ("Z" if closed else "")


def interp(profile, t):
    """Piecewise linear value from [(t, v), ...]."""
    if t <= profile[0][0]:
        return profile[0][1]
    for (a, va), (b, vb) in zip(profile, profile[1:]):
        if t <= b:
            k = (t - a) / (b - a)
            k = k * k * (3 - 2 * k)
            return va + (vb - va) * k
    return profile[-1][1]


def ribbon(spine, profile, u0=0.0, u1=1.0, offset=0.0, steps=90, wobble=0.0, seed=1):
    """Closed polygon along the spine whose half width follows the profile."""
    rnd = random.Random(seed)
    left, right = [], []
    for i in range(steps + 1):
        t = i / steps
        u = u0 + (u1 - u0) * t
        w = interp(profile, t) * 0.5
        w1 = w * (1 + rnd.uniform(-wobble, wobble))
        w2 = w * (1 + rnd.uniform(-wobble, wobble))
        left.append(spine.off(u, offset + w1))
        right.append(spine.off(u, offset - w2))
    return left + right[::-1]


def stroke(control, profile, color, opacity=1.0, seed=1, wobble=0.05, extra=""):
    """A single loaded-brush stroke."""
    s = control if isinstance(control, Spine) else Spine(control)
    return poly(ribbon(s, profile, wobble=wobble, seed=seed), color, opacity, extra)


def dry(control, width, color, opacity=1.0, seed=1, bristles=34, start=0.0, end=1.0,
        press=((0, 0.75), (0.12, 1.0), (0.6, 0.85), (1, 0.5)), ragged=0.25, core=0.62):
    """Dry-brush stroke: a solid core plus separate bristle hairs that run out."""
    s = control if isinstance(control, Spine) else Spine(control)
    rnd = random.Random(seed)
    out = []
    prof = [(t, v * width * core) for t, v in press]
    out.append(poly(ribbon(s, prof, start, end - (end - start) * ragged * 0.55,
                           wobble=0.07, seed=seed), color, opacity))
    for i in range(bristles):
        v = (i / (bristles - 1) - 0.5) + rnd.uniform(-0.02, 0.02)
        edge = abs(v) * 2
        a = start + (end - start) * rnd.uniform(0, 0.02 + 0.08 * edge)
        b = end - (end - start) * rnd.uniform(0, ragged * (0.4 + edge))
        w = width / bristles * rnd.uniform(0.9, 2.2)
        pts_l, pts_r = [], []
        for j in range(61):
            t = j / 60
            u = a + (b - a) * t
            pr = interp(press, (u - start) / (end - start))
            off = v * width * pr
            ww = w * min(1.0, 0.35 + 4 * t, 0.15 + 2.2 * (1 - t)) * 0.5
            pts_l.append(s.off(u, off + ww))
            pts_r.append(s.off(u, off - ww))
        out.append(poly(pts_l + pts_r[::-1], color, opacity * rnd.uniform(0.75, 1.0)))
    return "".join(out)


def blob(cx, cy, rx, ry, seed, rough=0.18, points=14, rot=0.0):
    """Irregular closed shape (ink blot, colour patch, cloud puff)."""
    rnd = random.Random(seed)
    ctrl = []
    for i in range(points):
        a = math.tau * i / points
        r = 1 + rnd.uniform(-rough, rough)
        x, y = math.cos(a) * rx * r, math.sin(a) * ry * r
        ctrl.append((cx + x * math.cos(rot) - y * math.sin(rot),
                     cy + x * math.sin(rot) + y * math.cos(rot)))
    return catmull(ctrl, 8, closed=True)


def circle(x, y, r, fill, opacity=1.0, extra=""):
    return '<circle cx="%s" cy="%s" r="%s" fill="%s" fill-opacity="%.3f" %s/>' % (
        f(x), f(y), f(r), fill, opacity, extra)


def group(content, filt=None, opacity=None, extra=""):
    a = ""
    if filt:
        a += ' filter="url(#%s)"' % filt
    if opacity is not None:
        a += ' opacity="%.3f"' % opacity
    return "<g%s %s>%s</g>" % (a, extra, content)


def splatter(cx, cy, spread, count, color, seed, size=(2, 9), opacity=0.9):
    rnd = random.Random(seed)
    out = []
    for _ in range(count):
        a = rnd.uniform(0, math.tau)
        d = spread * math.sqrt(rnd.random())
        r = rnd.uniform(*size) * (1 - 0.6 * d / spread)
        out.append(poly(blob(cx + math.cos(a) * d, cy + math.sin(a) * d, r, r * rnd.uniform(0.7, 1.3),
                             rnd.randrange(9999), 0.25, 7), color, opacity))
    return "".join(out)


def filters(scale=1.0):
    """Shared SVG filters. Scale matches the size of the drawing."""
    def rough(name, freq, disp, seed, blur=0.0):
        b = '<feGaussianBlur stdDeviation="%.1f"/>' % (blur * scale) if blur else ""
        return ('<filter id="%s" x="-60%%" y="-60%%" width="220%%" height="220%%">'
                '<feTurbulence type="fractalNoise" baseFrequency="%.4f" numOctaves="3" seed="%d" result="n"/>'
                '<feDisplacementMap in="SourceGraphic" in2="n" scale="%.1f" xChannelSelector="R" yChannelSelector="G"/>'
                '%s</filter>') % (name, freq / scale, seed, disp * scale, b)

    def wash(name, freq, disp, blur, seed, low):
        # Watery wash: rough edge, soft, with blotchy density.
        return ('<filter id="%s" x="-60%%" y="-60%%" width="220%%" height="220%%">'
                '<feTurbulence type="fractalNoise" baseFrequency="%.4f" numOctaves="4" seed="%d" result="n"/>'
                '<feDisplacementMap in="SourceGraphic" in2="n" scale="%.1f" xChannelSelector="R" yChannelSelector="G"/>'
                '<feGaussianBlur stdDeviation="%.1f" result="s"/>'
                '<feTurbulence type="fractalNoise" baseFrequency="%.4f" numOctaves="4" seed="%d" result="m"/>'
                '<feColorMatrix in="m" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 %.2f %.2f" result="a"/>'
                '<feComposite in="s" in2="a" operator="in"/></filter>') % (
                    name, freq / scale, seed, disp * scale, blur * scale,
                    freq * 1.6 / scale, seed + 3, 2.4 * (1 - low), low - 0.75 * (1 - low))

    return (rough("edge", 0.035, 7, 4)
            + rough("ink", 0.09, 6, 9)
            + rough("fine", 0.06, 3.5, 2)
            + rough("torn", 0.02, 26, 7)
            + wash("wash", 0.012, 46, 3, 5, 0.55)
            + wash("soft", 0.008, 70, 14, 11, 0.6)
            + rough("cloud", 0.008, 80, 13, 9))


def document(w, h, body, scale=1.0, defs="", vb=None):
    vb = vb or (0, 0, w, h)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s %s %s %s">'
            "<defs>%s%s</defs>%s</svg>") % (w, h, f(vb[0]), f(vb[1]), f(vb[2]), f(vb[3]),
                                            filters(scale), defs, body)


def grain(x, y, w, h, opacity, seed=21, freq=0.8, color="0.1 0.08 0.06"):
    """Paper grain over a rectangle."""
    r, g, b = color.split()
    fid = "grain%d" % seed
    return ('<filter id="%s" x="0" y="0" width="100%%" height="100%%">'
            '<feTurbulence type="fractalNoise" baseFrequency="%.3f" numOctaves="2" seed="%d"/>'
            '<feColorMatrix type="matrix" values="0 0 0 0 %s  0 0 0 0 %s  0 0 0 0 %s  0 0 0 -2.6 1.5"/></filter>'
            '<rect x="%s" y="%s" width="%s" height="%s" filter="url(#%s)" opacity="%.3f"/>') % (
                fid, freq, seed, r, g, b, f(x), f(y), f(w), f(h), fid, opacity)
