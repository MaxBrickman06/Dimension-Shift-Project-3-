extends SceneTree
## Tests the round-wall mechanic: wrapping onto a wall, the orbiting camera, leaving onto the
## right thing, popping off the top or bottom, round walls in the normal 2D view, that
## level 11 can't be skipped with the normal flatten, and that the goal can't be reached through
## the wall.
## Run: godot --headless -s res://tests/round_wall_test.gd

var main: Node
var player: Player
var rig: CameraRig
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await _test_camera_and_landing()
	await _test_over_the_top()
	await _test_fall_off_bottom()
	await _test_flat_view_and_top()
	await _test_no_shortcuts()
	await _test_goal_not_through_wall()
	await _test_wrap_from_block_corners()
	await _test_level_11_no_gaps()
	await _test_wall_behind_doesnt_block()
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


## Level 11: the camera orbits with the player, and leaving lands on the real block.
func _test_camera_and_landing() -> void:
	print("\n== camera follows the wall, leaving lands on the real block ==")
	await _load_file("level_11.json")
	player.teleport(Vector3(0, 0.5, 4.4), true)
	await _frames(10)
	await _tap("rotate_left")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "wrapped onto the wall")
	_check(is_equal_approx(_dist_from_axis(), player.wrap_radius), "held on the wall's circle (r=%.2f)" % _dist_from_axis())
	Input.action_press("move_right")
	await _frames(25)
	Input.action_release("move_right")
	await _frames(30)
	var wall := player.wrap_wall
	var angle := wall.angle_of(player.global_position)
	_check(angle > 0.3, "running right goes around the wall (angle %.0f°)" % rad_to_deg(angle))
	_check(absf(_dist_from_axis() - player.wrap_radius) < 0.01, "still on the circle after moving (r=%.2f)" % _dist_from_axis())
	var camera := rig.get_node("Camera") as Camera3D
	var out := wall.radial(player.global_position)
	var cam_out := wall.radial(camera.global_position)
	_check(cam_out.dot(out) > 0.999, "camera sits on the line from the wall's axis through the player")
	_check((-camera.global_basis.z).dot(-out) > 0.999, "camera looks straight at the wall")
	_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "the view is flat (orthographic)")
	var text: String = (main.get_node("HUD").get("_mode_label") as Label).text
	_check(text.contains("round wall"), "HUD says round wall (%s)" % text)

	# Climb onto the far, floating block (Platform2, about 13 units out) and leave the wall.
	await _run_wrap_to("Platform2")
	_check(player.wrap_floor_source != null and player.wrap_floor_source.name == "Platform2", "standing on the floating block's wrapped copy")
	await _tap("rotate_left")
	_check(player.is_wrapped(), "Q/E don't change anything on a round wall")
	await _tap("switch_dimension")
	await _frames(50)
	_check(not player.is_wrapped() and not player.is_flat(), "back in 3D")
	_check(player.is_on_floor() and player.floor_platform != null and player.floor_platform.name == "Platform2",
		"landed on the real floating block (%s, floor %s)" % [_fmt(player.global_position), player.floor_platform])
	_unload()


## Jumping above the top of a wall pops the player out onto its top.
func _test_over_the_top() -> void:
	print("\n== jumping over the top lands on the wall's top ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.5, 4.2)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 0.5, 0), "radius": 3.5, "height": 2.0, "color": Color.GRAY})
	await _load_data(data)
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "wrapped onto a short wall (top at y=1.5)")
	Input.action_press("jump")
	await _frames(70)
	Input.action_release("jump")
	await _frames(30)
	_check(not player.is_wrapped(), "jumping above the top leaves the wall")
	_check(player.is_on_floor() and player.floor_round_wall != null, "and lands on top of it (%s)" % _fmt(player.global_position))
	_unload()


## Running off the bottom of what you're standing on drops you back into 3D.
func _test_fall_off_bottom() -> void:
	print("\n== falling below the wall returns to 3D ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.5, 4.2)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 2.0, 0), "radius": 3.5, "height": 4.0, "color": Color.GRAY})
	await _load_data(data)
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "wrapped")
	Input.action_press("move_left")
	var left := false
	for i in 200:
		await physics_frame
		if not player.is_wrapped():
			left = true
			break
	Input.action_release("move_left")
	_check(left, "fell below the wall and left it (y=%.1f)" % player.global_position.y)
	_unload()


## In the normal flat view a round wall blocks like any wall, and you can stand on its top.
func _test_flat_view_and_top() -> void:
	print("\n== round walls in the normal 2D view ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(-8, 0.5, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(24, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 2.5, -10), "radius": 2.0, "height": 4.0, "color": Color.GRAY})
	await _load_data(data)
	rig.yaw = 0.0
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat() and not player.is_wrapped(), "far from the wall, F flattens normally")
	Input.action_press("move_right")
	await _frames(120)
	Input.action_release("move_right")
	await _frames(10)
	_check(player.global_position.x < -2.0, "the round wall's silhouette blocks the way in 2D (x=%.1f)" % player.global_position.x)
	_unload()

	data.spawn_position = Vector3(0.5, 4.6, -10.5)
	await _load_data(data)
	_check(player.is_on_floor() and player.floor_round_wall != null, "can stand on top of a round wall")
	rig.yaw = 0.0
	player.velocity = Vector3.UP * 7.5  # Jump so the flatten isn't next to the wall's side.
	await _frames(12)
	await _tap("switch_dimension")
	await _frames(60)
	await _tap("switch_dimension")
	await _frames(60)
	_check(not player.is_flat() and player.is_on_floor() and player.floor_round_wall != null,
		"flattening on top of it and back leaves you on top (%s)" % _fmt(player.global_position))
	_unload()


## Level 11 can only be solved by wrapping: the normal flatten, in every direction and from every
## part of the start platform, never reaches the goal.
func _test_no_shortcuts() -> void:
	print("\n== level 11 has no normal-2D shortcut ==")
	var wins := 0
	var tries := 0
	for x in [-2.5, 2.5]:
		for z in [8.5, 6.0]:
			for turns in 4:
				for dir in [-1, 1]:
					await _load_file("level_11.json")
					player.teleport(Vector3(x, 0.5, z), true)
					await _frames(5)
					rig.yaw = turns * PI * 0.5
					await _tap("switch_dimension")
					await _frames(45)
					if player.is_flat():
						tries += 1
						await _run_jumping(dir, 400)
					if main.get("_won"):
						wins += 1
					_unload()
	_check(tries > 0, "tried %d normal-2D runs" % tries)
	_check(wins == 0, "none of them reached the goal (%d did)" % wins)


## Level 11's start platform runs right under the round wall, so there are no gaps beside it to
## fall into: you can stand right up against the wall anywhere around its front, and F wraps you.
func _test_level_11_no_gaps() -> void:
	print("\n== level 11: the start platform runs under the wall, no gaps beside it ==")
	for deg in [-80.0, -50.0, -25.0, 0.0, 25.0, 50.0, 80.0]:
		await _load_file("level_11.json")
		var a := deg_to_rad(deg)
		player.teleport(Vector3(sin(a), 0.0, cos(a)) * 3.95 + Vector3.UP * 0.6, true)
		await _frames(30)
		_check(player.is_on_floor() and player.global_position.y > 0.4, "standing right against the wall at %.0f° (%s)" % [deg, _fmt(player.global_position)])
		await _tap("switch_dimension")
		await _frames(45)
		_check(player.is_wrapped(), "and F wraps onto it from there")
		_unload()


## A wall on the far side of a round wall lines up with you in the normal 2D view, as does the
## round wall's own silhouette. Neither should stop you attaching to the round wall: a little out
## of wrapping reach, F attaches you anyway instead of refusing the normal flatten. And if
## something lines up with you on the wall itself, you're slid along to the nearest free spot.
func _test_wall_behind_doesnt_block() -> void:
	print("\n== a wall behind the round wall doesn't stop you attaching ==")
	for has_wall in [true, false]:
		for spot in [Vector3(0, 0.5, 4.6), Vector3(0, 0.5, 5.4), Vector3(3.6, 0.5, 2.4)]:
			var data := LevelData.new()
			data.spawn_position = spot
			data.goal_position = Vector3(50, 50, 50)
			data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(30, 1, 30), "color": Color.GRAY})
			if has_wall:
				data.platforms.append({"position": Vector3(0, 3, -7), "size": Vector3(10, 6, 1), "color": Color.RED})
			data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.0, "height": 9.0, "color": Color.GRAY})
			await _load_data(data)
			var gap := (main.get_node("Level").get_children().filter(func(n: Node) -> bool: return n is RoundWall)[0] as RoundWall).surface_distance(spot)
			await _tap("switch_dimension")
			await _frames(45)
			if not has_wall and spot.x > 3.0:
				# Off to the side with nothing lined up, the normal flatten isn't blocked: it happens.
				_check(player.is_flat(), "no wall, %.1f away off to the side: the normal flatten still works" % gap)
			else:
				_check(player.is_wrapped(), "%s, %.1f from the round wall: F attaches to it (%s)" \
					% ["wall behind" if has_wall else "no wall", gap, _fmt(player.global_position)])
			_unload()
	# Too far away it's still the normal flatten, refused because the wall lines up with you.
	var far := LevelData.new()
	far.spawn_position = Vector3(0, 0.5, 9.0)
	far.goal_position = Vector3(50, 50, 50)
	far.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(30, 1, 30), "color": Color.GRAY})
	far.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.0, "height": 9.0, "color": Color.GRAY})
	await _load_data(far)
	await _tap("switch_dimension")
	await _frames(45)
	_check(not player.is_wrapped() and not player.is_flat(), "6 away it doesn't attach (normal flatten refused)")
	_unload()


# --- Helpers -----------------------------------------------------------------------------------

## On a round wall the goal must be on the player's side: lining up with it through the wall (same
## height, opposite side) doesn't count, because it's half a lap away around the wall.
func _test_goal_not_through_wall() -> void:
	print("\n== the goal can't be collected through the wall ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.5, 4.2)
	data.goal_position = Vector3(0, 1.4, -4.2)  # Directly behind the wall, at the player's height.
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 3, 0), "radius": 3.5, "height": 6.0, "color": Color.GRAY})
	await _load_data(data)
	var goal := root.get_tree().get_first_node_in_group("goal") as Goal
	var reached := [false]
	goal.reached.connect(func() -> void: reached[0] = true)
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "wrapped onto the wall")
	_check(not reached[0], "the goal on the far side of the wall wasn't collected")
	goal.global_position = Vector3(0, 1.4, 4.6)  # Now on the player's side.
	await _frames(5)
	_check(reached[0], "the goal on the player's side is collected")
	_unload()


## The block leading up to a round wall is square, so beside its middle there are gaps between
## its front edge and the curved wall. Standing at that edge anywhere along it (not just in the
## middle, right up against the wall) F should still wrap you onto the wall.
func _test_wrap_from_block_corners() -> void:
	print("\n== F wraps from anywhere along the edge of the block leading to the wall ==")
	for file in ["level_18.json", "level_21.json", "level_22.json"]:
		for x in [-2.7, 0.0, 2.7]:
			await _load_file(file)
			player.teleport(Vector3(x, 0.5, 4.15), true)
			await _frames(10)
			_check(player.is_on_floor(), "%s: standing at the block's front edge (x %.1f)" % [file, x])
			await _tap("switch_dimension")
			await _frames(45)
			_check(player.is_wrapped(), "%s: F wraps onto the wall from x %.1f (%s)" % [file, x, _fmt(player.global_position)])
			if player.is_wrapped():
				await _frames(20)
				_check(player.is_on_floor() and player.wrap_floor_source == _platform_named("Platform1"),
					"%s: and you stand on the block's wrapped copy" % file)
			_unload()
	# Level 24's tower is reached from the west, off a block that ends just short of it.
	for z in [-15.7, -14.0, -12.3]:
		await _load_file("level_24.json")
		player.teleport(Vector3(7.85, 0.5, z), true)
		await _frames(10)
		var block := player.floor_platform
		await _tap("switch_dimension")
		await _frames(45)
		_check(player.is_wrapped(), "level_24.json: F wraps onto the tower from z %.1f (%s)" % [z, _fmt(player.global_position)])
		await _frames(20)
		_check(block != null and player.wrap_floor_source == block, "level_24.json: and you stand on the block's wrapped copy")
		_unload()
	# Away from the edge it's still the normal flatten.
	await _load_file("level_11.json")
	player.teleport(Vector3(2.7, 0.5, 7.0), true)
	await _frames(10)
	await _tap("switch_dimension")
	await _frames(45)
	_check(not player.is_wrapped(), "further back on the block, F doesn't wrap")
	_unload()


func _platform_named(node_name: String) -> Node:
	return main.get_node_or_null("Level/" + node_name)


func _load_file(file: String) -> void:
	await _load_data(LevelData.load_file(LevelData.path_for(file)), file)


func _load_data(data: LevelData, file: String = "test.json") -> void:
	# The previous level shares the physics world until it is actually freed; wait for that so
	# its platforms can't touch the new player.
	while main != null and is_instance_valid(main):
		await process_frame
	var state := root.get_node("GameState")
	state.current_file = file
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


## Wrapped and in mid-air: is the player over (the inner part of) the block named `target`?
func _over(target: String) -> bool:
	var platform := main.get_node_or_null("Level/" + target) as Platform
	if platform == null:
		return false
	var box := platform.get_world_aabb()
	if box.end.y > player.global_position.y + 0.05:
		return false
	var span := WrapSpace.band_span(player.wrap_wall, box, player.wrap_radius)
	var inner := Vector2(span.x + 0.3 / player.wrap_radius, span.y - 0.3 / player.wrap_radius)
	return inner.x < inner.y and WrapSpace.span_has(inner, player.wrap_wall.angle_of(player.global_position))


func _run_wrap_to(target: String) -> void:
	Input.action_press("move_right")
	for i in 400:
		await physics_frame
		var source := player.wrap_floor_source
		if player.is_on_floor() and source != null and source.name == target:
			break
		if player.is_on_floor():
			Input.action_press("move_right")
		elif player.velocity.y <= 0.0 and _over(target):
			Input.action_release("move_right")  # Over the target: ease off and drop onto it.
		if player.is_on_floor() and source is Platform:
			var span := WrapSpace.band_span(player.wrap_wall, (source as Platform).get_world_aabb(), player.wrap_radius)
			var to_end := wrapf(span.y - player.wrap_wall.angle_of(player.global_position), -PI, PI) * player.wrap_radius
			if to_end < 0.45 or player.is_on_wall():  # Edge of the block, or a step up.
				Input.action_press("jump")
		else:
			Input.action_release("jump")
	Input.action_release("move_right")
	Input.action_release("jump")
	await _frames(20)


## Runs one way in the normal 2D view, jumping at platform edges.
func _run_jumping(direction: int, frames: int) -> void:
	var action := "move_right" if direction > 0 else "move_left"
	Input.action_press(action)
	for i in frames:
		await physics_frame
		if main.get("_won") or player.global_position.y < -10.0:
			break
		var plat := player.floor_platform
		if plat != null and player.is_on_floor():
			var screen_right := Vector3(cos(rig.yaw), 0, -sin(rig.yaw)) * direction
			var box := plat.get_world_aabb()
			if player.global_position.dot(screen_right) > maxf(box.position.dot(screen_right), box.end.dot(screen_right)) - 0.45:
				Input.action_press("jump")
		else:
			Input.action_release("jump")
	Input.action_release(action)
	Input.action_release("jump")


func _dist_from_axis() -> float:
	var c := player.wrap_wall.global_position
	return Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length()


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
