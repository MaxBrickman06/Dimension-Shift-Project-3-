extends Node
## Autoload that registers every input action in code, so controls live in one readable place.
## Keyboard uses physical keys, so WASD works on any keyboard layout.
##
## Keyboard / mouse bindings can be changed in the settings menu: each rebindable action has three
## slots (a main key and alternatives). Changes are saved to the settings file's [bindings]
## section and applied at startup. Gamepad buttons are fixed. Esc always opens the pause menu.

signal bindings_changed

const PATH: String = "user://settings.cfg"
## How many keyboard / mouse bindings each rebindable action has.
const SLOTS: int = 3

## The actions shown in the settings menu, in order, with their names there.
const REBINDABLE: Array = [
	["move_forward", "Move forward (3D)"],
	["move_back", "Move back (3D)"],
	["move_left", "Move left"],
	["move_right", "Move right"],
	["jump", "Jump"],
	["switch_dimension", "Switch 2D / 3D"],
	["rotate_left", "Rotate 2D view left"],
	["rotate_right", "Rotate 2D view right"],
	["restart", "Restart level"],
	["next_level", "Next level (after finishing)"],
	["toggle_fullscreen", "Fullscreen on / off"],
]

## Default keyboard / mouse bindings: physical keys, or "mouse:<button>", or "alt+<key>".
var _defaults: Dictionary = {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"jump": [KEY_SPACE],
	"switch_dimension": [KEY_F, "mouse:%d" % MOUSE_BUTTON_RIGHT, KEY_TAB],
	"rotate_left": [KEY_Q],
	"rotate_right": [KEY_E],
	"restart": [KEY_R],
	"next_level": [KEY_ENTER, KEY_KP_ENTER],
	"toggle_fullscreen": [KEY_F11, "alt+%d" % KEY_ENTER],
}


func _enter_tree() -> void:
	for action: String in _defaults:
		_ensure(action)
		for spec: Variant in _defaults[action]:
			InputMap.action_add_event(action, _event_from_spec(spec))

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
	_button("next_level", JOY_BUTTON_START)

	_load_saved()


# --- Rebinding ---------------------------------------------------------------------------------

## The keyboard / mouse bindings of `action`, one per slot (null for an empty slot).
func slots(action: StringName) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if _is_rebindable_event(ev) and out.size() < SLOTS:
			out.append(ev)
	while out.size() < SLOTS:
		out.append(null)
	return out


## Puts `event` (a key or mouse button) in `action`'s slot. If another action already uses it,
## it's taken off that action. Returns the name of the action it was taken from, or "".
func set_slot(action: StringName, slot: int, event: InputEvent) -> String:
	var taken_from := ""
	for entry: Array in REBINDABLE:
		var other: String = entry[0]
		var other_slots := slots(other)
		for i in SLOTS:
			if other_slots[i] != null and same_binding(other_slots[i], event) and not (other == action and i == slot):
				other_slots[i] = null
				_apply_slots(other, other_slots)
				if other != action:
					taken_from = entry[1]
	var current := slots(action)
	current[slot] = event
	_apply_slots(action, current)
	_save()
	bindings_changed.emit()
	return taken_from


func clear_slot(action: StringName, slot: int) -> void:
	var current := slots(action)
	current[slot] = null
	_apply_slots(action, current)
	_save()
	bindings_changed.emit()


## Puts every keyboard / mouse binding back to the default.
func reset_to_defaults() -> void:
	for action: String in _defaults:
		var events: Array = []
		for spec: Variant in _defaults[action]:
			events.append(_event_from_spec(spec))
		_apply_slots(action, events, true)
	_save()
	bindings_changed.emit()


## True if two key / mouse events are the same binding.
static func same_binding(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka := a as InputEventKey
		var kb := b as InputEventKey
		return ka.physical_keycode == kb.physical_keycode and ka.alt_pressed == kb.alt_pressed \
			and ka.ctrl_pressed == kb.ctrl_pressed and ka.shift_pressed == kb.shift_pressed
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


## The gamepad bindings of `action` as readable text, e.g. "A" or "LB".
func gamepad_text(action: StringName) -> String:
	var names: PackedStringArray = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			names.append(_JOY_NAMES.get((ev as InputEventJoypadButton).button_index, "Button"))
		elif ev is InputEventJoypadMotion:
			var axis := (ev as InputEventJoypadMotion).axis
			if axis == JOY_AXIS_LEFT_X or axis == JOY_AXIS_LEFT_Y:
				if not names.has("Left stick"):
					names.append("Left stick")
	return " / ".join(names) if not names.is_empty() else "—"


const _JOY_NAMES: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
}


static func _is_rebindable_event(ev: InputEvent) -> bool:
	return ev is InputEventKey or ev is InputEventMouseButton


## Replaces `action`'s keyboard / mouse events with `events` (nulls skipped); gamepad stays.
## `all`: keep every event given, not just the first SLOTS (used for the defaults).
func _apply_slots(action: StringName, events: Array, all: bool = false) -> void:
	for ev in InputMap.action_get_events(action):
		if _is_rebindable_event(ev):
			InputMap.action_erase_event(action, ev)
	var added := 0
	for ev: Variant in events:
		if ev != null and (all or added < SLOTS):
			InputMap.action_add_event(action, ev)
			added += 1


func _save() -> void:
	var config := ConfigFile.new()
	config.load(PATH)  # Keep the other settings in the file.
	if config.has_section("bindings"):
		config.erase_section("bindings")
	for entry: Array in REBINDABLE:
		var specs: Array = []
		for ev: Variant in slots(entry[0]):
			specs.append(_spec_from_event(ev) if ev != null else "")
		config.set_value("bindings", entry[0], specs)
	config.save(PATH)


func _load_saved() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) != OK or not config.has_section("bindings"):
		return
	for entry: Array in REBINDABLE:
		var action: String = entry[0]
		if not config.has_section_key("bindings", action):
			continue
		var events: Array = []
		for spec: Variant in config.get_value("bindings", action, []):
			events.append(_event_from_spec(spec) if str(spec) != "" else null)
		_apply_slots(action, events)


## A saved binding: a physical key code, "alt+<code>" (or ctrl+ / shift+), or "mouse:<button>".
static func _event_from_spec(spec: Variant) -> InputEvent:
	var text := str(spec)
	if text.begins_with("mouse:"):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = int(text.trim_prefix("mouse:")) as MouseButton
		return mouse
	var key := InputEventKey.new()
	while text.contains("+"):
		var modifier := text.get_slice("+", 0)
		text = text.substr(modifier.length() + 1)
		match modifier:
			"alt":
				key.alt_pressed = true
			"ctrl":
				key.ctrl_pressed = true
			"shift":
				key.shift_pressed = true
	key.physical_keycode = int(text) as Key
	return key


static func _spec_from_event(ev: InputEvent) -> String:
	if ev is InputEventMouseButton:
		return "mouse:%d" % (ev as InputEventMouseButton).button_index
	var key := ev as InputEventKey
	var prefix := ""
	if key.ctrl_pressed:
		prefix += "ctrl+"
	if key.shift_pressed:
		prefix += "shift+"
	if key.alt_pressed:
		prefix += "alt+"
	return prefix + str(key.physical_keycode)


# --- Readable names ----------------------------------------------------------------------------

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
			MOUSE_BUTTON_XBUTTON1:
				return "Mouse back"
			MOUSE_BUTTON_XBUTTON2:
				return "Mouse forward"
			var other:
				return "Mouse %d" % other
	return ""


# --- Registration helpers ------------------------------------------------------------------------

func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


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
