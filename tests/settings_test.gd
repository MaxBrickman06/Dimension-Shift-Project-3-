extends SceneTree
## Tests the settings menu: volume sliders and their audio buses, the compass toggle, the
## controls list, rebinding keys (including taking a key from another action, clearing a slot,
## cancelling, mouse buttons), saving it all, and resetting the controls.
## Run: godot --headless -s res://tests/settings_test.gd

var failures: int = 0
var settings: Node
var input: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame  # Let the autoloads join the tree.
	root.size = Vector2i(1280, 720)
	settings = root.get_node("Settings")
	input = root.get_node("GameInput")
	var saved_music: float = settings.music_volume
	var saved_sfx: float = settings.sfx_volume
	var saved_compass: bool = settings.show_compass
	input.reset_to_defaults()

	# Play a level and open the settings from the pause menu.
	var state := root.get_node("GameState")
	state.current_file = "level_01.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_01.json"))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(10)
	var pause := game.get_node("PauseMenu") as PauseMenu
	pause.call("_pause")
	pause.call("_open_settings")
	await _frames(2)
	var menu := pause.settings_menu
	_check(menu.visible and paused, "the pause menu's Settings button opens the settings over the paused game")

	# Volume.
	var music: HSlider = menu.get("_music")
	var sfx: HSlider = menu.get("_sfx")
	music.value = 25
	sfx.value = 0
	_check(is_equal_approx(settings.music_volume, 0.25), "the music slider sets the music volume (%.2f)" % settings.music_volume)
	var music_bus := AudioServer.get_bus_index("Music")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	_check(music_bus != -1 and sfx_bus != -1, "there are Music and SFX audio buses")
	_check(absf(AudioServer.get_bus_volume_db(music_bus) - linear_to_db(0.25)) < 0.01, "and the Music bus follows it")
	_check(AudioServer.is_bus_mute(sfx_bus), "sound effects at 0% mutes the SFX bus")
	_check((menu.get("_music_label") as Label).text == "25%", "the slider shows its value")

	# Compass toggle (on by default).
	var hud := game.get_node("HUD") as Hud
	var toggle: CheckButton = menu.get("_compass_toggle")
	settings.set_show_compass(true)
	menu.call("_refresh_general")
	_check(toggle.button_pressed and hud.compass.visible, "the compass toggle starts on")
	toggle.button_pressed = false
	_check(not settings.show_compass and not hud.compass.visible, "turning it off hides the compass")
	var icon := hud.get("_lock_icon") as CameraLockIcon
	_check(icon.offset_top < 20, "and the camera-lock icon moves up into its place")
	toggle.button_pressed = true
	_check(hud.compass.visible and icon.offset_top > 50, "turning it back on shows it again")

	# Saved.
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	_check(is_equal_approx(float(config.get_value("audio", "music")), 0.25) and config.get_value("display", "compass") == true,
		"volume and compass are saved")

	# The controls list.
	menu.show_page("Controls")
	var slot_buttons: Dictionary = menu.get("_slot_buttons")
	_check(slot_buttons.size() == input.REBINDABLE.size(), "every rebindable action is listed (%d)" % slot_buttons.size())
	_check((slot_buttons["jump"][0] as Button).text == "Space", "Jump shows Space")
	_check((slot_buttons["switch_dimension"][1] as Button).text == "Right-click" and (slot_buttons["switch_dimension"][2] as Button).text == "Tab",
		"Switch shows F, Right-click and Tab")

	# Rebind jump's main key to K.
	(slot_buttons["jump"][0] as Button).pressed.emit()
	_check(menu.listening_action == "jump", "clicking a key button waits for a new key")
	await _press_key(KEY_K)
	_check(menu.listening_action == "" and _key_does(KEY_K, "jump") and not _key_does(KEY_SPACE, "jump"), "pressing K makes K jump instead of Space")
	_check((hud.get("_help_label") as Label).text.contains("K jump"), "the controls help on screen updates")

	# A key used elsewhere moves: F to jump's alternative takes it off "switch".
	(slot_buttons["jump"][1] as Button).pressed.emit()
	await _press_key(KEY_F)
	_check(_key_does(KEY_F, "jump") and not _key_does(KEY_F, "switch_dimension"), "binding F to jump takes it off switching")
	_check((menu.get("_status") as Label).text.contains("taken from"), "and says so")

	# Esc cancels; Delete clears.
	(slot_buttons["jump"][1] as Button).pressed.emit()
	await _press_key(KEY_ESCAPE)
	_check(_key_does(KEY_F, "jump") and menu.visible, "Esc cancels without closing the menu")
	(slot_buttons["jump"][1] as Button).pressed.emit()
	await _press_key(KEY_DELETE)
	_check(not _key_does(KEY_F, "jump") and input.slots("jump")[1] == null, "Delete clears that slot")

	# Mouse buttons can be bound too (but a left click just cancels).
	(slot_buttons["rotate_left"][1] as Button).pressed.emit()
	var middle := InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	menu.call("_input", middle)
	middle.pressed = true
	_check(middle.is_action_pressed("rotate_left"), "a middle click can rotate the view left")

	# Saved, and loaded again at startup.
	config.load("user://settings.cfg")
	_check(str(config.get_value("bindings", "jump")[0]) == str(KEY_K), "the new bindings are saved")
	InputMap.action_erase_events("jump")
	input.call("_load_saved")
	_check(_key_does(KEY_K, "jump"), "and loaded back at startup")
	input.call("_button", "jump", JOY_BUTTON_A)  # Put back the gamepad button erased above.

	# Reset.
	input.reset_to_defaults()
	_check(_key_does(KEY_SPACE, "jump") and _key_does(KEY_F, "switch_dimension") and not _key_does(KEY_K, "jump"), "Reset puts every key back")
	_check((slot_buttons["jump"][0] as Button).text == "Space", "and the list shows it")

	# Esc closes the settings and goes back to the pause menu, still paused.
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(2)
	_check(not menu.visible and paused and (pause.get("_box") as Control).visible, "Esc closes the settings, back to the pause menu")

	settings.set_music_volume(saved_music)
	settings.set_sfx_volume(saved_sfx)
	settings.set_show_compass(saved_compass)
	paused = false
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _key_does(key: Key, action: StringName) -> bool:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = true
	return ev.is_action_pressed(action)


func _press_key(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
