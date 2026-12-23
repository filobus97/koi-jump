extends RefCounted
## Saves battery outside a run: at most 60 frames per second in menus, while
## paused and on the results, and the screen may go to sleep there.

const MENU_FPS := 60

## True while a run is being played.
static var running := false


## Called by whoever starts, pauses or ends a run, and by the main menu.
static func set_running(on: bool) -> void:
	running = on
	# The headless tests run with --fixed-fps; a cap would only slow them.
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = 0 if on else MENU_FPS
	if OS.has_feature("mobile") or DisplayServer.get_name() in ["Windows", "macOS", "X11"]:
		DisplayServer.screen_set_keep_on(on)
