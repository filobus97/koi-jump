extends VBoxContainer
## The "Progress" rows of the settings: export the progress to a file, import
## one, and undo the last import. Which file window is used depends on the
## platform; where there is none (iOS) the group is not shown.

## A button appeared or vanished: the focus order has to be redone.
signal rows_changed
## A result was written below the buttons.
signal told(label: Control)

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Transfer := preload("res://scripts/transfer.gd")
const ConfirmScreen := preload("res://scripts/ui/confirm_screen.gd")
const TARGET := 92.0

## The page adds an <input type="file">; the browser asks for the file.
const WEB_PICKER := """window.koiJumpPick = function (done, limit) {
	var input = document.createElement('input');
	input.type = 'file';
	input.accept = '.json,application/json';
	input.onchange = function () {
		var file = input.files[0];
		if (!file) { return; }
		if (file.size > limit) { done(null, true); return; }
		file.text().then(function (text) { done(text, false); },
				function () { done(null, false); });
	};
	input.click();
};"""

var export_button: Button
var import_button: Button
var undo_button: Button
## The settings screen this group is on; questions are shown above it.
var host: Node = null
## Only there while it asks.
var confirm: ConfirmScreen = null

var _import_hint: Label
var _status: Label
var _dialog: FileDialog = null
var _web_callback: JavaScriptObject = null


static func is_supported() -> bool:
	if OS.has_feature("web"):
		return true
	if OS.has_feature("android"):
		return DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
	# Desktop: the system's file window, or else the engine's own.
	return OS.has_feature("pc")


func _init() -> void:
	name = "ProgressGroup"
	add_theme_constant_override("separation", 12)
	export_button = _button("ExportButton", "Export progress", _on_export_pressed)
	_hint("Save your progress to a file.")
	import_button = _button("ImportButton", "Import progress", _on_import_pressed)
	_import_hint = _hint("")
	undo_button = _button("UndoImportButton", "Undo import", _on_undo_pressed)
	_status = _hint("")
	_status.name = "ProgressStatus"


## Call when the settings open.
func refresh(keep_status: bool = false) -> void:
	var running: bool = Progress.is_run_active()
	import_button.disabled = running
	undo_button.disabled = running
	_import_hint.text = "Not during a run." if running \
			else "Replace it with the one in a file."
	undo_button.visible = GameState.can_undo_import()
	if not keep_status:
		_say("")
	rows_changed.emit()


# --- Files ----------------------------------------------------------------------

func _on_export_pressed() -> void:
	AudioManager.play_sfx(&"click")
	_say("")
	if OS.has_feature("web"):
		var text: String = GameState.export_text()
		if text.is_empty():
			_say("The file could not be saved.")
			return
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), Transfer.file_name(),
				"application/json")
		_say("Download started: " + Transfer.file_name())
		return
	_pick(true)


func _on_import_pressed() -> void:
	AudioManager.play_sfx(&"click")
	_say("")
	if not OS.has_feature("web"):
		_pick(false)
		return
	if _web_callback == null:
		JavaScriptBridge.eval(WEB_PICKER, true)
		_web_callback = JavaScriptBridge.create_callback(_on_web_file)
	var window: Variant = JavaScriptBridge.get_interface("window")
	window.koiJumpPick(_web_callback, Transfer.MAX_BYTES)


func _on_web_file(arguments: Array) -> void:
	if bool(arguments[1]):
		_say(Transfer.TOO_LARGE)
	elif arguments[0] == null:
		_say("The file could not be read.")
	else:
		import_bytes(str(arguments[0]).to_utf8_buffer())


## Opens the file window; cancelling it does nothing.
func _pick(saving: bool) -> void:
	var title: String = "Export progress" if saving else "Import progress"
	var suggested: String = Transfer.file_name() if saving else ""
	if OS.has_feature("android"):
		# Opening is not filtered: apps label .json files in different ways.
		var filters := PackedStringArray(["*.json;Progress file;application/json"] if saving else [])
		var error: int = DisplayServer.file_dialog_show(title, "", suggested, false,
				DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if saving
				else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters,
				_on_android_file.bind(saving))
		if error != OK:
			_say("No file window could be opened.")
		return
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.mode_overrides_title = false
	_dialog.title = title
	_dialog.filters = PackedStringArray(["*.json ; Progress file"])
	_dialog.use_native_dialog = true
	_dialog.theme = UITheme.make_theme()
	var documents: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if DirAccess.dir_exists_absolute(documents):
		_dialog.current_dir = documents
	_dialog.current_file = suggested
	_dialog.file_selected.connect(export_to if saving else import_from)
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(660, 1000))


## Android gives a content:// address, which FileAccess reads and writes.
func _on_android_file(picked: bool, paths: PackedStringArray, _filter: int, saving: bool) -> void:
	if not picked or paths.is_empty():
		return
	if saving:
		export_to(paths[0])
	else:
		import_from(paths[0])


func export_to(path: String) -> void:
	var bytes: PackedByteArray = GameState.export_text().to_utf8_buffer()
	var saved: bool = false
	var file: FileAccess = null
	if not bytes.is_empty():
		file = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(bytes)
		file.close()
		# Android does not report a failed write, so read it back.
		file = FileAccess.open(path, FileAccess.READ)
		saved = file != null and file.get_buffer(bytes.size() + 1) == bytes
	_say("Progress saved." if saved else "The file could not be saved.")


func import_from(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_say("The file could not be read.")
		return
	# One byte more than allowed tells a too large file; its size is not asked.
	import_bytes(file.get_buffer(Transfer.MAX_BYTES + 1))


## Checks the file and asks before anything changes.
func import_bytes(bytes: PackedByteArray) -> void:
	var found: Dictionary = Transfer.parse_export(bytes)
	if found.has("error"):
		_say(found["error"])
		return
	# The settings may have been left while the file window was open.
	if Progress.is_run_active() or not host.call(&"is_open"):
		return
	_ask("Replace your progress?", "In the file", found,
			"The file replaces your progress. The two are not merged.", "Replace",
			func() -> void:
				var done: bool = GameState.import_progress(found)
				refresh()
				_say("Progress imported." if done else "Could not import. Nothing was changed."),
			import_button)


func _on_undo_pressed() -> void:
	AudioManager.play_sfx(&"click")
	var undo: Dictionary = Transfer.read_undo()
	if undo.is_empty() or Progress.is_run_active():
		refresh()
		return
	_ask("Undo the import?", "Before", undo,
			"You get back what you had. Anything played since the import is lost.", "Undo import",
			func() -> void:
				var done: bool = GameState.undo_import()
				refresh()
				_say("Your earlier progress is back." if done
						else "Could not undo. Nothing was changed."),
			undo_button)


# --- Widgets --------------------------------------------------------------------

func _ask(title: String, other_name: String, other: Dictionary, note: String,
		yes: String, action: Callable, opener: Button) -> void:
	if confirm != null:
		return
	var now: Dictionary = Progress.export_data()
	var rows: Array = [
		["Best height", "%d m" % GameState.best_height_m, "%d m" % int(other["best_height_m"])],
		["Golden scales", str(Progress.balance()),
				str(Progress.balance_of(other["progress"], int(other["total_scales"])))],
		["Fish", str(Progress.fish_count_of(now)), str(Progress.fish_count_of(other["progress"]))],
	]
	confirm = ConfirmScreen.new(title, other_name, rows, note, yes)
	host.add_child(confirm)
	confirm.confirmed.connect(action)
	confirm.closed.connect(_on_confirm_closed.bind(opener))
	confirm.open()


func _on_confirm_closed(opener: Button) -> void:
	confirm.queue_free()
	# Kept until after this frame's back press has been handled.
	_forget_confirm.call_deferred(opener)


func _forget_confirm(opener: Button) -> void:
	confirm = null
	if host.call(&"is_open"):
		(opener if opener.visible else import_button).grab_focus()


func _say(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()
	if _status.visible:
		told.emit(_status)


func _button(node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(TARGET, TARGET)
	# PASS lets a finger drag that starts on a button scroll the list.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(action)
	add_child(button)
	return button


func _hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label
