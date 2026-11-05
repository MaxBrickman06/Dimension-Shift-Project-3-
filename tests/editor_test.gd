extends SceneTree
## Headless test of the level editor: picking, dragging, inspector edits, add/copy/delete,
## round walls, save + reload round trip, the playtest hand-off, and deleting a level.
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

	# Make it a moving platform from the inspector.
	var rows: Dictionary = editor.get("_rows")
	_check(not rows["time"].visible, "the travel time is hidden until the platform moves")
	var move_spins: Array = editor.get("_move_spins")
	(move_spins[1] as SpinBox).value = 3.0
	(editor.get("_time_spin") as SpinBox).value = 2.5
	_check(target.move_offset.is_equal_approx(Vector3(0, 3, 0)) and is_equal_approx(target.move_time, 2.5),
		"\"Moves by\" and time make it a moving platform")
	_check(rows["time"].visible and target.get_node_or_null("MoveGhost") != null, "its time shows, and a ghost marks where it ends up")

	# Surface: pick Ice from the dropdown.
	var surface: OptionButton = editor.get("_surface")
	surface.select(Platform.SURFACES.find(Platform.ICE))
	surface.item_selected.emit(Platform.SURFACES.find(Platform.ICE))
	_check(target.surface == Platform.ICE, "the Surface dropdown makes it ice")
	_check(not rows["color"].visible, "and hides the color picker (ice has a fixed look)")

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

	# Round walls: add, click to select, resize from the inspector.
	editor.call("_add_round_wall")
	await _frames(3)
	var wall := editor.get("selected") as RoundWall
	_check(wall != null, "+ Round wall adds one and selects it")
	wall.position = Vector3(-14, 2.5, 6)
	editor.call("select_node", null)
	await _frames(3)
	await _click(camera.unproject_position(wall.global_position))
	_check(editor.get("selected") == wall, "clicking a round wall selects it")
	var wall_spins: Array = editor.get("_wall_spins")
	(wall_spins[0] as SpinBox).value = 4.0
	(wall_spins[1] as SpinBox).value = 8.0
	_check(is_equal_approx(wall.radius, 4.0) and is_equal_approx(wall.height, 8.0), "radius and height can be set in the inspector")
	editor.call("_duplicate_selected")
	await _frames(2)
	_check(_round_walls(level).size() == 2, "Copy duplicates a round wall")
	editor.call("_delete_selected")
	await _frames(2)
	_check(_round_walls(level).size() == 1, "Delete removes it")

	# Coins: add, copy and delete.
	var coins_before := _coins(level).size()
	editor.call("_add_coin")
	await _frames(2)
	var coin := editor.get("selected") as Coin
	_check(coin != null, "+ Coin adds one and selects it")
	coin.position = Vector3(3, 2, 4)
	editor.call("_duplicate_selected")
	await _frames(2)
	_check(_coins(level).size() == coins_before + 2, "Copy duplicates a coin")
	editor.call("_delete_selected")
	await _frames(2)
	_check(_coins(level).size() == coins_before + 1, "Delete removes it")

	# Double jump power-up: at most one per level.
	editor.call("_add_double_jump")
	await _frames(2)
	var power := editor.get("selected") as DoubleJumpPickup
	_check(power != null, "+ Add > Double jump adds one and selects it")
	power.position = Vector3(2, 3, 1)
	editor.call("_add_double_jump")
	await _frames(2)
	var powers := level.get_children().filter(func(n: Node) -> bool: return n is DoubleJumpPickup)
	_check(powers.size() == 1 and editor.get("selected") == power, "adding a second one just selects the first")
	editor.call("_duplicate_selected")
	await _frames(2)
	powers = level.get_children().filter(func(n: Node) -> bool: return n is DoubleJumpPickup)
	_check(powers.size() == 1, "and it can't be copied")

	# Spikes: add, turn to point at a wall, copy.
	editor.call("_add_spikes")
	await _frames(2)
	var spikes := editor.get("selected") as Spikes
	_check(spikes != null and spikes.direction == Spikes.UP, "+ Add > Spikes adds a strip pointing up")
	_check(rows["points"].visible and rows["size"].visible, "the inspector shows Size and Points for spikes")
	var points: OptionButton = editor.get("_points")
	points.select(Spikes.DIRECTIONS.find(Spikes.EAST))
	points.item_selected.emit(points.selected)
	_check(spikes.direction == Spikes.EAST, "Points turns them to face east")
	spikes.position = Vector3(1, 2, 3)
	editor.call("_duplicate_selected")
	await _frames(2)
	_check((editor.get("selected") as Spikes).direction == Spikes.EAST, "Copy keeps their direction")
	editor.call("_delete_selected")
	await _frames(2)

	# Camera lock field: add, resize, and clicks go through it to what's behind.
	editor.call("_add_camera_lock")
	await _frames(2)
	var field := editor.get("selected") as CameraLockField
	_check(field != null, "+ Add > Camera lock field adds one and selects it")
	(size_spins[0] as SpinBox).value = 7.0
	_check(is_equal_approx(field.size.x, 7.0), "the inspector resizes it")
	field.position = target.position + Vector3.UP * 1.0
	field.size = Vector3(target.size.x + 2.0, 4.0, target.size.z + 2.0)
	await _frames(3)
	editor.call("select_node", null)
	await _click(camera.unproject_position(target.global_position + Vector3.UP * 0.5))
	_check(editor.get("selected") == target, "clicking a platform inside a field still selects the platform")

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
	_check((first["move_offset"] as Vector3).is_equal_approx(Vector3(0, 3, 0)), "the movement was saved")
	_check(first["surface"] == Platform.ICE, "the surface was saved")
	_check(LevelData.list_files().has(TEST_FILE), "the new level shows up in the level list")
	_check(reloaded.round_walls.size() == 1 and is_equal_approx(reloaded.round_walls[0]["radius"], 4.0),
		"the round wall was saved (%d)" % reloaded.round_walls.size())
	_check(reloaded.coins.size() == coins_before + 1 and reloaded.coins.any(func(c: Vector3) -> bool: return c.is_equal_approx(Vector3(3, 2, 4))),
		"the coin was saved")
	_check(reloaded.spikes.size() == 1 and reloaded.spikes[0]["direction"] == Spikes.EAST, "the spikes were saved")
	_check(reloaded.camera_locks.size() == 1 and is_equal_approx((reloaded.camera_locks[0]["size"] as Vector3).y, 4.0), "the camera lock field was saved")
	_check(reloaded.has_double_jump and reloaded.double_jump_position.is_equal_approx(Vector3(2, 3, 1)), "the double jump was saved")

	# Playtest hand-off keeps the editor's version.
	editor.call("_add_platform")
	var captured: LevelData = editor.call("_capture")
	_check(captured.platforms.size() == 10, "playtest uses unsaved changes too")

	# Delete level: asks first, then removes the file and goes back to the level select.
	editor.call("_ask_delete_level")
	await _frames(2)
	var dialog: ConfirmationDialog = editor.get("_confirm_delete")
	_check(dialog.visible, "Delete level asks for confirmation first")
	_check(FileAccess.file_exists(path), "and nothing is deleted before confirming")
	dialog.get_ok_button().pressed.emit()
	await _frames(5)
	_check(not FileAccess.file_exists(path), "confirming deletes the level's file")
	_check(not LevelData.list_files().has(TEST_FILE), "and it's gone from the level list")
	_check(current_scene != null and current_scene.name == "LevelSelect", "then it returns to the level select")

	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _platforms(level: Node) -> Array:
	return level.get_children().filter(func(n: Node) -> bool: return n is Platform and not n.is_queued_for_deletion())


func _round_walls(level: Node) -> Array:
	return level.get_children().filter(func(n: Node) -> bool: return n is RoundWall and not n.is_queued_for_deletion())


func _coins(level: Node) -> Array:
	return level.get_children().filter(func(n: Node) -> bool: return n is Coin and not n.is_queued_for_deletion())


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
