# Koi Jump – balance

Apart from the data points below, every number here comes from a simulation
with bot players, not from real people. Treat days, hours and incomes as planning
values until play data exists.

## One real player

One player, the owner, so far:

- reached **927 m** in the first run of a build where every scale was worth 1,
  and had almost 1000 scales on the first day (runs and purchases unknown);
- later **gained 573 scales in one run of 482 m** and found that too much.
  That build had, below 482 m, a median of 482 scales on offer (400 generated
  levels, 9 in 10 under 537, most 595). The bots take about 43 % of what is on
  offer, so this player takes about **twice as much as they do**, plus prizes.
  The current level offers 257 there (9 in 10 under 292, most 329);
  `greed.py offer 482` repeats the check.

So the owner is a keen collector. Profiles used below: "owner" (bot skill 0.8
rising to 0.95) and **"collector"**: the same skill with 1.9 times the scales,
**assumed from this one data point**. Slower players must still get their month.

## Targets

| What | Target |
|---|---|
| Run length (median) | new player 30–60 s, regular about 2 min, skilled 3–5 min |
| One sitting / one day | 5–7 minutes / about 20 minutes |
| Everything available | at most 50 days for a regular player; a keen collector like the owner not before about three weeks |
| Pickups in a run of about 480 m | median 100–115, 9 runs in 10 under 150 |
| First run of about 480 m on an empty save, prizes included | normally under 250 |
| One good run | buys no more than the first colour |
| Shop, first days | 1–2 colours on day 1 for skilled players |
| First purchase | day 1, also for a beginner |
| Achievement prizes | 20–35 % of all golden scales earned, small on the first day |
| Longest stretch without any reward | about 3 days |

No daily bonus, streak or waiting timer.

## Sources

Read on 2026-12-23 as **search summaries only**: the pages could not be opened.

| Source | Date (data) | Says | Quality |
|---|---|---|---|
| [GameAnalytics 2026 benchmarks](https://www.gameanalytics.com/reports/2026-mobile-pc-gaming-benchmarks) | 2026 (2025) | median mobile session about 3.1–3.5 min | industry data, all genres |
| [GameAnalytics 2025 benchmarks](https://www.gameanalytics.com/reports/2025-mobile-gaming-benchmarks) | 2025 (2024) | median 5–6 min, top quarter 8–9 min, about 4 sessions a day | industry data; disagrees with the 2026 one |
| Design guides, for example [this one](https://fastplaygames.com/blog/complete-guide-endless-runner-games) | undated | runs: beginners 30–60 s, strong players several minutes | blogs: weak |
| [Goal gradient and time discounting](https://home.uchicago.edu/ourminsky/Goal%20vs%20Reward%202023.pdf) | 2023 | effort rises as a goal gets near | research, not about games |

Nothing was found on run lengths measured by a studio, or on first-purchase
timing in games. Those targets are our own judgement.

## Golden scales

Low down, scales are common and worth 1. Higher up they are rarer and worth
more: the chance per platform falls from 28 % to 12 % at 1550 m, and after 14
platforms without a scale the next one always has one.

| Place | Pond | River | Gorge | Summit | Sky | Space edge | Solar | Galaxy | Deep |
|---|---|---|---|---|---|---|---|---|---|
| Ordinary scale | 1 | 1 | 2 | 4 | 6 | 9 | 12 | 16 | 20 |
| Triple scale (x3) | 3 | 3 | 6 | 12 | 18 | 27 | 36 | 48 | 60 |
| Shining scale (x5) | 5 | 5 | 10 | 20 | 30 | 45 | 60 | 80 | 100 |
| Income per minute (simulated) | 24 | 26 | 43 | 57 | 72 | 98 | 107 | 119 | 162 |

A **triple** scale takes the place of an ordinary one above a platform, every
200–300 m from 100 m up. A **shining** one is extra, every 130–240 m, off the
path.

### A run and a first run of about 480 m

Simulated runs ending at 430–540 m (skill 0.5–1.0, 266 runs); the first run is
on an empty save:

| | Median | 9 in 10 under | Highest |
|---|---|---|---|
| Pickups | 111 | 145 | |
| Prizes | 75 | 110 | |
| First run, total | 190 | 237 | 339 |

About 8 % of first runs reach 250. Prizes in such a run: first ripple 5, first
scale 5, heights 40, 150 and 400 m 10 + 15 + 25, 30 scales in a run 10, first
wind charm 5 (in 85 %); rarely the three lotus secret 30, 150 scales in a run 20,
30 wet rocks 15, the four charm secret 40. A 927 m first run gives about 710
(300 pickups, 400 prizes), less than the second colour.

**A keen collector gets more:** about 300 in a first run of 480 m (some 210 from
pickups), above the 250 aimed at, and close to 1000 after a 927 m run. Both
still buy the first colour only.

## Greed against height

The same runs, played by bots that ignore shining scales and by bots that go for
every one (skill 0 = new, 0.5 = regular, 1 = skilled):

| Skill | Income per run | Income per minute | Mean height | One shining scale every |
|---|---|---|---|---|
| 0 | +5 % | +11 % | +1 % | 262 s |
| 0.5 | +19 % | +13 % | +4 % | 136 s |
| 0.8 | +1 % | +7 % | −7 % | 106 s |
| 1.0 | +15 % | +17 % | −1 % | 107 s |

Greed pays per minute and can cost some height. The "ignore" bot still picks up
a few by accident. Real players may be better or worse at the detour than the bot.

## Shop

"Day" is the median day on which the profile can afford it.

| Item | Price | Collector: day | Owner: day | Regular: day | hours | Slow: day |
|---|---|---|---|---|---|---|
| Ogon | 100 | 1 | 1 | 1 | 0.1 | 1 |
| Asagi | 1000 | 1 | 1 | 2 | 0.7 | 2 |
| Showa | 2000 | 2 | 3 | 5 | 1.7 | 6 |
| Tancho | 3200 | 3 | 5 | 8 | 2.8 | 9 |
| Salmon | 4500 | 5 | 8 | 12 | 4.2 | 15 |
| Pufferfish | 6000 | 7 | 11 | 17 | 5.9 | 22 |
| Tuna | 7500 | 10 | 16 | 22 | 7.9 | 31 |
| Swordfish | 9500 | 12 | 21 | 28 | 10.3 | 40 |
| Anglerfish | 12000 | 17 | 27 | 36 | 13.0 | 53 |
| Mystery | 16000 | 22 | 38 | 49 | 17.9 | over 60 |

Total 61 800. In 30 days the collector picks up about 75 300 and wins about
12 200 in prizes (14 % of the total, below the 20–35 % aimed at), the owner
profile 39 700 and 11 900 (23 %), a regular player 28 300 and 9400 (25 %), a
slow one 19 200 and 4700 (20 %).

### Existing saves

Collected scales stay as counted. Prizes are worked out from the unlocked
achievements, so they shrink to the new amounts; unlocked rows stay unlocked and
bought fish stay owned. The balance is collected + prizes − spent, never below
0: a save that spent more than that shows 0 and counts new scales from there.
For the achievements of a first day with a 927 m run (assumed), prizes go from
1575 to 750, so such a balance drops by about 800. For a single 480 m run it
drops by about 10. A reinstall starts from 0.

## Heights

About 3 m of climbing per second. Heights are unchanged.

| Height | Place or stage | Collector and owner: day | Regular: day | Slow: day |
|---|---|---|---|---|
| 40–400 m | River, Golden Koi, Gorge, Whiskered Koi, Summit, Dragon Koi | 1 | 1 | 1 |
| 700 m | Sky, Dragon | 1 | 6 | 14 |
| 900 m | Edge of Space | 1 | 10 | 33 |
| 1100 m | Solar System | 2 | 13 | over 60 |
| 1350 m | Galaxy | 4 | 22 | over 60 |
| 1550 m | Deep Space | 9 | 36 | over 60 |

A player like the owner sees every place in the first ten days. Raising the
heights would make slower players see even less, so they were left alone; the
rest of the month rests on the shop and the totals.

## Achievement prizes

48 achievements, 12 710 scales in prizes. "Scales" targets count value. Ids in
the code keep their old numbers; the texts show the real targets.

| Achievement (target) | Prize | Collector: day | Owner: day | Regular: day |
|---|---|---|---|---|
| First ripple, first scale | 5 each | 1 | 1 | 1 |
| Heights 40, 150, 400, 700, 900 m | 10, 15, 25, 100, 90 | 1 | 1 | 1, 1, 1, 6, 10 |
| Heights 1100, 1350, 1550 m | 150, 300, 600 | 2, 4, 9 | 2, 4, 9 | 13, 22, 36 |
| Scales in one run: 30, 150, 300, 600 | 10, 20, 150, 500 | 1, 1, 1, 1 | 1, 1, 1, 4 | 1, 4, 11, 19 |
| Scales in total: 300, 5000, 9000, 20 000, 26 000 | 10, 200, 300, 600, 1200 | 1, 3, 5, 9, 12 | 1, 5, 8, 16, 21 | 1, 8, 13, 23, 28 |
| Lotus: 60, 450, 1600 | 20, 300, 400 | 2, 10, 32 | 2, 10, 32 | 2, 10, 33 |
| Wind charms: 1, 130, 300 | 5, 350, 600 | 1, 11, 25 | 1, 11, 25 | 1, 13, 27 |
| Crumbling rocks: 100, 1300, 2700 | 40, 500, 700 | 1, 12, 24 | 1, 12, 24 | 5, 21, 35 |
| Wet rocks: 30 in a run, 4000, 5500 | 15, 500, 700 | 1, 15, 20 | 1, 15, 20 | 4, 25, 33 |
| Edge crossings: 150; past your best | 20; 10 | 1 | 1 | 2; 1 |
| Runs: 30, 80, 135, 150 | 40, 200, 450, 700 | 5, 14, 24, 27 | 5, 14, 24, 27 | 2, 6, 12, 13 |
| Bounces: 3000, 8500, 23 000, 42 000 | 60, 350, 700, 700 | 2, 6, 15, 27 | 2, 6, 15, 27 | 3, 7, 17, 30 |
| Empty Pockets (100 m, no scale) | 150 | when tried | when tried | when tried |
| First new swimmer; all five fish; the mystery | 10; 500; 300 | 1; 17; 22 | 1; 27; 38 | 1; 36; 49 |
| Secrets: 10 lotus, 30 crossings, 4 charms in one run | 30, 30, 40 | 1 | 1 | 4, 4, 5 |

## The month

| Days | Collector | Owner profile | Regular player |
|---|---|---|---|
| 1 | two colours, up to the sky, about 20 achievements | two colours, about 19 achievements | one colour, about 10 |
| 2–7 | Showa to pufferfish, all places but Deep Space | Showa, Tancho, the Solar System and Galaxy | Asagi to Showa, the Dragon |
| 8–14 | tuna, swordfish, big totals, Deep Space | salmon, pufferfish, Deep Space, totals | Tancho, salmon, Edge of Space, Solar System |
| 15–21 | anglerfish, more totals | tuna, swordfish, totals | pufferfish, totals |
| 22–31 | Mystery, the last totals | anglerfish, the largest totals | Galaxy, tuna, swordfish, totals |
| 32–50 | – | Mystery (day 38) | Deep Space, anglerfish, Mystery (day 49) |

Longest stretch without a reward (median): 3 days for the owner profile, 4 for a
collector or a regular player, 6 for a slow one. Half of the players have
everything (except Empty Pockets) by day 32 (collector), 38 (owner profile) or
49 (regular); one regular in ten needs more than 60 days.

## Sensitivity (regular player)

| If real players… | Mystery bought (day) | Prize share | Note |
|---|---|---|---|
| behave as modelled | 49 | 25 % | |
| collect half the scales | over 60 | 34 % | far too slow: lower prices |
| collect twice the scales | 29 | 16 % | |
| have runs half as long | 55 | 20 % | too slow |
| have runs twice as long | 43 | 25 % | |

## The model (`tools/balance/`)

```
python3 -B tools/balance/bank.py              # play 3300 runs, about a minute
python3 -B tools/balance/career.py            # days per reward, five profiles
python3 -B tools/balance/career.py sensitivity
python3 -B tools/balance/career.py days 3     # one regular player, day by day
python3 -B tools/balance/greed.py             # shining scales; income by place (greed.py 500: less noise)
python3 -B tools/balance/greed.py offer 482   # scales on offer below a height
```

`sim.py` ports the movement in `player.gd`, the landing and pickup tests in
`game.gd`, `level_generator.gd` and the log movement in `platform.gd`. Constants,
scale values and factors, prices, achievements and heights are read from the GDScript files;
formulas written inline there are copied by hand and must be kept in step.

Differences from the game: its own random numbers; a 720x1520 view; no pause,
game speed or animation; bots steer like keys or tilt, using the wrap.

The bots are **assumptions**: reaction time 0.30 / 0.20 / 0.12 s, aiming error
40 / 28 / 18 px, slips of attention in 7.5 / 3 / 1.2 % of jumps (new, regular,
skilled), plus how well moving logs are led, how often they detour for a scale,
and that they try for 60 % of shining scales. Every day above follows from these.

Checks: a bot without aiming errors reaches 1200 m in 47 of 60 runs (it is not a
perfect player: wet rocks and moving logs still catch it; the old level gave 45
of 60). The new-player bot reaches 60 m in two thirds of its runs. The chain of
safe platforms is built as before; shining scales add nothing to stand on.

## After real play data

Log per run: duration, height, scales, shining scales. Then adjust, in order:

1. Scales per minute far from the model: scale all prices in `species.gd` and the
   "scales" targets by the same factor.
2. Run length far from 2 minutes: the heights and their texts.
3. Runs per day far from 7–15: the "play N runs" targets.
4. Prize share outside 20–35 %: the `reward` column.

Run the model again after each change, and keep prices rising.

## Limits

- One real player, a few numbers; the collector factor of 1.9 rests on one run. Bots do not get tired, bored, careless or bolder.
- Nothing here shows that the game stays interesting for a month; it only shows
  that rewards keep arriving.
- Slow players do not finish within two months.
- Old saves keep achievements already unlocked, even where the target is now
  higher, and get their new prizes.
