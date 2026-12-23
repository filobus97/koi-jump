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
			&"bounce", 1, false, false, &"ripple", 5],
	[&"first_glint", "A Glint in the Water", "Collect a golden scale.",
			&"scale", 1, false, false, &"scale", 5],
	# The journey upwards (heights match biomes.gd).
	[&"reach_river", "Against the Current", "Climb to the Salmon River (40 m).",
			&"height", 40, true, false, &"fish", 10],
	[&"reach_gorge", "Song of the Falls", "Climb to the Waterfall Gorge (150 m).",
			&"height", 150, true, false, &"drop", 15],
	[&"reach_summit", "Above the Mist", "Climb to the Misty Summit (400 m).",
			&"height", 400, true, false, &"mountain", 25],
	[&"dragon", "Through the Dragon Gate", "Become a dragon and reach the sky (700 m).",
			&"height", 700, true, false, &"dragon", 100],
	[&"reach_space", "Where the Air Ends", "Climb to the Edge of Space (900 m).",
			&"height", 900, true, false, &"cloud", 90],
	[&"reach_solar", "Among Wandering Worlds", "Climb to the Solar System (1100 m).",
			&"height", 1100, true, false, &"planet", 150],
	[&"reach_galaxy", "River of Stars", "Climb to the Galaxy (1350 m).",
			&"height", 1350, true, false, &"star", 300],
	[&"reach_deep", "The Red Horizon", "Climb into Deep Space (1550 m).",
			&"height", 1550, true, false, &"star", 600],
	# Golden scales.
	[&"scales_run_10", "Pocketful of Sun", "Collect 30 golden scales in one run.",
			&"scale", 30, true, false, &"scale", 10],
	[&"scales_run_30", "Robed in Gold", "Collect 150 golden scales in one run.",
			&"scale", 150, true, false, &"scale", 20],
	[&"scales_run_80", "Heavy with Gold", "Collect 300 golden scales in one run.",
			&"scale", 300, true, false, &"scale", 150],
	[&"scales_run_150", "Sunk in Treasure", "Collect 600 golden scales in one run.",
			&"scale", 600, true, false, &"scale", 500],
	[&"scales_100", "Golden Shoal", "Collect 300 golden scales in total.",
			&"scale", 300, false, false, &"scale", 10],
	[&"scales_500", "The Dragon's Hoard", "Collect 5000 golden scales in total.",
			&"scale", 5000, false, false, &"scale", 200],
	[&"scales_2500", "A River of Gold", "Collect 9000 golden scales in total.",
			&"scale", 9000, false, false, &"scale", 300],
	[&"scales_6000", "The Gilded Pond", "Collect 20000 golden scales in total.",
			&"scale", 20000, false, false, &"scale", 600],
	[&"scales_10000", "A Sea of Suns", "Collect 26000 golden scales in total.",
			&"scale", 26000, false, false, &"scale", 1200],
	# Things on the way.
	[&"lotus_10", "Lotus Dancer", "Spring from 60 lotus flowers in total.",
			&"lotus", 60, false, false, &"lotus", 20],
	[&"lotus_250", "Lotus Keeper", "Spring from 450 lotus flowers in total.",
			&"lotus", 450, false, false, &"lotus", 300],
	[&"lotus_700", "Garden on the Water", "Spring from 1600 lotus flowers in total.",
			&"lotus", 1600, false, false, &"lotus", 400],
	[&"first_charm", "Borrowed Wind", "Catch a wind charm.",
			&"charm", 1, false, false, &"charm", 5],
	[&"charm_60", "Friend of the Wind", "Catch 130 wind charms in total.",
			&"charm", 130, false, false, &"charm", 350],
	[&"charm_200", "Carried by the Sky", "Catch 300 wind charms in total.",
			&"charm", 300, false, false, &"charm", 600],
	[&"crumble_25", "Stones That Let Go", "Leap from 100 crumbling rocks in total.",
			&"crumble", 100, false, false, &"rock", 40],
	[&"crumble_500", "Nothing Holds Forever", "Leap from 1300 crumbling rocks in total.",
			&"crumble", 1300, false, false, &"rock", 500],
	[&"crumble_1300", "Master of Falling Stones", "Leap from 2700 crumbling rocks in total.",
			&"crumble", 2700, false, false, &"rock", 700],
	[&"wet_5", "Grace on Wet Stone", "Bounce on 30 wet rocks in one run.",
			&"wet_rock", 30, true, false, &"drop", 15],
	[&"wet_1200", "Sure of Every Stone", "Bounce on 4000 wet rocks in total.",
			&"wet_rock", 4000, false, false, &"drop", 500],
	[&"wet_3600", "One with the Spray", "Bounce on 5500 wet rocks in total.",
			&"wet_rock", 5500, false, false, &"drop", 700],
	[&"wrap_10", "Around the Scroll", "Swim off one side and back on the other 150 times in total.",
			&"wrap", 150, false, false, &"loop", 20],
	[&"pure_100", "Empty Pockets", "Reach 100 m without collecting a single scale.",
			&"pure_height", 100, true, false, &"ripple", 150],
	# Persistence.
	[&"beat_best", "Past Your Reflection", "Climb beyond your own best height.",
			&"beat_best", 1, false, false, &"ripple", 10],
	[&"runs_10", "Thirty Tides", "Play 30 runs.",
			&"runs", 30, false, false, &"ripple", 40],
	[&"runs_50", "The Patient Koi", "Play 80 runs.",
			&"runs", 80, false, false, &"fish", 200],
	[&"runs_120", "Tide After Tide", "Play 135 runs.",
			&"runs", 135, false, false, &"fish", 450],
	[&"runs_200", "Old Friend of the Falls", "Play 150 runs.",
			&"runs", 150, false, false, &"fish", 700],
	[&"leaps_5000", "Never Still", "Bounce 8500 times in total.",
			&"bounce", 8500, false, false, &"ripple", 350],
	[&"leaps_15000", "The Long Climb", "Bounce 23000 times in total.",
			&"bounce", 23000, false, false, &"mountain", 700],
	[&"leaps_28000", "Higher Than the Rain", "Bounce 42000 times in total.",
			&"bounce", 42000, false, false, &"cloud", 700],
	# The Fish Pond.
	[&"first_fish_bought", "A New Friend", "Get a new swimmer in the Fish Pond.",
			&"fish_bought", 1, false, false, &"fish", 10],
	[&"all_species", "Every Fin", "Own the salmon, pufferfish, tuna, swordfish and anglerfish.",
			&"species_owned", 5, false, false, &"fish", 500],
	# Secrets.
	[&"three_blossoms", "Garland of Blossoms", "Spring from 10 lotus flowers in one run.",
			&"lotus", 10, true, true, &"lotus", 30],
	[&"endless_circle", "The Endless Circle", "Cross the edge 30 times in one run.",
			&"wrap", 30, true, true, &"loop", 30],
	[&"wind_child", "Child of the Wind", "Catch 4 wind charms in one run.",
			&"charm", 4, true, true, &"charm", 40],
	[&"thousand_leaps", "Leaps Beyond Count", "Bounce 3000 times in total.",
			&"bounce", 3000, false, true, &"dragon", 60],
	[&"mystery_friend", "Behind the Blot", "Find out who was hiding in the Fish Pond.",
			&"mystery_owned", 1, false, true, &"star", 300],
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
