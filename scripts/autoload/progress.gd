extends Node
## Autoload "Progress": achievements and their prizes, local best-5 leaderboard
## (by height), hints already seen, golden scales spent and the fish bought.
##
## Saved as JSON at SAVE_PATH. Every field is checked when loading, the file is
## written to a temp file first and the previous good file is kept as BACKUP_PATH.
## It is written when a run ends or is left, when an achievement unlocks outside a
## run, when a leaderboard entry is added and when the app goes to the background.
##
## game.gd calls begin_run(), record() and end_run().

signal achievement_unlocked(id: StringName)
signal balance_changed(balance: int)
## The equipped fish changed.
signal fish_changed(id: StringName)

const Config := preload("res://scripts/config.gd")
const Achievements := preload("res://scripts/achievements.gd")
const Species := preload("res://scripts/species.gd")

const SAVE_PATH := "user://progress.json"
const BACKUP_PATH := "user://progress.json.bak"
const TEMP_PATH := "user://progress.json.tmp"
const SAVE_VERSION := 1
## Larger files are treated as corrupt.
const MAX_FILE_BYTES := 65536
const MAX_COUNT := 1000000000
const MAX_HINTS := 32
const MAX_HINT_LENGTH := 32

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

var _run_active: bool = false
var _dirty: bool = false
## True while the file at SAVE_PATH is known to be good (safe to keep as backup).
var _main_is_good: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_defs = Achievements.build()
	for def in _defs:
		_by_id[def["id"]] = def
	load_data()
	_seed_leaderboard()
	GameState.scales_changed.connect(_on_scales_changed)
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
	_run_active = true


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
		copy.append(entry.duplicate())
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


## A player from before the leaderboard finds their record on it.
func _seed_leaderboard() -> void:
	if not _board.is_empty() or GameState.best_height_m <= 0:
		return
	var stage: int = 0
	for i in Config.EVOLUTION_HEIGHTS.size():
		if GameState.best_height_m >= Config.EVOLUTION_HEIGHTS[i]:
			stage = i
	_board.append(_make_entry(DEFAULT_NAME, GameState.best_height_m, stage, Species.DEFAULT))
	_dirty = true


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


## Hides the secret swimmers again (progress was reset).
func lock_secrets() -> void:
	var was: StringName = _equipped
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
	if id != _equipped:
		_equipped = id
		_dirty = true
		save_if_dirty()
		fish_changed.emit(id)
	return true


func _on_scales_changed(_scales: int) -> void:
	balance_changed.emit(balance())


# --- Persistence ----------------------------------------------------------------

## Reads the save file, or the backup if it is missing or corrupt.
func load_data() -> void:
	_reset_fields()
	var data: Variant = _read_json(SAVE_PATH)
	_main_is_good = data != null
	if data == null:
		data = _read_json(BACKUP_PATH)
	if data != null:
		_apply(data)


func save_if_dirty() -> void:
	if _dirty:
		save_data()


func save_data() -> void:
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Koi Jump: could not write progress (error %d)" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(_to_data()))
	file.flush()
	var write_error: int = file.get_error()
	file.close()
	if write_error != OK:
		push_warning("Koi Jump: could not write progress (error %d)" % write_error)
		return
	# Keep the previous good file as the backup, never a corrupt one.
	if FileAccess.file_exists(SAVE_PATH):
		if _main_is_good:
			if FileAccess.file_exists(BACKUP_PATH):
				DirAccess.remove_absolute(BACKUP_PATH)
			DirAccess.rename_absolute(SAVE_PATH, BACKUP_PATH)
		else:
			DirAccess.remove_absolute(SAVE_PATH)
	var err: int = DirAccess.rename_absolute(TEMP_PATH, SAVE_PATH)
	if err != OK:
		push_warning("Koi Jump: could not save progress (error %d)" % err)
		_main_is_good = false
		return
	_main_is_good = true
	_dirty = false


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
	_dirty = false


## The file as a Dictionary, or null if missing, too big or not valid.
func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE_BYTES:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return null
	if not json.data is Dictionary:
		return null
	return json.data


func _to_data() -> Dictionary:
	var unlocked: Array[String] = []
	for id in _unlocked:
		unlocked.append(String(id))
	return {
		"version": SAVE_VERSION,
		"unlocked": unlocked,
		"life": _stats_to_data(_life),
		"best": _stats_to_data(_best),
		"board": _board,
		"last_name": last_name,
		"hints": _hints,
		"spent": _spent,
		"owned": owned_fish().map(func(id: StringName) -> String: return String(id)),
		"equipped": String(_equipped),
	}


func _stats_to_data(stats: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for stat in stats:
		out[String(stat)] = stats[stat]
	return out


## Copy only well-formed values out of the loaded data.
func _apply(data: Dictionary) -> void:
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
			_insert_entry(_make_entry(sanitize_name(row["name"]), height_m,
					_to_count(row.get("stage")),
					StringName(fish) if fish is String else Species.DEFAULT))
	if data.get("last_name") is String:
		last_name = sanitize_name(data["last_name"])
	var hints: Variant = data.get("hints")
	if hints is Array:
		for value in hints:
			if value is String and value.length() <= MAX_HINT_LENGTH \
					and not _hints.has(value) and _hints.size() < MAX_HINTS:
				_hints.append(value)
	# Never more than was collected and won: if the scale count is lost or
	# reset, the fish stay and new scales count again.
	_spent = mini(_to_count(data.get("spent")), GameState.total_scales + achievement_bonus())
	var owned: Variant = data.get("owned")
	if owned is Array:
		for value in owned:
			if value is String and Species.exists(StringName(value)):
				_owned[StringName(value)] = true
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
