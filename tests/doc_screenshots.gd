extends SceneTree
## Renders the screenshots used in docs/SCENARIOS.md, one per step of each end-to-end scenario.
## Run (needs a display, e.g. xvfb-run): godot -s res://tests/doc_screenshots.gd -- <out_dir>
## It changes the saved coins, store and progress while it runs and puts them back at the end.


func _initialize() -> void:
	_run()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var state := root.get_node("GameState")
	var s := root.get_node("Settings")
	await process_frame
	var saved := [s.found_coins.duplicate(), s.coins_spent, s.owned.duplicate(), s.equipped.duplicate(), s.best_times.duplicate()]
	_reset_store(s)
	s.best_times = {}

	# Scenario 1: a new player opens the game.
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(40)
	await _shot(out, "01_main_menu")

	# Scenario 2: the Character screen.
	s.set_face(":D")
	s.set_player_color(Color(0.15, 0.7, 0.65))
	menu.get("character_menu").open()
	await _frames(30)
	await _shot(out, "02_character")
	menu.get("character_menu").visible = false

	# Scenario 3: the Store with no coins.
	menu.get("store_menu").open()
	await _frames(10)
	await _shot(out, "03_store_empty")
	menu.queue_free()
	await _frames(2)

	# Scenario 1: level 2 in 3D, then flattened into 2D.
	state.current_file = "level_02.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_02.json"))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(40)
	await _shot(out, "04_level02_3d")
	Input.action_press("switch_dimension")
	await _frames(3)
	Input.action_release("switch_dimension")
	await _frames(60)
	await _shot(out, "05_level02_2d")
	game.queue_free()
	await _frames(2)

	# Scenario 1 / 3: finishing level 1 with all three coins.
	state.current_file = "level_01.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_01.json"))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in 90:
		await physics_frame
	for coin: Coin in game.level.find_children("*", "Coin", false, false):
		coin.collect()
	await _frames(10)
	game.call("_on_goal_reached")
	await _frames(10)
	await _shot(out, "06_level_complete")
	game.queue_free()
	await _frames(2)

	# Scenario 3: progress on the level select after clearing levels 1-3.
	for file in ["level_02.json", "level_03.json"]:
		for i in 3:
			s.find_coin("%s#%d" % [file, i])
	s.record_clear("level_02.json", 24.6)
	s.record_clear("level_03.json", 31.85)
	var select := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
	root.add_child(select)
	await _frames(30)
	await _shot(out, "07_level_select_progress")
	select.queue_free()
	await _frames(2)

	# Scenario 3: the Store with 9 coins, after buying the ball cap and the bow tie.
	menu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(20)
	s.buy("ball_cap")
	s.buy("bowtie")
	menu.get("store_menu").open()
	await _frames(10)
	await _shot(out, "08_store_bought")
	menu.get("store_menu").visible = false

	# Scenario 3: wearing them in the Locker.
	s.wear("hat", "ball_cap")
	s.wear("outfit", "bowtie")
	var character: CharacterMenu = menu.get("character_menu")
	character.open()
	await _frames(5)
	(character.get("_hanger") as Button).pressed.emit()
	await _frames(30)
	await _shot(out, "09_locker")
	menu.queue_free()
	await _frames(2)

	# Scenario 4: building a level in the editor (level 5, a platform selected), and its 2D preview.
	state.current_file = "level_05.json"
	state.editor_data = LevelData.load_file(LevelData.path_for("level_05.json"))
	var editor := (load("res://scenes/level_editor.tscn") as PackedScene).instantiate()
	root.add_child(editor)
	await _frames(20)
	editor.call("select_node", editor.get("level_root").get_node("Platform6"))
	await _frames(5)
	await _shot(out, "10_editor")
	editor.call("_set_view", 1)
	await _frames(5)
	await _shot(out, "11_editor_2d")
	editor.queue_free()
	await _frames(2)

	# Scenario 5: a round wall unrolled into a flat strip (level 11).
	state.current_file = "level_11.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_11.json"))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(10)
	var p: Player = game.get_node("Player")
	p.teleport(Vector3(0, 0.5, 4.4), true)
	await _frames(10)
	Input.action_press("switch_dimension")
	await _frames(3)
	Input.action_release("switch_dimension")
	await _frames(90)
	await _shot(out, "12_round_wall_unrolled")
	game.queue_free()
	await _frames(2)

	# Scenario 5: gravity fields (levels 25 and 27).
	for file in ["level_25.json", "level_27.json"]:
		state.current_file = file
		state.play_data = LevelData.load_file(LevelData.path_for(file))
		game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(game)
		var rig: CameraRig = game.get_node("CameraRig")
		rig.yaw = 0.5
		rig.pitch = -0.6
		await _frames(40)
		await _shot(out, "13_" + file.get_basename() + "_gravity")
		game.queue_free()
		await _frames(2)

	# Scenario 6: rebinding controls in Settings.
	menu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(20)
	menu.get("settings_menu").open()
	menu.get("settings_menu").call("show_page", "Controls")
	await _frames(10)
	await _shot(out, "14_settings_controls")
	menu.queue_free()
	await _frames(2)

	s.found_coins = saved[0]
	s.coins_spent = saved[1]
	s.owned = saved[2]
	s.equipped = saved[3]
	s.best_times = saved[4]
	quit()


func _reset_store(s: Node) -> void:
	s.found_coins = PackedStringArray()
	s.coins_spent = 0
	s.owned = PackedStringArray()
	s.equipped = PackedStringArray()


func _shot(out: String, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))
	print("saved ", label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
