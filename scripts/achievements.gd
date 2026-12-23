extends RefCounted
## Achievement definitions (data only). Progress (autoload) counts and unlocks.
##
## `stat` names a counter kept by Progress. `per_run` true means the target must
## be reached within one run; false means it adds up over all runs.
## `icon` is a short name the achievements screen may map to a picture.

## Every counter an achievement can use.
const STATS: Array[StringName] = [
	&"bounce", &"lotus", &"charm", &"wet_rock", &"crumble", &"wrap",
	&"scale", &"height", &"pure_height", &"beat_best", &"runs",
	# Read from what is owned in the Fish Pond (see Progress).
	&"fish_bought", &"species_owned", &"mystery_owned",
]

## id, title, description, stat, target, per_run, secret, icon, reward (golden
## scales paid once; see docs/BALANCE.md)
const ROWS: Array[Array] = [
	# First steps.
	[&"first_ripple", "First Ripple", "Bounce on a platform.",
			&"bounce", 1, false, false, &"ripple", 10],
	[&"first_glint", "A Glint in the Water", "Collect a golden scale.",
			&"scale", 1, false, false, &"scale", 10],
	# The journey upwards (heights match biomes.gd).
	[&"reach_river", "Against the Current", "Climb to the Salmon River (40 m).",
			&"height", 40, true, false, &"fish", 15],
	[&"reach_gorge", "Song of the Falls", "Climb to the Waterfall Gorge (150 m).",
			&"height", 150, true, false, &"drop", 25],
	[&"reach_summit", "Above the Mist", "Climb to the Misty Summit (400 m).",
			&"height", 400, true, false, &"mountain", 60],
	[&"dragon", "Through the Dragon Gate", "Become a dragon and reach the sky (700 m).",
			&"height", 700, true, false, &"dragon", 150],
	[&"reach_space", "Where the Air Ends", "Climb to the Edge of Space (900 m).",
			&"height", 900, true, false, &"cloud", 200],
	[&"reach_solar", "Among Wandering Worlds", "Climb to the Solar System (1100 m).",
			&"height", 1100, true, false, &"planet", 250],
	[&"reach_galaxy", "River of Stars", "Climb to the Galaxy (1350 m).",
			&"height", 1350, true, false, &"star", 300],
	[&"reach_deep", "The Red Horizon", "Climb into Deep Space (1550 m).",
			&"height", 1550, true, false, &"star", 400],
	# Golden scales.
	[&"scales_run_10", "Pocketful of Sun", "Collect 10 golden scales in one run.",
			&"scale", 10, true, false, &"scale", 15],
	[&"scales_run_30", "Robed in Gold", "Collect 60 golden scales in one run.",
			&"scale", 60, true, false, &"scale", 30],
	[&"scales_run_80", "Heavy with Gold", "Collect 80 golden scales in one run.",
			&"scale", 80, true, false, &"scale", 80],
	[&"scales_run_150", "Sunk in Treasure", "Collect 150 golden scales in one run.",
			&"scale", 150, true, false, &"scale", 200],
	[&"scales_100", "Golden Shoal", "Collect 100 golden scales in total.",
			&"scale", 100, false, false, &"scale", 20],
	[&"scales_500", "The Dragon's Hoard", "Collect 1200 golden scales in total.",
			&"scale", 1200, false, false, &"scale", 40],
	[&"scales_2500", "A River of Gold", "Collect 2500 golden scales in total.",
			&"scale", 2500, false, false, &"scale", 80],
	[&"scales_6000", "The Gilded Pond", "Collect 6000 golden scales in total.",
			&"scale", 6000, false, false, &"scale", 150],
	[&"scales_10000", "Ten Thousand Suns", "Collect 10000 golden scales in total.",
			&"scale", 10000, false, false, &"scale", 250],
	# Things on the way.
	[&"lotus_10", "Lotus Dancer", "Spring from 60 lotus flowers in total.",
			&"lotus", 60, false, false, &"lotus", 20],
	[&"lotus_250", "Lotus Keeper", "Spring from 250 lotus flowers in total.",
			&"lotus", 250, false, false, &"lotus", 100],
	[&"lotus_700", "Garden on the Water", "Spring from 700 lotus flowers in total.",
			&"lotus", 700, false, false, &"lotus", 150],
	[&"first_charm", "Borrowed Wind", "Catch a wind charm.",
			&"charm", 1, false, false, &"charm", 15],
	[&"charm_60", "Friend of the Wind", "Catch 60 wind charms in total.",
			&"charm", 60, false, false, &"charm", 120],
	[&"charm_200", "Carried by the Sky", "Catch 200 wind charms in total.",
			&"charm", 200, false, false, &"charm", 200],
	[&"crumble_25", "Stones That Let Go", "Leap from 100 crumbling rocks in total.",
			&"crumble", 100, false, false, &"rock", 30],
	[&"crumble_500", "Nothing Holds Forever", "Leap from 500 crumbling rocks in total.",
			&"crumble", 500, false, false, &"rock", 150],
	[&"crumble_1300", "Master of Falling Stones", "Leap from 1300 crumbling rocks in total.",
			&"crumble", 1300, false, false, &"rock", 200],
	[&"wet_5", "Grace on Wet Stone", "Bounce on 30 wet rocks in one run.",
			&"wet_rock", 30, true, false, &"drop", 20],
	[&"wet_1200", "Sure of Every Stone", "Bounce on 1200 wet rocks in total.",
			&"wet_rock", 1200, false, false, &"drop", 150],
	[&"wet_3600", "One with the Spray", "Bounce on 3600 wet rocks in total.",
			&"wet_rock", 3600, false, false, &"drop", 200],
	[&"wrap_10", "Around the Scroll", "Swim off one side and back on the other 150 times in total.",
			&"wrap", 150, false, false, &"loop", 20],
	[&"pure_100", "Empty Pockets", "Reach 100 m without collecting a single scale.",
			&"pure_height", 100, true, false, &"ripple", 100],
	# Persistence.
	[&"beat_best", "Past Your Reflection", "Climb beyond your own best height.",
			&"beat_best", 1, false, false, &"ripple", 20],
	[&"runs_10", "Thirty Tides", "Play 30 runs.",
			&"runs", 30, false, false, &"ripple", 25],
	[&"runs_50", "The Patient Koi", "Play 50 runs.",
			&"runs", 50, false, false, &"fish", 60],
	[&"runs_120", "Tide After Tide", "Play 120 runs.",
			&"runs", 120, false, false, &"fish", 100],
	[&"runs_200", "Old Friend of the Falls", "Play 200 runs.",
			&"runs", 200, false, false, &"fish", 200],
	[&"leaps_5000", "Never Still", "Bounce 5000 times in total.",
			&"bounce", 5000, false, false, &"ripple", 100],
	[&"leaps_15000", "The Long Climb", "Bounce 15000 times in total.",
			&"bounce", 15000, false, false, &"mountain", 200],
	[&"leaps_28000", "Higher Than the Rain", "Bounce 28000 times in total.",
			&"bounce", 28000, false, false, &"cloud", 150],
	# The Fish Pond.
	[&"first_fish_bought", "A New Friend", "Get a new swimmer in the Fish Pond.",
			&"fish_bought", 1, false, false, &"fish", 20],
	[&"all_species", "Every Fin", "Own the salmon, pufferfish, tuna, swordfish and anglerfish.",
			&"species_owned", 5, false, false, &"fish", 300],
	# Secrets.
	[&"three_blossoms", "Garland of Blossoms", "Spring from 10 lotus flowers in one run.",
			&"lotus", 10, true, true, &"lotus", 30],
	[&"endless_circle", "The Endless Circle", "Cross the edge 30 times in one run.",
			&"wrap", 30, true, true, &"loop", 30],
	[&"wind_child", "Child of the Wind", "Catch 4 wind charms in one run.",
			&"charm", 4, true, true, &"charm", 60],
	[&"thousand_leaps", "Leaps Beyond Count", "Bounce 3000 times in total.",
			&"bounce", 3000, false, true, &"dragon", 50],
	[&"mystery_friend", "Behind the Blot", "Find out who was hiding in the Fish Pond.",
			&"mystery_owned", 1, false, true, &"star", 100],
]


## All definitions as dictionaries, in display order.
static func build() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for row in ROWS:
		list.append({
			"id": row[0],
			"title": row[1],
			"description": row[2],
			"stat": row[3],
			"target": row[4],
			"per_run": row[5],
			"secret": row[6],
			"icon": row[7],
			"reward": row[8],
		})
	return list
