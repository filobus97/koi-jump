extends Node
## Autoload "Progress": achievements and their prizes, local best-5 leaderboard
## (by height), hints already seen, golden scales spent, the fish bought and the
## stages each fish has been seen in.
##
## Saved as JSON at SAVE_PATH with safe_file.gd. Every field is checked when
## loading; keys and ids of a newer version are kept and written back.
## It is written when a run ends or is left, when an achievement unlocks outside a
## run, when a leaderboard entry is added and when the app goes to the background.
##
## game.gd calls begin_run(), record() and end_run().

signal achievement_unlocked(id: StringName)
signal balance_changed(balance: int)
## The equipped fish changed.
signal fish_changed(id: StringName)
## A fish reached a later stage in a run than ever before.
signal stage_seen(id: StringName, stage: int)

const Config := preload("res://scripts/config.gd")
const Achievements := preload("res://scripts/achievements.gd")
const Species := preload("res://scripts/species.gd")
const SafeFile := preload("res://scripts/safe_file.gd")

const SAVE_PATH := "user://progress.json"
const BACKUP_PATH := "user://progress.json.bak"
const TEMP_PATH := "user://progress.json.tmp"
const SAVE_VERSION := 1
## Larger files are treated as corrupt.
const MAX_FILE_BYTES := 65536
const MAX_COUNT := 1000000000
const MAX_HINTS := 32
const MAX_HINT_LENGTH := 32
## Limits for ids of a newer version that are only carried along.
const MAX_UNKNOWN_IDS := 256
const MAX_ID_LENGTH := 64

const BOARD_SIZE := 5
const NAME_LENGTH := 3
const NAME_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 "
const DEFAULT_NAME := "KOI"

## Last initials used.
var last_name: String = DEFAULT_NAME

var _defs: Array[Dictionary] = []
var _by_id: Dictionary = {}        # id -> definition
var _unlocked: Dictionary = {}     # id -> true
var _life: Dictionary = {}         # stat -> total over all runs
var _best: Dictionary = {}         # stat -> best value of a single run
var _run: Dictionary = {}          # stat -> value in the current run
var _board: Array[Dictionary] = []
var _hints: Array[String] = []
var _spent: int = 0
var _owned: Dictionary = {Species.DEFAULT: true}   # id -> true
var _equipped: StringName = Species.DEFAULT
var _seen: Dictionary = {}         # fish id -> highest stage reached in a run
var _run_fish: StringName = Species.DEFAULT

var _run_active: bool = false
var _dirty: bool = false
## The loaded file, for what this version does not understand.
var _loaded: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_defs = Achievements.build()
	for def in _defs:
		_by_id[def["id"]] = def
	load_data()
	_seed_leaderboard()
	GameState.scales_changed.connect(_on_scales_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	# Players who already got far keep what they earned.
	_evaluate_all()
	save_if_dirty()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_if_dirty()


# --- Runs and events ------------------------------------------------------------

## Start counting a new run.
func begin_run() -> void:
	_run.clear()
	_run_fish = _equipped
	_run_active = true


## True from begin_run() to end_run().
func is_run_active() -> bool:
	return _run_active


## Count the run as played (also one left early) and save. Safe to call twice.
func end_run() -> void:
	if not _run_active:
		return
	_run_active = false
	if int(_run.get(&"height", 0)) > 0:
		_add(&"runs", 1)
		_evaluate(&"runs")
	save_if_dirty()


## Report something that happened. &"height" takes the height in metres reached
## so far in this run; every other event adds `amount`.
func record(event: StringName, amount: int = 1) -> void:
	if not Achievements.STATS.has(event) or amount <= 0:
		return
	if event == &"height":
		_raise(&"height", amount)
		# "pure" height only grows while no scale has been collected.
		if int(_run.get(&"scale", 0)) == 0:
			_raise(&"pure_height", amount)
			_evaluate(&"pure_height")
	else:
		_add(event, amount)
	_evaluate(event)


func _add(stat: StringName, amount: int) -> void:
	_run[stat] = mini(int(_run.get(stat, 0)) + amount, MAX_COUNT)
	_life[stat] = mini(int(_life.get(stat, 0)) + amount, MAX_COUNT)
	_best[stat] = maxi(int(_best.get(stat, 0)), int(_run[stat]))
	_dirty = true


func _raise(stat: StringName, value: int) -> void:
	_run[stat] = maxi(int(_run.get(stat, 0)), mini(value, MAX_COUNT))
	if int(_run[stat]) > int(_best.get(stat, 0)):
		_best[stat] = _run[stat]
		_dirty = true


# --- Achievements ---------------------------------------------------------------

func all_achievements() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for def in _defs:
		list.append({
			"id": def["id"],
			"title": def["title"],
			"description": def["description"],
			"target": def["target"],
			"secret": def["secret"],
			"icon": def["icon"],
			"reward": _reward_of(def),
		})
	return list


func is_unlocked(id: StringName) -> bool:
	return _unlocked.has(id)


func progress_of(id: StringName) -> int:
	if not _by_id.has(id):
		return 0
	var def: Dictionary = _by_id[id]
	var target: int = def["target"]
	if _unlocked.has(id):
		return target
	return clampi(_saved_value(def), 0, target)


func unlocked_count() -> int:
	return _unlocked.size()


## Golden scales given by the unlocked achievements. Derived, never stored, so
## nothing is paid twice and old saves get their prizes too.
func achievement_bonus() -> int:
	var total: int = 0
	for id in _unlocked:
		total += _reward_of(_by_id[id])
	return mini(total, MAX_COUNT)


func _reward_of(def: Dictionary) -> int:
	return maxi(0, int(def.get("reward", 0)))


## Best value on record for the counter behind a definition.
func _saved_value(def: Dictionary) -> int:
	var stat: StringName = def["stat"]
	# The shop counters follow what is owned, so they can never disagree with it.
	if stat == &"fish_bought":
		return Species.ORDER.filter(is_owned).size() - 1
	if stat == &"species_owned":
		return Species.FIVE_FISH.filter(is_owned).size()
	if stat == &"mystery_owned":
		return Species.MYSTERY_IDS.filter(is_owned).size()
	if def["per_run"]:
		var value: int = int(_best.get(stat, 0))
		if stat == &"height":
			value = maxi(value, GameState.best_height_m)
		return value
	# Lifetime scales are kept by GameState (they predate this file).
	if stat == &"scale":
		return GameState.total_scales
	return int(_life.get(stat, 0))


## Unlock every definition using `stat` whose target has just been reached.
func _evaluate(stat: StringName) -> void:
	for def in _defs:
		if def["stat"] != stat or _unlocked.has(def["id"]):
			continue
		var value: int = int(_run.get(stat, 0)) if def["per_run"] else _saved_value(def)
		if value >= int(def["target"]):
			_unlock(def["id"])


## Unlock from saved totals and records.
func _evaluate_all() -> void:
	for def in _defs:
		if not _unlocked.has(def["id"]) and _saved_value(def) >= int(def["target"]):
			_unlock(def["id"])


func _unlock(id: StringName) -> void:
	_unlocked[id] = true
	_dirty = true
	# No disk write in the middle of a run: end_run() and leaving the app save.
	# Otherwise one write at the end of the frame, however many unlock at once.
	if not _run_active:
		save_if_dirty.call_deferred()
	achievement_unlocked.emit(id)
	if _reward_of(_by_id[id]) > 0:
		balance_changed.emit(balance())


# --- Leaderboard ----------------------------------------------------------------

## Best entries, highest first: {name, height_m, stage, fish}.
func leaderboard() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for entry in _board:
		var row: Dictionary = entry.duplicate()
		row.erase("saved")
		copy.append(row)
	return copy


func qualifies(height_m: int) -> bool:
	if height_m <= 0:
		return false
	return _board.size() < BOARD_SIZE or height_m > int(_board[_board.size() - 1]["height_m"])


## Add a result. Returns its rank (0 = best) or -1 if it did not make the board.
## `fish` is the fish of the run; empty means the equipped one.
func add_leaderboard_entry(initials: String, height_m: int, stage: int,
		fish: StringName = &"") -> int:
	if not qualifies(height_m):
		return -1
	last_name = sanitize_name(initials)
	var rank: int = _insert_entry(_make_entry(last_name, height_m, stage,
			_equipped if fish == &"" else fish))
	_dirty = true
	save_if_dirty()
	return rank


## Puts an entry in its place (equal heights keep the older one above) and
## trims the board. Returns the rank.
func _insert_entry(entry: Dictionary) -> int:
	var rank: int = 0
	while rank < _board.size() and int(_board[rank]["height_m"]) >= int(entry["height_m"]):
		rank += 1
	_board.insert(rank, entry)
	if _board.size() > BOARD_SIZE:
		_board.resize(BOARD_SIZE)
	return rank


## Upper case A-Z, 0-9 and space, at most three; blank becomes "KOI".
func sanitize_name(raw: String) -> String:
	var out: String = ""
	for c in raw.left(64).to_upper():
		if NAME_CHARS.contains(c):
			out += c
			if out.length() >= NAME_LENGTH:
				break
	return DEFAULT_NAME if out.strip_edges().is_empty() else out


func _make_entry(initials: String, height_m: int, stage: int, fish: StringName) -> Dictionary:
	return {
		"name": initials,
		"height_m": clampi(height_m, 0, MAX_COUNT),
		"stage": clampi(stage, 0, Config.EVOLUTION_NAMES.size() - 1),
		"fish": String(Species.valid_id(fish)),
	}


## A player from before the leaderboard (no "board" in the file) finds their
## record on it. Later, a height from a run that never ended adds no entry.
func _seed_leaderboard() -> void:
	if _loaded.has("board") or GameState.best_height_m <= 0:
		return
	_board.append(_make_entry(DEFAULT_NAME, GameState.best_height_m,
			_stage_at(GameState.best_height_m), Species.DEFAULT))
	_dirty = true


func _stage_at(height_m: int) -> int:
	var stage: int = 0
	for i in Config.EVOLUTION_HEIGHTS.size():
		if height_m >= Config.EVOLUTION_HEIGHTS[i]:
			stage = i
	return stage


# --- Stages seen ----------------------------------------------------------------

## The latest stage the player has been with this fish in a run; 0 is the base
## form, which always counts.
func seen_stage(id: StringName) -> int:
	return mini(int(_seen.get(id, 0)), Config.EVOLUTION_NAMES.size() - 1)


## Only a run counts. Written with the next save (pause, end or leaving).
func _on_stage_changed(stage: int) -> void:
	if _run_active and _mark_seen(_run_fish, stage):
		stage_seen.emit(_run_fish, stage)


func _mark_seen(id: StringName, stage: int) -> bool:
	if stage <= int(_seen.get(id, 0)):
		return false
	_seen[id] = stage
	_dirty = true
	return true


## For saves from before stages were recorded: what the leaderboard shows, and
## for the koi the best height.
func _derive_seen() -> void:
	for entry in _board:
		_mark_seen(StringName(str(entry["fish"])), int(entry["stage"]))
	_mark_seen(Species.DEFAULT, _stage_at(GameState.best_height_m))


# --- Hints and golden scales ----------------------------------------------------

func has_seen_hint(id: StringName) -> bool:
	return _hints.has(String(id))


## Saved with the next save (no disk write in the middle of a run).
func mark_hint_seen(id: StringName) -> void:
	var key: String = String(id)
	if _hints.has(key) or key.length() > MAX_HINT_LENGTH or _hints.size() >= MAX_HINTS:
		return
	_hints.append(key)
	_dirty = true


## Golden scales available to spend: collected plus prizes, minus spent.
func balance() -> int:
	return maxi(0, GameState.total_scales + achievement_bonus() - _spent)


## Spend without getting anything. False (and nothing changes) if the balance
## is too small.
func spend(amount: int) -> bool:
	if amount <= 0 or amount > balance():
		return false
	_spent += amount
	_dirty = true
	save_if_dirty()
	balance_changed.emit(balance())
	return true


# --- Fish -----------------------------------------------------------------------

## Owned fish in shop order. The koi is always there.
func owned_fish() -> Array[StringName]:
	var list: Array[StringName] = []
	for id in Species.shop_ids():
		if _owned.has(id):
			list.append(id)
	return list


func is_owned(id: StringName) -> bool:
	return _owned.has(id)


func equipped_fish() -> StringName:
	return _equipped


## Pay for a fish and own it, saved at once in one write. False (and nothing
## changes) if it is unknown, already owned or too expensive.
func buy(id: StringName) -> bool:
	if not Species.exists(id) or Species.is_secret(id) or _owned.has(id):
		return false
	var price: int = Species.price_of(id)
	if price > balance():
		return false
	_spent += price
	_owned[id] = true
	_dirty = true
	save_if_dirty()
	balance_changed.emit(balance())
	for stat: StringName in [&"fish_bought", &"species_owned", &"mystery_owned"]:
		_evaluate(stat)
	return true


## Own a hidden swimmer, free of charge and saved at once. False if `id` is not
## one or is owned already.
func unlock_secret(id: StringName) -> bool:
	if not Species.is_secret(id) or _owned.has(id):
		return false
	_owned[id] = true
	_dirty = true
	save_if_dirty()
	return true


## Progress was reset: hides the secret swimmers and the stages seen again.
func lock_secrets() -> void:
	var was: StringName = _equipped
	_seen.clear()
	_loaded.erase("seen")
	for id in Species.SECRETS:
		_owned.erase(id)
	for entry in _board:
		if Species.is_secret(StringName(str(entry["fish"]))):
			entry["fish"] = String(Species.DEFAULT)
	if Species.is_secret(_equipped):
		_equipped = Species.DEFAULT
	_dirty = true
	save_if_dirty()
	if was != _equipped:
		fish_changed.emit(_equipped)


## Swim as an owned fish. False if it is not owned.
func equip(id: StringName) -> bool:
	if not _owned.has(id):
		return false
	# The player's choice replaces a fish only a newer version knows.
	var replaced: bool = _loaded.erase("equipped") and id == _equipped
	if replaced:
		_dirty = true
		save_if_dirty()
	if id != _equipped:
		_equipped = id
		_dirty = true
		save_if_dirty()
		fish_changed.emit(id)
	return true


func _on_scales_changed(_scales: int) -> void:
	balance_changed.emit(balance())


# --- Persistence ----------------------------------------------------------------

## Reads the save file, or a copy of it if it is missing or corrupt.
func load_data() -> void:
	_reset_fields()
	var text: String = SafeFile.read(SAVE_PATH, MAX_FILE_BYTES, _is_valid)
	if not text.is_empty():
		_apply(SafeFile.parse_object(text))
	_dirty = false
	if not _loaded.has("seen"):
		_derive_seen()


func _is_valid(text: String) -> bool:
	return SafeFile.parse_object(text) != null


func save_if_dirty() -> void:
	if _dirty:
		save_data()


## False if the file could not be written.
func save_data() -> bool:
	var saved: bool = SafeFile.write(SAVE_PATH, JSON.stringify(_to_data()),
			MAX_FILE_BYTES, _is_valid)
	_dirty = not saved
	return saved


## Reads a replaced save file and tells the screens. Nothing is evaluated, so
## no achievement is announced for what was imported.
func reload() -> void:
	load_data()
	balance_changed.emit(balance())
	fish_changed.emit(_equipped)


## What an export file is made of.
func export_data() -> Dictionary:
	return _to_data()


## The scales to spend with this progress.json data and lifetime count.
func balance_of(data: Dictionary, total_scales: int) -> int:
	var won: int = 0
	for def in _defs:
		if String(def["id"]) in data.get("unlocked", []):
			won += _reward_of(def)
	return maxi(0, total_scales + won - _to_count(data.get("spent")))


## The fish owned in this progress.json data, the koi included.
func fish_count_of(data: Dictionary) -> int:
	var owned: Array = data.get("owned", [])
	return Species.shop_ids().filter(func(id: StringName) -> bool:
		return id == Species.DEFAULT or String(id) in owned).size()


func _reset_fields() -> void:
	last_name = DEFAULT_NAME
	_unlocked.clear()
	_life.clear()
	_best.clear()
	_board.clear()
	_hints.clear()
	_spent = 0
	_owned = {Species.DEFAULT: true}
	_equipped = Species.DEFAULT
	_seen.clear()
	_loaded = {}
	_dirty = false


## The loaded file with everything this version knows written over it.
func _to_data() -> Dictionary:
	var unlocked: Array = []
	for id in _unlocked:
		unlocked.append(String(id))
	unlocked.append_array(_unknown_ids("unlocked", _is_achievement))
	var owned: Array = owned_fish().map(func(id: StringName) -> String: return String(id))
	owned.append_array(_unknown_ids("owned", Species.exists))
	var equipped: String = String(_equipped)
	var other: Variant = _loaded.get("equipped")
	if other is String and other.length() <= MAX_ID_LENGTH \
			and not Species.exists(StringName(other)):
		equipped = other
	var data: Dictionary = _loaded.duplicate()
	data.merge({
		"version": maxi(SAVE_VERSION, _to_count(_loaded.get("version"))),
		"unlocked": unlocked,
		"life": _stats_to_data(_life, _loaded.get("life")),
		"best": _stats_to_data(_best, _loaded.get("best")),
		"board": _board.map(_row_to_data),
		"last_name": last_name,
		"hints": _hints,
		"spent": _spent,
		"owned": owned,
		"equipped": equipped,
		"seen": _seen_to_data(),
	}, true)
	return data


## Known fish from here, unknown ones as they were loaded.
func _seen_to_data() -> Dictionary:
	var loaded: Variant = _loaded.get("seen")
	var out: Dictionary = loaded.duplicate() if loaded is Dictionary else {}
	for id in Species.shop_ids():
		out.erase(String(id))
	for id in _seen:
		out[String(id)] = _seen[id]
	return out


func _is_achievement(id: StringName) -> bool:
	return _by_id.has(id)


## Ids in a loaded list that this version does not know.
func _unknown_ids(key: String, is_known: Callable) -> Array:
	var ids: Array = []
	var list: Variant = _loaded.get(key)
	if list is Array:
		for value in list:
			if value is String and value.length() <= MAX_ID_LENGTH and not ids.has(value) \
					and ids.size() < MAX_UNKNOWN_IDS and not is_known.call(StringName(value)):
				ids.append(value)
	return ids


func _stats_to_data(stats: Dictionary, loaded: Variant) -> Dictionary:
	var out: Dictionary = loaded.duplicate() if loaded is Dictionary else {}
	for stat in Achievements.STATS:
		out.erase(String(stat))
	for stat in stats:
		out[String(stat)] = stats[stat]
	return out


## A leaderboard row, with the extra fields, fish and stage it was loaded with.
func _row_to_data(entry: Dictionary) -> Dictionary:
	var saved: Dictionary = entry.get("saved", {})
	var row: Dictionary = saved.duplicate()
	row.merge(entry, true)
	row.erase("saved")
	var fish: Variant = saved.get("fish")
	if fish is String and fish.length() <= MAX_ID_LENGTH and not Species.exists(StringName(fish)):
		row["fish"] = fish
	row["stage"] = maxi(int(entry["stage"]), _to_count(saved.get("stage")))
	return row


## Copy only well-formed values out of the loaded data.
func _apply(data: Dictionary) -> void:
	_loaded = data
	var unlocked: Variant = data.get("unlocked")
	if unlocked is Array:
		for value in unlocked:
			if value is String and _by_id.has(StringName(value)):
				_unlocked[StringName(value)] = true
	_apply_stats(data.get("life"), _life)
	_apply_stats(data.get("best"), _best)
	var board: Variant = data.get("board")
	if board is Array:
		for value in board:
			if not value is Dictionary:
				continue
			var row: Dictionary = value
			# Older entries also had a score; only the height counts now.
			var height_m: int = _to_count(row.get("height_m"))
			if not row.get("name") is String or height_m <= 0:
				continue
			# Entries from before the shop have no fish: they were koi.
			var fish: Variant = row.get("fish")
			var entry: Dictionary = _make_entry(sanitize_name(row["name"]), height_m,
					_to_count(row.get("stage")),
					StringName(fish) if fish is String else Species.DEFAULT)
			var saved: Dictionary = row.duplicate()
			saved.erase("score")
			entry["saved"] = saved
			_insert_entry(entry)
	if data.get("last_name") is String:
		last_name = sanitize_name(data["last_name"])
	var hints: Variant = data.get("hints")
	if hints is Array:
		for value in hints:
			if value is String and value.length() <= MAX_HINT_LENGTH \
					and not _hints.has(value) and _hints.size() < MAX_HINTS:
				_hints.append(value)
	# Never more than was collected and won: if the scale count is lost or
	# reset, the fish stay and new scales count again. A newer version's prizes
	# cannot be counted here, so then nothing is cut.
	_spent = _to_count(data.get("spent"))
	if _to_count(data.get("version")) <= SAVE_VERSION \
			and _unknown_ids("unlocked", _is_achievement).is_empty() \
			and _unknown_ids("owned", Species.exists).is_empty():
		_spent = mini(_spent, GameState.total_scales + achievement_bonus())
	var owned: Variant = data.get("owned")
	if owned is Array:
		for value in owned:
			if value is String and Species.exists(StringName(value)):
				_owned[StringName(value)] = true
	var seen: Variant = data.get("seen")
	if seen is Dictionary:
		for id: StringName in Species.shop_ids():
			_mark_seen(id, _to_count(seen.get(String(id))))
	var equipped: Variant = data.get("equipped")
	if equipped is String and _owned.has(StringName(equipped)):
		_equipped = StringName(equipped)


func _apply_stats(source: Variant, target: Dictionary) -> void:
	if not source is Dictionary:
		return
	var dict: Dictionary = source
	for stat in Achievements.STATS:
		var value: int = _to_count(dict.get(String(stat)))
		if value > 0:
			target[stat] = value


## A JSON number as an int in 0..MAX_COUNT; anything else is 0.
func _to_count(value: Variant) -> int:
	if not (value is float or value is int):
		return 0
	var number: float = float(value)
	if not is_finite(number):
		return 0
	return int(clampf(number, 0.0, float(MAX_COUNT)))
