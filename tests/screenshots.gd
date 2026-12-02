extends SceneTree
## Renders screenshots of the main menu, the level select, the editor, and each level for a visual check.
## Run (needs a display, e.g. xvfb-run): godot -s res://tests/screenshots.gd -- <out_dir>


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var state := root.get_node("GameState")

	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(20)
	await _shot(out, "main_menu")
	menu.queue_free()
	await _frames(2)

	var select := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
	root.add_child(select)
	await _frames(20)
	await _shot(out, "level_select")
	select.queue_free()

	state.current_file = "level_05.json"
	state.editor_data = LevelData.load_file(LevelData.path_for("level_05.json"))
	var editor := (load("res://scenes/level_editor.tscn") as PackedScene).instantiate()
	root.add_child(editor)
	await _frames(20)
	editor.call("select_node", editor.get("level_root").get_node("Platform6"))
	await _frames(5)
	await _shot(out, "editor")
	editor.call("_set_view", 1)
	await _frames(5)
	await _shot(out, "editor_2d")
	editor.queue_free()

	# The round-wall level in the editor, with the wall selected.
	state.current_file = "level_11.json"
	state.editor_data = LevelData.load_file(LevelData.path_for("level_11.json"))
	editor = (load("res://scenes/level_editor.tscn") as PackedScene).instantiate()
	root.add_child(editor)
	await _frames(20)
	editor.call("select_node", editor.get("level_root").get_node("RoundWall1"))
	await _frames(5)
	await _shot(out, "editor_round_wall")
	editor.queue_free()

	# Wrapped onto the round wall, partway around.
	state.play_data = LevelData.load_file(LevelData.path_for("level_11.json"))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(10)
	var p: Player = game.get_node("Player")
	p.teleport(Vector3(0, 0.5, 4.4), true)
	await _frames(10)
	Input.action_press("switch_dimension")
	await _frames(3)
	Input.action_release("switch_dimension")
	await _frames(50)
	await _shot(out, "level_12_wrapped_start")
	# Run right, jumping near the end of each block, until standing on the third block.
	Input.action_press("move_right")
	for i in 400:
		await physics_frame
		var source := p.wrap_floor_source
		if p.is_on_floor() and source != null and source.name == "Platform4":
			break
		if p.is_on_floor() and source is Platform:
			var span := WrapSpace.box_span(p.wrap_wall, (source as Platform).get_world_aabb())
			if wrapf(span.y - p.wrap_wall.angle_of(p.global_position), -PI, PI) * p.wrap_radius < 0.45:
				Input.action_press("jump")
		else:
			Input.action_release("jump")
	Input.action_release("jump")
	Input.action_release("move_right")
	await _frames(40)
	await _shot(out, "level_12_wrapped_ledge")
	game.queue_free()
	await _frames(2)

	# The moving-platform level in the editor, with the shuttle selected (shows its ghost).
	state.current_file = "level_12.json"
	state.editor_data = LevelData.load_file(LevelData.path_for("level_12.json"))
	editor = (load("res://scenes/level_editor.tscn") as PackedScene).instantiate()
	root.add_child(editor)
	await _frames(20)
	editor.call("select_node", editor.get("level_root").get_node("Platform2"))
	await _frames(5)
	await _shot(out, "editor_moving")
	editor.queue_free()

	# Finishing a level with 2 of its 3 coins.
	state.current_file = "level_09.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_09.json"))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(20)
	for coin: Coin in game.level.find_children("*", "Coin", false, false).slice(0, 2):
		coin.collect()
	await _frames(20)
	game.call("_on_goal_reached")
	await _frames(5)
	await _shot(out, "level_complete")
	game.queue_free()
	await _frames(2)

	for n in range(1, 31):
		var file := "level_%02d.json" % n
		state.current_file = file
		state.play_data = LevelData.load_file(LevelData.path_for(file))
		var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		var rig: CameraRig = main.get_node("CameraRig")
		rig.yaw = 0.5
		rig.pitch = -0.6
		await _frames(30)
		await _shot(out, file.get_basename() + "_3d")
		main.queue_free()
		await _frames(2)
	quit()


func _shot(out: String, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))
	print("saved ", label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
