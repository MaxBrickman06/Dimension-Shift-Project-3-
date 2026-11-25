extends SceneTree
## Tests gravity fields with small purpose-built levels: ceilings and walls in 3D, turned gravity
## in a 2D side view, and the top-down view when gravity pulls into the screen.
## Run: godot --headless -s res://tests/gravity_test.gd

var main: Node
var player: Player
var rig: CameraRig
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await _test_ceiling_3d()
	await _test_wall_3d()
	await _test_side_view_2d()
	await _test_top_down()
	await _test_flatten_to_top_down()
	await _test_fall_out()
	_test_save()
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


## A floor (top at y = 0.5) with a ceiling (bottom at y = 7.5) over its west half, and an "up"
## field under the ceiling.
func _ceiling_level() -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(8, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(24, 1, 8), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(-2, 8, 0), "size": Vector3(14, 1, 8), "color": Color.GRAY})
	data.gravity_fields.append({"position": Vector3(-2, 4, 0), "size": Vector3(6, 7, 8), "direction": "up"})
	return data


func _test_ceiling_3d() -> void:
	print("\n== an up field lets you walk on the ceiling (3D) ==")
	await _load(_ceiling_level())
	_check(player.gravity_dir.is_equal_approx(Vector3.DOWN), "gravity is normal outside the field")
	player.teleport(Vector3(-2, 1.0, 0), true)
	await _frames(60)
	_check(player.gravity_dir.is_equal_approx(Vector3.UP), "inside the field gravity points up")
	_check(player.is_on_floor() and player.floor_platform == _platform("Platform2"),
		"the player fell up and stands on the ceiling (%s)" % _fmt(player.global_position))
	_check(absf(player.global_position.y - 7.5) < 0.05, "feet against the ceiling's underside")
	_check(player.global_basis.y.is_equal_approx(Vector3.DOWN), "the body hangs upside down")
	_check(rig.up_vector().is_equal_approx(Vector3.DOWN), "the camera turned upside down too")
	Input.action_press("jump")
	await _frames(8)
	Input.action_release("jump")
	_check(player.global_position.y < 7.2, "jumping goes down, away from the ceiling (y %.2f)" % player.global_position.y)
	await _frames(40)
	_check(player.is_on_floor() and absf(player.global_position.y - 7.5) < 0.05, "and lands back on the ceiling")
	# Walk west along the ceiling, out of the field: gravity goes back to normal and you drop.
	player.teleport(Vector3(-6, 7.5, 0))
	await _frames(5)
	_check(player.gravity_dir.is_equal_approx(Vector3.DOWN), "leaving the field puts gravity back")
	await _frames(70)
	_check(player.is_on_floor() and player.floor_platform == _platform("Platform1"), "and the player falls back to the floor")
	await _frames(40)
	_check(player.global_basis.is_equal_approx(Basis.IDENTITY) and rig.up_vector().is_equal_approx(Vector3.UP),
		"body and camera are upright again")
	_unload()


## A floor, a tall wall to the north (its south face at z = -5.5) and a "north" field in front of it.
func _wall_level() -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 6)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(20, 1, 20), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(0, 8, -6), "size": Vector3(20, 16, 1), "color": Color.GRAY})
	data.gravity_fields.append({"position": Vector3(0, 8, -3), "size": Vector3(20, 15, 5), "direction": "north"})
	return data


func _test_wall_3d() -> void:
	print("\n== a north field lets you walk up a wall (3D) ==")
	await _load(_wall_level())
	rig.yaw = 0.0  # Looking north, at the wall.
	player.teleport(Vector3(0, 3, -1), true)
	await _frames(60)
	_check(player.gravity_dir.is_equal_approx(Vector3.FORWARD), "gravity points north")
	_check(player.is_on_floor() and player.floor_platform == _platform("Platform2"),
		"the player stands on the wall (%s)" % _fmt(player.global_position))
	_check(absf(player.global_position.z + 5.5) < 0.05, "feet against its face")
	await _frames(30)  # Let the camera finish swinging round.
	var start := player.global_position
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	var moved := player.global_position - start
	_check(moved.y > 2.0 and absf(player.global_position.z + 5.5) < 0.05,
		"forward runs up the wall, staying on it (moved %s)" % _fmt(moved))
	Input.action_press("jump")
	await _frames(6)
	Input.action_release("jump")
	_check(player.global_position.z > -5.0, "jumping pushes off the wall, southward (z %.2f)" % player.global_position.z)
	await _frames(40)
	_check(player.is_on_floor() and absf(player.global_position.z + 5.5) < 0.05, "and gravity pulls you back onto it")
	_unload()


## In 2D looking north: a floor, a tall wall at the east end, and an "east" field far back in depth.
func _side_level() -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(24, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(12.5, 6, -20), "size": Vector3(1, 12, 6), "color": Color.GRAY})
	data.gravity_fields.append({"position": Vector3(9, 4, -20), "size": Vector3(6, 6, 6), "direction": "east"})
	return data


func _test_side_view_2d() -> void:
	print("\n== an east field in a 2D side view ==")
	await _load(_side_level())
	rig.yaw = 0.0
	await _tap("switch_dimension")
	await _frames(40)
	_check(player.is_flat() and player.flat_axis == Vector3.AXIS_Z, "flattened looking north")
	player.teleport(Vector3(8, 2.0, player.global_position.z), true)
	await _frames(60)
	_check(player.gravity_dir.is_equal_approx(Vector3.RIGHT) and not player.is_top_down(),
		"a field far back in depth still turns gravity once it lines up on screen")
	_check(player.is_on_floor() and absf(player.global_position.x - 12.0) < 0.05,
		"the player fell east onto the wall's flat copy (%s)" % _fmt(player.global_position))
	_check(player.floor_platform == _platform("Platform2"), "and knows which platform that is")
	_check(rig.view_basis().y.distance_to(Vector3.LEFT) < 0.02 and absf(rig.roll) < 0.01,
		"the view rolled so the wall is the bottom of the screen")
	var start_y := player.global_position.y
	Input.action_press("move_right")  # Screen right is now world up.
	await _frames(25)
	Input.action_release("move_right")
	_check(player.global_position.y - start_y > 1.5 and player.is_on_floor(),
		"right on screen walks up the wall (y %.2f -> %.2f)" % [start_y, player.global_position.y])
	_check(player.flat_axis == Vector3.AXIS_Z and is_equal_approx(player.global_position.z, player.locked_depth),
		"still in the same 2D view")
	# F: back to 3D onto the real wall (far back in depth).
	await _tap("switch_dimension")
	await _frames(40)
	_check(not player.is_flat() and absf(player.global_position.z + 20.0) < 3.1,
		"F moves you onto the real wall in 3D (z %.1f)" % player.global_position.z)
	_unload()


## In 2D looking north: a floor, an "into the screen" (north) field above it, a block inside the
## field as a maze wall, and a catch platform beyond the field's north end.
func _top_down_level() -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(24, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(0, 8, -14), "size": Vector3(4, 1, 4), "color": Color.GRAY})  # Maze wall.
	data.platforms.append({"position": Vector3(0, 0, -26), "size": Vector3(24, 1, 12), "color": Color.GRAY})  # Catch.
	data.gravity_fields.append({"position": Vector3(0, 6, -8), "size": Vector3(12, 10, 20), "direction": "north"})
	return data


func _test_top_down() -> void:
	print("\n== gravity into the screen makes 2D top-down ==")
	await _load(_top_down_level())
	rig.yaw = 0.0
	player.teleport(Vector3(8, 0.5, 0), true)  # Outside the field, on screen and in 3D.
	await _frames(5)
	await _tap("switch_dimension")
	await _frames(40)
	_check(player.is_flat() and not player.is_top_down(), "a normal side view outside the field")
	var hud := main.get_node("HUD") as Hud
	player.teleport(Vector3(0, 1.6, player.global_position.z), true)
	await _frames(5)
	_check(player.is_top_down(), "inside the field, gravity points into the screen: top-down")
	_check((hud.get("_mode_label") as Label).text.ends_with("top-down"), "the HUD says top-down")
	_check(rig.look_dir().is_equal_approx(Vector3.FORWARD) and rig.view_basis().y.is_equal_approx(Vector3.UP),
		"the picture didn't move: still looking north, up is still up on screen")
	var y0 := player.global_position.y
	await _frames(30)
	_check(absf(player.global_position.y - y0) < 0.05, "nothing pulls you around the screen (no falling)")
	Input.action_press("move_forward")  # Up on screen.
	await _frames(40)
	Input.action_release("move_forward")
	_check(player.global_position.y > y0 + 2.0, "up moves you up the screen (y %.2f -> %.2f)" % [y0, player.global_position.y])
	await _frames(10)
	var y1 := player.global_position.y
	Input.action_press("jump")
	await _frames(10)
	Input.action_release("jump")
	_check(absf(player.global_position.y - y1) < 0.05, "jump does nothing top-down")
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	var center := player.center()
	_check(center.y < 7.5 - Player.RADIUS + 0.1, "a block lined up on screen is a wall you can't walk through (center y %.2f)" % center.y)
	# Walk round it and on up to the top of the field.
	Input.action_press("move_right")
	await _frames(40)
	Input.action_release("move_right")
	Input.action_press("move_forward")
	await _frames(70)
	Input.action_release("move_forward")
	_check(player.center().y > 8.5, "around the block and above it (center y %.2f)" % player.center().y)
	# F in top-down: back to 3D, where gravity (still north in the field) carries you out of its
	# north end; then normal gravity drops you onto the catch platform.
	await _tap("switch_dimension")
	await _frames(40)
	_check(not player.is_flat(), "F goes back to 3D from top-down")
	await _frames(150)
	_check(player.is_on_floor() and player.floor_platform == _platform("Platform3"),
		"in 3D you fall north out of the field, then down onto the catch platform (%s)" % _fmt(player.global_position))
	_unload()


## Under sideways gravity, flattening while the camera looks along "up" flattens top-down.
func _test_flatten_to_top_down() -> void:
	print("\n== flattening under sideways gravity ==")
	await _load(_wall_level())
	rig.yaw = 0.0
	player.teleport(Vector3(0, 3, -1), true)
	await _frames(90)
	_check(player.gravity_dir.is_equal_approx(Vector3.FORWARD) and player.is_on_floor(), "standing on the wall")
	# The camera is behind the player looking "forward" up the wall (world +Y), which no 2D view can
	# look along, so F turns to the nearest side view: along X, with the wall as the floor.
	await _tap("switch_dimension")
	await _frames(40)
	_check(player.is_flat() and not player.is_top_down() and player.flat_axis == Vector3.AXIS_X,
		"F looking up the wall gives the nearest side view, with the wall as the floor")
	_check(rig.view_basis().y.distance_to(Vector3.BACK) < 0.02, "the wall is the bottom of the screen")
	var start_y := player.global_position.y
	Input.action_press("move_left")
	Input.action_press("move_right")
	Input.action_release("move_left")
	await _frames(20)
	Input.action_release("move_right")
	_check(absf(player.global_position.y - start_y) > 1.0 and player.is_on_floor(), "and you run along the wall in 2D")
	await _tap("rotate_left")
	await _frames(30)
	_check(player.flat_axis == Vector3.AXIS_X, "Q is refused: turning would look along up")
	_unload()


func _test_fall_out() -> void:
	print("\n== falling the wrong way ==")
	var data := _ceiling_level()
	data.platforms.remove_at(1)  # No ceiling: an up field flings you into the sky.
	data.gravity_fields[0]["size"] = Vector3(6, 60, 8)
	data.gravity_fields[0]["position"] = Vector3(-2, 30, 0)
	await _load(data)
	player.teleport(Vector3(-2, 1.0, 0), true)
	var respawned := false
	for i in 400:
		await physics_frame
		if player.global_position.distance_to(Vector3(8, 0.6, 0)) < 0.7 and i > 5:
			respawned = true
			break
	_check(respawned, "falling up out of the level respawns you, like falling off the bottom")
	_check(player.gravity_dir.is_equal_approx(Vector3.DOWN), "with normal gravity")
	_unload()


func _test_save() -> void:
	print("\n== saving ==")
	var data := _side_level()
	var path := "user://zz_gravity_test.json"
	data.save_file(path)
	var loaded := LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(loaded.gravity_fields.size() == 1 and loaded.gravity_fields[0]["direction"] == "east"
		and (loaded.gravity_fields[0]["size"] as Vector3).is_equal_approx(Vector3(6, 6, 6)),
		"gravity fields survive a save and reload")


# --- Helpers -----------------------------------------------------------------------------------

func _load(data: LevelData) -> void:
	while main != null and is_instance_valid(main):
		await process_frame
	var state := root.get_node("GameState")
	state.current_file = "test.json"
	state.play_data = data
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	player = main.get_node("Player")
	rig = main.get_node("CameraRig")
	await _frames(30)


func _unload() -> void:
	for a in ["move_right", "move_left", "move_forward", "move_back", "jump"]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _platform(node_name: String) -> Platform:
	return main.get_node("Level/" + node_name) as Platform


func _fmt(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
