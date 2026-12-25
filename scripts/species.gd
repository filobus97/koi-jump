extends RefCounted
## The catalogue of the Fish Pond shop (data only): every swimmer the player can
## be. All are cosmetic: same size, physics and evolution heights.
## Progress (autoload) keeps what is owned; koi_art.gd draws the ids listed here.
##
## To add an entry, append it to ORDER with a price above the last one. The last
## entry is always the mystery character, so the previous one then shows openly.
## A new mystery also goes into MYSTERY_IDS.
## SECRETS are not for sale and are listed after ORDER; players read "Special".

const Config := preload("res://scripts/config.gd")

## Always owned, and used when an id is unknown.
const DEFAULT := &"kohaku"

## Shop order, cheapest first.
const ORDER: Array[StringName] = [&"kohaku", &"ogon", &"asagi", &"showa", &"tancho",
		&"salmon", &"puffer", &"tuna", &"swordfish", &"angler", &"frog"]
## Hidden swimmers: unlocked, never bought. They count for no achievement.
const SECRETS: Array[StringName] = [&"bass", &"sole"]
## What players call the SECRETS, as a group.
const SPECIAL_NAME := "Special"
## The fish of the "own them all" achievement. Fixed: later entries do not count.
const FIVE_FISH: Array[StringName] = [&"salmon", &"puffer", &"tuna", &"swordfish", &"angler"]
## Characters that are or were the mystery, for the secret achievement.
const MYSTERY_IDS: Array[StringName] = [&"frog"]

## id -> name, short name (used in stage names), price in golden scales, description.
const ENTRIES := {
	&"kohaku": ["Koi", "Koi", 0, "The red and white climber."],
	&"ogon": ["Golden Ogon", "Koi", 100, "A koi of plain, warm gold."],
	&"asagi": ["Blue Asagi", "Koi", 1000, "Blue scales over a red belly."],
	&"showa": ["Black Showa", "Koi", 2000, "Ink black with red and white."],
	&"tancho": ["Red-cap Tancho", "Koi", 3200, "White, with one red sun."],
	&"salmon": ["Salmon", "Salmon", 4500, "Born to leap up waterfalls."],
	&"puffer": ["Pufferfish", "Puffer", 6000, "Round, spiny and pleased."],
	&"tuna": ["Tuna", "Tuna", 7500, "A sleek swimmer of open seas."],
	&"swordfish": ["Swordfish", "Swordfish", 9500, "A long bill that points the way."],
	&"angler": ["Anglerfish", "Angler", 12000, "Brings a little lamp to the dark."],
	&"frog": ["Frog", "Frog", 16000, "Not a fish, and proud to climb."],
	&"bass": ["Bass", "Bass", 0, "Sings very, very low."],
	&"sole": ["Sole", "Sole", 0, "Flat out the fastest. Not really."],
}


static func exists(id: StringName) -> bool:
	return ENTRIES.has(id)


## `id`, or the default if it is unknown.
static func valid_id(id: StringName) -> StringName:
	return id if ENTRIES.has(id) else DEFAULT


static func name_of(id: StringName) -> String:
	return ENTRIES[valid_id(id)][0]


static func short_name_of(id: StringName) -> String:
	return ENTRIES[valid_id(id)][1]


static func price_of(id: StringName) -> int:
	return ENTRIES[valid_id(id)][2]


static func description_of(id: StringName) -> String:
	return ENTRIES[valid_id(id)][3]


## Everyone, in the order the shop lists them.
static func shop_ids() -> Array[StringName]:
	var ids: Array[StringName] = ORDER.duplicate()
	ids.append_array(SECRETS)
	return ids


static func is_secret(id: StringName) -> bool:
	return SECRETS.has(id)


## The order of the Fish Pond, in two groups. First the fish: the owned ones, then
## those for sale (cheap to dear, so the mystery last). Then the SECRETS: the
## found ones, then the locked ones. Each part keeps the catalogue order. What is
## equipped changes nothing.
static func pond_order(owned: Array[StringName]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for group: Array[StringName] in [ORDER, SECRETS]:
		for have: bool in [true, false]:
			for id in group:
				if owned.has(id) == have:
					ids.append(id)
	return ids


## The last entry of the catalogue.
static func mystery_id() -> StringName:
	return ORDER[ORDER.size() - 1]


## True while the shop must not show who `id` is: the last entry, not yet owned.
static func is_mystery(id: StringName, owned: Array[StringName]) -> bool:
	return id == mystery_id() and not owned.has(id)


## "Salmon", "Golden Salmon", ... "Dragon"; the koi names are in Config.
static func stage_name(id: StringName, stage: int) -> String:
	var index: int = clampi(stage, 0, Config.EVOLUTION_NAMES.size() - 1)
	return Config.EVOLUTION_NAMES[index].replace("Koi", short_name_of(id))


## "a" or "an", for the word that follows.
static func article_for(word: String) -> String:
	return "an" if not word.is_empty() and "aeiou".contains(word.left(1).to_lower()) else "a"
