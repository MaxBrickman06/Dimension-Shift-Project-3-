extends SceneTree
## Headless test of the level editor: picking, dragging, inspector edits, add/copy/delete,
## save + reload round trip, and the playtest hand-off.
## Run (needs a real window for mouse picking, e.g. xvfb-run): godot -s res://tests/editor_test.gd

const TEST_FILE: String = "zz_editor_test.json"

var failures: int = 0
var state: Node
var editor: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	root.size = Vector2i(1280, 720)  # Headless windows start tiny; give the UI room.
	state = root.get_node("GameState")
	state.current_file = TEST_FILE
	state.editor_data = LevelData.load_file(LevelData.path_for("level_05.json"))
	state.editor_dirty = false
	editor = (load("res://scenes/level_editor.tscn") as PackedScene).instantiate()
	root.add_child(editor)
	await _frames(5)

	var level: Node3D = editor.get("level_root")
	var camera := root.get_camera_3d()
	var platforms := _platforms(level)
	_check(platforms.size() == 8, "loaded level 5 into the editor (%d platforms)" % platforms.size())

	# Click on a platform to select it.
	var target: Platform = level.get_node("Platform1")
	var screen := camera.unproject_position(target.global_position + Vector3.UP * 0.5)
	await _click(screen)
	_check(editor.get("selected") == target, "clicking a platform selects it")

	# Drag it and check it moved and stayed on the 0.5 grid.
	var before := target.position
	await _drag(screen, screen + Vector2(120, 40))
	var moved := target.position
	_check(moved != before, "dragging moves it (%s -> %s)" % [before, moved])
	_check(is_equal_approx(moved.y, before.y), "a plain drag keeps its height")
	_check(_on_grid(moved), "it snaps to the grid (%s)" % moved)

	# Inspector size edit.
	var size_spins: Array = editor.get("_size_spins")
	(size_spins[0] as SpinBox).value = 9.0
	_check(is_equal_approx(target.size.x, 9.0), "setting size in the inspector resizes it")
	await _frames(3)
	var solid := target.get_node("Solid").get_child(0) as CollisionShape3D
	_check(is_equal_approx((solid.shape as BoxShape3D).size.x, 9.0), "and its collision resizes too")

	# Add, copy, delete.
	editor.call("_add_platform")
	await _frames(2)
	_check(_platforms(level).size() == 9, "+ Platform adds one")
	editor.call("_duplicate_selected")
	await _frames(2)
	_check(_platforms(level).size() == 10, "Copy duplicates it")
	editor.call("_delete_selected")
	await _frames(2)
	_check(_platforms(level).size() == 9, "Delete removes it")
	editor.call("select_node", level.get_node("Goal"))
	editor.call("_delete_selected")
	await _frames(2)
	_check(level.get_node_or_null("Goal") != null, "the goal can't be deleted")
	editor.call("_add_sign")
	await _frames(2)

	# 2D preview views.
	editor.call("_set_view", 1)
	await _frames(2)
	_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "2D N/S view is orthographic")
	editor.call("_set_view", 0)

	# Save, then reload from disk and compare.
	var name_edit: LineEdit = editor.get("_name_edit")
	name_edit.text = "Test Level"
	name_edit.text_changed.emit("Test Level")
	_check(editor.get("_dirty") == true, "edits mark the level unsaved")
	_check(editor.call("_save") == true, "saving works")
	var path := LevelData.save_dir().path_join(TEST_FILE)
	var reloaded := LevelData.load_file(path)
	_check(reloaded != null and reloaded.name == "Test Level", "the saved file has the new name")
	_check(reloaded.platforms.size() == 9, "and 9 platforms (%d)" % reloaded.platforms.size())
	_check(reloaded.hints.size() == 5, "and the added sign (%d signs)" % reloaded.hints.size())
	var first: Dictionary = reloaded.platforms[0]
	_check((first["position"] as Vector3).is_equal_approx(moved), "the dragged position was saved")
	_check(is_equal_approx((first["size"] as Vector3).x, 9.0), "the new size was saved")
	_check(LevelData.list_files().has(TEST_FILE), "the new level shows up in the level list")

	# Playtest hand-off keeps the editor's version.
	editor.call("_add_platform")
	var captured: LevelData = editor.call("_capture")
	_check(captured.platforms.size() == 10, "playtest uses unsaved changes too")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _platforms(level: Node) -> Array:
	return level.get_children().filter(func(n: Node) -> bool: return n is Platform and not n.is_queued_for_deletion())


func _on_grid(v: Vector3) -> bool:
	return is_equal_approx(fmod(absf(v.x), 0.5), 0.0) and is_equal_approx(fmod(absf(v.z), 0.5), 0.0)


func _click(pos: Vector2) -> void:
	_mouse_button(pos, true)
	await _frames(2)
	_mouse_button(pos, false)
	await _frames(2)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse_button(from, true)
	await _frames(2)
	for i in 10:
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, (i + 1) / 10.0)
		motion.relative = (to - from) / 10.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion)
		await _frames(1)
	_mouse_button(to, false)
	await _frames(2)


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	root.push_input(ev)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
