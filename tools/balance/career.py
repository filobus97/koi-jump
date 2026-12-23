"""A month of play: 20 minutes a day, drawn from the run bank (bank.py).

    python3 -B career.py              tables for the player profiles
    python3 -B career.py sensitivity  half / twice the scales and run length
    python3 -B career.py days         day by day, one regular player

Prices, achievements, prizes and heights are read from the GDScript files.
"""
import json
import math
import random
import re
import sys
from pathlib import Path

import sim

DAY = 20 * 60.0
MENU = 10.0  # seconds between two runs (game over, name entry, restart)
DAYS = 60
## name: (starting skill, final skill, hours to close 63% of the way). ASSUMED.
PROFILES = {
    "slow": (0.0, 0.45, 4.0),
    "regular": (0.0, 0.80, 2.5),
    # Places like the owner's first run (927 m): between regular and skilled.
    "owner": (0.8, 0.95, 2.5),
    "skilled": (0.5, 1.00, 2.5),
    "collector": (0.8, 0.95, 2.5),
}
## Scales picked up, as a multiple of the bot's. ASSUMED from one data point: the
## owner gained 573 in one 482 m run, about twice what the bots take there.
COLLECTS = {"collector": 1.9}


def array(name, text):
    body = re.search(r"const %s: Array\[\w+\] = \[(.*?)\]" % name, text, re.S).group(1)
    return [float(x) for x in re.findall(r"-?[\d.]+", body)]


def load_rules():
    shop = sim.source("species.gd")
    ids = re.findall(r'&"(\w+)"', re.search(r"const ORDER.*?= \[(.*?)\]", shop, re.S).group(1))
    prices = dict((i, int(p)) for i, p in
                  re.findall(r'&"(\w+)": \["[^"]*", "[^"]*", (\d+),', shop))
    rows = re.findall(
        r'\[&"(\w+)", "([^"]*)", "[^"]*",\s*&"(\w+)", (\d+), (true|false), (true|false), '
        r'&"\w+"(?:, (\d+))?\]', sim.source("achievements.gd"))
    awards = [dict(id=r[0], title=r[1], stat=r[2], target=int(r[3]), per_run=r[4] == "true",
                   reward=int(r[6] or 0)) for r in rows]
    five = re.findall(r'&"(\w+)"', re.search(r"const FIVE_FISH.*?= \[(.*?)\]", shop, re.S).group(1))
    mystery = re.findall(r'&"(\w+)"', re.search(r"const MYSTERY_IDS.*?= \[(.*?)\]", shop, re.S).group(1))
    return dict(
        shop=[(i, prices[i]) for i in ids[1:]], awards=awards, five=five, mystery=mystery,
        places=array("START_HEIGHTS", sim.source("biomes.gd"))[1:],
        stages=array("EVOLUTION_HEIGHTS", sim.source("config.gd"))[1:])


BANK = json.loads(Path(__file__).with_name("bank.json").read_text())


def skill_at(profile, hours):
    start, end, tau = PROFILES[profile]
    return end - (end - start) * math.exp(-hours / tau)


def career(rules, profile, seed, scale_factor=1.0, time_factor=1.0, days=DAYS, start=0):
    """Returns (events, days_log). Events: (day, kind, name, seconds played)."""
    rng = random.Random(seed)
    keys = BANK["keys"]
    life = {}
    best_h = 0
    collected = bonus = spent = 0
    wallet = start  # golden scales carried over from an earlier build
    owned = []
    unlocked = set()
    reached = set()
    events = []
    log = []
    played = 0.0
    shop = list(rules["shop"])

    for day in range(1, days + 1):
        left = DAY
        runs = 0
        while left > 0:
            # Practice counts play, not menus.
            level = skill_at(profile, played / 3600.0) * 10 + rng.uniform(-0.5, 0.5)
            pool = BANK["runs"][min(max(int(round(level)), 0), 10)]
            r = dict(zip(keys, rng.choice(pool)))
            for k in r:
                if k != "scale":
                    r[k] = r[k] * time_factor
            r["scale"] = r["scale"] * scale_factor * time_factor * COLLECTS.get(profile, 1.0)
            r["scale"] = int(r["scale"] + rng.random())
            runs += 1
            left -= r["t"] + MENU
            played += r["t"] + MENU
            collected += r["scale"]

            run_stats = dict(r, height=r["h"], runs=1 if r["h"] > 0 else 0,
                             beat_best=1 if best_h > 20 and r["h"] > best_h else 0)
            for k, v in run_stats.items():
                life[k] = life.get(k, 0) + v
            best_h = max(best_h, r["h"])

            def event(kind, name):
                events.append((day, kind, name, played))

            for kind in ("places", "stages"):
                for i, h in enumerate(rules[kind]):
                    if r["h"] >= h and (kind, i) not in reached:
                        reached.add((kind, i))
                        event(kind[:-1], "%d m" % h)

            # Buy the cheapest thing not yet owned as soon as it is affordable.
            while shop and wallet + collected + bonus - spent >= shop[0][1]:
                fish, price = shop.pop(0)
                spent += price
                owned.append(fish)
                event("buy", fish)

            found = True
            while found:
                found = False
                for a in rules["awards"]:
                    if a["id"] in unlocked:
                        continue
                    stat = a["stat"]
                    if stat == "fish_bought":
                        value = len(owned)
                    elif stat == "species_owned":
                        value = len(set(owned) & set(rules["five"]))
                    elif stat == "mystery_owned":
                        value = len(set(owned) & set(rules["mystery"]))
                    elif a["per_run"]:
                        value = run_stats.get(stat, 0)
                    else:
                        value = life.get(stat, 0)
                    if value >= a["target"]:
                        unlocked.add(a["id"])
                        bonus += a["reward"]
                        event("award", a["id"])
                        found = True
        log.append(dict(day=day, runs=runs, best=best_h, collected=collected, bonus=bonus,
                        spent=spent, owned=len(owned), awards=len(unlocked),
                        skill=skill_at(profile, played / 3600.0)))
    return events, log


def pct(values, p):
    values = sorted(values)
    return values[min(int(p * len(values)), len(values) - 1)]


def many(rules, profile, n=200, **kw):
    """For each event: list of (day, hours) over n careers (day DAYS+1 if never)."""
    all_runs = [career(rules, profile, s, **kw) for s in range(n)]
    table = {}
    order = [("buy", f) for f, _ in rules["shop"]]
    order += [("stage", "%d m" % h) for h in rules["stages"]]
    order += [("place", "%d m" % h) for h in rules["places"]]
    order += [("award", a["id"]) for a in rules["awards"]]
    for key in order:
        table[key] = []
    for events, _ in all_runs:
        seen = {(e[1], e[2]): (e[0], e[3] / 3600.0) for e in events}
        for key in order:
            table[key].append(seen.get(key, (DAYS + 1, 99.0)))
    return table, all_runs


def summary(rules, profile, **kw):
    table, runs = many(rules, profile, **kw)
    last_buy = ("buy", rules["shop"][-1][0])
    done = []
    gaps = []
    share = []
    for events, log in runs:
        # "Empty Pockets" needs a deliberate run without scales: the bots never try.
        full = len(rules["shop"]) + len(rules["awards"]) + len(rules["places"]) + len(rules["stages"])
        missing = full - sum((e[1], e[2]) != ("award", "pure_100") for e in events) - 1
        end = events[-1][0] if missing <= 0 else DAYS + 1
        done.append(end)
        days = sorted({e[0] for e in events})
        gaps.append(max([b - a for a, b in zip(days, days[1:]) if b <= min(end, 30)] or [0]))
        month = log[29]
        share.append(month["bonus"] / max(1, month["bonus"] + month["collected"]))
    return table, dict(
        first_buy=pct([d for d, _ in table[("buy", rules["shop"][0][0])]], 0.5),
        last_buy=[pct([d for d, _ in table[last_buy]], p) for p in (0.1, 0.5, 0.9)],
        all_done=[pct(done, p) for p in (0.1, 0.5, 0.9)],
        longest_gap_days=[pct(gaps, p) for p in (0.5, 0.9)],
        prize_share=round(pct(share, 0.5), 2),
        month_collected=pct([log[29]["collected"] for _, log in runs], 0.5),
        month_bonus=pct([log[29]["bonus"] for _, log in runs], 0.5),
    )


if __name__ == "__main__":
    rules = load_rules()
    mode = sys.argv[1] if len(sys.argv) > 1 else "tables"
    if mode == "sensitivity":
        for label, kw in [("as modelled", {}), ("half the scales", {"scale_factor": 0.5}),
                          ("twice the scales", {"scale_factor": 2.0}),
                          ("runs half as long", {"time_factor": 0.5}),
                          ("runs twice as long", {"time_factor": 2.0})]:
            table, s = summary(rules, "regular", n=100, **kw)
            never = [n for (k, n), v in table.items() if pct([d for d, _ in v], 0.5) > 30]
            print(label, s, "\n   not reached by day 30:", " ".join(never) or "-")
    elif mode == "days":
        events, log = career(rules, "regular", int(sys.argv[2]) if len(sys.argv) > 2 else 1)
        for row in log[:35]:
            names = ["%s:%s" % (e[1], e[2]) for e in events if e[0] == row["day"]]
            print(row["day"], "runs %d best %d skill %.2f scales %d+%d" % (row["runs"], row["best"],
                  row["skill"], row["collected"], row["bonus"]), " ".join(names))
    else:
        for profile in PROFILES:
            table, s = summary(rules, profile)
            print("\n==", profile, s)
            for (kind, name), values in table.items():
                print("%-6s %-20s day %3d (%3d-%3d)  %5.1f h" % (kind, name,
                      pct([d for d, _ in values], 0.5), pct([d for d, _ in values], 0.1),
                      pct([d for d, _ in values], 0.9), pct([h for _, h in values], 0.5)))
