"""Sky, edge of space, solar system, galaxy and deep space creatures."""
import math

from brush import *  # noqa: F401,F403

SKY_INK = "#2c3247"
NIGHT_INK = "#10122b"
HULL = "#e8e6ee"


def goose(i):
    p = Picture(f"goose_{i}", 96, 68, seed="goose")
    far = [(50, 32), (38, 8), (22, 2), (32, 20), (40, 36)] if i == 0 else [(50, 38), (38, 56), (24, 62), (30, 48), (38, 36)]
    p.shape(far, "#6b5a4a", 1.8)
    p.shape([(26, 34), (8, 32), (10, 42), (28, 42)], INK_SOFT, 1.6)
    body = [(66, 34), (50, 28), (32, 32), (22, 38), (40, 46), (58, 44)]
    p.shape(body, "#b7a489", 2.4)
    p.wash([(58, 40), (44, 46), (30, 40), (46, 40)], WHITE, 0.95)
    p.stroke([(62, 35), (74, 30), (84, 28)], 8, "#2f2a26", 1.0, (1.0, 0.8))
    p.ellipse(85, 28, 6, 5, "#2f2a26", 1.0)
    p.ellipse(83, 30, 3, 2.4, WHITE, 1.0)
    p.stroke([(89, 28), (95, 30)], 3, GOLD, 1.0, (1.0, 0.3))
    p.dot(86.5, 26.5, 1.1, WHITE)
    near = [(56, 34), (46, 10), (28, 0), (32, 14), (26, 18), (34, 24), (32, 32), (42, 38)] if i == 0 else \
        [(56, 38), (46, 58), (28, 66), (32, 54), (26, 50), (34, 46), (32, 40), (42, 36)]
    p.shape(near, "#8a745c", 2.4)
    return p


def kite(i):
    p = Picture(f"kite_{i}", 100, 112)
    main, trim = [(RED, GOLD_LIGHT), (TEAL, WHITE)][i]
    if i == 0:
        frame = [(50, 3), (94, 40), (50, 104), (6, 40)]
    else:
        frame = [(50, 4), (66, 30), (96, 34), (74, 58), (80, 96), (50, 76), (20, 96), (26, 58), (4, 34), (34, 30)]
    p.wash(frame, main, 0.95, smooth=False)
    p.shade(frame, RED_DEEP if i == 0 else TEAL_DEEP, (0.7, 1), 0.0, 0.75, smooth=False)
    for a, b in zip(frame, frame[1:] + frame[:1]):
        p.stroke([a, b], 3, SKY_INK, 0.95, (0.7, 0.6))
    p.ellipse(50, 40, 16, 16, trim, 0.95)
    p.ellipse(50, 40, 7, 7, [INK, RED][i], 0.9)
    p.stroke([(50, 6), (51, 50), (50, 100 if i == 0 else 74)], 2, SKY_INK, 0.85)
    p.stroke([(8, 40), (50, 30), (92, 40)], 2, SKY_INK, 0.85)
    return p


def kite_tail():
    p = Picture("kite_tail", 60, 140)
    line = [(30, 0), (42, 28), (22, 58), (38, 90), (24, 120), (30, 138)]
    p.stroke(line, 1.8, SKY_INK, 0.85, (1.0, 0.6), 0.0)
    for k, (x, y) in enumerate(((42, 28), (22, 58), (38, 90), (24, 120))):
        c = [GOLD_LIGHT, RED][k % 2]
        p.shape([(x - 10, y - 6), (x, y), (x + 10, y - 5), (x + 9, y + 6), (x, y + 1), (x - 9, y + 7)], c, 1.4, SKY_INK)
    return p


def balloon():
    p = Picture("balloon", 160, 220)
    env = [(80, 4), (122, 14), (148, 48), (150, 84), (128, 122), (96, 154), (64, 154), (32, 122), (10, 84), (12, 48), (38, 14)]
    p.wash(env, PAPER, 1.0)
    for k, c in ((0, RED), (2, RED), (1, GOLD)):
        if k == 1:
            gore = [(80, 4), (94, 40), (96, 90), (88, 154), (72, 154), (64, 90), (66, 40)]
        else:
            s = -1 if k == 0 else 1
            gore = [(80, 4), (80 + s * 34, 24), (80 + s * 52, 70), (80 + s * 40, 114), (80 + s * 14, 154),
                    (80 + s * 8, 154), (80 + s * 22, 110), (80 + s * 30, 66), (80 + s * 18, 26)]
        p.wash(gore, c, 0.92)
    p.shade(env, "#3a2233", (1, 0.4), 0.0, 0.55)
    p.ellipse(50, 40, 14, 22, WHITE, 0.35, 30, 4)
    p.stroke(env[7:] + env[:2], 3.6, SKY_INK)
    p.stroke(env[1:5] + [env[5]], 2.6, SKY_INK)
    p.stroke([(32, 122), (80, 134), (128, 122)], 3, SKY_INK, 0.8)
    p.stroke([(64, 154), (80, 158), (96, 154)], 3, SKY_INK)
    for a, b in ((66, 68), (94, 92), (80, 80)):
        p.stroke([(a, 155), (b, 186)], 1.6, SKY_INK, 0.9, (1.0, 1.0))
    p.glow(80, 164, 12, 14, GOLD_LIGHT, 1.0)
    basket = [(62, 184), (98, 184), (94, 212), (66, 212)]
    p.wash(basket, WOOD, 1.0, smooth=False)
    p.stroke(basket + [basket[0]], 2.6, SKY_INK)
    for y in (193, 202):
        p.stroke([(65, y), (80, y + 2), (95, y)], 1.6, WOOD_DARK)
    return p


def lantern():
    p = Picture("lantern", 76, 96)
    p.glow(38, 50, 37, 46, "#ffb347", 0.75)
    paper = [(24, 24), (38, 20), (52, 24), (56, 48), (48, 70), (28, 70), (20, 48)]
    p.wash(paper, "#f6b35a", 1.0)
    p.shade(paper, RED, (0, -1), 0.0, 0.75)
    p.glow(38, 62, 18, 20, "#fff2b8", 1.0)
    p.stroke(paper + [paper[0]], 1.8, RED_DEEP, 0.85)
    for x in (31, 45):
        p.stroke([(x, 23), (x + (x - 38) * 0.6, 46), (x, 69)], 1.2, RED_DEEP, 0.6)
    p.stroke([(28, 71), (38, 73), (48, 71)], 3.2, WOOD_DARK)
    p.ellipse(38, 74, 3, 4, GOLD_LIGHT, 1.0)
    return p


def cloud_dragon():
    p = Picture("cloud_dragon", 360, 130)
    spine = [(16, 92), (58, 64), (104, 72), (148, 96), (196, 84), (232, 54), (272, 48), (306, 56)]
    p.stroke(spine, 34, WHITE, 0.92, (0.05, 0.9), 0.08)
    p.stroke([(x, y + 12) for x, y in spine[1:]], 7, TEAL_LIGHT, 0.85, (0.2, 0.8))
    p.stroke([(x, y - 15) for x, y in spine], 2.4, SKY_INK, 0.6, (0.3, 0.9))
    for x, y in ((60, 56), (104, 62), (150, 82), (196, 68), (232, 37)):
        p.stroke([(x + 8, y), (x - 4, y - 14), (x - 20, y - 14)], 7, TEAL_LIGHT, 0.9, (1.0, 0.1))
    for x, y in ((100, 84), (224, 70)):
        p.stroke([(x, y), (x + 4, y + 20), (x + 18, y + 26)], 8, WHITE, 0.95, (1.0, 0.2))
        for k in (0, 1, 2):
            p.stroke([(x + 16, y + 25), (x + 24, y + 20 + k * 6)], 2.2, SKY_INK, 0.7)
    p.shape([(296, 42), (318, 32), (340, 44), (354, 52), (348, 62), (326, 64), (338, 74), (312, 76), (296, 68)], WHITE, 2.4, SKY_INK)
    p.stroke([(312, 36), (298, 18), (276, 12)], 5, GOLD, 1.0, (1.0, 0.1))
    p.stroke([(324, 36), (316, 16), (300, 4)], 4, GOLD, 1.0, (1.0, 0.1))
    p.stroke([(348, 56), (358, 80), (344, 104)], 2.4, WHITE, 0.95, (1.0, 0.1))
    p.stroke([(336, 62), (326, 92), (304, 100)], 2.0, WHITE, 0.95, (1.0, 0.1))
    for x, y in ((296, 44), (284, 56), (290, 72)):
        p.stroke([(x + 12, y), (x - 8, y - 4), (x - 30, y + 6)], 7, TEAL_LIGHT, 0.85, (1.0, 0.1))
    p.eye(326, 46, 3.6)
    for x, y, r in ((30, 104, 20), (128, 108, 26), (250, 78, 18)):
        p.ellipse(x, y, r * 1.5, r * 0.55, WHITE, 0.55, 0, 3)
    return p


def satellite():
    p = Picture("satellite", 180, 96)
    p.glow(90, 48, 88, 46, STAR, 0.28)
    for x0 in (8, 118):
        panel = [(x0, 30), (x0 + 54, 30), (x0 + 54, 66), (x0, 66)]
        p.wash(panel, "#3f66a8", 1.0, smooth=False)
        p.shade(panel, "#a9d4ff", (-1, -1), 0.0, 0.6, smooth=False)
        p.stroke(panel + [panel[0]], 2.6, HULL)
        for k in (1, 2):
            p.stroke([(x0 + k * 18, 31), (x0 + k * 18 + 1, 65)], 1.4, HULL, 0.8)
        p.stroke([(x0 + 1, 48), (x0 + 53, 48)], 1.4, HULL, 0.8)
    p.stroke([(62, 48), (118, 48)], 4, HULL)
    body = [(72, 30), (108, 30), (110, 68), (70, 68)]
    p.shape(body, GOLD, 2.6, NIGHT_INK)
    p.shade(body, WOOD_DARK, (1, 0.5), 0.0, 0.8, smooth=False)
    p.shape([(76, 22), (90, 10), (104, 22), (90, 28)], HULL, 2.2, NIGHT_INK)
    p.stroke([(90, 12), (90, 1)], 1.6, HULL)
    p.dot(90, 2, 2.6, RED)
    p.ellipse(90, 48, 8, 8, NIGHT_INK, 0.95)
    p.dot(93, 45, 2.4, WHITE)
    return p


def weather_balloon():
    p = Picture("weather_balloon", 100, 190)
    p.glow(50, 50, 49, 52, STAR, 0.3)
    env = [(50, 6), (80, 18), (90, 46), (78, 76), (54, 94), (46, 94), (22, 76), (10, 46), (20, 18)]
    p.wash(env, "#e6ecf2", 0.82)
    p.shade(env, "#5d6c9c", (0.7, 0.8), 0.0, 0.8)
    p.ellipse(34, 30, 9, 15, WHITE, 0.8, 30, 2)
    p.stroke(env[5:] + env[:3], 2.6, HULL)
    p.stroke([(50, 8), (58, 46), (51, 92)], 1.2, HULL, 0.6)
    p.stroke([(50, 96), (47, 126), (53, 156)], 1.4, HULL, 0.9, (1.0, 1.0), 0.0)
    p.shape([(40, 116), (58, 118), (50, 130)], RED, 1.6, NIGHT_INK)
    box = [(38, 156), (66, 156), (66, 180), (38, 180)]
    p.shape(box, HULL, 2.4, NIGHT_INK)
    p.wash([(40, 164), (64, 164), (64, 170), (40, 170)], RED, 0.95, smooth=False)
    p.stroke([(66, 160), (80, 150)], 1.4, HULL)
    p.dot(81, 149, 2.4, GOLD_LIGHT)
    return p


def astronaut(i):
    p = Picture(f"astronaut_{i}", 210, 170, seed="astronaut")
    suit, seam = "#eeecf2", "#35385e"
    p.glow(130, 84, 78, 82, STAR, 0.25)
    tether = [(0, 150), (26, 154), (50, 132), (44, 108), (64, 96), (82, 112), (98, 112), (116, 100)]
    p.stroke(tether, 3.6, GOLD_LIGHT, 1.0, (1.0, 1.0), 0.0)
    p.shape([(100, 66), (114, 60), (118, 102), (102, 104)], "#9d9fbe", 2.4, seam)
    for leg in ([(122, 112), (116, 134), (102, 148)], [(140, 112), (154, 130), (156, 152)]):
        p.stroke(leg, 19, suit, 1.0, (1.0, 0.8), 0.03)
        p.stroke([(x + 9, y + 1) for x, y in leg], 2.4, seam, 0.8)
        p.ellipse(leg[-1][0] + 2, leg[-1][1] + 4, 12, 8, "#7d80a6", 1.0)
    body = [(112, 70), (132, 62), (150, 72), (150, 108), (134, 120), (114, 110)]
    p.shape(body, suit, 3.0, seam)
    p.shade(body, "#6b6e9a", (-1, 0.4), 0.0, 0.7)
    p.wash([(126, 84), (142, 84), (142, 98), (126, 98)], seam, 0.9, smooth=False)
    p.dot(130, 89, 2.4, RED)
    p.dot(138, 89, 2.4, TEAL_LIGHT)
    p.stroke([(116, 80), (100, 92), (92, 112)], 15, suit, 1.0, (1.0, 0.8), 0.03)
    p.ellipse(91, 116, 8, 8, "#7d80a6", 1.0)
    hand = [(182, 46)] if i == 0 else [(166, 28)]
    arm = [(148, 80), (170, 80), hand[0]] if i == 0 else [(148, 80), (170, 62), hand[0]]
    p.stroke(arm, 15, suit, 1.0, (1.0, 0.8), 0.03)
    p.stroke([(x + 3, y + 8) for x, y in arm], 2.2, seam, 0.8)
    hx, hy = hand[0]
    p.ellipse(hx, hy - 3, 9, 10, "#7d80a6", 1.0)
    p.stroke([(hx - 8, hy - 2), (hx - 13, hy - 9)], 5, "#7d80a6")
    helmet = [(132 + 27 * math.cos(a / 10 * 6.283), 45 + 25 * math.sin(a / 10 * 6.283)) for a in range(10)]
    p.shape(helmet, suit, 3.2, seam)
    p.ellipse(137, 46, 18, 15, "#1c2250", 1.0)
    p.shade([(120, 46), (137, 31), (155, 46), (137, 61)], GOLD, (1, 1), 0.0, 0.8)
    p.stroke([(125, 42), (131, 35), (142, 33)], 4, WHITE, 0.95)
    p.dot(146, 52, 2.2, WHITE, 0.8)
    return p


def meteor():
    """A white-gold head with a soft tail that fades out. No outline."""
    p = Picture("meteor", 200, 70)
    # (tail half width, color, strongest opacity, tail start, blur)
    for k, (half, color, strength, start, blur) in enumerate((
            (11, "#ffc46b", 0.55, (4, 13), 3.0), (6, "#ffe3a0", 0.85, (40, 21), 1.6),
            (2.6, "#fffdf4", 1.0, (92, 33), 0.8))):
        (x0, y0), (x1, y1) = start, (174, 52)
        p.defs.append(
            f'<linearGradient id="tail{k}" gradientUnits="userSpaceOnUse" x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}">'
            f'<stop offset="0" stop-color="{color}" stop-opacity="0"/>'
            f'<stop offset="0.6" stop-color="{color}" stop-opacity="{strength * 0.4}"/>'
            f'<stop offset="1" stop-color="{color}" stop-opacity="{strength}"/></linearGradient>')
        p.raw(f'<path d="M{x0},{y0} L{x1 + 1},{y1 - half} Q{x1 + half * 1.4},{y1} {x1 - 2},{y1 + half} Z" '
              f'fill="url(#tail{k})" style="filter:blur({blur}px)"/>')
    p.glow(174, 52, 24, 18, "#ffe6a8", 0.95)
    p.glow(175, 52, 10, 9, "#fffdf4", 1.0)
    p.dot(175, 52, 3.6, "#ffffff")
    for _ in range(12):
        x = p.rng.uniform(40, 150)
        p.dot(x, 14 + x * 0.22 + p.rng.uniform(-9, 9), p.rng.uniform(0.6, 1.4), GOLD_LIGHT, 0.7)
    return p


def ufo_hull(p, cx, cy, k, lit, frog=False):
    X = lambda v: cx + v * k
    Y = lambda v: cy + v * k
    dome = [(X(-28), Y(-6)), (X(-22), Y(-28)), (X(0), Y(-37)), (X(22), Y(-28)), (X(28), Y(-6)), (X(0), Y(0))]
    p.wash(dome, TEAL_LIGHT, 0.8)
    p.stroke(dome[:5], 2.6 * k, HULL)
    # A round, friendly pilot.
    p.ellipse(X(0), Y(-15), 10 * k, 11 * k, "#9bd07a", 1.0)
    for dx in (-4.5, 4.5):
        p.eye(X(dx), Y(-17), 2.8 * k)
    p.stroke([(X(-4), Y(-9)), (X(0), Y(-7)), (X(4), Y(-9))], 1.2 * k, NIGHT_INK)
    p.stroke([(X(-18), Y(-22)), (X(-10), Y(-31)), (X(0), Y(-33))], 3 * k, WHITE, 0.8)
    disc = [(X(-60), Y(6)), (X(-30), Y(-7)), (X(0), Y(-9)), (X(30), Y(-7)), (X(60), Y(6)),
            (X(34), Y(20)), (X(0), Y(24)), (X(-34), Y(20))]
    p.shape(disc, "#a7a3c4", 3.0 * k, HULL)
    p.shade(disc, "#35305e", (0, 1), 0.0, 0.85)
    p.stroke([(X(-57), Y(7)), (X(-20), Y(12)), (X(20), Y(12)), (X(57), Y(7))], 2.2 * k, NIGHT_INK, 0.8)
    for n, dx in enumerate((-40, -20, 0, 20, 40)):
        c = [GOLD_LIGHT, PINK][(n + lit) % 2]
        p.glow(X(dx), Y(13), 9 * k, 9 * k, c, 0.9)
        p.dot(X(dx), Y(13), 3.2 * k, c)


def ufo(i):
    p = Picture(f"ufo_{i}", 140, 90, seed="ufo")
    p.glow(70, 56, 68, 30, "#a48cff", 0.4)
    ufo_hull(p, 70, 52, 1.0, i)
    p.stroke([(52, 74), (70, 80), (88, 74)], 4, "#a48cff", 0.8)
    return p


def ufo_far(i):
    p = Picture(f"ufo_far_{i}", 56, 34, seed="ufofar")
    p.glow(28, 20, 27, 14, "#a48cff", 0.5)
    ufo_hull(p, 28, 21, 0.42, i)
    return p


def beam():
    p = Picture("beam", 120, 180)
    p.shade([(48, 0), (72, 0), (112, 176), (8, 176)], "#e4ffd2", (0, -1), 0.05, 0.85, smooth=False, edge=False)
    p.shade([(56, 0), (64, 0), (82, 170), (38, 170)], WHITE, (0, -1), 0.0, 0.7, smooth=False, edge=False)
    for y in (50, 92, 134):
        hw = 12 + y * 0.22
        p.stroke([(60 - hw, y), (60, y + 7), (60 + hw, y)], 2.4, WHITE, 0.55)
    return p


def comet():
    p = Picture("comet", 260, 110)
    for off, w, c, o in ((-26, 12, "#7fb0ff", 0.5), (0, 30, "#9fd4ff", 0.55), (22, 14, "#c6a8ff", 0.5)):
        p.stroke([(4, 30 + off), (80, 42 + off * 0.7), (160, 58 + off * 0.4), (222, 70)], w, c, o, (0.0, 1.0))
    p.stroke([(90, 52), (160, 62), (226, 71)], 10, WHITE, 0.9, (0.0, 1.0))
    p.glow(224, 70, 36, 34, STAR, 0.95)
    p.shape([(214, 62), (228, 58), (240, 68), (236, 81), (222, 84), (212, 74)], "#dcecff", 2.0, "#5a78c0")
    p.ellipse(222, 68, 4, 3, "#7f9ad8", 0.8)
    p.ellipse(231, 76, 3, 2.6, "#7f9ad8", 0.8)
    for _ in range(20):
        x = p.rng.uniform(10, 180)
        p.star(x, 26 + x * 0.2 + p.rng.uniform(-18, 30), p.rng.uniform(1.6, 4), STAR, 0.8)
    return p


def probe():
    p = Picture("probe", 170, 140)
    p.glow(85, 72, 80, 66, STAR, 0.2)
    p.stroke([(84, 76), (40, 104), (6, 132)], 3, HULL, 1.0, (1.0, 0.7))
    for k in (0.4, 0.65, 0.9):
        x, y = 84 - 78 * k, 76 + 56 * k
        p.stroke([(x - 5, y - 6), (x + 5, y + 6)], 3, GOLD_LIGHT)
    p.stroke([(92, 80), (130, 106), (162, 118)], 2.4, HULL)
    p.shape([(150, 108), (166, 114), (162, 128), (146, 122)], "#8b8fb6", 2.0, HULL)
    p.shape([(70, 70), (100, 64), (108, 92), (78, 98)], GOLD, 2.4, NIGHT_INK)
    dish = [(54, 40), (72, 18), (104, 10), (134, 20), (146, 40), (116, 62), (82, 62)]
    p.shape(dish, HULL, 3.0, "#3d406a")
    p.shade(dish, "#5a5d8c", (0.4, 1), 0.0, 0.85)
    p.ellipse(100, 30, 38, 13, "#c9c8de", 0.9)
    for a in ((66, 28), (132, 30), (100, 44)):
        p.stroke([a, (100, 2)], 1.6, HULL, 0.95, (1.0, 1.0), 0.0)
    p.dot(100, 3, 4, RED)
    p.stroke([(88, 82), (94, 84)], 6, NIGHT_INK)
    return p


def rocket(i):
    p = Picture(f"rocket_{i}", 80, 190, seed="rocket")
    f = 14 if i else 0
    p.glow(40, 148, 30, 42, "#ff9a4a", 0.7)
    p.wash([(28, 126), (52, 126), (50, 148), (42, 176 + f), (40, 158), (34, 170 + f * 0.5), (30, 146)], "#f08a3c", 0.95)
    p.wash([(33, 126), (47, 126), (42, 156 + f * 0.6), (37, 150)], GOLD_LIGHT, 1.0)
    for s in (-1, 1):
        p.shape([(40 + s * 17, 86), (40 + s * 36, 122), (40 + s * 36, 136), (40 + s * 14, 122)], RED, 2.4, NIGHT_INK)
    body = [(40, 6), (56, 28), (62, 66), (56, 122), (40, 126), (24, 122), (18, 66), (24, 28)]
    p.shape(body, HULL, 3.2, "#3d406a")
    p.shade(body, "#5a5d8c", (1, 0.2), 0.0, 0.8)
    p.wash([(40, 6), (56, 30), (40, 34), (24, 30)], RED, 0.95)
    p.ellipse(40, 58, 12, 12, "#3d406a", 1.0)
    p.ellipse(40, 58, 8.5, 8.5, TEAL_LIGHT, 1.0)
    p.dot(37, 54, 2.6, WHITE)
    p.stroke([(20, 92), (40, 96), (60, 92)], 5, RED, 0.9)
    return p


def whale(i):
    p = Picture(f"whale_{i}", 380, 200, seed="whale")
    t = 22 if i else 0
    p.glow(200, 104, 186, 92, "#6f7fe0", 0.3)
    body = [(360, 108), (340, 74), (290, 56), (220, 58), (150, 80), (90, 102), (54, 104 - t * 0.6), (48, 114 - t * 0.6),
            (92, 124), (160, 144), (240, 152), (310, 142), (350, 128)]
    flukes = [(58, 108 - t * 0.6), (24, 90 - t), (6, 56 - t), (34, 70 - t), (44, 90 - t * 0.7), (38, 112 - t), (10, 138 - t),
              (44, 130 - t * 0.8), (60, 112 - t * 0.6)]
    p.wash(flukes, "#8ea2f2", 0.5)
    p.stroke(flukes, 3, STAR, 0.8)
    p.wash(body, "#4a55b0", 0.55)
    p.shade(body, "#9fb8ff", (0, -1), 0.0, 0.55)
    p.shade([(360, 110), (300, 118), (230, 122), (150, 122), (240, 152), (310, 142)], "#d8c8ff", (0, 1), 0.1, 0.65)
    p.stroke(body[:7], 4, STAR, 0.9)
    p.stroke(body[7:] + [body[0]], 2.4, STAR, 0.65)
    for k in range(5):
        p.stroke([(352 - k * 12, 120 + k * 4), (300 - k * 14, 126 + k * 5), (232 - k * 6, 132 + k * 4)], 1.4, STAR, 0.45)
    p.stroke([(358, 110), (320, 114), (288, 108)], 2.6, STAR, 0.8)
    fin = [(236, 132), (204, 164 + t * 0.4), (162, 190 + t * 0.3), (188, 154), (206, 136)]
    p.wash(fin, "#8ea2f2", 0.65)
    p.stroke(fin, 2.6, STAR, 0.8)
    p.eye(316, 96, 4.6)
    p.stroke([(306, 90), (316, 86), (326, 90)], 1.6, STAR, 0.8)
    stars = [(p.rng.uniform(100, 320), p.rng.uniform(72, 128)) for _ in range(46)]
    for x, y in stars:
        p.dot(round(x, 1), round(y, 1), round(p.rng.uniform(0.6, 2.0), 1), WHITE, 0.9)
    path = [(330, 82), (282, 72), (236, 90), (196, 80), (150, 100), (96, 110)]
    p.raw('<path d="M' + " L".join(f"{x},{y}" for x, y in path) + f'" fill="none" stroke="{STAR}" stroke-width="0.9" stroke-opacity="0.6"/>')
    for x, y in path:
        p.star(x, y, 7, WHITE)
    for _ in range(10):
        p.star(p.rng.uniform(10, 370), p.rng.uniform(10, 190), p.rng.uniform(2, 4.5), STAR, 0.75)
    return p


def astro_koi(i):
    p = Picture(f"astro_koi_{i}", 140, 104, seed="astrokoi")
    t = 10 if i else -6
    p.glow(70, 52, 68, 50, STAR, 0.28)
    p.shape([(36, 52), (8, 30 + t), (18, 54 + t), (8, 80 + t), (38, 60)], RED, 2.2, "#f2d8d0", 0.9)
    body = [(112, 54), (100, 34), (76, 30), (50, 40), (30, 54), (50, 68), (76, 76), (100, 72)]
    p.shape(body, WHITE, 2.6, "#35385e")
    p.wash([(82, 32), (66, 34), (58, 46), (70, 52), (84, 46)], RED, 0.95)
    p.wash([(52, 58), (44, 56), (40, 62), (52, 66)], RED, 0.95)
    p.wash([(68, 70), (78, 62), (86, 72), (74, 75)], GOLD, 0.95)
    p.shape([(72, 72), (58, 94 - t * 0.5), (84, 76)], "#e8b9a8", 1.8, "#35385e")
    p.eye(98, 47, 4.2)
    p.stroke([(108, 58), (102, 61), (97, 59)], 1.8)
    p.stroke([(109, 60), (116, 70), (110, 76)], 1.6, GOLD)
    p.raw(f'<circle cx="96" cy="52" r="34" fill="{TEAL_LIGHT}" fill-opacity="0.2" stroke="{HULL}" stroke-width="3"/>')
    p.stroke([(72, 40), (80, 26), (96, 22)], 5, WHITE, 0.95)
    p.dot(120, 66, 3, WHITE, 0.8)
    p.stroke([(68, 40), (64, 52), (68, 66)], 8, "#9d9fbe", 1.0)
    return p


def jelly(i):
    p = Picture(f"jelly_{i}", 130, 200, seed="jelly")
    w = 8 if i else -4
    p.glow(65, 58, 64, 58, "#ff8a78", 0.45)
    for k, x in enumerate((36, 50, 66, 82, 96)):
        s = (1 if k % 2 else -1) * (10 + w)
        p.stroke([(x, 78), (x + s, 108), (x - s * 0.7, 138), (x + s * 0.6, 166), (x, 188 - abs(k - 2) * 14 - w)],
                 5 - abs(k - 2), "#ffb6a0", 0.6, (1.0, 0.1))
    p.stroke([(58, 80), (52 - w, 108), (66, 128), (58, 150)], 11, "#ffd2c0", 0.4, (1.0, 0.1))
    bell = [(65, 14), (96 + w, 26), (112 + w, 58), (108 + w, 82), (88, 74), (66, 84), (44, 74), (22 - w, 82), (18 - w, 58), (34 - w, 26)]
    p.wash(bell, "#ff9b8a", 0.55)
    p.shade(bell, "#fff0e6", (0, -1), 0.0, 0.6)
    p.stroke(bell[7:] + bell[:4], 3, "#ffe0d2", 0.85)
    for x in (44, 65, 86):
        p.stroke([(65, 18), (x, 42), (x + (x - 65) * 0.3, 72)], 1.6, "#ffe0d2", 0.55)
    p.glow(65, 48, 18, 16, WHITE, 0.8)
    for _ in range(9):
        p.star(p.rng.uniform(10, 120), p.rng.uniform(10, 190), p.rng.uniform(1.8, 4), "#ffd8cc", 0.75)
    return p


def ray(i):
    p = Picture(f"ray_{i}", 260, 170, seed="ray")
    up = -26 if i else 10
    p.glow(140, 84, 128, 78, "#e0507a", 0.35)
    p.stroke([(96, 86), (60, 96), (28, 84), (4, 96)], 6, "#ff9ab0", 0.8, (0.1, 1.0))
    body = [(236, 84), (196, 62), (164, 44), (126, 14 - up * 0.2), (90, 8 + up), (116, 46 + up * 0.4), (90, 80),
            (116, 120 - up * 0.4), (90, 160 - up), (126, 154 + up * 0.2), (164, 126), (196, 106)]
    p.wash(body, "#a03064", 0.55)
    p.shade(body, "#ff9a8a", (1, 0), 0.0, 0.7)
    p.stroke(body[:5], 4, "#ffd0d4", 0.85)
    p.stroke(body[8:] + [body[0]], 3, "#ffd0d4", 0.7)
    p.stroke([(92, 12 + up), (114, 48 + up * 0.4), (92, 80), (114, 118 - up * 0.4), (92, 156 - up)], 1.8, "#ffb0c0", 0.55)
    p.stroke([(226, 84), (160, 82), (98, 86)], 2.4, "#ffd0d4", 0.6)
    for s in (-1, 1):
        p.stroke([(232, 84 + s * 12), (246, 84 + s * 18), (256, 84 + s * 10)], 5, "#ffb0b8", 0.85, (1.0, 0.1))
        p.eye(212, 84 + s * 14, 3.2)
    for _ in range(30):
        p.dot(round(p.rng.uniform(115, 200), 1), round(p.rng.uniform(56, 112), 1), round(p.rng.uniform(0.6, 1.9), 1), WHITE, 0.85)
    return p


def light_streak():
    p = Picture("streak", 24, 240)
    p.stroke([(12, 2), (12, 120), (12, 238)], 14, "#e0507a", 0.45, (0.0, 0.0), 0.0)
    p.stroke([(12, 30), (12, 130), (12, 236)], 5, "#ffb090", 0.8, (0.0, 0.4), 0.0)
    p.stroke([(12, 150), (12, 200), (12, 232)], 2.4, WHITE, 0.95, (0.0, 0.5), 0.0)
    return p


def pictures():
    out = []
    for i in range(2):
        out += [goose(i), kite(i), astronaut(i), ufo(i), ufo_far(i), rocket(i), whale(i), astro_koi(i), jelly(i), ray(i)]
    out += [kite_tail(), balloon(), lantern(), cloud_dragon(), satellite(), weather_balloon(), meteor(), beam(), comet(),
            probe(), light_streak()]
    return out
