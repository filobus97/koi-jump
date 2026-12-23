"""Pond, river, gorge and summit creatures."""
import math

from brush import *  # noqa: F401,F403


def fish_shadow(i):
    p = Picture(f"fish_shadow_{i}", 100, 50, seed="fishshadow")
    s = -1 if i else 1
    body = [(92, 25), (78, 15), (55, 14), (32, 20), (18, 24 + 3 * s), (32, 30), (55, 36), (78, 35)]
    p.wash(body, "#1d3b3e", 0.85, soft=1.2)
    p.wash([(22, 24 + 3 * s), (4, 12 + 9 * s), (10, 25 + 7 * s), (3, 37 + 9 * s)], "#1d3b3e", 0.7, soft=1.2)
    p.wash([(62, 15), (50, 3), (44, 17)], "#1d3b3e", 0.6, soft=1.2)
    p.wash([(62, 35), (50, 47), (44, 33)], "#1d3b3e", 0.6, soft=1.2)
    p.stroke([(80, 20), (55, 19), (30, 24 + 2 * s)], 3, "#0f2326", 0.5)
    return p


def lily_seat():
    p = Picture("pad", 104, 40)
    pad = [(52, 5), (90, 10), (100, 21), (82, 33), (50, 37), (16, 32), (4, 20), (20, 9), (40, 6), (50, 19)]
    p.shape(pad, LEAF, 2.4, LEAF_DARK)
    p.shade(pad, LEAF_DARK, (0.3, 1), 0.0, 0.7)
    for x, y in ((14, 22), (30, 32), (64, 33), (90, 22), (76, 10)):
        p.stroke([(50, 20), ((50 + x) / 2, (20 + y) / 2 + 2), (x, y)], 1.6, "#2c5238", 0.7)
    p.glow(52, 36, 46, 6, INK, 0.25)
    return p


def frog_sit():
    p = Picture("frog_0", 78, 66)
    # Far hind leg, body, head.
    p.shape([(14, 50), (10, 36), (24, 33), (34, 44), (30, 58), (8, 62)], LEAF_DARK, 2.2)
    body = [(20, 40), (32, 24), (48, 17), (52, 9), (60, 9), (66, 17), (74, 26), (68, 34), (56, 40), (48, 56), (30, 58)]
    p.shape(body, "#76a85c", 2.8)
    p.shade(body, LEAF_DARK, (-0.4, -1), 0.0, 0.75)
    p.wash([(72, 30), (60, 38), (50, 52), (44, 46), (52, 34), (64, 31)], "#e9dfa8", 0.9)
    p.shape([(30, 46), (20, 40), (16, 50), (26, 60), (42, 62), (40, 56), (28, 53)], "#76a85c", 2.4)
    p.stroke([(50, 42), (56, 54), (54, 62)], 6, "#5f9a6a")
    p.stroke([(50, 42), (58, 53), (55, 62), (66, 63)], 2.4)
    p.stroke([(73, 28), (62, 31), (52, 29)], 1.8)
    p.ellipse(56, 13, 6, 6, GOLD_LIGHT, 1.0)
    p.eye(57.5, 13, 3.4)
    for x, y, r in ((34, 34, 2.6), (41, 27, 1.8), (27, 44, 2.0)):
        p.ellipse(x, y, r, r * 0.8, "#2f5238", 0.85)
    return p


def frog_leap():
    p = Picture("frog_1", 78, 66)
    p.stroke([(32, 40), (18, 46), (12, 56), (2, 62)], 7, LEAF_DARK)
    body = [(26, 42), (38, 26), (52, 16), (58, 6), (66, 8), (68, 17), (76, 22), (68, 30), (54, 38), (38, 48)]
    p.shape(body, "#76a85c", 2.8)
    p.shade(body, LEAF_DARK, (-0.4, -1), 0.0, 0.7)
    p.wash([(72, 26), (58, 34), (40, 46), (44, 36), (60, 26)], "#e9dfa8", 0.9)
    p.stroke([(32, 46), (30, 58), (18, 58), (8, 65)], 6.5, "#76a85c")
    p.stroke([(32, 46), (31, 59), (18, 59), (8, 65)], 2)
    p.stroke([(56, 34), (64, 44), (74, 46)], 4.5, "#76a85c")
    p.stroke([(56, 35), (64, 45), (75, 47)], 1.8)
    p.ellipse(62, 11, 5.5, 5.5, GOLD_LIGHT, 1.0)
    p.eye(63.5, 11, 3.0)
    return p


def dragonfly(i):
    p = Picture(f"dragonfly_{i}", 84, 64, seed="dragonfly")
    lift = [0, 14][i]
    for sx, sy, ex, ey in ((48, 32, 34, 6), (52, 32, 70, 10)):
        ey += lift
        for mirror in (False, True):
            ty = ey if not mirror else 64 - ey
            mx = (sx + ex) / 2
            wing = [(sx, sy), (mx - 8, (sy + ty) / 2), (ex - 5, ty), (ex + 4, ty + (2 if mirror else -2)),
                    (mx + 7, (sy + ty) / 2)]
            p.wash(wing, "#d8f1ee", 0.55)
            p.stroke([wing[0], wing[1], wing[2], wing[3]], 1.3, TEAL_DEEP, 0.75)
            p.stroke([(sx, sy), ((sx + ex) / 2, (sy + ty) / 2), (ex, ty)], 0.8, TEAL_DEEP, 0.5)
    p.stroke([(62, 32), (40, 33), (22, 35), (6, 40)], 6.5, RED, 1.0, (0.8, 0.3))
    for x in (38, 29, 20):
        p.stroke([(x, 31), (x - 1, 38)], 1.2)
    p.ellipse(56, 32, 8, 5.5, RED_DEEP, 1.0)
    p.ellipse(66, 31, 5, 4.6, INK, 1.0)
    p.dot(67.5, 29, 1.2, WHITE)
    return p


def strider(i):
    p = Picture(f"strider_{i}", 76, 60, seed="strider")
    s = 7 if i else -3
    for side in (-1, 1):
        y = lambda v: 30 + side * v
        legs = [[(42, y(3)), (54, y(12)), (70 - s / 2, y(14 + s / 3))],
                [(38, y(4)), (32 - s, y(20)), (14 - s, y(27))],
                [(34, y(3)), (22 + s / 2, y(10)), (4 + s, y(17))]]
        for leg in legs:
            p.stroke(leg, 2.2, INK, 0.9, (0.6, 0.2))
            x, yy = leg[-1]
            p.raw(f'<ellipse cx="{x}" cy="{yy}" rx="6" ry="3.4" fill="none" stroke="{WHITE}" stroke-width="1.3" stroke-opacity="0.9"/>')
    p.stroke([(52, 30), (38, 30), (24, 30)], 8, "#3a2f26", 1.0, (0.5, 0.2))
    p.stroke([(52, 29), (60, 24)], 1.4)
    p.stroke([(52, 31), (60, 36)], 1.4)
    return p


def turtle(i):
    p = Picture(f"turtle_{i}", 130, 96, seed="turtle")
    s = 8 if i else -6
    skin = "#8a9a62"
    for pts in ([(80, 30), (96 + s, 8), (108 + s, 6), (96, 34)], [(80, 66), (96 + s, 88), (108 + s, 90), (96, 62)],
                [(40, 32), (20 - s, 20), (14 - s, 26), (34, 40)], [(40, 64), (20 - s, 76), (14 - s, 70), (34, 56)]):
        p.shape(pts, skin, 2.2)
    p.shape([(94, 40), (110, 38), (124, 44), (125, 50), (112, 58), (94, 56)], skin, 2.4)
    p.eye(115, 44, 2.6)
    p.stroke([(34, 46), (18, 48), (8, 48)], 5, skin)
    shell = [(30, 48), (40, 25), (66, 17), (90, 26), (100, 48), (90, 70), (66, 79), (40, 71)]
    p.shape(shell, "#6e5a35", 3.4)
    p.shade(shell, "#33291a", (0.4, 1), 0.0, 0.75)
    plates = [(52, 37), (72, 34), (86, 48), (72, 62), (52, 59), (44, 48)]
    p.stroke(plates + [plates[0]], 2.2, "#2c2417", 0.85)
    for (x, y), (ex, ey) in zip(plates, ((42, 27), (76, 19), (99, 48), (76, 77), (42, 69), (31, 48))):
        p.stroke([(x, y), (ex, ey)], 1.8, "#2c2417", 0.7)
    p.ellipse(64, 40, 12, 7, GOLD, 0.4)
    return p


def salmon(i):
    p = Picture(f"salmon_{i}", 128, 70, seed="salmon")
    t = -9 if i else 7
    body = [(122, 36), (108, 24), (84, 18), (56, 20), (32, 30 + t * 0.4), (26, 34 + t * 0.6),
            (34, 40 + t * 0.4), (56, 49), (86, 52), (110, 46)]
    p.shape([(30, 33 + t * 0.5), (6, 18 + t), (13, 36 + t), (7, 54 + t), (31, 40 + t * 0.5)], "#7d5a63", 2.4)
    p.shape([(76, 21), (60, 6), (50, 22)], "#59707a", 2.2)
    p.shape(body, "#dfe2dc", 3.0)
    p.shade([(122, 36), (108, 24), (84, 18), (56, 20), (32, 30), (50, 32), (80, 34), (108, 33)], "#2f4f5c", (0, -1), 0.3, 1.0)
    p.shade([(104, 38), (84, 36), (50, 36), (30, 36), (50, 45), (84, 46)], "#d8635a", (0, -1), 0.55, 0.85)
    for _ in range(26):
        p.dot(p.rng.uniform(46, 100), p.rng.uniform(22, 33), p.rng.uniform(0.7, 1.7), INK, 0.75)
    p.stroke([(100, 25), (96, 36), (101, 47)], 2.0)
    p.stroke([(121, 38), (112, 40), (104, 38)], 1.8)
    p.shape([(88, 46), (78, 62), (74, 48)], "#c8766a", 1.8)
    p.eye(109, 32, 3.4)
    return p


def foam():
    p = Picture("foam", 110, 52)
    p.stroke([(8, 44), (30, 36), (55, 40), (80, 35), (103, 44)], 6, WHITE, 0.95)
    for x, y, cx, cy in ((34, 36, 20, 14), (48, 34, 42, 6), (64, 35, 74, 9), (76, 37, 94, 20)):
        p.stroke([(x, y), ((x + cx) / 2 + 2, (y + cy) / 2 - 4), (cx, cy)], 5, WHITE, 0.95, (1.0, 0.1))
        p.dot(cx - 3, cy - 4, 2.4, WHITE)
    p.stroke([(18, 47), (50, 43), (92, 48)], 2.2, TEAL, 0.7)
    for _ in range(12):
        p.dot(p.rng.uniform(12, 98), p.rng.uniform(6, 34), p.rng.uniform(0.8, 2.2), WHITE, 0.9)
    return p


def kingfisher(i):
    p = Picture(f"kingfisher_{i}", 92, 76, seed="kingfisher")
    far = [(46, 36), (36, 8), (24, 2), (28, 20), (34, 38)] if i == 0 else [(46, 42), (34, 66), (22, 72), (28, 56), (32, 42)]
    p.shape(far, TEAL_DEEP, 2.0)
    p.shape([(26, 40), (4, 44), (6, 50), (28, 48)], "#1d6f8a", 2.0)
    body = [(72, 34), (58, 30), (38, 36), (24, 42), (36, 50), (54, 52), (68, 44)]
    p.shape(body, "#e07b39", 2.6)
    p.shade([(74, 34), (64, 26), (48, 30), (26, 41), (46, 40), (64, 37)], "#1c7fa0", (0, -1), 0.8, 1.0)
    p.ellipse(62, 41, 6, 4, WHITE, 0.95)
    p.shape([(70, 30), (90, 37), (71, 39)], INK, 1.2)
    p.eye(67, 33, 2.8)
    near = [(56, 38), (50, 12), (34, 0), (36, 18), (30, 24), (40, 40)] if i == 0 else [(56, 42), (48, 66), (32, 76), (34, 60), (28, 54), (40, 42)]
    p.shape(near, "#2497b0", 2.4)
    y = -1 if i == 0 else 1
    p.stroke([(48, 40 + y * 2), (42, 40 + y * 20), (35, 40 + y * 34)], 2, "#bfe9ee", 0.9)
    return p


def leaf(i):
    p = Picture(f"leaf_{i}", 46, 36)
    color = [RED, GOLD][i]
    pts = [(42, 16), (30, 9), (32, 3), (22, 10), (12, 6), (15, 16), (6, 20), (17, 23), (16, 32), (26, 24), (34, 28), (33, 21)]
    p.wash(pts, color, 0.95, smooth=False)
    p.stroke(pts + [pts[0]], 1.4, RED_DEEP if i == 0 else WOOD, 0.8)
    p.stroke([(2, 25), (16, 19), (36, 15)], 2, WOOD_DARK)
    return p


def heron(i):
    p = Picture(f"heron_{i}", 180, 240, seed="heron")
    # Rock and reeds it stands on.
    rock = [(20, 232), (34, 208), (70, 198), (116, 204), (150, 224), (152, 236), (90, 239)]
    p.shape(rock, ROCK, 3.0)
    p.shade(rock, ROCK_DARK, (0, 1), 0.0, 0.9)
    for x, h, b in ((24, 70, -14), (36, 104, -6), (140, 86, 16), (152, 58, 22), (48, 56, 4)):
        p.stroke([(x, 226), (x + b * 0.3, 226 - h * 0.6), (x + b, 226 - h)], 4, LEAF_DARK, 0.9, (1.0, 0.1))
    # Legs.
    p.stroke([(84, 140), (78, 172), (86, 204)], 4.4, "#8a6a35", 1.0, (0.8, 0.6))
    p.stroke([(98, 138), (108, 170), (102, 202)], 4.4, "#b0863e", 1.0, (0.8, 0.6))
    for x, y in ((86, 204), (102, 202)):
        p.stroke([(x - 8, y + 4), (x, y), (x + 14, y + 3)], 2.6)
    body = [(128, 98), (112, 86), (86, 92), (60, 112), (34, 150), (28, 170), (58, 152), (92, 146), (118, 134), (130, 116)]
    p.shape(body, "#a9bac0", 3.2)
    p.shade(body, "#4b6470", (-0.6, 0.8), 0.0, 0.85)
    p.stroke([(108, 104), (84, 116), (58, 136), (30, 168)], 5, "#3c525c")
    p.stroke([(112, 118), (86, 130), (62, 142), (42, 158)], 3, "#3c525c", 0.8)
    if i == 0:
        neck = [(116, 100), (132, 82), (122, 62), (114, 44), (128, 30)]
        head = (132, 29)
        beak = [(140, 25), (176, 37), (139, 35)]
    else:
        neck = [(116, 102), (140, 92), (148, 104), (142, 126), (148, 146)]
        head = (149, 148)
        beak = [(153, 148), (162, 188), (145, 154)]
    p.stroke(neck, 17, WHITE, 1.0, (0.9, 0.55), 0.05)
    p.stroke([(x + 7, y + 2) for x, y in neck], 2.4)
    p.stroke([(x - 6, y - 1) for x, y in neck], 1.8, INK, 0.7)
    p.shape(beak, GOLD, 1.8)
    p.ellipse(head[0], head[1], 11, 8.5, WHITE, 1.0, 20)
    p.stroke([(head[0] + 4, head[1] - 7), (head[0] - 8, head[1] - 9), (head[0] - 28, head[1] - 2)], 4.5, INK, 1.0, (1.0, 0.1))
    p.eye(head[0] + 3, head[1] - 2, 2.6)
    return p


def otter(i):
    p = Picture(f"otter_{i}", 140, 76, seed="otter")
    b = 3 if i else 0
    fur, pale = "#6d4a32", "#d8c3a0"
    p.stroke([(36, 48), (18, 52), (6, 44 - b * 2)], 13, fur, 1.0, (1.0, 0.2))
    body = [(26, 46), (50, 34), (84, 34), (108, 40), (106, 56), (78, 62), (46, 60)]
    p.shape(body, fur, 3.0)
    p.wash([(44, 44), (70, 38), (96, 42), (84, 52), (56, 53)], pale, 0.9)
    p.shape([(98, 40), (104, 24), (118, 18), (132, 26), (134, 38), (124, 46), (108, 48)], fur, 2.8)
    p.ellipse(125, 37, 9, 7, pale, 0.95)
    p.dot(133, 33, 2.8, INK)
    p.eye(118, 29, 2.6)
    p.ellipse(105, 23, 4, 4.5, fur, 1.0)
    p.stroke([(126, 40), (138, 40)], 1, INK, 0.6)
    p.stroke([(126, 42), (136, 47)], 1, INK, 0.6)
    p.shape([(70, 30 - b), (80, 24 - b), (90, 30 - b), (80, 36 - b)], "#9fb0ae", 2.0)
    for x in (68, 86):
        p.stroke([(x + 6, 48), (x, 40), (x + 4, 33 - b)], 6, WOOD_DARK)
    p.stroke([(40, 58), (34, 42), (30, 36 - b)], 6, WOOD_DARK)
    p.stroke([(4, 64), (40, 68), (80, 65), (132, 68)], 3, WHITE, 0.85)
    p.stroke([(30, 73), (70, 72), (110, 74)], 2, TEAL, 0.6)
    return p


def swallow(i):
    p = Picture(f"swallow_{i}", 80, 64, seed="swallow")
    blue = "#24324f"
    if i == 0:
        p.shape([(44, 30), (30, 8), (14, 1), (24, 20), (32, 34)], "#1a2338", 1.8)
    p.stroke([(30, 34), (16, 33), (1, 24)], 4, blue, 1.0, (1.0, 0.1))
    p.stroke([(30, 36), (17, 39), (3, 48)], 4, blue, 1.0, (1.0, 0.1))
    body = [(68, 32), (56, 25), (40, 28), (26, 35), (42, 42), (60, 40)]
    p.shape(body, blue, 2.2)
    p.wash([(62, 37), (48, 40), (34, 38), (48, 34)], WHITE, 0.95)
    p.ellipse(62, 35, 5, 3.4, RED, 0.95)
    p.stroke([(68, 31), (76, 32)], 2.6)
    p.eye(62, 29, 2.2)
    near = [(52, 30), (42, 6), (24, 0), (32, 16), (36, 36)] if i == 0 else [(52, 34), (40, 56), (20, 62), (30, 48), (34, 34)]
    p.shape(near, blue, 2.2)
    return p


def ledge(p, x0, y, w):
    rock = [(x0, y), (x0 + w * 0.3, y - 5), (x0 + w * 0.7, y - 2), (x0 + w, y + 4),
            (x0 + w * 0.8, y + 18), (x0 + w * 0.45, y + 26), (x0 + w * 0.15, y + 36), (x0, y + 34)]
    p.shape(rock, ROCK, 3.2)
    p.shade(rock, INK, (0.2, 1), 0.0, 0.7)
    p.stroke([(x0 + 6, y + 2), (x0 + w * 0.45, y - 3), (x0 + w - 12, y + 3)], 7, LEAF_DARK, 0.85)
    for f in (0.3, 0.55, 0.72):
        p.stroke([(x0 + w * f, y + 6), (x0 + w * f - 5, y + 18)], 2, INK, 0.7)


def monkey(i):
    p = Picture(f"monkey_{i}", 170, 180, seed="monkey")
    fur, face = "#8a6b4e", "#e8b9a0"
    ledge(p, 2, 132, 150)
    tail = [(52, 122), (28, 126), (18, 148), (26, 164), (38, 156)] if i == 0 else [(52, 122), (28, 118), (14, 132), (10, 154), (20, 162)]
    p.stroke(tail, 9, fur, 1.0, (1.0, 0.4))
    body = [(58, 126), (52, 104), (60, 80), (80, 70), (100, 80), (102, 104), (96, 128), (78, 134)]
    p.shape(body, fur, 3.2)
    p.shade(body, WOOD_DARK, (-1, 0.5), 0.0, 0.8)
    p.ellipse(84, 108, 12, 18, "#d9c3a3", 0.85)
    p.shape([(68, 116), (92, 100), (110, 112), (102, 132), (90, 134), (94, 120), (78, 128)], fur, 2.8)
    if i == 0:
        p.stroke([(92, 90), (106, 108), (114, 124)], 9, fur)
        p.stroke([(93, 88), (110, 108), (116, 124)], 2.2)
    else:
        p.stroke([(92, 90), (116, 88), (124, 64)], 9, fur)
        p.stroke([(94, 94), (120, 92), (129, 66)], 2.2)
        p.ellipse(126, 61, 6, 6, face, 1.0)
    for x in (66, 108):
        p.ellipse(x, 54, 8, 9, fur, 1.0)
        p.ellipse(x, 54, 4, 5, face, 1.0)
    p.shape([(68, 56), (74, 37), (92, 34), (106, 46), (106, 64), (94, 76), (76, 72)], fur, 3.0)
    p.wash([(78, 50), (88, 46), (94, 50), (103, 50), (105, 62), (95, 72), (80, 66)], face, 1.0)
    p.eye(85, 55, 2.8)
    p.eye(98, 55, 2.8)
    p.dot(94, 62, 1.2)
    p.dot(98, 62, 1.2)
    p.stroke([(88, 67), (95, 69), (101, 66)], 1.8)
    return p


def deer(i):
    p = Picture(f"deer_{i}", 180, 210, seed="deer")
    coat, pale = "#b7784a", "#f0e2c6"
    ledge(p, 2, 172, 162)
    for x, c in ((56, WOOD_DARK), (114, WOOD_DARK), (68, coat), (104, coat)):
        p.stroke([(x, 120), (x - 2, 146), (x + 1, 172)], 7, c, 1.0, (0.9, 0.5))
        p.stroke([(x - 2, 170), (x + 3, 173)], 5)
    body = [(40, 108), (52, 94), (80, 98), (108, 92), (128, 108), (118, 128), (88, 132), (56, 130), (42, 122)]
    p.shape(body, coat, 3.2)
    p.shade(body, WOOD_DARK, (0, -1), 0.0, 0.55)
    p.wash([(56, 122), (90, 126), (116, 120), (92, 132), (62, 130)], pale, 0.9)
    p.ellipse(45, 110, 7, 11, pale, 0.95, 20)
    for _ in range(14):
        p.dot(p.rng.uniform(58, 108), p.rng.uniform(102, 116), p.rng.uniform(1.2, 2.4), pale, 0.9)
    if i == 0:
        neck, hx, hy, face = [(114, 106), (126, 86), (132, 66)], 138, 58, 1
    else:
        neck, hx, hy, face = [(114, 106), (122, 84), (122, 64)], 118, 56, -1
    p.stroke(neck, 20, coat, 1.0, (1.0, 0.7), 0.04)
    p.stroke([(x + 9 * face, y + 2) for x, y in neck], 2.6)
    p.stroke([(x - 9 * face, y) for x, y in neck], 2.2)
    muzzle = [(hx - 10 * face, hy - 7), (hx + 8 * face, hy - 9), (hx + 26 * face, hy + 4), (hx + 22 * face, hy + 10), (hx - 6 * face, hy + 9)]
    p.shape(muzzle, coat, 2.6)
    p.dot(hx + 24 * face, hy + 5, 3, INK)
    for ex in (-14, 2):
        p.shape([(hx + ex * face, hy - 6), (hx + (ex - 12) * face, hy - 20), (hx + (ex - 2) * face, hy - 16)], coat, 1.8)
    p.eye(hx + 5 * face, hy - 1, 2.8)
    for dx in (-6, 5):
        base = hx + dx * face
        p.stroke([(base, hy - 9), (base - 3 * face, hy - 28), (base + 6 * face, hy - 44)], 4, WOOD_DARK, 1.0, (1.0, 0.2))
        p.stroke([(base - 2 * face, hy - 24), (base - 12 * face, hy - 35)], 2.8, WOOD_DARK, 1.0, (1.0, 0.1))
        p.stroke([(base + 1 * face, hy - 34), (base + 12 * face, hy - 36)], 2.4, WOOD_DARK, 1.0, (1.0, 0.1))
    return p


def petal(i):
    p = Picture(f"petal_{i}", 24, 24)
    pts = [(3, 17), (6, 7), (15, 3), (20, 4), (17, 8), (21, 10), (17, 18), (9, 21)]
    p.wash(pts, [PINK, "#f6c9cc"][i], 1.0)
    p.shade(pts, RED, (-1, 0.6), 0.0, 0.5)
    p.stroke([(4, 17), (10, 12), (14, 10)], 1.0, RED_DEEP, 0.6)
    p.stroke([(5, 19), (13, 20), (19, 13)], 1.1, RED_DEEP, 0.6)
    return p


def squirrel(i):
    p = Picture(f"squirrel_{i}", 120, 96, seed="squirrel")
    fur, pale = "#9a7256", "#efe0c4"
    sp = 0 if i == 0 else 8
    p.stroke([(36, 48), (20, 46 + sp / 2), (3, 56 - sp)], 17, "#7d5a44", 1.0, (0.7, 0.5))
    web = [(92, 30), (96, 46), (90, 66), (76, 82 - sp), (58, 66), (40, 76 - sp), (30, 52), (38, 36), (42, 14 + sp), (62, 28), (80, 10 + sp)]
    p.shape(web, pale, 2.6)
    body = [(30, 50), (50, 36), (78, 36), (96, 42), (80, 54), (52, 58)]
    p.shape(body, fur, 2.6)
    for a, b in (((74, 40), (82, 9 + sp)), ((50, 40), (40, 13 + sp)), ((74, 50), (78, 84 - sp)), ((46, 52), (38, 79 - sp))):
        p.stroke([a, ((a[0] + b[0]) / 2 + 3, (a[1] + b[1]) / 2), b], 7, fur, 1.0, (1.0, 0.4))
    p.shape([(88, 38), (98, 30), (112, 36), (114, 44), (102, 52), (90, 48)], fur, 2.4)
    p.shape([(94, 32), (92, 21), (101, 30)], fur, 1.6)
    p.eye(103, 39, 3.6)
    p.dot(114, 43, 2, INK)
    return p


def crane(i):
    p = Picture(f"crane_{i}", 190, 160, seed="crane")
    tips = [(62, 6), (40, 62), (60, 150)][i]
    tx, ty = tips
    lift = (ty - 82)
    far = [(108, 76), (tx + 44, 80 + lift * 0.8), (tx + 30, ty + 6), (tx + 62, 80 + lift * 0.45), (122, 80)]
    p.shape(far, "#cfd3cf", 2.2)
    p.stroke([(74, 84), (44, 92), (14, 96)], 3.4, INK, 0.95, (0.9, 0.3))
    p.stroke([(76, 88), (48, 98), (22, 106)], 2.6, INK, 0.9, (0.9, 0.3))
    p.shape([(76, 80), (54, 78), (44, 86), (62, 90), (80, 90)], INK_SOFT, 1.8)
    body = [(132, 80), (116, 72), (92, 72), (72, 82), (90, 92), (114, 92)]
    p.shape(body, WHITE, 2.8)
    p.stroke([(126, 80), (142, 72), (158, 68), (168, 68)], 9, WHITE, 1.0, (0.9, 0.7))
    p.stroke([(126, 76), (142, 68), (158, 63), (170, 64)], 2.2)
    p.stroke([(130, 85), (144, 78), (162, 73)], 3.4, INK, 0.85)
    p.ellipse(170, 68, 8, 6, WHITE, 1.0)
    p.ellipse(169, 63.5, 6, 3, RED, 1.0)
    p.stroke([(175, 68), (189, 72)], 3, GOLD, 1.0, (1.0, 0.1))
    p.eye(172, 67, 1.9)
    near = [(98, 80), (tx + 14, 82 + lift * 0.75), (tx, ty), (tx + 24, 82 + lift * 0.6), (tx + 44, 82 + lift * 0.35), (118, 80)]
    p.shape(near, WHITE, 2.8)
    for k in range(5):
        f = k / 5
        x = tx + 4 + f * 34
        y = ty + (82 - ty) * f * 0.62
        p.stroke([(x + 12, y + (82 - y) * 0.25), (x - 3, y - (2 if lift < 0 else -2))], 4.4, INK, 0.95, (1.0, 0.2))
    return p


def snow(i):
    p = Picture(f"snow_{i}", 30, 30)
    p.glow(15, 15, 14, 14, WHITE, 0.9 if i else 0.55)
    if i == 0:
        for a in range(6):
            r = math.radians(a * 60)
            ex, ey = 15 + math.cos(r) * 12, 15 + math.sin(r) * 12
            p.raw(f'<path d="M15,15 L{ex:.1f},{ey:.1f}" stroke="#7fa3b0" stroke-width="3" stroke-linecap="round"/>')
            p.raw(f'<path d="M15,15 L{ex:.1f},{ey:.1f}" stroke="{WHITE}" stroke-width="1.6" stroke-linecap="round"/>')
    else:
        p.ellipse(15, 15, 6, 5.4, WHITE, 1.0, 30)
        p.stroke([(9, 17), (15, 22), (21, 17)], 1.6, "#7fa3b0", 0.9)
    return p


def eagle(i):
    p = Picture(f"eagle_{i}", 220, 130, seed="eagle")
    dark, mid = "#3d2a1d", "#6d4a30"
    up = -26 if i else 0
    for s in (-1, 1):
        X = lambda v: 110 + s * v
        wing = [(X(8), 56), (X(40), 42 + up * 0.5), (X(74), 36 + up), (X(108), 28 + up * 1.2), (X(96), 46 + up),
                (X(104), 52 + up), (X(86), 58 + up * 0.8), (X(92), 68 + up * 0.7), (X(68), 66 + up * 0.5), (X(40), 74), (X(10), 76)]
        p.shape(wing, mid, 2.8)
        p.shade(wing, dark, (s, -0.3), 0.0, 0.95)
        p.stroke([(X(14), 60), (X(46), 52 + up * 0.5), (X(94), 36 + up)], 3.6, dark, 0.9)
        for k, (ax, ay) in enumerate(((100, 40), (92, 56), (78, 62))):
            p.stroke([(X(ax - 30), ay - 3 + up * 0.6), (X(ax), ay + up * (1 - k * 0.15))], 2.6, INK, 0.8, (1.0, 0.1))
    p.shape([(100, 76), (110, 82), (120, 76), (128, 108), (110, 114), (92, 108)], WHITE, 2.4)
    body = [(110, 44), (124, 58), (122, 76), (110, 90), (98, 76), (96, 58)]
    p.shape(body, dark, 2.8)
    p.shape([(103, 50), (104, 36), (114, 30), (122, 38), (118, 52), (110, 56)], WHITE, 2.2)
    p.shape([(118, 36), (132, 40), (128, 50), (122, 44)], GOLD, 1.6)
    p.eye(116, 39, 2.4)
    return p


def goat(i):
    p = Picture(f"goat_{i}", 170, 170, seed="goat")
    wool = "#eae6da"
    ledge(p, 2, 134, 152)
    for x, c in ((52, "#b9b4a6"), (102, "#b9b4a6"), (64, wool), (92, wool)):
        p.stroke([(x, 92), (x + 1, 112), (x, 134)], 9, c, 1.0, (0.9, 0.6))
        p.stroke([(x - 3, 133), (x + 4, 134)], 5)
    body = [(36, 78), (52, 64), (80, 66), (104, 58), (118, 76), (108, 100), (86, 104), (66, 108), (48, 100)]
    p.shape(body, wool, 3.2)
    p.shade(body, "#7f8b90", (0, 1), 0.0, 0.6)
    for x, y in ((52, 100), (66, 104), (80, 100), (100, 96)):
        p.stroke([(x, y - 6), (x - 2, y + 4), (x - 6, y + 9)], 3.4, wool)
    dy = 8 if i else 0
    p.shape([(100, 66), (110, 40 + dy), (130, 36 + dy), (148, 54 + dy), (146, 64 + dy), (130, 64 + dy), (118, 80)], wool, 2.8)
    p.stroke([(116, 40 + dy), (110, 16 + dy), (90, 14 + dy), (84, 30 + dy)], 8, "#5b5248", 1.0, (1.0, 0.1))
    p.stroke([(124, 40 + dy), (122, 20 + dy), (108, 8 + dy)], 6, "#776b5c", 1.0, (1.0, 0.1))
    p.shape([(116, 46 + dy), (96, 48 + dy), (112, 54 + dy)], wool, 1.8)
    p.eye(130, 48 + dy, 2.8)
    p.stroke([(140, 64 + dy), (142, 78 + dy), (136, 88 + dy)], 5, wool, 1.0, (1.0, 0.1))
    p.stroke([(143, 66 + dy), (146, 76 + dy), (138, 89 + dy)], 1.4)
    p.dot(146, 57 + dy, 2, INK)
    p.stroke([(38, 76), (28, 66), (26, 56)], 7, wool, 1.0, (1.0, 0.1))
    return p


def pictures():
    out = []
    for i in range(2):
        out += [fish_shadow(i), dragonfly(i), strider(i), turtle(i), salmon(i), kingfisher(i), leaf(i), heron(i),
                otter(i), swallow(i), monkey(i), deer(i), petal(i), squirrel(i), snow(i), eagle(i), goat(i)]
    out += [lily_seat(), frog_sit(), frog_leap(), foam(), crane(0), crane(1), crane(2)]
    return out
