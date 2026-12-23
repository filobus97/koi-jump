"""The main menu painting, split into layers so it can move and fit any screen.

    python3 tools/art/brand/make_scene.py
    node tools/render_art.js tools/art/brand/menu assets/art/brand --webp

All layers are drawn in game units (720 wide) and rendered 1.5 times larger.
"""
import math
import os
import random

import brush as b
import koi

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "menu")
RES = 1.5
FLAME = ((0, 1.0), (0.4, 0.8), (1, 0.15))


def write(name, w, h, body, defs="", res=RES):
    with open(os.path.join(OUT, name + ".svg"), "w") as out:
        out.write(b.document(int(w * res), int(h * res), body, defs=defs, vb=(0, 0, w, h)))


def lin(gid, stops, x2=0, y2=1):
    inner = "".join('<stop offset="%.2f" stop-color="%s" stop-opacity="%.2f"/>' % s for s in stops)
    return '<linearGradient id="%s" x1="0" y1="0" x2="%s" y2="%s">%s</linearGradient>' % (gid, x2, y2, inner)


def ridge(pts, floor, color, opacity, seed):
    crest = b.catmull(pts, 14)
    rnd = random.Random(seed)
    jag = [(x, y + rnd.uniform(-5, 5)) for x, y in crest]
    out = b.group(b.poly(jag + [(pts[-1][0], floor), (pts[0][0], floor)], color, opacity), "torn")
    out += b.group(b.poly(jag + [(x, y + 40) for x, y in jag[::-1]], color, opacity * 0.6), "wash")
    out += b.group(b.dry(pts, 9, "#2c3550", opacity * 0.7, seed, 7, ragged=0.3, core=0.4), "fine")
    return out


def sky(name="sky", w=720, h=1280, sun=(392, 590, 214), horizon=0.0):
    """Opaque backdrop. `horizon` moves the mountains; the wide one is for landscape."""
    sx, sy, sr = sun
    mid = sy / h
    defs = lin("sky", [(0, "#27355f", 1), (mid * 0.48, "#54719a", 1), (mid * 0.91, "#c7b9a4", 1),
                       (mid * 1.2, "#f3dcb4", 1), (0.78, "#cfdcd2", 1), (1, "#7fb0ae", 1)])
    body = '<rect width="%d" height="%d" fill="url(#sky)"/>' % (w, h)
    rnd = random.Random(2)
    body += "".join(b.circle(rnd.uniform(0, w), rnd.uniform(0, sy - sr - 70), rnd.uniform(0.8, 2.4), "#fdf3d8",
                             rnd.uniform(0.3, 0.9)) for _ in range(70))
    # Great vermilion sun behind the leaping koi.
    body += b.group(b.circle(sx, sy, sr * 1.17, "#f08a52", 0.55), "soft")
    body += b.group(b.circle(sx, sy, sr, "#e2533a", 0.92), "edge")
    ring = [(sx + (sr + 4) * math.cos(math.radians(d)), sy + (sr + 4) * math.sin(math.radians(d)))
            for d in range(140, 450, 14)]
    body += b.group(b.dry(ring, 30, "#c8322b", 0.75, 6, 16, ragged=0.35, core=0.3), "fine")
    # Cloud bands, placed around the sun.
    for dx, dy, rx, ry, col, a, s in ((-0.38, -420, 260, 44, "#8fa3c0", 0.55, 1), (0.3, -290, 240, 52, "#e8dcc6", 0.75, 2),
                                      (-0.42, -160, 230, 40, "#f6ead0", 0.85, 3), (0.34, 70, 210, 30, "#f6ead0", 0.8, 4),
                                      (-0.22, 110, 260, 26, "#fbf2dc", 0.6, 5)):
        body += b.group(b.poly(b.blob(w * (0.5 + dx), sy + dy, rx, ry, s, 0.3, 16), col, a), "cloud")
    if w > h:
        body += b.group(b.poly(b.blob(w * 0.82, sy - 230, 300, 46, 21, 0.3, 16), "#f6ead0", 0.7), "cloud")
    k = w / 720.0

    def at(pts):
        return [(x * k, y + horizon) for x, y in pts]

    body += ridge(at([(-30, 800), (90, 690), (160, 760), (270, 720), (400, 830), (520, 740), (610, 650),
                      (750, 760)]), h + 50, "#7d93a6", 0.62, 4)
    body += b.group(b.poly(b.blob(w / 2, 900 + horizon, w * 0.72, 70, 9, 0.2, 18), "#eadfc4", 0.9), "cloud")
    body += ridge(at([(-30, 900), (80, 850), (190, 960), (330, 990), (470, 930), (580, 830), (750, 900)]),
                  h + 50, "#4f7580", 0.7, 7)
    body += b.group(b.poly(b.blob(w * 0.46, 1060 + horizon, w * 0.78, 80, 12, 0.2, 18), "#cfe0d6", 0.8), "cloud")
    body += b.grain(0, 0, w, h, 0.22)
    write(name, w, h, body, defs)


def sky_wide():
    sky("sky_wide", 1280, 800, (360, 410, 200), -190)


def dragon_head():
    """Profile facing +x, about 260 wide, origin between the eyes and the neck."""
    ink, skin, dark, gold = "#1d2b4a", "#e6e0c8", "#47698c", "#d9a441"
    out = ""
    # Mane.
    for pts, width in (([(-48, -30), (-100, -52), (-140, -30), (-190, -58)], 34),
                       ([(-58, -4), (-112, -4), (-150, 30), (-204, 16)], 36),
                       ([(-46, 22), (-92, 50), (-128, 46), (-168, 86)], 30),
                       ([(-10, 40), (-40, 74), (-78, 78), (-96, 112)], 22)):
        out += b.dry(pts, width, dark, 1.0, width, 14, press=FLAME, ragged=0.35, core=0.7)
    # Antlers.
    for pts, width in (([(-18, -42), (-50, -92), (-108, -108), (-152, -148)], 19),
                       ([(-70, -100), (-80, -136), (-70, -160)], 11),
                       ([(-112, -110), (-146, -104), (-170, -114)], 10)):
        out += b.stroke(pts, [(0, width + 9), (1, 5)], ink, 1.0, width)
        out += b.stroke(pts, [(0, width), (1, 1)], gold, 1.0, width + 1)
    upper = [(-66, -14), (-40, -44), (-6, -58), (18, -40), (56, -34), (88, -52), (116, -40), (122, -18),
             (104, -8), (62, -6), (22, -2), (0, 6), (-34, 34), (-70, 18)]
    lower = [(-52, 14), (-8, 14), (30, 26), (68, 36), (96, 30), (92, 46), (60, 54), (22, 52), (-22, 52),
             (-58, 34)]
    out += b.poly([(0, 6), (100, -10), (96, 34), (30, 28)], "#a1302a")
    out += b.stroke([(6, 16), (48, 14), (80, 4), (108, 14)], [(0, 14), (1, 2)], "#c8322b", 1.0, 2)
    for shape in (upper, lower):
        c = b.catmull(shape, 10, closed=True)
        out += b.poly(c, skin, 1.0, 'stroke="%s" stroke-width="7" stroke-linejoin="round"' % ink)
    out += b.poly(b.catmull([(-40, -34), (-8, -52), (24, -34), (68, -26), (100, -40), (114, -26), (60, -16),
                             (0, -12)], 8, closed=True), dark, 0.55)
    for tx, ty, d, s in ((100, -8, 22, 7), (74, -6, 13, 5), (48, -4, 11, 5), (86, 33, -18, 6), (58, 33, -11, 5)):
        out += b.poly([(tx - s, ty), (tx + s, ty), (tx + 1, ty + d)], "#fffaf0", 1.0,
                      'stroke="%s" stroke-width="2"' % ink)
    # Whiskers, brow and eye.
    for pts, width in (([(108, -36), (156, -60), (188, -20), (176, 40), (206, 82), (248, 84)], 10),
                       ([(90, -44), (104, -104), (66, -140), (10, -140), (-20, -176)], 9)):
        out += b.stroke(pts, [(0, width + 3), (0.6, width * 0.7), (1, 1)], ink, 1.0, width)
    for pts in ([(40, 50), (34, 84), (8, 96)], [(16, 52), (2, 80), (-26, 86)]):
        out += b.stroke(pts, [(0, 13), (1, 1)], dark, 1.0, 5)
    out += b.circle(6, -30, 15, gold) + b.circle(9, -30, 8, ink) + b.circle(5, -34, 3, "#fffaf0")
    out += b.stroke([(-24, -40), (-2, -54), (30, -44), (44, -30)], [(0, 3), (0.45, 13), (1, 2)], ink, 1.0, 9)
    out += b.circle(102, -38, 5, ink)
    return out


def dragon():
    """A long serpentine dragon winding through cloud, head low on the left."""
    ink, skin, dark, gold = "#1d2b4a", "#cfd6d2", "#47698c", "#d9a441"
    spine = b.Spine([(214, 250), (300, 190), (400, 120), (520, 110), (590, 200), (540, 300), (560, 390),
                     (660, 400), (712, 330), (690, 262), (734, 214)])
    prof = [(0, 78), (0.1, 88), (0.5, 76), (0.8, 46), (1, 8)]
    out = ""
    for i in range(30):
        u = 0.05 + i * 0.031
        half = b.interp(prof, u) * 0.5
        out += b.stroke([spine.off(u, -half * 0.7), spine.off(u + 0.012, -half - 16),
                         spine.off(u + 0.045, -half - 26)], [(0, 24), (1, 1)], dark, 1.0, i)
    out += b.poly(b.ribbon(spine, prof, steps=120), skin, 1.0, 'stroke="%s" stroke-width="7"' % ink)
    out += b.group(b.poly(b.ribbon(spine, [(t, v * 0.42) for t, v in prof], offset=16, steps=100), gold, 0.75), "fine")
    for i in range(38):
        u = 0.04 + i * 0.024
        half = b.interp(prof, u) * 0.5
        for v in (-0.55, -0.02):
            uu = u + (0.012 if v > -0.3 else 0)
            arc = [spine.off(uu, half * (v + 0.3)), spine.off(uu + 0.018, half * v), spine.off(uu, half * (v - 0.3))]
            out += b.stroke(b.catmull(arc, 8), [(0, 1), (0.5, max(2.0, half * 0.14)), (1, 1)], ink, 0.75, i)
    for i in range(20):
        u = 0.07 + i * 0.043
        half = b.interp(prof, u) * 0.5
        out += b.stroke([spine.off(u, half * 0.5), spine.off(u, half * 0.95)], [(0, 3), (1, 5)], ink, 0.5, i)
    # Claws.
    for u, side, reach in ((0.2, 1, 72), (0.52, 1, 58), (0.34, -1, 54)):
        half = b.interp(prof, u) * 0.5
        a = spine.off(u, side * half * 0.7)
        elbow = spine.off(u + 0.05, side * (half + reach * 0.6))
        paw = spine.off(u - 0.01, side * (half + reach))
        out += b.stroke([a, elbow, paw], [(0, 34), (0.6, 18), (1, 13)], ink, 1.0, int(u * 100))
        out += b.stroke([a, elbow, paw], [(0, 24), (0.6, 10), (1, 7)], skin, 1.0, int(u * 101))
        for k in (-1, 0, 1):
            tip = (paw[0] - 26 + 4 * abs(k), paw[1] + 22 * k + 10)
            out += b.stroke([paw, ((paw[0] + tip[0]) / 2, (paw[1] + tip[1]) / 2 - 8), tip], [(0, 10), (1, 1)], ink, 1.0, k + 3)
    # Tail tuft.
    tail = spine.off(1.0, 0)
    for dx, dy in ((34, -44), (50, -18), (6, -56)):
        out += b.stroke([tail, (tail[0] + dx * 0.4, tail[1] + dy * 0.7), (tail[0] + dx, tail[1] + dy)],
                        [(0, 18), (0.4, 14), (1, 1)], dark, 1.0, abs(dx))
    head = '<g transform="translate(200 262) rotate(-24) scale(-0.95 0.95)">%s</g>' % dragon_head()
    body = b.group(out + head, "fine")
    # Clouds wrap round the body.
    for cx, cy, rx, ry, s in ((420, 222, 150, 30, 3), (650, 130, 110, 30, 5), (690, 440, 130, 34, 8),
                              (410, 350, 130, 26, 11)):
        body += b.group(b.poly(b.blob(cx, cy, rx, ry, s, 0.3, 14), "#f4ead2", 0.82), "cloud")
        curl = [(cx + rx * 0.5 * math.cos(t / 3.0) * (1 - t / 24), cy + ry * 0.7 * math.sin(t / 3.0) * (1 - t / 24))
                for t in range(19)]
        body += b.group(b.stroke(curl, [(0, 1), (0.3, 7), (1, 1)], "#5a7690", 0.75, s), "fine")
    write("dragon", 800, 480, body)


def pine(x, y, size, seed, lean):
    out = b.stroke([(x, y), (x + lean * size * 0.2, y - size * 0.5), (x + lean * size * 0.55, y - size)],
                   [(0, size * 0.13), (1, size * 0.03)], "#2a1f1a", 1.0, seed)
    rnd = random.Random(seed)
    for i, t in enumerate((1.0, 0.76, 0.55)):
        cx = x + lean * size * (0.55 if t == 1.0 else 0.3 * t) + (0 if t == 1.0 else (-1) ** i * size * 0.3)
        cy = y - size * t
        out += b.poly(b.blob(cx, cy, size * 0.42, size * 0.13, seed + i, 0.3, 12), "#1f4a44", 0.95)
        for k in range(16):
            px = cx + rnd.uniform(-0.4, 0.4) * size
            out += b.stroke([(px, cy + 4), (px + rnd.uniform(-7, 7), cy - rnd.uniform(6, 18))],
                            [(0, 3), (1, 0.5)], "#12302c", 0.9, k)
    return out


def cliff(side, seed):
    """One rock wall; side -1 is left, 1 is right."""
    def m(x):
        return x if side < 0 else 720 - x
    if side < 0:
        edge = [(-10, 190), (60, 176), (128, 214), (140, 300), (190, 350), (176, 470), (214, 560),
                (196, 660), (232, 760), (226, 860)]
    else:
        edge = [(-10, 100), (48, 92), (116, 140), (112, 240), (164, 300), (156, 410), (200, 500),
                (188, 610), (240, 730), (250, 860)]
    pts = [(m(x), y) for x, y in edge]
    shape = b.catmull(pts, 10) + [(m(-10), 860)]
    out = b.group(b.poly(shape, "url(#rock)"), "torn")
    rnd = random.Random(seed)
    inner = ""
    for i in range(70):
        y = rnd.uniform(edge[0][1] + 20, 850)
        xmax = b.interp([(p[1], p[0]) for p in edge], y)
        x = rnd.uniform(-10, max(0, xmax - 16))
        length = rnd.uniform(30, 120)
        col = "#10181f" if i % 3 else "#8ea7a4"
        inner += b.dry([(m(x), y), (m(x + rnd.uniform(-10, 10)), y + length * 0.5), (m(x + rnd.uniform(-14, 14)), y + length)],
                       rnd.uniform(7, 24), col, rnd.uniform(0.2, 0.55), seed + i, 6, ragged=0.4, core=0.35)
    out += b.group(inner, "edge")
    for i in range(1, len(pts) - 2, 2):
        out += b.group(b.dry(pts[i - 1:i + 3], 15, b.INK, 0.8, seed + i, 9, ragged=0.4, core=0.45), "fine")
    moss = ""
    for i in range(60):
        k = rnd.randrange(len(pts) - 1)
        t = rnd.random()
        x = pts[k][0] + (pts[k + 1][0] - pts[k][0]) * t + side * rnd.uniform(0, 26)
        y = pts[k][1] + (pts[k + 1][1] - pts[k][1]) * t + rnd.uniform(-6, 10)
        moss += b.poly(b.blob(x, y, rnd.uniform(3, 10), rnd.uniform(2, 6), i, 0.3, 7),
                       "#5f9a6a" if i % 3 else "#1f4a44", 0.9)
    out += b.group(moss, "fine")
    return out


def falls():
    w, h = 720, 840
    defs = lin("rock", [(0, "#48666a", 1), (0.5, "#2c4450", 1), (1, "#17242f", 1)])
    defs += lin("water", [(0, "#f4f1e2", 0.0), (0.12, "#e6efe6", 0.9), (0.55, "#8fc9c2", 0.95), (1, "#2f8f8a", 1)])
    defs += lin("pool", [(0, "#8fc9c2", 0.0), (0.12, "#4aa09a", 0.95), (0.5, "#1f5f66", 1), (1, "#112f3d", 1)])
    # Ragged, washed-out sides, so the cliffs melt into the sky on wide screens.
    side = random.Random(17)
    edge = [(34 + side.uniform(-20, 40) + (40 if i < 2 else 0), i * 76.0) for i in range(12)]
    right = [(720 - 34 - side.uniform(-20, 40) - (40 if i < 2 else 0), i * 76.0) for i in range(12)]
    shape = b.catmull(edge, 8) + b.catmull(right, 8)[::-1]
    defs += '<mask id="fade">%s</mask>' % b.group(b.poly(shape, "#fff"), "cloud")
    rnd = random.Random(31)
    # The fall pours from the clouds between the cliffs.
    water = b.group(b.poly([(196, 150), (330, 122), (470, 140), (522, 300), (540, 520), (590, 760),
                            (130, 760), (172, 520), (178, 320)], "url(#water)"), "torn")
    streaks = ""
    for i in range(80):
        x = rnd.uniform(196, 500)
        y = rnd.uniform(150, 640)
        length = rnd.uniform(70, 230)
        drift = (x - 350) * 0.12
        col = ["#ffffff", "#fbf6ea", "#2f8f8a", "#1f5f66"][i % 4]
        streaks += b.dry([(x, y), (x + drift * 0.5, y + length * 0.5), (x + drift, y + length)],
                         rnd.uniform(5, 18), col, rnd.uniform(0.35, 0.85), i, 5, ragged=0.45, core=0.3,
                         press=((0, 0.2), (0.4, 1), (1, 0.6)))
    water += b.group(streaks, "fine")
    pool = b.group(b.poly([(-10, 700), (180, 676), (360, 694), (540, 672), (730, 696), (730, 850), (-10, 850)],
                          "url(#pool)"), "torn")
    ripples = ""
    for i in range(46):
        x, y = rnd.uniform(0, 640), rnd.uniform(724, 830)
        ln = rnd.uniform(40, 130)
        ripples += b.stroke([(x, y), (x + ln * 0.5, y - rnd.uniform(3, 9)), (x + ln, y)],
                            [(0, 1), (0.5, rnd.uniform(3, 6)), (1, 1)], "#d7ece4", rnd.uniform(0.2, 0.6), i)
    pool += b.group(ripples, "fine")
    foam = ""
    for i in range(34):
        x = rnd.gauss(355, 110)
        y = rnd.uniform(668, 724)
        foam += b.poly(b.blob(x, y, rnd.uniform(20, 56), rnd.uniform(12, 28), i, 0.3, 11), "#fbf6ea", 0.82)
    pool += b.group(foam, "torn")
    # Curling woodblock wave crests in the foam.
    curls = ""
    for x, y, r, s in ((188, 706, 44, 1), (262, 720, 30, -1), (466, 718, 34, 1), (540, 700, 48, -1)):
        spiral = [(x + s * r * (1 - t / 30) * math.cos(math.pi - t / 3.4), y - r * (1 - t / 30) * math.sin(math.pi - t / 3.4))
                  for t in range(24)]
        curls += b.stroke(spiral, [(0, 9), (0.25, 12), (1, 1)], "#1f5f66", 1.0, r)
    pool += b.group(curls, "fine")
    pool += b.splatter(355, 660, 210, 70, "#fbf6ea", 12, (2, 8))
    walls = cliff(-1, 5) + cliff(1, 9)
    trees = b.group(pine(52, 196, 116, 3, 1) + pine(116, 226, 66, 4, 1.4) + pine(674, 116, 100, 6, -1)
                    + pine(606, 156, 58, 7, -1.4) + pine(128, 350, 54, 8, 1.3) + pine(590, 410, 60, 9, -1.2), "fine")
    body = '<g mask="url(#fade)">%s</g>' % (water + walls + trees + pool + b.grain(0, 680, w, 160, 0.14, 33))
    write("falls", w, h, body, defs)


def koi_hero():
    w, h = 660, 780
    body = ""
    # Water thrown up by the leap.
    for pts, width, col, seed in (([(70, 650), (130, 540), (250, 492), (330, 530)], 46, "#2f8f8a", 1),
                                  ([(540, 640), (520, 520), (440, 470), (392, 508)], 38, "#1f5f66", 2),
                                  ([(150, 660), (200, 580), (300, 556), (420, 590)], 40, "#8fc9c2", 3),
                                  ([(90, 630), (160, 548), (250, 516)], 20, "#fbf6ea", 4),
                                  ([(520, 610), (486, 526), (428, 500)], 18, "#fbf6ea", 5)):
        body += b.group(b.dry(pts, width, col, 0.92, seed, 20, ragged=0.45, core=0.45,
                              press=((0, 0.3), (0.4, 1), (1, 0.3))), "edge")
    body += b.splatter(300, 540, 170, 55, "#fbf6ea", 14, (3, 11))
    body += b.splatter(330, 520, 200, 26, "#2f8f8a", 15, (3, 9))
    spine = [(428, 126), (332, 150), (248, 238), (232, 342), (270, 424), (338, 468)]
    body += koi.paint(spine, 66, uid="h", tail=0.45, curl=0.17, seed=3, line=1.05, halo="#fbf0d4", mirror=-1)
    body += b.splatter(470, 200, 70, 10, "#fbf6ea", 16, (3, 8))
    write("koi_hero", w, h, '<g transform="translate(20 10)">%s</g>' % body)


def mist():
    body = ""
    rnd = random.Random(4)
    for i in range(9):
        body += b.poly(b.blob(120 + i * 70 + rnd.uniform(-20, 20), 90 + rnd.uniform(-22, 22), rnd.uniform(70, 110),
                              rnd.uniform(18, 34), i, 0.3, 12), "#fbf4e0", 0.5)
    write("mist", 800, 180, b.group(body, "cloud"), res=0.75)


def water_streaks():
    """Thin light threads, repeating top to bottom, that scroll over the fall."""
    rnd = random.Random(6)
    body = ""
    for i in range(46):
        x = rnd.uniform(10, 246)
        y = rnd.uniform(0, 512)
        ln = rnd.uniform(40, 150)
        edge = min(1.0, min(x, 256 - x) / 60.0)
        for yy in (y - 512, y):
            body += b.stroke([(x, yy), (x + 1, yy + ln / 2), (x, yy + ln)], [(0, 0.5), (0.7, rnd.uniform(2, 5)), (1, 0.5)],
                             "#ffffff", 0.75 * edge, i)
    write("streaks", 256, 512, body, res=1.0)


def scale_icon():
    """A golden scale, shown next to the balance."""
    shape = b.catmull([(32, 4), (52, 16), (60, 38), (48, 56), (32, 60), (16, 56), (4, 38), (12, 16)], 10, closed=True)
    body = b.poly(shape, "#d9a441", 1.0, 'stroke="#3a2a10" stroke-width="4"')
    for r, col in ((21, "#f2d27a"), (11, "#a8741f")):
        body += b.stroke([(32 - r, 36), (32 - r * 0.6, 36 + r * 0.8), (32, 36 + r), (32 + r * 0.6, 36 + r * 0.8),
                          (32 + r, 36)], [(0, 1), (0.5, 6), (1, 1)], col, 1.0, r)
    body += b.circle(23, 18, 5, "#fff3c4")
    write("scale_icon", 64, 64, b.group(body, "fine"), res=1.0)


def petal():
    body = b.group(b.poly(b.catmull([(32, 6), (52, 20), (56, 40), (40, 56), (32, 48), (24, 56), (8, 40), (12, 20)],
                                    10, closed=True), "#f0aab2", 1.0, 'stroke="#b4525c" stroke-width="2"'), "fine")
    body += b.stroke([(32, 46), (30, 30), (32, 16)], [(0, 4), (1, 0.5)], "#fbe3e3", 0.9, 1)
    write("petal", 64, 64, body, res=0.75)


def main():
    os.makedirs(OUT, exist_ok=True)
    for make in (sky, sky_wide, dragon, falls, koi_hero, mist, water_streaks, scale_icon, petal):
        make()


if __name__ == "__main__":
    main()
