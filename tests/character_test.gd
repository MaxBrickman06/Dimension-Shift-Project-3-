extends SceneTree
## Tests the Character menu (face text, rotate, colour) and that the player wears the look.
## Run: godot --headless -s res://tests/character_test.gd

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var settings := root.get_node("Settings")
	var saved := {"face": settings.face, "turns": settings.face_turns, "color": settings.player_color}

	var menu_scene := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu_scene)
	await _frames(5)
	var buttons := menu_scene.get("_buttons") as VBoxContainer
	var names: Array = buttons.get_children().map(func(b: Button) -> String: return b.text)
	_check(names.find("Character") != -1 and names.find("Character") == names.find("Settings") - 1,
		"the main menu has Character right above Settings (%s)" % ", ".join(names))
	(buttons.get_child(names.find("Character")) as Button).pressed.emit()
	await _frames(3)
	var menu := menu_scene.get("character_menu") as CharacterMenu
	_check(menu.visible and not buttons.visible, "Character opens the character menu")

	menu.face_edit.text = ":)"
	menu.face_edit.text_changed.emit(":)")
	_check(settings.face == ":)", "typing in the face box sets the face")
	_check(settings.call("clean_face", "abcdef") == "abc", "faces are cut to 3 characters")
	var turns_before: int = settings.face_turns
	menu.rotate_button.pressed.emit()
	_check(settings.face_turns == (turns_before + 1) % 4, "the rotate button turns the face a quarter turn")
	var preview := menu.get("_preview") as Player
	var label := preview.get_node("Visual/Head/Face") as Label3D
	_check(label.text == ":)" and is_equal_approx(label.rotation.z, -settings.face_turns * PI * 0.5),
		"the preview shows the face, turned")
	settings.call("set_player_color", Color(0.25, 0.55, 0.95))
	await _frames(2)
	var head := preview.get_node("Visual/Head") as MeshInstance3D
	_check((head.material_override as StandardMaterial3D).albedo_color.is_equal_approx(Color(0.25, 0.55, 0.95)),
		"picking a colour paints the preview")
	_check(not preview.is_in_group("player"), "the preview isn't treated as the player")

	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	_check(config.get_value("character", "face") == ":)" and (config.get_value("character", "color") as Color).is_equal_approx(Color(0.25, 0.55, 0.95)),
		"the look is saved")
	menu.close()
	await _frames(2)
	_check(buttons.visible and not menu.visible, "Back returns to the main menu")
	menu_scene.queue_free()
	await _frames(3)

	# In a level the player wears it.
	var state := root.get_node("GameState")
	state.current_file = "level_01.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_01.json"))
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	var player := main.get_node("Player") as Player
	var face := player.get_node("Visual/Head/Face") as Label3D
	var body := player.get_node("Visual/Body") as MeshInstance3D
	_check(face.text == ":)" and (body.material_override as StandardMaterial3D).albedo_color.is_equal_approx(Color(0.25, 0.55, 0.95)),
		"in a level the player has the chosen face and colour")
	main.queue_free()
	await _frames(3)

	settings.call("reset_character")
	_check(settings.face == "XD" and settings.face_turns == 1, "Reset puts back the default face (XD, turned once)")
	# Leave the user's own look as it was.
	settings.call("set_face", saved["face"])
	settings.set("face_turns", saved["turns"])
	settings.call("_store", "character", "face_turns", saved["turns"])
	settings.call("set_player_color", saved["color"])
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
