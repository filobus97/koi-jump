"""Writes the SVG sources of the UI textures next to this file.

Run:  python3 tools/art/ui/generate.py
Then: node tools/render_art.js tools/art/ui assets/art/ui

The nine-patch textures use noise that repeats over the stretched middle part,
so their edges tile without seams (see scripts/ui/ui_theme.gd for the margins).
"""
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
PAPER, PAPER_DARK, INK, INK_SOFT = "#efe6d2", "#d9cdb2", "#23211f", "#4a4640"
RED, RED_DEEP, GOLD, GOLD_LIGHT = "#c8322b", "#8f1d1a", "#d9a441", "#f2d27a"
WHITE, TEAL, TEAL_DEEP, MIST = "#f7f1e6", "#2f8f8a", "#1f5f66", "#c9d6d2"


def save(name, w, h, body, defs=""):
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
           '<defs>%s</defs>%s</svg>\n') % (w, h, w, h, defs, body)
    with open(os.path.join(HERE, name + ".svg"), "w") as f:
        f.write(svg)


def noise(seed, period, amp, freqs=(1, 2, 3, 5, 8, 13, 21)):
    """A function that repeats every `period` pixels, in -amp..amp."""
    rng = random.Random(seed)
    waves = [(f, rng.uniform(0, 6.283), rng.uniform(0.6, 1.0) / f ** 0.6) for f in freqs]
    total = sum(a for _, _, a in waves) * 0.6

    def value(t):
        v = sum(a * math.sin(6.283185 * f * t / period + p) for f, p, a in waves)
        return max(-1.0, min(1.0, v / total)) * amp
    return value


def outline(w, h, margin, inset, amp, seed, step=3.0):
    """Points of a ragged rectangle, clockwise. Edges repeat over the middle."""
    lx, ly = w - 2 * margin, h - 2 * margin
    edges = [noise(seed + i, lx if i % 2 == 0 else ly, amp) for i in range(4)]
    corner = amp + 4
    pts = []

    def run(a, b):
        n = max(2, int(abs(b - a) / step))
        return [a + (b - a) * i / n for i in range(n)]

    for x in run(inset + corner, w - inset - corner):
        pts.append((x, inset + edges[0](x - margin)))
    pts.append((w - inset - corner * 0.3, inset + corner * 0.3))
    for y in run(inset + corner, h - inset - corner):
        pts.append((w - inset + edges[1](y - margin), y))
    pts.append((w - inset - corner * 0.3, h - inset - corner * 0.3))
    for x in run(w - inset - corner, inset + corner):
        pts.append((x, h - inset + edges[2](x - margin)))
    pts.append((inset + corner * 0.3, h - inset - corner * 0.3))
    for y in run(h - inset - corner, inset + corner):
        pts.append((inset + edges[3](y - margin), y))
    pts.append((inset + corner * 0.3, inset + corner * 0.3))
    return pts


def path(pts):
    return "M" + " L".join("%.1f %.1f" % p for p in pts) + "Z"


def stroke(w, h, margin, inset, width, color, seed, opacity=1.0, wobble=1.6):
    """A closed brush line whose width swells and thins."""
    outer = outline(w, h, margin, inset, wobble, seed)
    inner = outline(w, h, margin, inset + width, max(wobble, width * 0.42), seed + 50)
    # A thin dry-brush hair just inside the line.
    hair = outline(w, h, margin, inset + width * 1.3, wobble * 1.4, seed + 80)
    extra = '<path d="%s" fill="none" stroke="%s" stroke-width="0.9" stroke-opacity="%.2f" stroke-dasharray="21 9 5 13"/>' % (
        path(hair), color, opacity * 0.45)
    return '<path d="%s %s" fill="%s" fill-opacity="%.2f" fill-rule="evenodd"/>' % (
        path(outer), path(inner[::-1]), color, opacity) + extra


def grain(w, h, margin, seed, blobs=26, fibres=0, tone=PAPER_DARK, dark=INK_SOFT, strength=1.0):
    """Washes and paper fibres, copied sideways so the middle part tiles."""
    rng = random.Random(seed)
    lx, ly = w - 2 * margin, h - 2 * margin
    fibres = fibres or max(10, int(lx * ly / 2200))
    soft, fine = [], []
    for _ in range(blobs):
        x, y = rng.uniform(0, lx), rng.uniform(0, ly)
        rx, ry = rng.uniform(16, 60), rng.uniform(10, 36)
        op = rng.uniform(0.10, 0.24) * strength
        for dx in (-lx, 0, lx):
            for dy in (-ly, 0, ly):
                soft.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" fill-opacity="%.2f"/>'
                            % (margin + x + dx, margin + y + dy, rx, ry, tone, op))
    for _ in range(fibres):
        x, y = rng.uniform(0, lx), rng.uniform(0, ly)
        a, n = rng.uniform(0, 3.14), rng.uniform(3, 11)
        op = rng.uniform(0.04, 0.12) * strength
        for dx in (-lx, 0, lx):
            for dy in (-ly, 0, ly):
                px, py = margin + x + dx, margin + y + dy
                fine.append('<path d="M%.1f %.1f q%.1f %.1f %.1f %.1f" stroke="%s" stroke-opacity="%.2f" '
                            'stroke-width="0.9" fill="none"/>'
                            % (px, py, math.cos(a) * n / 2 + 1.5, math.sin(a) * n / 2 - 1.5,
                               math.cos(a) * n, math.sin(a) * n, dark, op))
    return '<g filter="url(#soft)">%s</g>%s' % ("".join(soft), "".join(fine))


def sheet(name, w, h, margin, inset, fill, seed, amp=3.0, extra="", shadow=0.34, lines=(), tone=PAPER_DARK,
          strength=1.0):
    """A piece of torn paper with a soft shadow and brush lines."""
    edge = path(outline(w, h, margin, inset, amp, seed))
    defs = ('<filter id="soft" x="-30%%" y="-30%%" width="160%%" height="160%%"><feGaussianBlur stdDeviation="7"/></filter>'
            '<filter id="drop" x="-20%%" y="-20%%" width="140%%" height="140%%"><feGaussianBlur stdDeviation="%.1f"/></filter>'
            '<clipPath id="cut"><path d="%s"/></clipPath>') % (inset * 0.45, edge)
    body = '<path d="%s" fill="#14120f" fill-opacity="%.2f" transform="translate(0 %.1f)" filter="url(#drop)"/>' % (
        edge, shadow, inset * 0.35)
    body += '<path d="%s" fill="%s"/>' % (edge, fill)
    body += '<g clip-path="url(#cut)">%s</g>' % grain(w, h, margin, seed + 7, tone=tone, strength=strength)
    # Torn fibres catch the light along the rim.
    body += '<path d="%s" fill="none" stroke="%s" stroke-width="2.2" stroke-opacity="0.75"/>' % (edge, WHITE)
    for dist, width, color, opacity in lines:
        body += stroke(w, h, margin, inset + dist, width, color, seed + int(dist) + 100, opacity)
    save(name, w, h, body + extra, defs)


# --- Panels ------------------------------------------------------------------
sheet("panel", 512, 512, 72, 18, PAPER, 3, amp=4.5,
      lines=((12, 5.5, INK, 0.92), (22, 1.6, INK, 0.45)))
sheet("plaque", 256, 160, 40, 10, PAPER, 11, amp=3.0, lines=((6, 3.2, INK, 0.85),))

# --- Brush ink button tags ---------------------------------------------------
BW, BH, BM = 384, 128, 56
sheet("button_normal", BW, BH, BM, 10, "#f3ecdb", 21, amp=2.0, shadow=0.4,
      lines=((3, 5.2, INK, 0.96), (13, 1.2, INK, 0.3)))
sheet("button_hover", BW, BH, BM, 10, "#e6dabd", 21, amp=2.0, shadow=0.45,
      lines=((3, 6.5, INK, 1.0), (13, 1.6, RED_DEEP, 0.7)))
sheet("button_pressed", BW, BH, BM, 10, RED_DEEP, 21, amp=2.0, shadow=0.25, tone="#5c100d", strength=0.55,
      lines=((3, 7.0, INK, 0.95), (13, 1.6, GOLD_LIGHT, 0.7)))
sheet("button_disabled", BW, BH, BM, 10, PAPER_DARK, 21, amp=2.0, shadow=0.15,
      lines=((3, 4.0, INK_SOFT, 0.55),))
# Focus ring: dark rim around a gold brush line, readable on paper and on space.
save("focus", BW, BH,
     stroke(BW, BH, BM, 1.0, 13.0, INK, 61, 1.0, 0.9)
     + stroke(BW, BH, BM, 4.0, 6.5, GOLD_LIGHT, 62, 1.0, 0.7))


# --- Brush strokes: slider and progress bar -----------------------------------
def bar(name, color, edge, opacity=1.0, w=192, h=28, margin=28, seed=71):
    top = noise(seed, w - 2 * margin, 1.6)
    low = noise(seed + 1, w - 2 * margin, 1.6)
    pts = [(x, 5 + top(x - margin)) for x in range(10, w - 9, 3)]
    pts += [(w - 3, h / 2)]
    pts += [(x, h - 5 + low(x - margin)) for x in range(w - 10, 9, -3)]
    pts += [(3, h / 2)]
    body = '<path d="%s" fill="%s" fill-opacity="%.2f" stroke="%s" stroke-width="2.6"/>' % (
        path(pts), color, opacity, edge)
    dry = noise(seed + 2, w - 2 * margin, 2.0)
    body += '<path d="M%s" fill="none" stroke="%s" stroke-opacity="0.45" stroke-width="1.6"/>' % (
        " L".join("%d %.1f" % (x, h * 0.42 + dry(x - margin)) for x in range(14, w - 12, 4)), WHITE)
    save(name, w, h, body)


bar("bar_bg", PAPER_DARK, INK)
bar("bar_fill", RED, INK)
bar("bar_gold", GOLD, INK)


# --- Small controls ----------------------------------------------------------
def blob(cx, cy, r, seed, amp=1.6, start=0.0, sweep=6.283, n=60):
    f = noise(seed, 6.283, amp, (2, 3, 5, 7))
    return [(cx + (r + f(a)) * math.cos(a), cy + (r + f(a)) * math.sin(a))
            for a in (start + sweep * i / n for i in range(n + 1))]


def enso(cx, cy, r, width, color, seed, opacity=1.0):
    """An open brush circle that thins towards its end."""
    outer, inner = [], []
    n = 70
    f = noise(seed, 6.283, 1.2, (2, 3, 5))
    for i in range(n + 1):
        t = i / n
        a = -1.9 + 6.0 * t
        half = width * (0.15 + 0.85 * math.sin(math.pi * min(1.0, t * 0.8 + 0.1)) ** 0.7) / 2
        outer.append((cx + (r + f(a) + half) * math.cos(a), cy + (r + f(a) + half) * math.sin(a)))
        inner.append((cx + (r + f(a) - half) * math.cos(a), cy + (r + f(a) - half) * math.sin(a)))
    return '<path d="%s" fill="%s" fill-opacity="%.2f"/>' % (path(outer + inner[::-1]), color, opacity)


for name, ring in (("grabber", INK), ("grabber_focus", INK)):
    body = '<path d="%s" fill="%s"/>' % (path(blob(36, 36, 30, 5)), PAPER)
    body += enso(36, 36, 27, 9, ring, 6)
    body += '<path d="%s" fill="%s"/>' % (path(blob(36, 36, 13, 8)), RED_DEEP)
    if name == "grabber_focus":
        body += '<circle cx="36" cy="36" r="33" fill="none" stroke="%s" stroke-width="5"/>' % GOLD
    save(name, 72, 72, body)

TICK = '<path d="M13 31 C19 33 23 39 26 45 C32 30 41 18 54 9 C43 16 33 25 27 34 C24 30 19 28 13 31Z" fill="%s" stroke="%s" stroke-width="2.5" stroke-linejoin="round"/>'
for name, on, radio in (("check_off", False, False), ("check_on", True, False),
                        ("radio_off", False, True), ("radio_on", True, True)):
    if radio:
        body = '<path d="%s" fill="%s"/>' % (path(blob(28, 28, 22, 9)), PAPER) + enso(28, 28, 21, 7, INK, 10)
        if on:
            body += '<path d="%s" fill="%s"/>' % (path(blob(28, 28, 11, 12)), RED_DEEP)
    else:
        body = '<path d="%s" fill="%s"/>' % (path(outline(56, 56, 18, 6, 1.2, 13)), PAPER)
        body += stroke(56, 56, 18, 5, 5.0, INK, 14, 1.0, 1.0)
        if on:
            body += TICK % (RED_DEEP, RED_DEEP)
    save(name, 56, 56, body)

for name, on in (("switch_off", False), ("switch_on", True)):
    edge = path(outline(112, 56, 20, 6, 1.2, 15))
    body = '<path d="%s" fill="%s"/>' % (edge, RED_DEEP if on else PAPER_DARK)
    body += stroke(112, 56, 20, 4, 4.5, INK, 16, 1.0, 1.0)
    x = 80 if on else 32
    body += '<path d="%s" fill="%s" stroke="%s" stroke-width="4"/>' % (path(blob(x, 28, 18, 17)), WHITE, INK)
    if on:  # A tick as well as a colour change.
        body += '<path d="M22 29 l8 9 l15 -19" fill="none" stroke="%s" stroke-width="6" stroke-linecap="round"/>' % WHITE
    else:
        body += '<path d="M76 28 l18 0" fill="none" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % INK
    save(name, 112, 56, body)

# --- Icons --------------------------------------------------------------------
save("icon_pause", 56, 56,
     '<path d="M13 8 C20 5 24 7 23 12 C21 24 22 36 23 47 C21 52 16 52 13 48 C14 35 13 20 13 8Z" fill="%s"/>'
     '<path d="M34 9 C39 5 45 6 44 11 C42 24 43 36 44 45 C43 51 37 53 34 49 C35 36 33 21 34 9Z" fill="%s"/>'
     % (INK, INK))
for name, flip in (("arrow_up", False), ("arrow_down", True)):
    shape = ('<path d="M6 40 C16 30 24 18 31 10 C34 8 36 10 38 13 C45 23 51 32 59 39 C54 44 50 42 46 38 '
             'C41 32 37 28 33 23 C27 31 21 39 15 44 C11 46 7 44 6 40Z" fill="%s"/>') % INK
    if flip:
        shape = '<g transform="translate(0 56) scale(1 -1)">%s</g>' % shape
    save(name, 64, 56, shape)


def fish_scale(cx, cy, r):
    d = "M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f Z" % (
        cx - r, cy - r * 0.3, cx - r, cy + r * 0.6, cx - r * 0.4, cy + r, cx, cy + r,
        cx + r * 0.4, cy + r, cx + r, cy + r * 0.6, cx + r, cy - r * 0.3)
    d = d[:-1] + "C%.1f %.1f %.1f %.1f %.1f %.1f Z" % (
        cx + r * 0.55, cy - r * 1.15, cx - r * 0.55, cy - r * 1.15, cx - r, cy - r * 0.3)
    return ('<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f"/>' % (d, GOLD, INK, r * 0.16)
            + '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>'
            % (cx - r * 0.55, cy - r * 0.1, cx - r * 0.2, cy + r * 0.55, cx + r * 0.3, cy + r * 0.62,
               GOLD_LIGHT, r * 0.22))


save("icon_scale", 48, 48, fish_scale(24, 25, 19))


# --- Medals and emblems -------------------------------------------------------
def medal(name, disc, rim, ribbon, ribbon2, seed):
    body = ('<path d="M30 70 C28 90 22 108 16 122 L32 116 L40 128 C45 110 52 96 56 82Z" fill="%s" stroke="%s" stroke-width="3"/>'
            '<path d="M82 70 C84 90 90 108 96 122 L80 116 L72 128 C67 110 60 96 56 82Z" fill="%s" stroke="%s" stroke-width="3"/>'
            % (ribbon, INK, ribbon2, INK))
    body += '<path d="%s" fill="%s"/>' % (path(blob(56, 54, 50, seed, 2.2)), disc)
    body += '<ellipse cx="44" cy="40" rx="22" ry="16" fill="%s" fill-opacity="0.35" filter="url(#b)"/>' % WHITE
    body += enso(56, 54, 45, 10, rim, seed + 1)
    body += '<path d="%s" fill="%s" fill-opacity="0.93"/>' % (path(blob(56, 54, 34, seed + 2, 1.2)), PAPER)
    save(name, 112, 128, body,
         '<filter id="b" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter>')


medal("medal", GOLD, INK, RED, RED_DEEP, 31)
medal("medal_locked", "#a9a597", INK_SOFT, "#8d897e", "#77736a", 31)


def brush(d, color=INK, width=5.0):
    return ('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"/>'
            % (d, color, width))


def fill(d, color, width=3.0):
    return '<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % (d, color, INK, width)


STAR = "M32 6 L39 24 L58 25 L43 37 L49 56 L32 45 L15 56 L21 37 L6 25 L25 24Z"
EMBLEMS = {
    "fish": fill("M32 4 C43 8 46 20 42 32 C40 40 36 44 34 46 C40 50 46 54 46 62 C40 58 36 58 32 55 C28 58 24 58 18 62 C18 54 24 50 30 46 C28 44 24 40 22 32 C18 20 21 8 32 4Z", WHITE)
    + fill("M22 26 C12 28 9 34 9 40 C16 38 21 35 24 33Z", WHITE, 2.5) + fill("M42 26 C52 28 55 34 55 40 C48 38 43 35 40 33Z", WHITE, 2.5)
    + '<path d="M28 14 C38 12 42 20 36 26 C30 30 24 22 28 14Z M29 33 C36 31 39 36 34 41 C30 42 27 37 29 33Z" fill="%s"/>' % RED
    + '<circle cx="25" cy="13" r="2.6" fill="%s"/><circle cx="39" cy="13" r="2.6" fill="%s"/>' % (INK, INK),
    "dragon": fill("M10 50 C14 36 26 42 30 32 C34 22 24 18 30 10 C40 4 56 10 56 22 C50 20 46 22 46 26 C52 28 54 34 50 36 C42 34 40 40 38 48 C32 60 18 58 10 50Z", RED)
    + brush("M32 10 C28 4 22 4 18 7 M50 12 C54 6 58 7 60 10 M54 24 C62 28 58 36 62 40", INK, 3.0)
    + '<circle cx="44" cy="17" r="3" fill="%s"/>' % GOLD_LIGHT,
    "scale": fish_scale(32, 34, 25),
    "lotus": fill("M32 10 C40 20 40 34 32 46 C24 34 24 20 32 10Z", "#e9a0a8")
    + fill("M10 24 C24 24 32 34 32 46 C18 46 10 38 10 24Z", "#e9a0a8")
    + fill("M54 24 C40 24 32 34 32 46 C46 46 54 38 54 24Z", "#e9a0a8") + brush("M10 54 C24 58 40 58 54 54", TEAL, 5),
    "charm": brush("M8 24 C22 24 34 24 42 22 C52 18 48 6 39 11") + brush("M8 36 C24 36 40 34 50 36 C62 40 56 56 45 48", TEAL_DEEP)
    + brush("M14 48 C22 48 28 48 32 50"),
    "drop": fill("M32 6 C40 20 52 30 50 42 C48 62 16 62 14 42 C12 30 24 20 32 6Z", TEAL) + brush("M23 40 C23 46 27 50 31 51", WHITE, 4),
    "rock": fill("M8 52 C10 34 18 22 28 24 C32 10 48 16 50 30 C58 34 60 44 58 52Z", "#8a8f8d") + brush("M28 26 L33 36 L27 44 L33 52", INK, 3),
    "mountain": fill("M4 54 C16 42 22 24 32 10 C40 24 50 40 60 54Z", "#6b6f6e") + fill("M25 22 C28 17 30 13 32 10 C35 15 37 19 40 23 L35 21 L32 27 L29 21Z", WHITE, 2),
    "cloud": fill("M12 46 C2 44 6 28 18 31 C18 16 40 12 43 28 C56 24 64 44 50 46Z", WHITE) + brush("M16 56 C26 54 38 56 48 54", TEAL_DEEP, 4),
    "star": fill(STAR, GOLD),
    "planet": fill("M32 14 C46 14 52 24 50 34 C48 46 38 52 28 50 C16 46 12 34 16 26 C20 18 24 14 32 14Z", RED)
    + brush("M6 42 C14 50 50 30 58 18", GOLD, 5) + brush("M6 42 C4 36 12 30 17 28", GOLD, 5),
    "trophy": fill("M18 10 L46 10 C46 28 42 38 32 40 C22 38 18 28 18 10Z", GOLD) + brush("M18 15 C6 14 8 30 22 30 M46 15 C58 14 56 30 42 30", INK, 4)
    + brush("M32 40 L32 50 M20 55 L44 55", INK, 6),
    "loop": brush("M10 26 C24 14 42 14 52 24 M52 24 L52 12 M52 24 L40 25") + brush("M54 40 C40 52 22 52 12 42 M12 42 L12 54 M12 42 L24 41", RED_DEEP),
    "ripple": brush("M6 36 C8 20 24 16 34 17 C50 19 60 28 58 38 C54 52 30 56 16 50 C9 47 6 42 6 36", TEAL_DEEP, 4)
    + brush("M19 36 C21 28 32 27 38 28 C47 30 48 38 43 41 C36 46 23 45 19 36", TEAL, 4) + '<ellipse cx="32" cy="35" rx="6" ry="4" fill="%s"/>' % RED_DEEP,
    "secret": brush("M21 22 C21 8 45 8 44 22 C44 32 32 30 32 42", INK, 7) + '<circle cx="32" cy="54" r="5" fill="%s"/>' % INK,
}
for key, art in EMBLEMS.items():
    save("emblem_" + key, 64, 64, art)
