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
	var start_signs: int = state.editor_data.hints.size()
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

	await _test_drag_axes(level.get_node("Platform2"), camera)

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
	_check(not rows["material"].visible, "and the Material picker (ice has its own look)")

	# Material: a new platform is grass; switch it to metal, then back to grass and pick the dirt.
	editor.call("_add_platform")
	await _frames(2)
	var fresh := editor.get("selected") as Platform
	_check(fresh.material == Platform.GRASS and fresh.get_node_or_null("GrassDecor") != null,
		"a new platform is grass, with tufts and flowers on top")
	_check(rows["material"].visible and rows["dirt"].visible, "the inspector shows Material and Dirt for grass")
	var material: OptionButton = editor.get("_material")
	material.select(Platform.MATERIALS.find(Platform.METAL))
	material.item_selected.emit(Platform.MATERIALS.find(Platform.METAL))
	_check(fresh.material == Platform.METAL and fresh.color.is_equal_approx(Platform.METAL_COLOR) and not rows["dirt"].visible,
		"picking Metal makes it a metal beam in the metal colour, and hides Dirt")
	material.select(Platform.MATERIALS.find(Platform.GRASS))
	material.item_selected.emit(Platform.MATERIALS.find(Platform.GRASS))
	var dirt: ColorPickerButton = editor.get("_dirt_button")
	dirt.color = Color(0.3, 0.2, 0.1)
	dirt.color_changed.emit(Color(0.3, 0.2, 0.1))
	_check(fresh.dirt_color.is_equal_approx(Color(0.3, 0.2, 0.1)), "the Dirt picker sets the dirt colour")
	editor.call("_duplicate_selected")
	await _frames(2)
	var copied := editor.get("selected") as Platform
	_check(copied.material == Platform.GRASS and copied.dirt_color.is_equal_approx(Color(0.3, 0.2, 0.1)), "Copy keeps material and dirt colour")
	var saved_look: Dictionary = (editor.call("_capture") as LevelData).platforms.back()
	_check(saved_look["material"] == Platform.GRASS, "the material is captured for saving")
	editor.call("_delete_selected")
	await _frames(2)
	editor.call("select_node", fresh)
	editor.call("_delete_selected")
	await _frames(2)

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

	# Gravity field: add, pick a direction, copy, and clicks go through it too.
	editor.call("_add_gravity_field")
	await _frames(2)
	var gravity := editor.get("selected") as GravityField
	_check(gravity != null, "+ Add > Gravity field adds one and selects it")
	var pull: OptionButton = editor.get("_pull")
	_check(pull.is_visible_in_tree(), "the inspector shows a Gravity direction picker")
	pull.select(GravityField.DIRECTIONS.find(Spikes.WEST))
	pull.item_selected.emit(GravityField.DIRECTIONS.find(Spikes.WEST))
	_check(gravity.direction == Spikes.WEST and gravity.gravity().is_equal_approx(Vector3.LEFT), "picking West makes it pull west")
	editor.call("_duplicate_selected")
	await _frames(2)
	_check((editor.get("selected") as GravityField).direction == Spikes.WEST, "Copy keeps its direction")
	editor.call("_delete_selected")
	await _frames(2)
	gravity.position = target.position + Vector3.UP * 1.0
	gravity.size = Vector3(target.size.x + 2.0, 4.0, target.size.z + 2.0)
	await _frames(3)
	editor.call("select_node", null)
	await _click(camera.unproject_position(target.global_position + Vector3.UP * 0.5))
	_check(editor.get("selected") == target, "clicking a platform inside a gravity field still selects the platform")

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
	_check(reloaded.hints.size() == start_signs + 1, "and the added sign (%d signs)" % reloaded.hints.size())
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
	_check(reloaded.gravity_fields.size() == 1 and reloaded.gravity_fields[0]["direction"] == Spikes.WEST, "the gravity field was saved")
	_check(reloaded.has_double_jump and reloaded.double_jump_position.is_equal_approx(Vector3(2, 3, 1)), "the double jump was saved")

	await _test_undo(level, camera)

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


## Dragging: a level camera reaches Y, Ctrl moves along the axis facing the camera (in 3D and the
## 2D views, and when pressed mid-drag), Shift keeps only the axis that moved most.
func _test_drag_axes(target: Platform, camera: Camera3D) -> void:
	var view := [editor.get("_focus"), editor.get("_yaw"), editor.get("_pitch"), editor.get("_distance")]
	var start := target.position
	var was_selected: Node3D = editor.get("selected")
	editor.set("_focus", target.global_position)
	editor.set("_distance", 20.0)
	editor.call("select_node", null)

	# A camera looking across the level (not down at it): dragging up the screen raises it.
	# (Try a few directions, so another platform isn't in the way.)
	var screen := Vector2.ZERO
	for yaw in [0.0, PI * 0.5, PI, -PI * 0.5]:
		editor.set("_yaw", yaw)
		editor.set("_pitch", -0.15)
		editor.call("_update_camera")
		screen = camera.unproject_position(target.global_position + Vector3.UP * 0.3)
		if (editor.call("_pick", screen) as Dictionary).get("node") == target:
			break
	var before := target.position
	await _drag(screen, screen + Vector2(60, -80))
	var after := target.position
	_check(after.y > before.y + 0.9, "with a level camera, dragging up raises it (y %.1f -> %.1f)" % [before.y, after.y])
	_check(not is_equal_approx(after.x, before.x) and is_equal_approx(after.z, before.z),
		"and moves it sideways, but not toward the camera (%s -> %s)" % [before, after])

	# Looking down: Ctrl+drag moves it along Y only (the axis pointing at the camera).
	editor.set("_yaw", 0.6)
	editor.set("_pitch", -0.9)
	editor.call("_update_camera")
	before = target.position
	screen = camera.unproject_position(target.global_position + Vector3.UP * 0.5)
	await _drag(screen, screen + Vector2(40, -70), [KEY_CTRL])
	after = target.position
	_check(after.y > before.y + 0.9, "looking down, Ctrl+drag moves it up (y %.1f -> %.1f)" % [before.y, after.y])
	_check(is_equal_approx(after.x, before.x) and is_equal_approx(after.z, before.z), "and only up (%s -> %s)" % [before, after])

	# Shift: a diagonal drag only moves along the axis that changed most.
	before = target.position
	screen = camera.unproject_position(target.global_position + Vector3.UP * 0.5)
	await _drag(screen, screen + Vector2(150, 40), [KEY_SHIFT])
	after = target.position
	var changed := 0
	for axis in 3:
		if not is_equal_approx(after[axis], before[axis]):
			changed += 1
	_check(changed == 1 and is_equal_approx(after.y, before.y), "Shift+drag moves along one floor axis only (%s -> %s)" % [before, after])

	# Ctrl pressed partway through a drag switches to the camera axis from where it is.
	before = target.position
	screen = camera.unproject_position(target.global_position + Vector3.UP * 0.5)
	await _drag(screen, screen + Vector2(-120, 0), [], screen + Vector2(-120, -80), [KEY_CTRL])
	after = target.position
	_check(not (is_equal_approx(after.x, before.x) and is_equal_approx(after.z, before.z)), "the first half of the drag moved it across the floor")
	_check(after.y > before.y + 0.9, "pressing Ctrl mid-drag then moved it up (y %.1f -> %.1f)" % [before.y, after.y])

	# 2D N/S view: plain drags reach X and Y, Ctrl moves it in depth (Z).
	editor.call("_set_view", 1)
	await _frames(2)
	before = target.position
	screen = camera.unproject_position(target.global_position)
	await _drag(screen, screen + Vector2(0, -80))
	after = target.position
	_check(after.y > before.y + 0.9 and is_equal_approx(after.z, before.z), "in the 2D N/S view, dragging up raises it (%s -> %s)" % [before, after])
	before = target.position
	screen = camera.unproject_position(target.global_position)
	await _drag(screen, screen + Vector2(0, -80), [KEY_CTRL])
	after = target.position
	_check(not is_equal_approx(after.z, before.z) and is_equal_approx(after.x, before.x) and is_equal_approx(after.y, before.y),
		"and Ctrl+drag moves it in depth only (%s -> %s)" % [before, after])

	editor.call("_set_view", 0)
	editor.set("_focus", view[0])
	editor.set("_yaw", view[1])
	editor.set("_pitch", view[2])
	editor.set("_distance", view[3])
	editor.call("_update_camera")
	target.position = start
	editor.call("select_node", was_selected)
	await _frames(2)


## Ctrl+Z / Ctrl+Y: adding, deleting, dragging and inspector edits all undo and redo, typing in a
## box is one step, the selection follows, and undoing back to the saved level shows "Saved".
func _test_undo(level: Node3D, camera: Camera3D) -> void:
	_check(editor.get("_dirty") == false, "(undo test starts from the just-saved level)")
	var count := _platforms(level).size()
	editor.call("_add_platform")
	_check(_platforms(level).size() == count + 1, "a platform was added")
	await _shortcut(KEY_Z)
	_check(_platforms(level).size() == count, "Ctrl+Z removes it again (%d)" % _platforms(level).size())
	_check(editor.get("_dirty") == false, "and the level is back to its saved state")
	await _shortcut(KEY_Y)
	_check(_platforms(level).size() == count + 1, "Ctrl+Y adds it back")
	await _shortcut(KEY_Z)

	# Delete, then undo.
	var coins := _coins(level).size()
	editor.call("select_node", _coins(level)[0])
	editor.call("_delete_selected")
	await _frames(1)
	_check(_coins(level).size() == coins - 1, "a coin was deleted")
	await _shortcut(KEY_Z)
	_check(_coins(level).size() == coins, "Ctrl+Z brings the coin back")
	_check(editor.get("selected") is Coin, "and selects it")

	# A drag is one step, and undo puts it back and selects it.
	var target: Platform = level.get_node("Platform1")
	var before := target.position
	var screen := camera.unproject_position(target.global_position + Vector3.UP * 0.5)
	await _drag(screen, screen + Vector2(-100, 30))
	_check(target.position != before, "dragged a platform")
	await _shortcut(KEY_Z)
	var again: Node3D = editor.get("selected")
	_check(again is Platform and again.position.is_equal_approx(before), "one Ctrl+Z puts the whole drag back (%s)" % again.position)

	# Several quick edits to one inspector box undo together.
	var pos_spins: Array = editor.get("_pos_spins")
	var x := again.position.x
	for v in [x + 1.0, x + 2.0, x + 3.0]:
		(pos_spins[0] as SpinBox).value = v
	_check(is_equal_approx(again.position.x, x + 3.0), "typed a new X three times")
	await _shortcut(KEY_Z)
	var after: Node3D = editor.get("selected")
	_check(is_equal_approx(after.position.x, x), "one Ctrl+Z undoes all three (x %.1f)" % after.position.x)
	await _shortcut(KEY_Z, true)
	_check(is_equal_approx((editor.get("selected") as Node3D).position.x, x + 3.0), "Ctrl+Shift+Z redoes it")
	await _shortcut(KEY_Z)
	_check(editor.get("_dirty") == false, "undoing everything since saving shows the level as saved")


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


## Left-drags from `from` to `to` holding `keys`. With `then_to`, it carries on to there after
## also pressing `then_keys`.
func _drag(from: Vector2, to: Vector2, keys: Array = [], then_to: Variant = null, then_keys: Array = []) -> void:
	for k in keys:
		_key(k, true)
	_mouse_button(from, true)
	await _frames(2)
	await _move_mouse(from, to)
	if then_to != null:
		for k in then_keys:
			_key(k, true)
		await _frames(1)
		await _move_mouse(to, then_to)
		to = then_to
	_mouse_button(to, false)
	await _frames(2)
	for k in keys + then_keys:
		_key(k, false)
	await _frames(1)


func _move_mouse(from: Vector2, to: Vector2) -> void:
	for i in 10:
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, (i + 1) / 10.0)
		motion.relative = (to - from) / 10.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion)
		await _frames(1)


## Presses Ctrl (+ Shift) + `keycode` as one shortcut.
func _shortcut(keycode: Key, shift: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.ctrl_pressed = true
	ev.shift_pressed = shift
	root.push_input(ev)
	await _frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	root.push_input(ev)
	await _frames(1)


## Presses or releases a key through Input, so Input.is_key_pressed sees it too.
func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.ctrl_pressed = keycode == KEY_CTRL and pressed
	ev.shift_pressed = keycode == KEY_SHIFT and pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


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
