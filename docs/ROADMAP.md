# Koi Jump – roadmap ideas

Proposals only; nothing here is promised. "Source" means a page says it (see the end;
read as search summaries, not full pages). "View" is our own judgement.
Effort: S = about a day or less, M = a few days, L = a week or more.

Already in progress and not repeated below: new art, wildlife, the journey up to space,
achievements, local top-5 leaderboard, accessibility settings.

## What similar games teach

| Source says | View for Koi Jump |
|---|---|
| Doodle Jump: simple control, danger that rises with height; players liked seeing lines marking how high others got [1] | Show your own best height as a line in the world |
| Doodle Jump: complaints of too little new content and too few environments [1] | The changing biomes answer this; give each one something of its own to *do* |
| Alto's Odyssey: praised for calm mood, art and sound; goals give direction but are optional [2] | Mood is a feature. Add goals, never force them |
| Alto's Odyssey: all three goals of a level had to be done to get new ones; some found them frustrating [2] | Replace each finished goal on its own |
| Happy Jump, Mr Jump: complaints about very frequent ads and paid boosts [3] | "No ads, no purchases, offline" is a selling point; say so in the store text |
| Mega Jump 2: one review says free-to-play hooks watered down the core [3] | Shop stays cosmetic; no paid or bought power |
| Daily runs: everyone gets the same seed for a day [4] | Cheap for us: the generator already has `set_seed()` |
| Juice studies: too much amplified feedback can get in the way; coherent beats maximal [4] | Small, clear reactions; respect `reduced_motion` |
| Near-misses are healthy when they teach a skill, problematic when random [4] | Only reward real close catches; never stage them |

No PapiJump-specific material was found. Open-source jumpers turned up as hobby projects and
clones [5]; none was studied closely.

## Ranked improvements (player value against effort)

| # | Idea | Value | Effort | Notes |
|---|---|---|---|---|
| 1 | Best-height marker: a brush line and seal "best 214 m" in the world | high | S | `best_height_m` is already saved. Add top-5 lines later |
| 2 | Three small goals per run, shown in pause and game over | high | M | "Bounce on 3 lily pads", "reach the Gorge". Pay a few scales. Reuse `Progress.record` events |
| 3 | Close-call feedback: catching the very edge of a platform gives a ripple, a soft note, a "close!" | high | S | Feedback only, no score, so balance is unchanged |
| 4 | One gentle hazard or helper per biome | high | L | Heron (Pond), current (River), gusting wind (Gorge), snow ledge (Summit), drifting cloud (Sky), meteor (space). Telegraph it; add one at a time |
| 5 | Daily climb: seed from the date, own best score, unlimited tries | high | S/M | Call `set_seed` after `setup()`, before `reset()`. Check no other randomness shapes the level |
| 6 | Store listing and F-Droid | high | M | See below. Without it nobody finds the game |
| 7 | Onboarding: 2 to 3 one-time hints (tilt or drag, wrap round the edges, lotus) | medium | S | `hud.show_hint` and `has_seen_hint` cover it |
| 8 | Music layers per biome (add an instrument, do not swap tracks) | medium | M | Loops generated like the current audio |
| 9 | "Journey" screen: a scroll showing biomes reached and animals seen | medium | M | Gives the trip a memory; fits the ink style |
| 10 | Photo or zen mode: no falling, just drift through the biomes | low/medium | M | Alto's Zen Mode was praised [2]; no scores or scales in it |

Not recommended: online leaderboards (server, privacy, cheating), shooting or combat
(against the calm mood), streaks or daily login rewards (pressure), ads of any kind.

### Store listing and F-Droid
- F-Droid accepts only free software, forbids proprietary ad and tracking libraries, and
  builds from source [6]. The game fits in spirit.
- View: the hard part is building Godot's Android templates from source; developers report
  long build times and trouble [7]. Try a test recipe early. Offer signed APKs on GitHub
  releases meanwhile.
- Prepare `fastlane/metadata/android/` (short and full text, icon, screenshots). Not checked
  against current F-Droid docs.

## Random surprises (plan, not built)

Short events that make a stretch of the climb harder, mostly by an animal of the current
place covering part of the screen. They should feel like the world being alive, not like bad luck.

### Rules
- **Announced:** a sound and a shadow or tip at the edge about 1 second before.
- **Never blind:** at most a third of the screen is covered, and never the koi or the next
  platform for longer than about half a second.
- **One at a time**, 3 to 6 seconds long, 25 to 45 seconds apart. None below 60 m, and none
  during a wind charm, a slip, an evolution or a pause. Slowly more frequent higher up.
- **Worth something:** getting through one pays 3 golden scales. A wind charm chases it away.
- **Comfort:** a setting (On, Gentle, Off). Gentle and high contrast make the animal
  half transparent; reduced motion replaces sweeps with a slow fade.
- The level itself does not change, so it stays climbable.

### Screen covers

| Place | From an edge | Across the screen |
|---|---|---|
| Pond | A big frog hops onto the "glass" and slides down | A shoal of dark carp |
| River | A heron leans its neck and beak in from the side | A run of salmon leaping past |
| Gorge | A bear's paw reaches in, fishing | A bank of spray blows through |
| Summit | A snow-laden branch bends in | An eagle sweeps by, wings wide |
| Sky | A cloud dragon peers in | A hot-air balloon drifts past |
| Edge of space | An astronaut bumps against the screen and waves | A satellite tumbles by |
| Solar system | A UFO hovers in and shines its beam | A comet with a broad tail |
| Galaxy | Tentacles of a star jellyfish hang down | A star whale crosses slowly |
| Deep space | A red glow creeps in from the sides | A swarm of embers |

### Other surprises
- **Ink:** a squid squirts three or four blots that run down and fade.
- **Wind or current:** pushes the koi gently to one side; drifting leaves show the direction.
- **Heavy water:** steering is slower for a few seconds, with drops on the koi.

Not recommended: reversed controls (unpleasant, above all with tilt), shaking the screen
(motion sickness) and a full blackout (unfair).

### Order of work
1. The event timer, the setting, and two covers (heron, eagle). Test on a phone.
2. One edge cover and one crossing for every place.
3. Ink and wind. Two achievements.

## Shop plan

**Rules:** golden scales from runs are the only currency. No real money, no loot boxes, no
ads, no timers, no limited offers, no "almost enough!" popups. Every item shows its price and
a preview. Cosmetic only: no hitbox, speed or score change. Consumer bodies flag artificial
scarcity and unclear currency costs as manipulative [8].

### Income per run
Simulated from `scripts/level_generator.gd` (4000 runs, copy of its placement odds).
A normal safe platform has a 30% scale roll, 6% of those are lines of 3; lotus and charm
rolls come first, so the real figure is slightly under 30%.

| Run height | Scales spawned (average) | Collected at 35% | at 50% | at 70% |
|---|---|---|---|---|
| 100 m | 35 | 12 | 18 | 25 |
| 300 m | 95 | 33 | 47 | 66 |
| 500 m | 143 | 50 | 71 | 100 |

The collection rate is a **guess**, not measured (the koi skips platforms). Play-test it, for
example by logging scales per run, before fixing prices.

### Catalogue and prices (at 50% collection)

| Item | Price | Runs of 300 m |
|---|---|---|
| Kohaku (white, red): starter | free | 0 |
| Ogon (single metallic colour) | 60 | 1 to 2 |
| Asagi (blue-grey netted back) | 150 | 3 |
| Showa (black, red, white) | 250 | 5 |
| Tancho (white, one red head spot) | 400 | 8 to 9 |
| Later: 3 trails (ink, petals, bubbles) | 150 each | 3 each |
| Later: 2 splash styles (ink bloom, gold dust) | 100 each | 2 each |
| Later: alternative journey (night river, winter climb) | 800 | 17 |

Variety colours follow common descriptions [9]. All varieties: 860 scales (about 12 runs of
500 m, 18 of 300 m). With trails and splashes: 1510 (about 32 runs of 300 m). The first buy
should arrive within the first few runs.

Alternative journeys are new content (palette, scenery, wildlife, platform skins), so they
are L effort. Never lock the main journey or any evolution stage behind scales.

### UI flow
Main menu "Koi Pond" → row of koi drawn with `koi_art.gd` → tap to preview → "Buy, 150
scales" or "Swim as this" → balance always visible. A locked item says how many scales it
costs, nothing more. Back/Esc closes (same overlay contract as the other screens). No refunds
needed if preview is free; a second tap confirms a purchase.

### Save data
JSON, owned by `Progress`: `{ "spent": 210, "owned": ["ogon", "asagi"], "equipped": "asagi" }`.
`balance()` stays lifetime scales minus spent. Validate each field: unknown ids ignored,
equipped must be owned, spent clamped to 0..lifetime; write to a temp file, then rename.
Editing the file is possible and harmless offline.

Gap to fix first: lifetime scales are saved at run end (and on sound toggle). A run left from
the pause menu and followed by closing the app loses its scales. Save on leaving too.

### Fairness and risks
- **Grind:** keep prices low; do not raise them when content grows.
- **Variety hidden by evolution:** gold covers the body as you climb and the last stage is a
  dragon. Each variety must keep its pattern or an accent at every stage, or buyers feel cheated.
- **Readability:** every variety and trail must pass high-contrast and reduced-motion modes.
- **Veterans** start with a balance from past scales. That is fine; it rewards them.
- **Art cost** is the real cost, not code.

### Should scales also drive evolution? (owner's idea)

| For | Against |
|---|---|
| Collecting feels meaningful in the moment | Evolution is now tied to the journey: the dragon appears where the sky begins |
| A reason to risk a detour | Luck of the spawns would decide the stage |
| Rewards skill besides climbing | If lifetime scales count, the koi starts evolved and the run loses its arc |
| | Spending scales in a shop would compete with evolving |

**Recommendation: keep evolution on height.** Give run scales a visible side effect instead:
every 10 scales in a run adds a gold glint or a longer shimmering tail until the run ends.
No effect on stage, score or price. If players still want more, try a bonus in a test build:
a full gold set in one run gives a golden aura.

### Decision
**Being built.** The owner chose fish species (salmon, pufferfish, tuna, swordfish, anglerfish) as
the main items, with the four koi colours as the first, cheapest ones. Prices are in
`scripts/species.gd` and rise along the list. The last entry is always a **mystery character**:
hidden until bought, never better, only more expensive than everything before it. Adding a new
entry at the end reveals the previous mystery.
The first plan was:

1. One "Koi Pond" screen.
2. Five varieties (Kohaku free; Ogon, Asagi, Showa, Tancho) through `koi_art.set_variant`.
3. `spent`, `owned`, `equipped` in the save, with `buy()` and `equip()` in `Progress`.
4. The equipped koi shows on the menu and in runs.
5. No trails, splashes or journeys until players ask.

Effort: S/M if every variant's art works at all stages. Skip the shop if art cannot do that.

## Suggested order
1. Play-test this round; log scales per run.
2. Best-height line, close-call feedback, hints.
3. Smallest shop, then three goals (they feed it).
4. Daily climb; F-Droid test build and store assets.
5. Biome hazards one at a time, then music layers.

## Sources
1. Doodle Jump reviews: <https://www.pocketgamer.com/doodle-jump/review/>,
   <https://www.windowscentral.com/doodle-jump-review>,
   <https://www.macstories.net/stories/doodle-jump-2-review-a-modern-take-on-a-classic/>
2. Alto's Odyssey reviews: <https://mobilesyrup.com/2018/02/22/altos-odyssey-review/>,
   <https://macstories.net/reviews/altos-odyssey-review-desert-tranquility/>,
   <https://api.thecrimson.com/article/2018/2/26/altos-odyssey>
3. Jumper reviews: <https://apps.apple.com/us/app/id576874056>,
   <https://www.appspy.com/review/8111/mega-jump-2>,
   <https://apps.apple.com/au/app/id955157084?l=en-au>
4. Feedback, near-miss, daily runs: <https://arxiv.org/pdf/2011.09201>,
   <https://publikationen.bibliothek.kit.edu/1000171104/152952099>,
   <https://gamedeveloper.com/design/liberty-bell-liberty-bell-cherry-gaming-gambling-and-the-near-miss>,
   <https://gamedeveloper.com/design/the-24-hour-ticket-examining-daily-runs->
5. Open-source peers: <https://github.com/Rymfaar/Doodle-Jump>
6. <https://www.f-droid.org/en/docs/Inclusion_Policy/>
7. <https://forum.f-droid.org/t/pipeline-timeout-building-a-new-app/32809>,
   <https://forum.godotengine.org/t/help-me-build-revengate-for-f-droid/42107>
8. <https://www.vzbv.de/sites/default/files/2025-04/25-03-11_Paper_vzbv_Manipulative_design_unfair_practices_online_games.pdf>,
   <https://sozialministerium.at/dam/jcr:4ae72154-ba09-45b5-8a26-d874cbb80732/EN_Policy_Paper_Konsumentenschutz_Mobile_Gaming.pdf>
9. Koi varieties: <https://www.allpondsolutions.co.uk/fishkeeping-advice/koi-varieties-a-beginners-guide.html>
