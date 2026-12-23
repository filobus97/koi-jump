"""Play many single runs at eleven skill levels and keep them in bank.json.

    python3 -B bank.py [runs_per_level]   (about a minute on three cores)
"""
import json
import sys
from multiprocessing import Pool
from pathlib import Path

import sim

LEVELS = [i / 10 for i in range(11)]
OUT = Path(__file__).with_name("bank.json")
KEYS = ["t", "h", "scale", "bounce", "lotus", "charm", "wet_rock", "crumble", "wrap", "pure_height",
        "shining", "shining_value"]


def level(args):
    skill, count = args
    params = sim.skill_params(skill)
    runs = []
    for i in range(count):
        r = sim.run(params, int(skill * 10) * 100000 + i)
        runs.append([r[k] for k in KEYS])
    return runs


if __name__ == "__main__":
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 500
    with Pool(3) as pool:
        data = pool.map(level, [(s, count) for s in LEVELS], chunksize=1)
    OUT.write_text(json.dumps({"keys": KEYS, "runs": data}, separators=(",", ":")))
    print("skill  median s  p90 s  median m  p90 m  scales/run  scales/min")
    for skill, runs in zip(LEVELS, data):
        n = len(runs)
        t = sorted(r[0] for r in runs)
        h = sorted(r[1] for r in runs)
        scales = sum(r[2] for r in runs)
        print("%.1f %9.0f %7.0f %8d %7d %9.1f %10.1f" % (skill, t[n // 2], t[n * 9 // 10],
              h[n // 2], h[n * 9 // 10], scales / n, 60 * scales / sum(t)))
