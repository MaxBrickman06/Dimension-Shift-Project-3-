extends SceneTree
## Tests moving between screens: menu -> play -> next level, pause -> level select,
## editor -> playtest -> back to editor with unsaved changes kept.
## Run: godot --headless -s res://tests/flow_test.gd

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var state := root.get_node("GameState")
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

	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
