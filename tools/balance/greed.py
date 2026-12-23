"""Greed against height, and scale income by place.

    python3 -B greed.py [runs]      (about a minute on three cores; more runs, less noise)
    python3 -B greed.py offer [metres] [levels]   scales on offer below a height

The same runs (same seeds) are played by bots that ignore shining scales and by
bots that go for every one.
"""
import sys
from multiprocessing import Pool

import sim


def play(args):
    skill, tempt, count = args
    params = sim.skill_params(skill)
    return [sim.run(params, 7000000 + i, tempt=tempt) for i in range(count)]


def middle(values):
    return sorted(values)[len(values) // 2]


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "offer":
        height = float(sys.argv[2]) if len(sys.argv) > 2 else 482.0
        levels = int(sys.argv[3]) if len(sys.argv) > 3 else 400
        found = sorted(sim.offer(height, seed) for seed in range(levels))
        print("on offer below %d m, %d levels: median %d, p90 %d, max %d" % (
            height, levels, middle(found), found[len(found) * 9 // 10], found[-1]))
        sys.exit()
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 200
    jobs = [(s, t, count) for s in (0.0, 0.5, 0.8, 1.0) for t in (0.0, 1.0)]
    with Pool(3) as pool:
        data = pool.map(play, jobs, chunksize=1)
    print("skill shine  income/run  per min  median m  mean m  mean s  shining/run  per shining every s")
    places = [[0.0, 0] for _ in sim.PLACES]
    for (skill, tempt, _), runs in zip(jobs, data):
        n = len(runs)
        value = sum(r["scale"] for r in runs)
        secs = sum(r["t"] for r in runs)
        got = sum(r["shining"] for r in runs)
        print("%.1f %5s %11.1f %8.1f %9d %7.0f %7.0f %12.2f %8.0f" % (
            skill, "all" if tempt else "none", value / n, 60 * value / secs,
            middle([r["h"] for r in runs]), sum(r["h"] for r in runs) / n, secs / n,
            got / n, secs / max(got, 1)))
        for r in runs:
            for total, one in zip(places, r["places"]):
                total[0] += one[0]
                total[1] += one[1]
    print("income per minute by place:",
          " ".join("%.0f:%.0f" % (start, 60 * v / s) if s else "-"
                   for start, (s, v) in zip(sim.PLACES, places)))
