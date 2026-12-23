"""Headless port of the Koi Jump run: physics, level generator and player bots.

Ported from scripts/config.gd, player.gd, game.gd, level_generator.gd,
platform.gd and pickup.gd. Numbers that live in those files are read from them
where possible. Bots are NOT people: see docs/BALANCE.md.
"""
import math
import random
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def source(name):
    return (ROOT / "scripts" / name).read_text()


def vector(name, text):
    x, y = re.search(r"const %s := Vector2\(([\d.]+), ([\d.]+)\)" % name, text).groups()
    return float(x), float(y)


def constants(name):
    """Plain number constants of a GDScript file."""
    found = re.findall(r"^const (\w+) := (-?[\d.]+)\s*$", source(name), re.M)
    return {key: float(value) for key, value in found}


C = constants("config.gd")
G = constants("level_generator.gd")
P = constants("player.gd")
M = constants("game.gd")
F = constants("platform.gd")

WIDTH = C["WORLD_WIDTH"]
GRAVITY = C["GRAVITY"]
JUMP = C["JUMP_VELOCITY"]
SPRING = C["SPRING_VELOCITY"]
MOVE = C["MOVE_SPEED"]
ACCEL = C["MOVE_ACCEL"]
SLIP_ACCEL = C["SLIP_ACCEL"]
SLIP_TIME = C["SLIP_TIME"]
CHARM_TIME = C["CHARM_DURATION"]
CHARM_SPEED = C["CHARM_SPEED"]
MAX_GAP = C["MAX_SAFE_GAP"]
PPM = C["PIXELS_PER_METER"]
MAX_DIFF_H = C["MAX_DIFFICULTY_HEIGHT"]
VALUES = [int(v) for v in re.search(r"const SCALE_VALUES: Array\[int\] = \[(.*?)\]",
                                    source("config.gd")).group(1).split(",")]
PLACES = [float(v) for v in re.search(r"const START_HEIGHTS: Array\[float\] = \[(.*?)\]",
                                      source("biomes.gd"), re.S).group(1).split(",") if v.strip()]
SHINING = int(C["SHINING_FACTOR"])
TRIPLE = int(C["TRIPLE_FACTOR"])
TRIPLE_GAP = vector("TRIPLE_GAP", source("level_generator.gd"))
SHINE_GAP = vector("SHINING_GAP", source("level_generator.gd"))
SHINE_OFFSET = vector("SHINING_OFFSET", source("level_generator.gd"))
SHINE_RISE = vector("SHINING_RISE", source("level_generator.gd"))
TERMINAL = P["TERMINAL_FALL_SPEED"]
FEET = P["FEET_OFFSET"]
HALF = P["HALF_WIDTH"]
DT = 1.0 / 60.0
## 720x1280 design with stretch "expand": a tall phone shows more.
VIEW_H = 1520.0

ROCK, LILY, LOG, CRUMBLE, WET = range(5)
HALF_WIDTHS = [62.0, 52.0, 78.0, 56.0, 62.0]
LOTUS, CHARM, SCALE = range(3)
RADIUS = [30.0, 26.0, 20.0]

# Bot skill anchors: 0 = new player, 0.5 = regular, 1 = skilled. ASSUMPTIONS,
# tuned so that median runs match the targets in docs/BALANCE.md.
#        react  aim   lapse  lead  greed  tilt
SKILLS = {
    0.0: (0.30, 40.0, 0.075, 0.20, 0.35),
    0.5: (0.20, 28.0, 0.030, 0.65, 0.55),
    1.0: (0.12, 18.0, 0.012, 0.95, 0.70),
}
PERFECT = (0.0, 0.0, 0.0, 1.0, 0.3)


## Share of the shining scales a player tries to fetch. ASSUMED.
TEMPT = 0.6


def place_of(height_m):
    return max(i for i, start in enumerate(PLACES) if height_m >= start)


def skill_params(s):
    lo, hi = (0.0, 0.5) if s <= 0.5 else (0.5, 1.0)
    t = min(max((s - lo) / 0.5, 0.0), 1.0)
    out = []
    for a, b in zip(SKILLS[lo], SKILLS[hi]):
        # Error sizes and rates move geometrically, so each step feels alike.
        out.append(a * (b / a) ** t if a > 0 and b > 0 else a + (b - a) * t)
    return tuple(out)


class Platform:
    __slots__ = ("kind", "x", "y", "hw", "vx", "active", "lotus")

    def __init__(self, kind, x, y, hw, vx):
        self.kind, self.x, self.y, self.hw, self.vx = kind, x, y, hw, vx
        self.active = True
        self.lotus = False


class Level:
    """level_generator.gd, same odds and order of rolls."""

    def __init__(self, rng):
        self.r = rng
        self.platforms = []
        self.pickups = []  # [kind, x, y, active, cooldown, value, shining]
        self.dry = 0
        self.next_shining = G["SHINING_MIN_HEIGHT"] + rng.random() * SHINE_GAP[1]
        self.perch_y = None
        self.next_triple = G["TRIPLE_MIN_HEIGHT"] + rng.random() * (TRIPLE_GAP[1] - TRIPLE_GAP[0])
        self.count = 0
        self.last_kind = -1
        self.last_charm = -1000.0
        self.safe_gaps = []
        y = 60.0
        self._platform(ROCK, WIDTH * 0.5, y, 0.0)
        self.last_x = WIDTH * 0.5
        self.last_kind = ROCK
        self.next_y = y - self._gap(0.0)
        top = -C["DESIGN_HEIGHT"] - G["SPAWN_MARGIN"]
        while self.next_y > top:
            self._place()

    def update(self, top, bottom):
        while self.next_y > top - G["SPAWN_MARGIN"]:
            self._place()
        limit = bottom + G["RECYCLE_MARGIN"]
        self.platforms = [p for p in self.platforms if p.y <= limit]
        self.pickups = [k for k in self.pickups if k[2] <= limit and (k[3] or k[0] == LOTUS)]

    def _gap(self, d):
        gap = (G["GAP_EASY"] + (MAX_GAP - G["GAP_EASY"]) * d) * self.r.uniform(0.7, 1.0)
        return min(max(gap, G["GAP_MIN"]), MAX_GAP)

    def _place(self):
        r = self.r
        y = self.next_y
        h = max(0.0, -y) / PPM
        intro = self.count < G["INTRO_COUNT"]
        d = 0.0 if intro else min(max(h / MAX_DIFF_H, 0.0), 1.0)
        kind = self._kind(d, h, intro)
        x = self._x_away(self.last_x)
        plat = self._platform(kind, x, y, d)
        if self.perch_y is not None and h >= self.next_shining:
            self._shining(self.last_x, self.perch_y, x)
            self.next_shining = h + r.uniform(*SHINE_GAP)
        count = len(self.pickups)
        self._pickups(plat, x, y, h, intro)
        lotus = len(self.pickups) > count and self.pickups[-1][0] == LOTUS
        self.perch_y = y if not intro and kind in (ROCK, LILY) and not lotus else None
        gap = self._gap(d)
        if not intro and h > G["CRUMBLE_MIN_HEIGHT"] and gap >= 110.0 \
                and r.random() < 0.08 + 0.27 * d:
            cy = y - gap * r.uniform(0.4, 0.6)
            self._platform(CRUMBLE, self._x_away(x), cy, d)
        self.safe_gaps.append(gap)
        self.last_x = x
        self.last_kind = kind
        self.count += 1
        self.next_y = y - gap

    def _kind(self, d, h, intro):
        rock = 60.0 - 35.0 * d
        lily = 30.0 - 10.0 * d
        log = wet = 0.0
        if not intro:
            if h >= G["LOG_MIN_HEIGHT"]:
                log = 8.0 + 20.0 * d
            if h >= G["WET_MIN_HEIGHT"] and self.last_kind != WET:
                wet = 6.0 + 16.0 * d
        roll = self.r.random() * (rock + lily + log + wet)
        if roll < rock:
            return ROCK
        roll -= rock
        if roll < lily:
            return LILY
        roll -= lily
        if roll < log:
            return LOG
        return WET if wet > 0.0 else ROCK

    def _x_away(self, other):
        lo = G["PLACE_HALF_WIDTH"] + G["EDGE_MARGIN"]
        hi = WIDTH - lo
        x = self.r.uniform(lo, hi)
        for _ in range(4):
            if abs(x - other) >= G["MIN_X_DISTANCE"]:
                break
            x = self.r.uniform(lo, hi)
        return x

    def _platform(self, kind, x, y, d):
        hw = HALF_WIDTHS[kind] + self.r.uniform(-6.0, 6.0)
        vx = 0.0
        if kind == LOG:
            x = min(max(x, hw), WIDTH - hw)
            speed = F["LOG_SPEED_MIN"] + (F["LOG_SPEED_MAX"] - F["LOG_SPEED_MIN"]) * d
            vx = speed if self.r.random() < 0.5 else -speed
        p = Platform(kind, x, y, hw, vx)
        self.platforms.append(p)
        return p

    def _pickup(self, kind, x, y, value=0, shining=False):
        self.pickups.append([kind, x, y, True, 0.0, value, shining])

    def _gold(self, x, y, shining=False, triple=False):
        value = VALUES[place_of(max(0.0, -y) / PPM)] * (SHINING if shining else 1)
        value *= TRIPLE if triple else 1
        self._pickup(SCALE, x, y, value, shining)

    def _shining(self, x, y, next_x):
        offset = self.r.uniform(*SHINE_OFFSET)
        side = -1.0 if next_x > x else 1.0
        if not 30.0 <= x + side * offset <= WIDTH - 30.0:
            side = -side
        sx = min(max(x + side * offset, 30.0), WIDTH - 30.0)
        self._gold(sx, y - self.r.uniform(*SHINE_RISE), True)

    def _scale_above(self, x, y, triple=False):
        sx = min(max(x + self.r.uniform(-30.0, 30.0), 30.0), WIDTH - 30.0)
        self._gold(sx, y - self.r.uniform(70.0, 120.0), triple=triple)

    def _pickups(self, plat, x, y, h, intro):
        r = self.r
        cx = min(max(x, 30.0), WIDTH - 30.0)
        if intro:
            if self.count > 0 and r.random() < G["INTRO_SCALE_CHANCE"]:
                self._scale_above(x, y)
            return
        if h > G["CHARM_MIN_HEIGHT"] and h - self.last_charm >= G["CHARM_MIN_SPACING"] \
                and r.random() < G["CHARM_CHANCE"]:
            self._pickup(CHARM, cx, y - 110.0)
            self.last_charm = h
            return
        if plat.kind in (ROCK, LILY) and r.random() < G["LOTUS_CHANCE"]:
            self._pickup(LOTUS, x + r.uniform(-25.0, 25.0), y - 18.0)
            plat.lotus = True
            return
        self.dry += 1
        low, high = G["SCALE_CHANCE_LOW"], G["SCALE_CHANCE_HIGH"]
        chance = low + (high - low) * min(max(h / G["SCALE_THIN_HEIGHT"], 0.0), 1.0)
        if r.random() < chance or self.dry >= G["SCALE_MAX_DRY"]:
            self.dry = 0
            if r.random() < G["SCALE_LINE_CHANCE"]:
                base = y - r.uniform(70.0, 90.0)
                for i in range(3):
                    self._gold(cx, base - 45.0 * i)
            elif h >= self.next_triple:
                self.next_triple = h + r.uniform(*TRIPLE_GAP)
                self._scale_above(x, y, True)
            else:
                self._scale_above(x, y)


def offer(height_m, seed):
    """Value of all the golden scales a level has below height_m (none taken)."""
    level = Level(random.Random(seed))
    seen = {}  # keeps recycled pickups alive, so ids stay unique
    climbed = 0.0
    while climbed <= (height_m + 20.0) * PPM:
        level.update(-climbed - 640.0, -climbed + 640.0)
        for k in level.pickups:
            if k[0] == SCALE and -k[2] < height_m * PPM:
                seen[id(k)] = k
        climbed += 320.0
    return sum(k[5] for k in seen.values())


def reach(t, v0, accel):
    """Distance covered in time t towards a side, starting at speed v0."""
    ramp = min(max((MOVE - v0) / accel, 0.0), t)
    return v0 * ramp + 0.5 * accel * ramp * ramp + MOVE * (t - ramp)


def predict(p, when, lead):
    """Where a platform will be, as far as the bot can tell (logs bounce)."""
    if not p.vx or lead <= 0.0:
        return p.x
    lo, span = p.hw, WIDTH - 2 * p.hw
    at = (p.x - lo + p.vx * when * lead) % (2 * span)
    return lo + (at if at <= span else 2 * span - at)


def wrap_delta(a, b):
    """Shortest signed distance from a to b round the column."""
    return (b - a + WIDTH * 0.5) % WIDTH - WIDTH * 0.5


class Bot:
    def __init__(self, params, rng, tempt=TEMPT):
        self.tempt = tempt
        self.shine = None
        self.seen = {}  # shining pickup -> will this player go for it?
        self.react, self.aim, self.lapse, self.lead, self.greed = params
        self.r = rng
        self.target = None
        self.scale = None
        self.higher = None
        self.error = 0.0
        self.wait = 0.0
        self.launch = 0.0  # feet height of the last landing

    def bounced(self, feet):
        """A new jump: the choice takes a reaction time to happen."""
        self.wait = self.react
        self.launch = feet
        if self.r.random() < self.lapse:
            # A slip of attention: late, and aiming badly.
            self.wait += self.r.uniform(0.3, 0.9)
            self.error = self.r.gauss(0.0, 160.0)
        else:
            self.error = self.r.gauss(0.0, self.aim)
        self.pending = True

    def wants(self, k):
        key = id(k)
        if key not in self.seen:
            self.seen[key] = self.r.random() < self.tempt
        return self.seen[key]

    def look_for_shine(self, x, y, vx, vy, level, accel):
        if vy >= 0:
            return None
        apex = y - vy * vy / (2 * GRAVITY)
        for k in level.pickups:
            # Also one already passed on the way up: it can be met coming down.
            if not k[6] or not k[3] or not (apex - 25.0 <= k[2] < self.launch - 60.0):
                continue
            if not self.wants(k):
                continue
            # Time until the koi has passed this height again, on the way down.
            fall = max(k[2] - apex, 0.0)
            t = -vy / GRAVITY + math.sqrt(2 * fall / GRAVITY)
            delta = wrap_delta(x, k[1])
            if abs(delta) - 40.0 <= reach(max(t - 0.05, 0.0), vx if delta >= 0 else -vx, accel):
                return k
        return None

    def plan(self, x, y, vx, vy, level, bottom, slipping):
        feet = y + FEET
        rise = vy * vy / (2 * GRAVITY) if vy < 0 else 0.0
        apex = feet - rise
        up = -vy / GRAVITY if vy < 0 else 0.0
        accel = SLIP_ACCEL if slipping else ACCEL
        self.higher = None
        shines = [k for k in level.pickups if k[6] and k[3] and k[2] < feet - 60.0
                  and self.wants(k)]
        best = None
        best_score = -1e9
        for p in level.platforms:
            if not p.active or p.y < apex + 12.0 or p.y > bottom:
                continue
            if vy >= 0 and p.y < feet:
                continue
            fall = p.y - apex if vy < 0 else p.y - feet
            v0 = 0.0 if vy < 0 else vy
            t = up + (-v0 + math.sqrt(v0 * v0 + 2 * GRAVITY * fall)) / GRAVITY
            px = predict(p, t, self.lead)
            delta = wrap_delta(x, px)
            dist = abs(delta)
            if p.y < self.launch - 20.0 and (self.higher is None or p.y > self.higher.y):
                self.higher = p
            v0 = vx if delta >= 0 else -vx
            if dist - p.hw > reach(max(t - 0.05, 0.0), v0, accel):
                continue
            # Higher is better; far, moving, breaking or wet ones less so.
            score = (bottom - p.y) - 0.35 * dist - abs(p.vx) * 0.3
            score += 400.0 if p.y < self.launch - 20.0 else 0.0
            # The platform a wanted shining scale hangs by is worth the stop.
            for k in shines:
                if 140.0 < p.y - k[2] < 250.0 and abs(p.x - k[1]) <= SHINE_OFFSET[1] + 10.0:
                    score += 600.0
            score -= (p.kind == CRUMBLE) * 40.0 + (p.kind == WET) * 30.0 - p.lotus * 90.0
            if score > best_score:
                best, best_score = p, score
        self.target = best
        self.scale = None
        self.shine = self.look_for_shine(x, y, vx, vy, level, accel)
        if self.shine is not None or best is None or self.r.random() > self.greed:
            return
        top = min(apex - FEET, y)
        for k in level.pickups:
            if k[0] == LOTUS or k[6] or not k[3] or not (top - 20.0 <= k[2] < y):
                continue
            # Worth it only if both the pickup and the platform stay in reach.
            a = abs(wrap_delta(x, k[1]))
            b = abs(wrap_delta(k[1], best.x))
            t_up = (-vy - math.sqrt(max(vy * vy - 2 * GRAVITY * (y - k[2]), 0.0))) / GRAVITY if vy < 0 else 9.0
            fall = best.y - apex
            total = up + math.sqrt(2 * max(fall, 0.0) / GRAVITY)
            if a - 45.0 <= reach(t_up, 0.0, accel) \
                    and b - best.hw <= reach(max(total - t_up - 0.08, 0.0), 0.0, accel):
                self.scale = k
                break

    def axis(self, x, y, vx, vy, level, bottom, slipping):
        if self.wait > 0.0:
            self.wait -= DT
            return None  # keeps what it was doing
        t = self.target
        if self.pending or t is None or not t.active or (vy > 0 and y + FEET > t.y + 4.0):
            self.pending = False
            self.plan(x, y, vx, vy, level, bottom, slipping)
            t = self.target
        k = self.shine
        if k is not None:
            if k[3] and not (vy > 0 and y > k[2] + 35.0):
                return steer(x, (k[1] + self.error) % WIDTH, SLIP_ACCEL if slipping else ACCEL)
            # Got it or missed it: find the way on from here.
            self.seen[id(k)] = False
            self.plan(x, y, vx, vy, level, bottom, slipping)
            t = self.target
        if self.scale is not None:
            k = self.scale
            if not k[3] or y < k[2] - 10.0 or vy > 0:
                self.scale = None
            else:
                return steer(x, k[1])
        if t is None:
            return 0.0
        tx = t.x
        high = self.higher
        if high is not None and t.y >= self.launch - 20.0 and vy > 0:
            # Nothing above is in reach from a standstill: take a run-up and
            # leave the platform already moving, as a player would.
            left = (t.y - (y + FEET)) / max(vy, 1.0)
            if left < 0.12 and abs(wrap_delta(x, t.x)) < t.hw * 0.6:
                return 1.0 if wrap_delta(x, high.x) > 0 else -1.0
        if t.kind == LOG:
            fall = max(t.y - (y + FEET), 0.0)
            when = (-vy + math.sqrt(vy * vy + 2 * GRAVITY * fall)) / GRAVITY
            tx = predict(t, when, self.lead)
        return steer(x, (tx + self.error) % WIDTH, SLIP_ACCEL if slipping else ACCEL)


def steer(x, target, accel=ACCEL):
    """The proportional rule of touch steering (steering.gd), with wrap, and
    braking early enough to stop when the grip is weak (wet rock)."""
    delta = wrap_delta(x, target)
    goal = min(abs(delta) / 90.0, 1.0, math.sqrt(2 * accel * abs(delta)) / MOVE * 0.8)
    return math.copysign(goal, delta)


def run(params, seed, max_seconds=1800.0, max_height=None, tempt=TEMPT):
    """One run. Returns the counters game.gd reports."""
    rng = random.Random(seed)
    level = Level(rng)
    bot = Bot(params, random.Random(seed * 7919 + 1), tempt)
    x, y, vx, vy = WIDTH * 0.5, 0.0, 0.0, -JUMP
    bot.bounced(y + FEET)
    cam = -VIEW_H * 0.25
    slip = charm = 0.0
    axis = 0.0
    time = 0.0
    out = dict(h=0, scale=0, bounce=0, lotus=0, charm=0, wet_rock=0, crumble=0, wrap=0,
               pure_height=0, shining=0, shining_value=0)
    by_place = [[0.0, 0] for _ in PLACES]  # seconds and value collected there
    height = 0.0
    while time < max_seconds:
        time += DT
        by_place[place_of(height)][0] += DT
        prev_feet = y + FEET
        bottom = cam + VIEW_H * 0.5
        wanted = bot.axis(x, y, vx, vy, level, bottom + M["FALL_MARGIN"], slip > 0.0)
        if wanted is not None:
            axis = wanted
        accel = ACCEL
        if slip > 0.0:
            accel = SLIP_ACCEL
            slip = max(0.0, slip - DT)
        goal = axis * MOVE
        vx = min(vx + accel * DT, goal) if goal > vx else max(vx - accel * DT, goal)
        if charm > 0.0:
            vy = -CHARM_SPEED
            charm -= DT
            if charm <= 0.0:
                charm = 0.0
                vy = -JUMP
                bot.bounced(y + FEET)
        else:
            vy = min(vy + GRAVITY * DT, TERMINAL)
        x += vx * DT
        y += vy * DT
        if x < 0.0 or x >= WIDTH:
            x %= WIDTH
            out["wrap"] += 1

        for p in level.platforms:
            if p.vx and p.active:
                p.x += p.vx * DT
                if p.x <= p.hw:
                    p.x, p.vx = p.hw, abs(p.vx)
                elif p.x >= WIDTH - p.hw:
                    p.x, p.vx = WIDTH - p.hw, -abs(p.vx)

        feet = y + FEET
        falling = vy > 0.0 and charm <= 0.0
        fired = False
        for k in level.pickups:
            if k[4] > 0.0:
                k[4] -= DT
                if k[4] <= 0.0:
                    k[3] = True
            if not k[3] or abs(y - k[2]) > 90.0:
                continue
            if k[0] == LOTUS:
                top = k[2] - RADIUS[LOTUS] * 0.5
                if falling and abs(x - k[1]) <= RADIUS[LOTUS] + HALF * 0.5 \
                        and prev_feet <= top + M["LOTUS_TOLERANCE"] and feet >= top:
                    vy = -SPRING
                    k[3], k[4] = False, 0.15
                    fired = True
                    out["lotus"] += 1
                    bot.bounced(y + FEET)
            elif math.hypot(x - k[1], y - k[2]) < RADIUS[k[0]] + M["COLLECT_REACH"]:
                k[3] = False
                if k[0] == CHARM:
                    charm = CHARM_TIME
                    out["charm"] += 1
                else:
                    out["scale"] += k[5]
                    by_place[place_of(max(0.0, -k[2]) / PPM)][1] += k[5]
                    if k[6]:
                        out["shining"] += 1
                        out["shining_value"] += k[5]

        if not fired and falling:
            best = None
            for p in level.platforms:
                if not p.active or prev_feet > p.y + M["LAND_TOLERANCE"] or feet < p.y:
                    continue
                if abs(x - p.x) > p.hw + HALF * 0.5:
                    continue
                if best is None or p.y < best.y:
                    best = p
            if best is not None:
                y = best.y - FEET
                vy = -JUMP
                out["bounce"] += 1
                if best.kind == CRUMBLE:
                    best.active = False
                    out["crumble"] += 1
                elif best.kind == WET:
                    slip = SLIP_TIME
                    out["wet_rock"] += 1
                bot.bounced(y + FEET)

        cam = min(cam, y - M["CAMERA_LEAD"])
        level.update(cam - VIEW_H * 0.5, cam + VIEW_H * 0.5)
        if -y / PPM > height:
            height = -y / PPM
            if out["scale"] == 0:
                out["pure_height"] = int(height)
        if y > cam + VIEW_H * 0.5 + M["FALL_MARGIN"]:
            break
        if max_height and height >= max_height:
            break
    out["places"] = by_place
    out["h"] = int(height)
    out["t"] = round(time, 2)
    out["max_gap"] = max(level.safe_gaps)
    return out
