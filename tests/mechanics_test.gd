extends SceneTree
## Tests the platform mechanics with small purpose-built levels.
## Run: godot --headless -s res://tests/mechanics_test.gd

var main: Node
var player: Player
var rig: CameraRig
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await _test_moving_3d()
	await _test_moving_2d()
	await _test_moving_round_wall()
	_test_moving_data()
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


# --- Moving platforms --------------------------------------------------------------------------

func _moving_level() -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(8, 3, 0), "move_time": 2.0})
	return data


func _test_moving_3d() -> void:
	print("\n== moving platforms carry the player in 3D ==")
	await _load(_moving_level())
	var plat := _platform("Platform1")
	var start := plat.global_position
	await _frames(60)
	_check(plat.global_position.distance_to(start) > 2.0, "the platform moves during play")
	_check(player.is_on_floor() and player.floor_platform == plat, "the player is still standing on it")
	_check(absf(player.global_position.x - plat.global_position.x) < 0.5, "and was carried along (player x %.1f, platform x %.1f)" \
		% [player.global_position.x, plat.global_position.x])
	await _frames(120)  # There and back again.
	_check(player.floor_platform == plat and absf(player.global_position.x - plat.global_position.x) < 0.5,
		"still riding after it turns around")
	_unload()


func _test_moving_2d() -> void:
	print("\n== moving platforms in 2D ==")
	await _load(_moving_level())
	var plat := _platform("Platform1")
	await _tap("switch_dimension")
	await _frames(40)
	_check(player.is_flat(), "flattened on a moving platform")
	_check(player.floor_platform == plat and absf(player.global_position.x - plat.global_position.x) < 0.6,
		"kept riding through the flatten animation (player x %.1f, platform x %.1f)" % [player.global_position.x, plat.global_position.x])
	await _frames(60)
	_check(player.floor_platform == plat and absf(player.global_position.x - plat.global_position.x) < 0.6, "carried in 2D")
	await _tap("switch_dimension")
	await _frames(40)
	_check(not player.is_flat() and player.floor_platform == plat, "back in 3D, still on the platform")
	_unload()

	# A platform sliding toward the camera looks still in 2D, but it's carrying you in depth:
	# leaving 2D puts you onto it wherever it has got to.
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(0, 0, -10), "move_time": 2.0})
	await _load(data)
	plat = _platform("Platform1")
	rig.yaw = 0.0
	await _tap("switch_dimension")
	await _frames(70)
	await _tap("switch_dimension")
	await _frames(40)
	_check(player.floor_platform == plat and player.global_position.distance_to(plat.global_position + Vector3.UP * 0.5) < 1.6,
		"leaving 2D lands on a platform that moved in depth (player %s, platform %s)" % [_fmt(player.global_position), _fmt(plat.global_position)])
	_unload()


func _test_moving_round_wall() -> void:
	print("\n== moving platforms around a round wall ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 4.4)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(4, 1, 4), "color": Color.GRAY,
		"move_offset": Vector3(6, 3, -4), "move_time": 2.0})
	data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.5, "height": 10.0, "color": Color.GRAY})
	await _load(data)
	var plat := _platform("Platform1")
	var wall := main.get_node("Level/RoundWall1") as RoundWall
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "wrapped onto the wall from a moving platform")
	var gaps: Array[float] = []
	for i in 6:
		await _frames(20)
		gaps.append(absf(wrapf(wall.angle_of(player.global_position) - wall.angle_of(plat.global_position), -PI, PI)))
		if not player.is_on_floor() or player.wrap_floor_source != plat:
			break
	_check(player.is_on_floor() and player.wrap_floor_source == plat, "still riding its wrapped copy after 2 s")
	_check(gaps.max() - gaps.min() < 0.1, "carried around the wall with it (angle gap varied by %.0f°)" % rad_to_deg(gaps.max() - gaps.min()))
	_check(absf(player.global_position.y - plat.get_world_aabb().end.y) < 0.15, "and up and down with it")
	_unload()


func _test_moving_data() -> void:
	print("\n== moving platforms save and load ==")
	var data := _moving_level()
	data.platforms.append({"position": Vector3(5, 0, 0), "size": Vector3(2, 1, 2), "color": Color.GRAY})
	var dict := data.to_dict()
	_check(dict["platforms"][0].has("move") and not dict["platforms"][1].has("move"), "only moving platforms write a \"move\" entry")
	var path := "user://zz_mechanics_test.json"
	data.save_file(path)
	var loaded := LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check((loaded.platforms[0]["move_offset"] as Vector3).is_equal_approx(Vector3(8, 3, 0)) \
		and is_equal_approx(loaded.platforms[0]["move_time"], 2.0), "offset and time survive a save and reload")
	_check((loaded.platforms[1]["move_offset"] as Vector3) == Vector3.ZERO, "static platforms load as static")

	var holder := Node3D.new()
	root.add_child(holder)
	LevelBuilder.build(data, holder, true, true)
	var editor_plat := holder.get_node("Platform1") as Platform
	_check(not editor_plat.is_physics_processing() and editor_plat.get_node_or_null("MoveGhost") != null,
		"in the editor it stays put and shows a ghost where it ends up")
	holder.free()


# --- Helpers -----------------------------------------------------------------------------------

func _load(data: LevelData) -> void:
	var state := root.get_node("GameState")
	state.current_file = "test.json"
	state.play_data = data
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	player = main.get_node("Player")
	rig = main.get_node("CameraRig")
	await _frames(30)


func _unload() -> void:
	for a in ["move_right", "move_left", "jump"]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _platform(node_name: String) -> Platform:
	return main.get_node("Level/" + node_name) as Platform


func _fmt(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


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
