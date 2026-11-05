extends Node
## Autoload that registers every input action in code, so controls live in one readable place.
## Keyboard uses physical keys, so WASD works on any keyboard layout.


func _enter_tree() -> void:
	_keys("move_left", [KEY_A, KEY_LEFT])
	_keys("move_right", [KEY_D, KEY_RIGHT])
	_keys("move_forward", [KEY_W, KEY_UP])
	_keys("move_back", [KEY_S, KEY_DOWN])
	_keys("jump", [KEY_SPACE])
	_keys("switch_dimension", [KEY_F, KEY_TAB])
	_keys("rotate_left", [KEY_Q])
	_keys("rotate_right", [KEY_E])
	_keys("restart", [KEY_R])
	_keys("next_level", [KEY_ENTER, KEY_KP_ENTER])
	_button("next_level", JOY_BUTTON_START)
	_keys("toggle_fullscreen", [KEY_F11])
	var alt_enter := InputEventKey.new()
	alt_enter.physical_keycode = KEY_ENTER
	alt_enter.alt_pressed = true
	InputMap.action_add_event("toggle_fullscreen", alt_enter)

	_mouse("switch_dimension", MOUSE_BUTTON_RIGHT)

	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis("cam_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("cam_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis("cam_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("cam_down", JOY_AXIS_RIGHT_Y, 1.0)
	_button("jump", JOY_BUTTON_A)
	_button("switch_dimension", JOY_BUTTON_Y)
	_button("rotate_left", JOY_BUTTON_LEFT_SHOULDER)
	_button("rotate_right", JOY_BUTTON_RIGHT_SHOULDER)
	_button("restart", JOY_BUTTON_BACK)


func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


func _keys(action: StringName, keys: Array) -> void:
	_ensure(action)
	for key: Key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)


func _mouse(action: StringName, button: MouseButton) -> void:
	_ensure(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _button(action: StringName, button: JoyButton) -> void:
	_ensure(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = direction
	InputMap.action_add_event(action, ev)


## The keyboard / mouse bindings of `action` as readable text, e.g. "Space" or "F / Tab".
func binding_text(action: StringName, limit: int = 2) -> String:
	var names: PackedStringArray = []
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			var text := event_text(ev)
			if text != "" and names.size() < limit:
				names.append(text)
	return " / ".join(names) if not names.is_empty() else "(unbound)"


## A keyboard key or mouse button as readable text ("" for gamepad events).
static func event_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key := ev as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var text := OS.get_keycode_string(code)
		if key.alt_pressed:
			text = "Alt+" + text
		if key.shift_pressed:
			text = "Shift+" + text
		if key.ctrl_pressed:
			text = "Ctrl+" + text
		return text
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "Left-click"
			MOUSE_BUTTON_RIGHT:
				return "Right-click"
			MOUSE_BUTTON_MIDDLE:
				return "Middle-click"
			var other:
				return "Mouse %d" % other
	return ""
