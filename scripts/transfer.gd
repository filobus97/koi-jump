extends RefCounted
## The progress as one file, to move it between devices, and the safe swap of
## the save files when such a file is imported or an import is undone.
##
## An export is plain JSON and only ever goes through the JSON parser and the
## checks here: ConfigFile can create objects, so it never sees foreign text.
## The settings are not part of it, they belong to the device.

const Config := preload("res://scripts/config.gd")
const SafeFile := preload("res://scripts/safe_file.gd")

const FORMAT := "koi-jump-progress"
const FORMAT_VERSION := 1
## Larger files are refused.
const MAX_BYTES := 262144

## progress.gd's SAVE_PATH and MAX_FILE_BYTES.
const PROGRESS_PATH := "user://progress.json"
const PROGRESS_BYTES := 65536
## What the last import replaced.
const UNDO_PATH := "user://import_undo.json"
## Exists while staged files are being moved into place.
const MARKER_PATH := "user://import.commit"
const STAGED := ".import"

const MAX_COUNT := 1000000000
const MAX_ITEMS := 256
const MAX_TEXT := 64

const TOO_LARGE := "That file is too large to be a Koi Jump progress file."
const FOREIGN := "That file is not a Koi Jump progress file."
const DAMAGED := "That progress file is damaged."
const NEWER := "That file comes from a newer Koi Jump. Update the game first."


static func file_name() -> String:
	return "koi-jump-progress-%s.json" % Time.get_date_string_from_system()


## The text of an export file. "" if the progress cannot be written.
static func make_export(best_height_m: int, total_scales: int, progress: Dictionary) -> String:
	var clean: Variant = _clean_progress(JSON.parse_string(JSON.stringify(progress)))
	if clean == null:
		return ""
	return JSON.stringify({
		"format": FORMAT,
		"format_version": FORMAT_VERSION,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"date": Time.get_date_string_from_system(),
		"best_height_m": best_height_m,
		"total_scales": total_scales,
		"progress": clean,
	}, "\t")


## {best_height_m, total_scales, progress} of an export file, or {error}.
## Unknown extra fields are left out; anything wrong refuses the whole file.
static func parse_export(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() > MAX_BYTES:
		return {"error": TOO_LARGE}
	var data: Variant = SafeFile.parse_object(bytes.get_string_from_utf8())
	if data == null or not data.get("format") is String or data["format"] != FORMAT:
		return {"error": FOREIGN}
	var version: Variant = data.get("format_version")
	if not _is_count(version) or int(version) < 1:
		return {"error": DAMAGED}
	if int(version) > FORMAT_VERSION:
		return {"error": NEWER}
	var progress: Variant = _clean_progress(data.get("progress"))
	if not _is_count(data.get("best_height_m")) or not _is_count(data.get("total_scales")) \
			or progress == null or JSON.stringify(progress).to_utf8_buffer().size() > PROGRESS_BYTES:
		return {"error": DAMAGED}
	return {
		"best_height_m": int(data["best_height_m"]),
		"total_scales": int(data["total_scales"]),
		"progress": progress,
	}


## The known fields of a progress.json, or null if one is missing or wrong.
static func _clean_progress(value: Variant) -> Variant:
	if not value is Dictionary:
		return null
	var data: Dictionary = value
	if not _are_texts(data.get("unlocked")) or not _are_texts(data.get("owned")) \
			or not _is_text(data.get("equipped")) or not _is_count(data.get("spent")):
		return null
	for key: String in ["life", "best", "seen"]:
		if not _are_counts(data.get(key)):
			return null
	if not data.get("board") is Array or data["board"].size() > MAX_ITEMS:
		return null
	var board: Array = []
	for row: Variant in data["board"]:
		if not row is Dictionary or not _is_text(row.get("name")) \
				or not _is_count(row.get("height_m")) or not _is_count(row.get("stage")) \
				or not _is_text(row.get("fish", "")):
			return null
		var out: Dictionary = {}
		for key: String in ["name", "height_m", "stage", "fish"]:
			if row.has(key):
				out[key] = row[key]
		board.append(out)
	var clean: Dictionary = {"board": board}
	for key: String in ["unlocked", "owned", "equipped", "spent", "life", "best", "seen"]:
		clean[key] = data[key]
	# Fields a file may do without.
	if not _is_text(data.get("last_name", "")) or not _are_texts(data.get("hints", [])) \
			or not _is_count(data.get("version", 1)):
		return null
	for key: String in ["last_name", "hints", "version"]:
		if data.has(key):
			clean[key] = data[key]
	return clean


## A whole number from 0 to MAX_COUNT.
static func _is_count(value: Variant) -> bool:
	if not (value is int or value is float):
		return false
	var number: float = float(value)
	return is_finite(number) and number >= 0.0 and number <= MAX_COUNT and number == floorf(number)


static func _is_text(value: Variant) -> bool:
	return value is String and value.length() <= MAX_TEXT


static func _are_texts(value: Variant) -> bool:
	return value is Array and value.size() <= MAX_ITEMS and value.all(_is_text)


static func _are_counts(value: Variant) -> bool:
	return value is Dictionary and value.size() <= MAX_ITEMS \
			and value.keys().all(_is_text) and value.values().all(_is_count)


# --- Undo -----------------------------------------------------------------------

## The undo file keeps the replaced progress.json word for word.
static func make_undo(best_height_m: int, total_scales: int, progress_text: String) -> String:
	return JSON.stringify({"best_height_m": best_height_m, "total_scales": total_scales,
			"progress_text": progress_text})


## {best_height_m, total_scales, progress_text, progress}, or {} if there is
## nothing to undo.
static func read_undo() -> Dictionary:
	var data: Variant = SafeFile.parse_object(_read(UNDO_PATH))
	if data == null or not _is_count(data.get("best_height_m")) \
			or not _is_count(data.get("total_scales")) or not data.get("progress_text") is String:
		return {}
	var progress: Variant = SafeFile.parse_object(data["progress_text"])
	if progress == null:
		return {}
	data["progress"] = progress
	return data


static func clear_undo() -> void:
	_remove(UNDO_PATH)
	_remove(UNDO_PATH + SafeFile.BACKUP)


# --- Swapping files -------------------------------------------------------------

## Replaces several files (path -> text) as one: all of them or none. Every new
## file is first written next to the old one; only when all are complete are
## they renamed into place, which needs no free space. A crash during the
## renames is finished by recover() at the next start.
static func swap(files: Dictionary) -> bool:
	var paths: Array = files.keys()
	for path: String in paths:
		if not _write(path + STAGED, files[path]):
			_drop_staged(paths)
			return false
	if not _write(MARKER_PATH, "import\n"):
		_remove(MARKER_PATH)
		_drop_staged(paths)
		return false
	var moved: Array = []
	for path: String in paths:
		var had_file: bool = FileAccess.file_exists(path)
		if not _move_in(path):
			# Back to the old files, keeping the new ones staged until the marker
			# is gone: a crash here still ends with all new or all old.
			for done: Array in moved:
				DirAccess.rename_absolute(done[0], done[0] + STAGED)
				if done[1]:
					DirAccess.rename_absolute(done[0] + SafeFile.BACKUP, done[0])
			_remove(MARKER_PATH)
			_drop_staged(paths)
			return false
		moved.append([path, had_file])
	_remove(MARKER_PATH)
	return true


## Call before the save files are read.
static func recover() -> void:
	var paths: Array = [PROGRESS_PATH, Config.SAVE_PATH, UNDO_PATH]
	if not FileAccess.file_exists(MARKER_PATH):
		_drop_staged(paths)
		return
	for path: String in paths:
		if FileAccess.file_exists(path + STAGED) and not _move_in(path):
			return  # try again at the next start
	_remove(MARKER_PATH)


static func _move_in(path: String) -> bool:
	var had_file: bool = FileAccess.file_exists(path)
	if had_file and DirAccess.rename_absolute(path, path + SafeFile.BACKUP) != OK:
		return false
	if DirAccess.rename_absolute(path + STAGED, path) != OK:
		if had_file:
			DirAccess.rename_absolute(path + SafeFile.BACKUP, path)
		return false
	return true


static func _write(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	file.close()
	return _read(path) == text


static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return ""
	return file.get_as_text()


static func _drop_staged(paths: Array) -> void:
	for path: String in paths:
		_remove(path + STAGED)


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
