extends RefCounted
## Writing and reading the save files, so that a crash or a full disk cannot
## lose them. Each file has two companions: <path>.tmp while it is written and
## <path>.bak with the previous good one.
##
## `valid` is a func(text: String) -> bool that tells a usable file from a
## damaged one; `max_bytes` refuses absurdly large files.

const TEMP := ".tmp"
const BACKUP := ".bak"


## The text of the main file, else of the .tmp, else of the .bak: the first one
## that is valid. "" if none is.
static func read(path: String, max_bytes: int, valid: Callable) -> String:
	for candidate: String in [path, path + TEMP, path + BACKUP]:
		var text: String = _text_of(candidate, max_bytes)
		if not text.is_empty() and valid.call(text):
			return text
	return ""


## Replaces the file. The new text is read back before anything is touched; on
## failure the good copies stay and false is returned, so try again later.
static func write(path: String, text: String, max_bytes: int, valid: Callable) -> bool:
	var temp: String = path + TEMP
	var main_is_good: bool = _is_good(path, max_bytes, valid)
	# A .tmp that is the only newest copy must not be overwritten: make it main.
	if not main_is_good and _is_good(temp, max_bytes, valid):
		main_is_good = DirAccess.rename_absolute(temp, path) == OK
		if not main_is_good:
			return _failed(path, "rename")
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return _failed(path, "open")
	file.store_string(text)
	file.flush()
	var error: int = file.get_error()
	file.close()
	if error != OK or _text_of(temp, max_bytes) != text or not valid.call(text):
		DirAccess.remove_absolute(temp)
		return _failed(path, "write")
	# Only a good file may replace the backup.
	if main_is_good and DirAccess.rename_absolute(path, path + BACKUP) != OK:
		DirAccess.remove_absolute(temp)
		return _failed(path, "backup")
	# Should this fail, the .tmp is complete and read() finds it.
	if DirAccess.rename_absolute(temp, path) != OK:
		return _failed(path, "rename")
	return true


## The JSON object in `text`, or null. JSON.parse() reports bad data without
## printing an engine error.
static func parse_object(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	return json.data


static func _text_of(path: String, max_bytes: int) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > max_bytes:
		return ""
	return file.get_as_text()


static func _is_good(path: String, max_bytes: int, valid: Callable) -> bool:
	var text: String = _text_of(path, max_bytes)
	return not text.is_empty() and valid.call(text)


static func _failed(path: String, step: String) -> bool:
	push_warning("Koi Jump: could not save %s (%s failed)" % [path.get_file(), step])
	return false
