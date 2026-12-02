extends SceneTree
## Wrapped onto a round wall, blocks must be solid exactly where they are on screen: running into a
## block far out from the wall, or close to it, stops the player when they touch it on screen
## (not before), and a block that runs into the tower isn't widened by its hidden part.
## Checked in both round-wall views (Settings > Flat round walls): the curved view, where the
## camera orbits the wall, and the flat view, where the wall is unrolled and blocks are drawn
## exactly at the angles they cover.
## Run: godot --headless -s res://tests/wrap_collision_test.gd

var main: Node
var player: Player
var rig: CameraRig
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Blocks east of a tower (wall radius 2.5, centred at the origin), at the player's height:
	# one far out, one between the wall and the player's circle. The player starts south of the
	# tower and runs anticlockwise (screen right), toward the east, into each.
	for flat in [false, true]:
		root.get_node("Settings").set("flat_round_walls", flat)
		for test: Array in [["far out", Vector3(9.5, 1.5, 0), Vector3(2, 2, 2)], ["close in", Vector3(3.3, 1.5, 0), Vector3(1.0, 2, 1.0)]]:
			await _run_into(test[0], test[1], test[2], flat)
	await _test_hidden_part()
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _level(block_pos: Vector3, block_size: Vector3) -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.5, 4.6)
	data.goal_position = Vector3(50, 50, 50)
	# A floor all round the tower (it surrounds the axis, so its band is a full ring).
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(26, 1, 26), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 1.5, 0), "radius": 2.5, "height": 12.0, "color": Color.GRAY})
	data.platforms.append({"position": block_pos, "size": block_size, "color": Color.GRAY})
	return data


## The gap on screen between the player's side and the block's nearest edge. Curved view: the
## orbiting camera looks straight in at the wall through the player. Flat view: sideways on
## screen is angle times the player's circle.
func _screen_gap(block: Platform, flat: bool) -> float:
	var wall := player.wrap_wall
	var p := wall.angle_of(player.global_position)
	var box := block.get_world_aabb()
	if flat:
		var span := WrapSpace.box_span(wall, box)
		var to_edge := minf(absf(wrapf(span.x - p, -PI, PI)), absf(wrapf(span.y - p, -PI, PI)))
		return to_edge * player.wrap_radius - Player.RADIUS
	var nearest := INF
	for x in [box.position.x, box.end.x]:
		for z in [box.position.z, box.end.z]:
			var corner := Vector3(x, 0, z)
			var d := Vector2(x - wall.global_position.x, z - wall.global_position.z).length()
			nearest = minf(nearest, absf(d * sin(wrapf(wall.angle_of(corner) - p, -PI, PI))))
	return nearest - Player.RADIUS


func _run_into(what: String, block_pos: Vector3, block_size: Vector3, flat: bool) -> void:
	print("\n== a block %s (%s view) ==" % [what, "flat" if flat else "curved"])
	await _load(_level(block_pos, block_size))
	rig.yaw = 0.0
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "wrapped onto the tower")
	# Hold right (anticlockwise seen from above, toward the east).
	Input.action_press("move_right")
	var stopped := false
	var last := 0.0
	for i in 400:
		await physics_frame
		var a := player.wrap_wall.angle_of(player.global_position)
		if i > 30 and absf(a - last) < 0.0005:
			stopped = true
			break
		last = a
	Input.action_release("move_right")
	var gap := _screen_gap(main.get_node("Level/Platform2") as Platform, flat)
	_check(stopped and absf(gap) < 0.12, "stopped right as it touches the block on screen (gap %.2f)" % gap)
	_unload()


## A block that runs into the tower: the part inside the tower doesn't count, so running toward
## it from the far side stops where its visible part starts.
func _test_hidden_part() -> void:
	print("\n== a block half inside the tower ==")
	await _load(_level(Vector3(2.5, 1.5, -1.5), Vector3(3, 2, 1)))
	var space_span := WrapSpace.box_span(main.get_node("Level/RoundWall1") as RoundWall,
		(main.get_node("Level/Platform2") as Platform).get_world_aabb())
	# Its visible part (x from about 2 to 4 outside the circle) lies between these angles.
	var corners_only_low := atan2(1.0, -2.0)  # The hidden inner corner (1, -2) would push the span to here.
	_check(space_span.y < corners_only_low - 0.1, "the hidden corner inside the tower doesn't widen its span (%.2f vs %.2f)" % [space_span.y, corners_only_low])
	_unload()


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
	for a in ["move_right", "move_left", "jump"]:
		Input.action_release(a)
	main.queue_free()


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
