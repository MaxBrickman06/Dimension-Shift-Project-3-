extends SceneTree
## Tests moving between screens: menu -> play -> next level, pause -> level select,
## editor -> playtest -> back to editor with unsaved changes kept.
## Run: godot --headless -s res://tests/flow_test.gd

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var state := root.get_node("GameState")
	var settings := root.get_node("Settings")

	# Main menu: a random level behind it, never the same twice in a row, with a moving camera.
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main_menu.tscn", "the game starts at the main menu")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _frames(5)
	_check(current_scene.name == "MainMenu", "the main menu opens")
	var first_bg: String = current_scene.get("background_file")
	_check(LevelData.list_files().has(first_bg) and current_scene.get_node("Level").get_child_count() > 3,
		"one of the levels is built behind it (%s)" % first_bg)
	_check(settings.menu_level == first_bg, "and remembered")
	var camera := root.get_camera_3d()
	var cam_start := camera.global_position
	await _frames(40)
	_check(camera.global_position.distance_to(cam_start) > 0.01, "the camera sweeps across it")
	var picks: Dictionary = {}
	var repeats := 0
	var last := first_bg
	for i in 40:
		var pick: String = load("res://scripts/main_menu.gd").pick_background(LevelData.list_files(), last)
		picks[pick] = true
		if pick == last:
			repeats += 1
		last = pick
	_check(repeats == 0 and picks.size() > 5, "picks are random and never repeat the last one (%d different in 40)" % picks.size())
	_check(load("res://scripts/main_menu.gd").pick_background(PackedStringArray(["only.json"]), "only.json") == "only.json",
		"with a single level it still shows that one")
	current_scene.call("_open_settings")
	await _frames(2)
	_check((current_scene.get("settings_menu") as Control).visible, "Settings opens the settings menu")
	(current_scene.get("settings_menu") as SettingsMenu).close()
	await _frames(2)
	_check(not (current_scene.get("settings_menu") as Control).visible, "Back closes it")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _frames(5)
	_check(current_scene.get("background_file") != first_bg, "the next time, a different level is behind the menu")
	var play_button := (current_scene.get("_buttons") as Control).get_child(0) as Button
	_check(play_button.text == "Play", "the first button is Play")
	play_button.pressed.emit()
	await _frames(5)
	_check(current_scene.name == "LevelSelect", "Play goes to the level select")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(5)
	_check(current_scene.name == "MainMenu", "Esc on the level select goes back to the main menu")

	change_scene_to_file("res://scenes/level_select.tscn")
	await _frames(5)
	_check(current_scene.name == "LevelSelect", "starts at the level select")

	state.play("level_01.json")
	await _frames(5)
	_check(current_scene.name == "Main", "Play opens the game")
	var title: String = (current_scene.get_node("HUD").get("_title_label") as Label).text
	_check(title.begins_with("Level 1"), "HUD shows the level number (%s)" % title)

	current_scene.call("_on_goal_reached")
	current_scene.call("_continue_after_win")
	await _frames(5)
	title = (current_scene.get_node("HUD").get("_title_label") as Label).text
	_check(title.begins_with("Level 2"), "finishing goes to the next level (%s)" % title)

	(current_scene.get_node("PauseMenu") as PauseMenu).exit_requested.emit()
	await _frames(5)
	_check(current_scene.name == "LevelSelect", "pause menu exit returns to the level select")

	state.edit("level_07.json")
	await _frames(5)
	_check(current_scene.name == "LevelEditor", "Edit opens the editor")
	current_scene.call("_add_platform")
	current_scene.call("_playtest")
	await _frames(5)
	_check(current_scene.name == "Main" and state.playtesting, "playtest opens the game")
	_check(current_scene.get("_data").platforms.size() == 7, "with the unsaved platform in it")
	title = (current_scene.get_node("HUD").get("_title_label") as Label).text
	_check(title.begins_with("Playtest"), "HUD says it's a playtest (%s)" % title)
	(current_scene.get_node("PauseMenu") as PauseMenu).exit_requested.emit()
	await _frames(5)
	_check(current_scene.name == "LevelEditor", "leaving a playtest returns to the editor")
	_check(current_scene.call("_capture").platforms.size() == 7, "and the unsaved platform is still there")
	_check(current_scene.get("_dirty") == true, "still marked unsaved")

	# Being squished by a moving platform restarts the level (the game is the real current scene here).
	var crusher := LevelData.new()
	crusher.spawn_position = Vector3(0, 0.6, 0)
	crusher.goal_position = Vector3(50, 50, 50)
	crusher.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(10, 1, 6), "color": Color.GRAY})
	crusher.platforms.append({"position": Vector3(0, 4, 0), "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(0, -3.4, 0), "move_time": 1.5})
	crusher.coins.append(Vector3(4, 1.3, 0))
	state.playtest(crusher, false)
	await _frames(10)
	var first_run := current_scene
	var runner := first_run.get_node("Player") as Player
	runner.teleport(Vector3(4, 0.5, 0), true)
	await physics_frame
	await physics_frame
	runner.teleport(Vector3(0, 0.5, 0), true)
	_check(first_run.name == "Main" and first_run.get("coins_collected") == 1, "a level with a crusher starts (coin collected)")
	var squished := false
	for i in 200:
		await physics_frame
		if is_instance_valid(first_run) and first_run.get("squished"):
			squished = true
			break
	_check(squished, "the player gets squished")
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline and is_instance_valid(first_run):
		await process_frame
	await _frames(5)
	_check(not is_instance_valid(first_run) and current_scene.name == "Main", "the level restarts by itself")
	_check(not current_scene.get("squished") and not (current_scene.get_node("Player") as Player).frozen, "the player can move again")
	_check(current_scene.get("coins_collected") == 0, "coins start over (%d)" % current_scene.get("coins_collected"))
	state.back_to_editor()
	await _frames(5)

	# Fullscreen: toggles, and the choice is saved for next time. (No real window here.)
	var was: bool = settings.is_fullscreen()
	settings.toggle_fullscreen()
	_check(settings.is_fullscreen() != was, "fullscreen toggles")
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	_check(config.get_value("display", "fullscreen") == settings.is_fullscreen(), "and the setting is saved")
	var f11 := InputEventKey.new()
	f11.physical_keycode = KEY_F11
	f11.pressed = true
	_check(f11.is_action_pressed("toggle_fullscreen"), "F11 is bound to fullscreen")
	var alt_enter := InputEventKey.new()
	alt_enter.physical_keycode = KEY_ENTER
	alt_enter.alt_pressed = true
	alt_enter.pressed = true
	_check(alt_enter.is_action_pressed("toggle_fullscreen"), "and so is Alt+Enter")
	settings.set_fullscreen(was)

	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
