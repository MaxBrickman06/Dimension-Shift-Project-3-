extends SceneTree
## Renders screenshots of the level select, the editor, and each level for a visual check.
## Run (needs a display, e.g. xvfb-run): godot -s res://tests/screenshots.gd -- <out_dir>


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var state := root.get_node("GameState")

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

	for n in range(1, 11):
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
