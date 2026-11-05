extends Node
## Autoload for player settings that persist between sessions (currently: fullscreen).
## F11 or Alt+Enter toggles fullscreen from any screen, including while paused.
##
## When the game runs inside the Godot editor's Game tab ("Embed Game on Next Play"), it is a
## panel inside the editor rather than its own window, and the engine refuses any window mode
## other than windowed. In that case fullscreen is skipped and a short notice explains how to
## get a real window instead. The saved choice is left alone, so it still applies next time the
## game runs in its own window or as an exported build.

signal fullscreen_changed(on: bool)

const PATH: String = "user://settings.cfg"
const EMBEDDED_NOTICE: String = "Fullscreen isn't available while the game runs inside the Godot editor's Game tab.\n" \
	+ "Turn off \"Embed Game on Next Play\" in the Game tab's window menu, then run again."

var fullscreen: bool = false
## Tests set this to behave as if embedded in the editor's Game tab.
var simulate_embedded: bool = false

var _notice: Label
var _notice_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		fullscreen = bool(config.get_value("display", "fullscreen", false))
	_build_notice()
	_apply()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()  # So Alt+Enter doesn't also count as Enter.


## False while the game is embedded in the editor's Game tab, where only windowed mode works.
func can_fullscreen() -> bool:
	return not (Engine.is_embedded_in_editor() or simulate_embedded)


func toggle_fullscreen() -> void:
	if not can_fullscreen():
		show_notice(EMBEDDED_NOTICE)
		return
	set_fullscreen(not is_fullscreen())


## True if the window is fullscreen right now (the OS can change it behind our back).
func is_fullscreen() -> bool:
	if not _has_window():
		return fullscreen
	if not can_fullscreen():
		return false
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


## Shows a short message at the bottom of the screen that fades out (works on every screen).
func show_notice(text: String) -> void:
	_notice.text = text
	if _notice_tween != null:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(4.0)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.6)


func _apply() -> void:
	if not _has_window() or not can_fullscreen():
		return
	# Borderless fullscreen at the desktop resolution: instant to switch and alt-tab friendly.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _has_window() -> bool:
	return DisplayServer.get_name() != "headless"


func _build_notice() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100  # Above the HUD, menus and pause screen.
	add_child(layer)
	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.add_theme_color_override("font_color", Color.WHITE)
	_notice.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_notice.add_theme_constant_override("outline_size", 6)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.09, 0.14, 0.92)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(12)
	_notice.add_theme_stylebox_override("normal", box)
	_notice.anchor_left = 0.15
	_notice.anchor_right = 0.85
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.offset_top = -150
	_notice.offset_bottom = -70
	_notice.modulate.a = 0.0
	layer.add_child(_notice)
