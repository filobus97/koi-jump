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

## id, title, description, stat, target, per_run, secret, icon
const ROWS: Array[Array] = [
	# First steps.
	[&"first_ripple", "First Ripple", "Bounce on a platform.",
			&"bounce", 1, false, false, &"ripple"],
	[&"first_glint", "A Glint in the Water", "Collect a golden scale.",
			&"scale", 1, false, false, &"scale"],
	# The journey upwards (heights match biomes.gd).
	[&"reach_river", "Against the Current", "Climb to the Salmon River (40 m).",
			&"height", 40, true, false, &"fish"],
	[&"reach_gorge", "Song of the Falls", "Climb to the Waterfall Gorge (130 m).",
			&"height", 130, true, false, &"drop"],
	[&"reach_summit", "Above the Mist", "Climb to the Misty Summit (300 m).",
			&"height", 300, true, false, &"mountain"],
	[&"dragon", "Through the Dragon Gate", "Become a dragon and reach the sky (500 m).",
			&"height", 500, true, false, &"dragon"],
	[&"reach_space", "Where the Air Ends", "Climb to the Edge of Space (700 m).",
			&"height", 700, true, false, &"cloud"],
	[&"reach_solar", "Among Wandering Worlds", "Climb to the Solar System (950 m).",
			&"height", 950, true, false, &"planet"],
	[&"reach_galaxy", "River of Stars", "Climb to the Galaxy (1300 m).",
			&"height", 1300, true, false, &"star"],
	[&"reach_deep", "The Red Horizon", "Climb into Deep Space (1750 m).",
			&"height", 1750, true, false, &"star"],
	# Golden scales.
	[&"scales_run_10", "Pocketful of Sun", "Collect 10 golden scales in one run.",
			&"scale", 10, true, false, &"scale"],
	[&"scales_run_30", "Robed in Gold", "Collect 30 golden scales in one run.",
			&"scale", 30, true, false, &"scale"],
	[&"scales_100", "Golden Shoal", "Collect 100 golden scales in total.",
			&"scale", 100, false, false, &"scale"],
	[&"scales_500", "The Dragon's Hoard", "Collect 500 golden scales in total.",
			&"scale", 500, false, false, &"scale"],
	# Things on the way.
	[&"lotus_10", "Lotus Dancer", "Spring from 10 lotus flowers in total.",
			&"lotus", 10, false, false, &"lotus"],
	[&"first_charm", "Borrowed Wind", "Catch a wind charm.",
			&"charm", 1, false, false, &"charm"],
	[&"crumble_25", "Stones That Let Go", "Leap from 25 crumbling rocks in total.",
			&"crumble", 25, false, false, &"rock"],
	[&"wet_5", "Grace on Wet Stone", "Bounce on 5 wet rocks in one run.",
			&"wet_rock", 5, true, false, &"drop"],
	[&"wrap_10", "Around the Scroll", "Swim off one side and back on the other 10 times in total.",
			&"wrap", 10, false, false, &"loop"],
	[&"pure_100", "Empty Pockets", "Reach 100 m without collecting a single scale.",
			&"pure_height", 100, true, false, &"ripple"],
	# Persistence.
	[&"beat_best", "Past Your Reflection", "Climb beyond your own best height.",
			&"beat_best", 1, false, false, &"ripple"],
	[&"runs_10", "Ten Tides", "Play 10 runs.",
			&"runs", 10, false, false, &"ripple"],
	[&"runs_50", "The Patient Koi", "Play 50 runs.",
			&"runs", 50, false, false, &"fish"],
	# The Fish Pond.
	[&"first_fish_bought", "A New Friend", "Get a new swimmer in the Fish Pond.",
			&"fish_bought", 1, false, false, &"fish"],
	[&"all_species", "Every Fin", "Own the salmon, pufferfish, tuna, swordfish and anglerfish.",
			&"species_owned", 5, false, false, &"fish"],
	# Secrets.
	[&"three_blossoms", "Three Blossoms", "Spring from 3 lotus flowers in one run.",
			&"lotus", 3, true, true, &"lotus"],
	[&"endless_circle", "The Endless Circle", "Cross the edge 6 times in one run.",
			&"wrap", 6, true, true, &"loop"],
	[&"wind_child", "Child of the Wind", "Catch 3 wind charms in one run.",
			&"charm", 3, true, true, &"charm"],
	[&"thousand_leaps", "A Thousand Leaps", "Bounce 1000 times in total.",
			&"bounce", 1000, false, true, &"dragon"],
	[&"mystery_friend", "Behind the Blot", "Find out who was hiding in the Fish Pond.",
			&"mystery_owned", 1, false, true, &"star"],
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
		})
	return list
