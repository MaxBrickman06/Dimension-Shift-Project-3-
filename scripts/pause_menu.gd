class_name PauseMenu
extends CanvasLayer
## Esc menu during play: resume, restart, or leave (to the level select, or back to the editor
## when playtesting). Runs while the game is paused.

signal resumed
signal restart_requested
signal exit_requested

var _panel: Control
var _exit_button: Button
var _fullscreen_button: Button
var _box: VBoxContainer
var settings_menu: SettingsMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10

	_panel = ColorRect.new()
	(_panel as ColorRect).color = Color(0.05, 0.06, 0.1, 0.7)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)

	var box := VBoxContainer.new()
	_box = box
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(280, 0)
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	_add_button(box, "Resume", _resume)
	_add_button(box, "Restart level", func() -> void: restart_requested.emit())
	_add_button(box, "Settings", _open_settings)
	_fullscreen_button = _add_button(box, "", func() -> void: _settings().toggle_fullscreen())
	_settings().fullscreen_changed.connect(_on_fullscreen_changed)
	_update_fullscreen_text()
	_exit_button = _add_button(box, "Level select", func() -> void: exit_requested.emit())

	_panel.visible = false

	settings_menu = SettingsMenu.new()
	add_child(settings_menu)
	settings_menu.closed.connect(func() -> void: _box.visible = true)


func _open_settings() -> void:
	_box.visible = false  # The settings screen has its own backdrop and panel.
	settings_menu.open()


func setup(playtesting: bool) -> void:
	_exit_button.text = "Back to editor" if playtesting else "Level select"


## The Settings autoload, looked up by path: this script can be compiled before autoloads exist
## (when a test script references PauseMenu), so the global name isn't available yet.
func _settings() -> Node:
	return get_node("/root/Settings")


func _on_fullscreen_changed(_on: bool) -> void:
	_update_fullscreen_text()


func _update_fullscreen_text() -> void:
	_fullscreen_button.text = "Windowed (F11)" if _settings().is_fullscreen() else "Fullscreen (F11)"


func _unhandled_input(event: InputEvent) -> void:
	if settings_menu.visible:
		return  # Esc there closes the settings first (handled by SettingsMenu).
	if event.is_action_pressed("ui_cancel"):
		if _panel.visible:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()


func _pause() -> void:
	_update_fullscreen_text()
	_panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume() -> void:
	if settings_menu.visible:
		settings_menu.close()
	_panel.visible = false
	get_tree().paused = false
	resumed.emit()


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
