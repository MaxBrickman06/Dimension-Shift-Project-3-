extends Node
## Autoload for player settings that persist between sessions (currently: fullscreen).
## F11 or Alt+Enter toggles fullscreen from any screen, including while paused.

signal fullscreen_changed(on: bool)

const PATH: String = "user://settings.cfg"

var fullscreen: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		fullscreen = bool(config.get_value("display", "fullscreen", false))
	_apply()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()  # So Alt+Enter doesn't also count as Enter.


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


## True if the window is fullscreen right now (the OS can change it behind our back).
func is_fullscreen() -> bool:
	if not _has_window():
		return fullscreen
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply()
	var config := ConfigFile.new()
	config.load(PATH)
	config.set_value("display", "fullscreen", on)
	config.save(PATH)
	fullscreen_changed.emit(on)


func _apply() -> void:
	if not _has_window():
		return
	# Borderless fullscreen at the desktop resolution: instant to switch and alt-tab friendly.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _has_window() -> bool:
	return DisplayServer.get_name() != "headless"
