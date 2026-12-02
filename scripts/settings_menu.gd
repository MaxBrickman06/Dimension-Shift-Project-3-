class_name SettingsMenu
extends Control
## The settings screen, shown over the main menu or the pause menu.
##
## General: music and sound effect volume sliders, and on / off toggles for the compass, flat
## round walls and fullscreen. Controls: every control in the game with its keys, mouse buttons and gamepad
## buttons. Click a key to rebind it: press the new key or mouse button, Esc to cancel, or
## Delete / Backspace to clear that slot. A key already used elsewhere moves to the new action.
## Everything is saved as soon as it changes.

signal closed

const PANEL_SIZE: Vector2 = Vector2(920, 610)

## The action and slot waiting for a new key, or "" when not rebinding.
var listening_action: String = ""
var listening_slot: int = -1

var _pages: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _music: HSlider
var _sfx: HSlider
var _music_label: Label
var _sfx_label: Label
var _compass_toggle: CheckButton
var _flat_walls_toggle: CheckButton
var _fullscreen_toggle: CheckButton
var _slot_buttons: Dictionary = {}  # action -> Array[Button]
var _status: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.08, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.card_box(Color(0.09, 0.1, 0.15)))
	panel.custom_minimum_size = PANEL_SIZE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -PANEL_SIZE.x * 0.5
	panel.offset_right = PANEL_SIZE.x * 0.5
	panel.offset_top = -PANEL_SIZE.y * 0.5
	panel.offset_bottom = PANEL_SIZE.y * 0.5
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UiStyle.ACCENT)
	header.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	header.add_child(gap)
	var tabs := ButtonGroup.new()
	for page_name: String in ["General", "Controls"]:
		var tab := Button.new()
		tab.text = page_name
		tab.toggle_mode = true
		tab.button_group = tabs
		tab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tab.custom_minimum_size = Vector2(120, 0)
		tab.pressed.connect(show_page.bind(page_name))
		header.add_child(tab)
		_tab_buttons[page_name] = tab
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var back := UiStyle.accent(Button.new())
	back.text = "Back"
	back.custom_minimum_size = Vector2(110, 0)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	header.add_child(back)

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(pages)
	_pages["General"] = _build_general()
	_pages["Controls"] = _build_controls()
	for page: Control in _pages.values():
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pages.add_child(page)

	_input_node().bindings_changed.connect(_refresh_bindings)
	_settings().fullscreen_changed.connect(func(_on: bool) -> void: _refresh_general())
	show_page("General")
	visible = false


## Shows the menu (on the General page).
func open() -> void:
	_refresh_general()
	_refresh_bindings()
	show_page("General")
	visible = true


func close() -> void:
	_stop_listening("")
	visible = false
	closed.emit()


func show_page(page_name: String) -> void:
	for key: String in _pages:
		(_pages[key] as Control).visible = key == page_name
		(_tab_buttons[key] as Button).set_pressed_no_signal(key == page_name)
	_stop_listening("")


# --- General -----------------------------------------------------------------------------------

func _build_general() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.add_child(_heading("Audio"))
	var music_row := _slider_row("Music volume")
	_music = music_row[0]
	_music_label = music_row[1]
	_music.value_changed.connect(func(v: float) -> void:
		_settings().set_music_volume(v / 100.0)
		_music_label.text = "%d%%" % roundi(v))
	box.add_child(music_row[2])
	var sfx_row := _slider_row("Sound effects volume")
	_sfx = sfx_row[0]
	_sfx_label = sfx_row[1]
	_sfx.value_changed.connect(func(v: float) -> void:
		_settings().set_sfx_volume(v / 100.0)
		_sfx_label.text = "%d%%" % roundi(v))
	box.add_child(sfx_row[2])

	box.add_child(_heading("Display"))
	_compass_toggle = _toggle_row(box, "Compass", "The direction strip at the top of the screen while playing.")
	_compass_toggle.toggled.connect(func(on: bool) -> void: _settings().set_show_compass(on))
	_flat_walls_toggle = _toggle_row(box, "Flat round walls",
		"In 2D on a round wall, unroll it into a flat strip. Off: the view curves around the wall.")
	_flat_walls_toggle.toggled.connect(func(on: bool) -> void: _settings().set_flat_round_walls(on))
	_fullscreen_toggle = _toggle_row(box, "Fullscreen", "Also F11 or Alt+Enter, on any screen.")
	_fullscreen_toggle.toggled.connect(func(on: bool) -> void:
		if on != _settings().is_fullscreen():
			_settings().toggle_fullscreen()
		_refresh_general.call_deferred())
	return box


func _refresh_general() -> void:
	var settings := _settings()
	_music.set_value_no_signal(roundf(settings.music_volume * 100.0))
	_music_label.text = "%d%%" % roundi(settings.music_volume * 100.0)
	_sfx.set_value_no_signal(roundf(settings.sfx_volume * 100.0))
	_sfx_label.text = "%d%%" % roundi(settings.sfx_volume * 100.0)
	_compass_toggle.set_pressed_no_signal(settings.show_compass)
	_flat_walls_toggle.set_pressed_no_signal(settings.flat_round_walls)
	_fullscreen_toggle.set_pressed_no_signal(settings.is_fullscreen())


func _slider_row(label_text: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(240, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0, 28)
	row.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size = Vector2(60, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return [slider, value, row]


func _toggle_row(parent: Control, label_text: String, hint: String) -> CheckButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = label_text
	texts.add_child(label)
	var small := Label.new()
	small.text = hint
	small.add_theme_font_size_override("font_size", 14)
	small.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	texts.add_child(small)
	row.add_child(texts)
	var toggle := CheckButton.new()
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(toggle)
	parent.add_child(row)
	return toggle


# --- Controls ----------------------------------------------------------------------------------

func _build_controls() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var note := Label.new()
	note.text = "Click a key to change it, then press the new key or mouse button. Esc cancels; " \
		+ "Delete or Backspace clears it."
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	box.add_child(note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2 + _slot_count()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

	for text: String in ["Action", "Key", "Alternative", "Alternative", "Gamepad"]:
		var head := Label.new()
		head.text = text
		head.add_theme_font_size_override("font_size", 14)
		head.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		grid.add_child(head)

	for entry: Array in _input_node().REBINDABLE:
		var action: String = entry[0]
		var name_label := Label.new()
		name_label.text = entry[1]
		name_label.custom_minimum_size = Vector2(250, 0)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		var buttons: Array[Button] = []
		for slot in _slot_count():
			var button := Button.new()
			button.custom_minimum_size = Vector2(150, 36)
			button.clip_text = true
			button.pressed.connect(_listen.bind(action, slot))
			grid.add_child(button)
			buttons.append(button)
		_slot_buttons[action] = buttons
		var pad := Label.new()
		pad.text = _input_node().gamepad_text(action)
		pad.custom_minimum_size = Vector2(110, 0)
		pad.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		grid.add_child(pad)

	# Controls that can't be changed, listed so every control is in one place.
	for fixed: Array in [["Orbit camera (3D)", "Mouse", "", "", "Right stick"], ["Pause menu", "Esc", "", "", "—"]]:
		for i in fixed.size():
			var cell := Label.new()
			cell.text = fixed[i]
			if i > 0:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if i < 4 else HORIZONTAL_ALIGNMENT_LEFT
				cell.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
			grid.add_child(cell)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_color_override("font_color", UiStyle.ACCENT)
	footer.add_child(_status)
	var reset := Button.new()
	reset.text = "Reset controls to default"
	reset.pressed.connect(func() -> void:
		_stop_listening("")
		_input_node().reset_to_defaults()
		_status.text = "Controls reset to default.")
	footer.add_child(reset)
	return box


func _refresh_bindings() -> void:
	for action: String in _slot_buttons:
		var slots: Array = _input_node().slots(action)
		var buttons: Array = _slot_buttons[action]
		for i in buttons.size():
			var button := buttons[i] as Button
			var ev: Variant = slots[i]
			button.text = _input_node().event_text(ev) if ev != null else "—"
			button.modulate = Color.WHITE if ev != null else Color(1, 1, 1, 0.55)


func _listen(action: String, slot: int) -> void:
	_refresh_bindings()
	listening_action = action
	listening_slot = slot
	var button := (_slot_buttons[action] as Array)[slot] as Button
	button.text = "Press a key..."
	button.modulate = UiStyle.ACCENT.lightened(0.3)
	_status.text = "Press a key or mouse button for \"%s\" (Esc cancels)." % _action_name(action)


func _stop_listening(message: String) -> void:
	listening_action = ""
	listening_slot = -1
	if _status != null:
		_status.text = message
	if not _slot_buttons.is_empty():
		_refresh_bindings()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if listening_action == "":
		if event.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		get_viewport().set_input_as_handled()
		match key.physical_keycode:
			KEY_ESCAPE:
				_stop_listening("")
			KEY_DELETE, KEY_BACKSPACE:
				var action := listening_action
				_input_node().clear_slot(listening_action, listening_slot)
				_stop_listening("Cleared a key for \"%s\"." % _action_name(action))
			_:
				var bound := InputEventKey.new()
				bound.physical_keycode = key.physical_keycode
				_bind(bound)
	elif event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		get_viewport().set_input_as_handled()
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_stop_listening("")  # Clicking cancels; the left button runs the menus.
		elif mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return
		else:
			var bound := InputEventMouseButton.new()
			bound.button_index = mouse.button_index
			_bind(bound)


## Binds `event` to the slot being listened for.
func _bind(event: InputEvent) -> void:
	var action := listening_action
	var taken_from: String = _input_node().set_slot(action, listening_slot, event)
	var text: String = _input_node().event_text(event)
	if taken_from != "":
		_stop_listening("%s now does \"%s\" (taken from \"%s\")." % [text, _action_name(action), taken_from])
	else:
		_stop_listening("%s now does \"%s\"." % [text, _action_name(action)])


func _action_name(action: String) -> String:
	for entry: Array in _input_node().REBINDABLE:
		if entry[0] == action:
			return entry[1]
	return action


## How many key slots each action has (GameInput.SLOTS; the header has a column for each).
func _slot_count() -> int:
	return _input_node().SLOTS


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	return label


## The autoloads, looked up by path (this script can be compiled before autoloads exist).
func _input_node() -> Node:
	return get_node("/root/GameInput")


func _settings() -> Node:
	return get_node("/root/Settings")
