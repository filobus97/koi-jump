# Koi Jump – balance

Apart from the two data points below, every number here comes from a simulation
with bot players, not from real people. Treat days, hours and incomes as planning
values until play data exists.

## One real player

On the build before scale values (every scale worth 1), one player, the owner,
who had played earlier builds:

- reached **927 m** in the first run of the build;
- had **almost 1000 golden scales** to spend on the first day (number of runs,
  minutes and purchases unknown).

The model of that older economy explains the 1000 as about 15–25 minutes of
play (3 to 9 runs), of which **60–75 % were achievement prizes**, mostly the
height prizes from one long first run. A single run of 927 m is something our
skill levels 0.8–1.0 manage in 15–30 % of runs and level 0.5 never, so this
player is placed between "regular" and "skilled" (the "owner" profile, 0.8
rising to 0.95). It is one person on one day: the month is planned to work for
slower players too.

## Targets

| What | Target |
|---|---|
| Run length (median) | new player 30–60 s, regular about 2 min, skilled 3–5 min |
| One sitting / one day | 5–7 minutes / about 20 minutes |
| Everything available | 25–35 days for a player like the owner, at most 45–50 for a regular one |
| Shop for the owner | 1–2 colours on day 1, fourth colour about day 4, first species about day 6 |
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
more: the chance per platform falls from 36 % to 15 % at 1550 m, and after 14
platforms without a scale the next one always has one.

| Place | Pond | River | Gorge | Summit | Sky | Space edge | Solar | Galaxy | Deep |
|---|---|---|---|---|---|---|---|---|---|
| Ordinary scale | 1 | 2 | 3 | 5 | 7 | 10 | 12 | 16 | 20 |
| Shining scale (x5) | 5 | 10 | 15 | 25 | 35 | 50 | 60 | 80 | 100 |
| Income per minute (simulated) | 30 | 65 | 83 | 91 | 104 | 114 | 137 | 155 | 173 |

Climbing therefore always pays better than staying low, and a scale that has
been passed or taken never comes back.

## Greed against height

A shining scale appears every 70–140 m of climbing, beside a still platform
and away from the next one: it can be fetched from that platform and the koi can
land on it again. The same runs, played by bots that ignore shining scales and
by bots that go for every one (skill 0 = new, 0.5 = regular, 1 = skilled):

| Skill | Income per run | Income per minute | Mean height | One shining scale every |
|---|---|---|---|---|
| 0 | +3 % | +5 % | −2 % | 130 s |
| 0.5 | +12 % | +9 % | −2 % | 72 s |
| 0.8 | +4 % | +14 % | −8 % | 62 s |
| 1.0 | +10 % | +16 % | −6 % | 62 s |

Greed pays per minute and costs some height, so neither choice always wins. The
"ignore" bot still picks up a few by accident. Real players may be better or
worse at the detour than the bot.

## Shop

"Day" is the median day on which the profile can afford it.

| Item | Price | Owner: day | Regular: day | hours | Slow: day |
|---|---|---|---|---|---|
| Ogon | 150 | 1 | 1 | 0.1 | 1 |
| Asagi | 1500 | 1 | 2 | 0.5 | 2 |
| Showa | 3000 | 2 | 4 | 1.3 | 5 |
| Tancho | 4500 | 4 | 7 | 2.4 | 8 |
| Salmon | 6000 | 6 | 10 | 3.5 | 11 |
| Pufferfish | 8000 | 9 | 14 | 4.9 | 17 |
| Tuna | 10000 | 13 | 18 | 6.6 | 23 |
| Swordfish | 12000 | 18 | 23 | 8.4 | 31 |
| Anglerfish | 15000 | 23 | 29 | 10.5 | 39 |
| Mystery | 20000 | 28 | 35 | 12.9 | 50 |

Total 80 150. In 30 days the owner profile collects about 63 000 and wins about
23 000 in prizes (26 % of the total).

**Balance kept from the earlier build:** prizes are worked out from the
unlocked achievements, so after updating they are paid at the new amounts, and
almost 1000 scales becomes about 1400–1700 (more if rare rows were unlocked).
Starting with 1500, the owner profile still buys two colours on day 1 and the
fourth a day earlier; the mystery still comes on day 28. With 2100, the third
colour is bought on day 1 too. A reinstall starts from 0.

## Heights

About 3 m of climbing per second. Heights are unchanged.

| Height | Place or stage | Owner: day | Regular: day | Slow: day |
|---|---|---|---|---|
| 40–400 m | River, Golden Koi, Gorge, Whiskered Koi, Summit, Dragon Koi | 1 | 1 | 1 |
| 700 m | Sky, Dragon | 1 | 7 | 17 |
| 900 m | Edge of Space | 1 | 10 | 46 |
| 1100 m | Solar System | 2 | 14 | over 60 |
| 1350 m | Galaxy | 4 | 22 | over 60 |
| 1550 m | Deep Space | 7 | 33 | over 60 |

A player like the owner sees every place in the first week. Raising the heights
would make slower players see even less, so they were left alone; the rest of
the month rests on the shop and the totals.

## Achievement prizes

48 achievements, 23 085 scales in prizes. "Scales" targets count value. Ids in
the code keep their old numbers; the texts show the real targets.

| Achievement (target) | Prize | Owner: day | Regular: day |
|---|---|---|---|
| First ripple, first scale | 5 each | 1 | 1 |
| Heights 40, 150, 400, 700, 900 m | 10, 15, 30, 100, 150 | 1 | 1, 1, 1, 7, 10 |
| Heights 1100, 1350, 1550 m | 300, 600, 1200 | 2, 4, 7 | 14, 22, 33 |
| Scales in one run: 30, 200, 600, 1000 | 10, 50, 300, 1200 | 1, 1, 2, 5 | 1, 2, 14, 23 |
| Scales in total: 500, 8000, 21 000, 40 000, 50 000 | 20, 150, 600, 1200, 2500 | 1, 5, 11, 20, 25 | 1, 7, 15, 26, 31 |
| Lotus: 60, 450, 1100 | 50, 300, 900 | 2, 9, 22 | 2, 10, 23 |
| Wind charms: 1, 110, 360 | 10, 400, 1200 | 1, 9, 28 | 1, 11, 31 |
| Crumbling rocks: 100, 1300, 2500 | 100, 500, 1500 | 1, 12, 22 | 5, 21, 33 |
| Wet rocks: 30 in a run, 3000, 5500 | 50, 500, 1500 | 1, 15, 26 | 3, 20, 32 |
| Edge crossings: 150; past your best | 50; 10 | 1 | 2; 1 |
| Runs: 30, 80, 110, 150 | 50, 150, 700, 1500 | 5, 14, 19, 26 | 2, 6, 9, 13 |
| Bounces: 3000, 10 000, 25 000, 40 000 | 150, 300, 1000, 1500 | 3, 7, 17, 27 | 3, 8, 18, 28 |
| Empty Pockets (100 m, no scale) | 300 | when tried | when tried |
| First new swimmer; all five fish; the mystery | 20; 1000; 500 | 1; 23; 28 | 1; 29; 35 |
| Secrets: 10 lotus, 30 crossings, 4 charms in one run | 100, 100, 200 | 1 | 3, 4, 4 |

## The month

| Days | Owner profile | Regular player |
|---|---|---|
| 1 | two colours, up to the sky, about 19 achievements | one colour, about 10 achievements |
| 2–7 | Showa, Tancho, salmon, all places | Asagi to Tancho, the Dragon |
| 8–14 | pufferfish, tuna, first big totals | Edge of Space, Solar System, salmon, pufferfish |
| 15–21 | swordfish, more totals | tuna, Galaxy, totals |
| 22–30 | anglerfish, the largest totals, Mystery | swordfish, anglerfish, totals |
| 31–36 | – | Deep Space, last totals, Mystery |

Longest stretch without a reward (median): 2 days for the owner profile, 3 for a
regular player, 5 for a slow one. Half of the owner-profile players have
everything (except Empty Pockets) by day 29, half of the regular ones by day 36;
one regular in ten needs more than 60 days, mostly for Deep Space.

## Sensitivity (regular player)

| If real players… | Mystery bought (day) | Prize share | Note |
|---|---|---|---|
| behave as modelled | 35 | 25 % | |
| collect half the scales | over 60 | 33 % | far too slow: lower prices |
| collect twice the scales | 22 | 16 % | shop empty too soon: raise prices |
| have runs half as long | 40 | 18 % | 900 m and above not reached |
| have runs twice as long | 32 | 27 % | |

## The model (`tools/balance/`)

```
python3 -B tools/balance/bank.py              # play 5500 runs, about 2 minutes
python3 -B tools/balance/career.py            # days per reward, four profiles
python3 -B tools/balance/career.py sensitivity
python3 -B tools/balance/career.py days 3     # one regular player, day by day
python3 -B tools/balance/greed.py             # shining scales; income by place
```

`sim.py` ports the movement in `player.gd`, the landing and pickup tests in
`game.gd`, `level_generator.gd` and the log movement in `platform.gd`. Constants,
scale values, prices, achievements and heights are read from the GDScript files;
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

- One real player, two numbers. Bots do not get tired, bored, careless or bolder.
- Nothing here shows that the game stays interesting for a month; it only shows
  that rewards keep arriving.
- Slow players do not finish within two months.
- Old saves keep achievements already unlocked, even where the target is now
  higher, and get their new prizes.
