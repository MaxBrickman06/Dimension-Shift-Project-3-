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
	await _test_squish()
	await _test_ice()
	await _test_honey()
	await _test_coins()
	await _test_double_jump()
	await _test_compass()
	await _test_camera_lock()
	await _test_spikes()
	await _test_one_way()
	await _test_unflatten_midair()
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
	_check(not main.get("squished"), "riding a platform up and down never counts as being squished")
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
	_check(not main.get("squished"), "riding in 2D never counts as being squished")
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
	_check(not main.get("squished"), "riding around a round wall never counts as being squished")
	_unload()


## A floor with a platform that moves down from `start` by `drop` and back, every 1.5 s.
func _crusher_level(start: Vector3, drop: float) -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(10, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": start, "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(0, -drop, 0), "move_time": 1.5})
	return data


## Waits up to `frames` physics frames for the player to be squished.
func _squished_within(frames: int) -> bool:
	for i in frames:
		if main.get("squished"):
			return true
		await physics_frame
	return main.get("squished")


func _test_squish() -> void:
	print("\n== squished by moving platforms ==")
	# 3D: a platform comes down right on top of the player.
	await _load(_crusher_level(Vector3(0, 4.0, 0), 3.4))
	_check(await _squished_within(120), "a platform coming down on you squishes you")
	var banner: Label = main.get_node("HUD").get("_banner_label")
	_check(banner.visible and banner.text.begins_with("Squished!"), "the screen says \"Squished!\"")
	await _frames(15)
	_check(player.frozen and (player.get_node("Visual") as Node3D).scale.y < 0.5, "the player is flattened and can't move")
	var y := player.global_position.y
	await _frames(20)
	_check(absf(player.global_position.y - y) < 0.01 and player.global_position.y > 0.35,
		"they don't phase through the floor (y=%.2f)" % player.global_position.y)
	_unload()

	# The same platform stopping just short of the player's head (top at y 2.1) is fine.
	await _load(_crusher_level(Vector3(0, 4.0, 0), 1.3))
	_check(not await _squished_within(120), "a platform that stops above your head doesn't")
	_unload()

	# 2D: the platform is 8 units behind in depth. In 3D it passes harmlessly by...
	await _load(_crusher_level(Vector3(0, 4.0, -8), 3.4))
	_check(not await _squished_within(120), "in 3D, a platform coming down far behind you is harmless")
	_unload()
	# ...but flattened, it lines up with you and comes down on you.
	await _load(_crusher_level(Vector3(0, 4.0, -8), 3.4))
	rig.yaw = 0.0
	await _tap("switch_dimension")
	_check(await _squished_within(150), "in 2D the same platform lines up with you and squishes you")
	_unload()

	# Round wall: a platform far out from the wall, lined up with the player, comes down.
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 4.4)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(0, 4.0, 14), "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(0, -3.4, 0), "move_time": 1.5})
	data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.5, "height": 10.0, "color": Color.GRAY})
	await _load(data)
	await _tap("switch_dimension")
	_check(await _squished_within(150) and player.is_wrapped(), "on a round wall, a lined-up platform coming down squishes you")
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


# --- Ice ---------------------------------------------------------------------------------------

## A wide floor: normal on the left (x < 0), the given surface on the right (x > 0).
func _surface_level(surface: String) -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(-20, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(-15, 0, 0), "size": Vector3(30, 1, 10), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(15, 0, 0), "size": Vector3(30, 1, 10), "color": Color.GRAY, "surface": surface})
	return data


## Runs right at full speed starting at x = `from_x`, lets go at x = `release_x`, and returns how
## far the player slides after letting go.
func _slide_distance(from_x: float, release_x: float) -> float:
	player.teleport(Vector3(from_x, 0.6, 0), true)
	await _frames(10)
	Input.action_press("move_right")
	for i in 300:
		await physics_frame
		if player.global_position.x >= release_x:
			break
	Input.action_release("move_right")
	var released := player.global_position.x
	await _frames(150)
	return player.global_position.x - released


func _test_ice() -> void:
	print("\n== ice ==")
	await _load(_surface_level(Platform.ICE))
	rig.yaw = 0.0
	var normal := await _slide_distance(-25.0, -12.0)
	var ice := await _slide_distance(2.0, 14.0)
	_check(normal < 0.8, "on normal ground you stop almost at once (%.2f units)" % normal)
	_check(ice > 9.0, "on ice you keep sliding a long way (%.2f units)" % ice)
	player.teleport(Vector3(4, 0.6, 0), true)
	await _frames(10)
	Input.action_press("move_right")
	await _frames(12)
	Input.action_release("move_right")
	var speed_on_ice := player.velocity.length()
	_check(speed_on_ice < 1.0, "and it takes a while to get going on ice (%.1f of %.0f speed after 0.2 s)" % [speed_on_ice, player.move_speed])
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat(), "flattened on ice")
	var flat_ice := await _slide_distance(2.0, 14.0)
	_check(absf(flat_ice - ice) < 1.0, "ice is just as slippery in 2D (%.2f units)" % flat_ice)
	var ice_top := await _top_speed(2.0, 270)
	_check(ice_top > player.move_speed * 1.15, "and you get going faster on ice in the end (%.1f)" % ice_top)
	_unload()

	# Level 13: running straight at the corner and letting go just before it slides you off.
	var data := LevelData.load_file(LevelData.path_for("level_13.json"))
	await _load(data)
	rig.yaw = 0.0
	Input.action_press("move_forward")
	for i in 300:
		await physics_frame
		if player.global_position.z < -12.0:
			break
	Input.action_release("move_forward")
	await _frames(90)
	_check(player.global_position.y < -1.0, "on level 13, letting go late slides you off the bridge (z=%.1f)" % player.global_position.z)
	_unload()

	var save := _surface_level(Platform.ICE)
	var dict := save.to_dict()
	_check(dict["platforms"][1].get("surface") == "ice" and not dict["platforms"][0].has("surface"),
		"only non-normal surfaces are written to the level file")
	var path := "user://zz_mechanics_test.json"
	save.save_file(path)
	var loaded := LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(loaded.platforms[1]["surface"] == Platform.ICE and loaded.platforms[0]["surface"] == Platform.NORMAL,
		"surfaces survive a save and reload")


# --- Honey -------------------------------------------------------------------------------------

## Top running speed starting from x = `from_x`.
func _top_speed(from_x: float, frames: int = 40) -> float:
	player.teleport(Vector3(from_x, 0.6, 0), true)
	await _frames(10)
	Input.action_press("move_right")
	await _frames(frames)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_right")
	await _frames(20)
	return speed


## Height of a full (held) jump from x = `at_x`.
func _jump_height(at_x: float) -> float:
	player.teleport(Vector3(at_x, 0.6, 0), true)
	await _frames(15)
	var ground := player.global_position.y
	var peak := ground
	Input.action_press("jump")
	for i in 60:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	Input.action_release("jump")
	await _frames(20)
	return peak - ground


func _test_honey() -> void:
	print("\n== honey ==")
	await _load(_surface_level(Platform.HONEY))
	rig.yaw = 0.0
	var normal_speed := await _top_speed(-25.0)
	var honey_speed := await _top_speed(5.0)
	_check(is_equal_approx(normal_speed, player.move_speed), "normal top speed is %.1f" % normal_speed)
	_check(absf(honey_speed - player.move_speed * player.honey_speed) < 0.1, "on honey it's only %.1f" % honey_speed)
	var normal_jump := await _jump_height(-20.0)
	var honey_jump := await _jump_height(10.0)
	_check(normal_jump > 1.1, "a normal jump clears a 1-unit step (%.2f high)" % normal_jump)
	_check(honey_jump < 0.5 and honey_jump > 0.25, "a jump from honey is under a third as high (%.2f)" % honey_jump)
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat(), "flattened on honey")
	var flat_jump := await _jump_height(12.0)
	_check(absf(flat_jump - honey_jump) < 0.05, "honey works the same in 2D (%.2f)" % flat_jump)
	_unload()

	# Landing on honey grabs you: run off normal ground and jump onto it.
	await _load(_surface_level(Platform.HONEY))
	rig.yaw = 0.0
	player.teleport(Vector3(-6, 0.6, 0), true)
	await _frames(10)
	Input.action_press("move_right")
	await _frames(40)
	Input.action_press("jump")
	var landed_speed := INF
	for i in 120:
		await physics_frame
		if i > 5 and player.is_on_floor() and player.floor_surface() == Platform.HONEY:
			landed_speed = absf(player.velocity.x)
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	_check(landed_speed < player.move_speed * player.honey_speed + 0.1, "landing on honey stops you dead (%.2f)" % landed_speed)
	_unload()

	# Level 14: crossing the honey in 3D and jumping at the step never gets you up it.
	await _load(LevelData.load_file(LevelData.path_for("level_14.json")))
	rig.yaw = 0.0
	Input.action_press("move_right")
	for i in 600:
		await physics_frame
		if player.is_on_floor() and player.global_position.x > 10.5:
			Input.action_press("jump")
		elif player.is_on_floor():
			Input.action_release("jump")
		if player.global_position.y > 1.4:
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	await _frames(10)
	_check(player.global_position.y < 1.4 and player.floor_platform != null and player.floor_platform.surface == Platform.HONEY,
		"on level 14, the step can't be jumped from the honey (stuck at %s)" % _fmt(player.global_position))
	_unload()


# --- Coins -------------------------------------------------------------------------------------

func _test_coins() -> void:
	print("\n== coins ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(8, 1.6, 0)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(20, 1, 6), "color": Color.GRAY})
	data.coins.append(Vector3(4, 1.3, 0))     # On the way to the goal.
	data.coins.append(Vector3(-4, 1.3, -12))  # Far behind in depth: only reachable in 2D.
	data.coins.append(Vector3(-8, 6.0, 0))    # Too high to reach.
	await _load(data)
	var hud_label: Label = main.get_node("HUD").get("_coin_label")
	_check(main.get("coins_total") == 3 and hud_label.visible and hud_label.text == "Coins  0 / 3", "the HUD shows %s" % hud_label.text)
	rig.yaw = 0.0
	# In 3D, walking past the far coin's x doesn't collect it (it's 12 units away in depth).
	Input.action_press("move_left")
	await _frames(50)
	Input.action_release("move_left")
	await _frames(10)
	_check(main.get("coins_collected") == 0, "in 3D, a coin far away in depth isn't collected")
	await _tap("switch_dimension")
	await _frames(45)
	player.teleport(Vector3(-4, 0.5, player.global_position.z), true)
	await _frames(5)
	_check(main.get("coins_collected") == 1, "in 2D it only has to line up on screen")
	await _tap("switch_dimension")
	await _frames(45)
	# Falling off keeps the coins you have.
	player.teleport(Vector3(0, -40, 0), true)
	await _frames(10)
	_check(main.get("coins_collected") == 1, "falling and respawning keeps collected coins")
	player.teleport(Vector3(4, 0.5, 0), true)
	await _frames(5)
	player.teleport(Vector3(8, 0.5, 0), true)
	await _frames(5)
	var banner: Label = main.get_node("HUD").get("_banner_label")
	_check(main.get("_won") and banner.text.contains("Coins: 2 / 3"), "the level-complete screen says \"Coins: 2 / 3\"")
	_check(hud_label.text == "Coins  2 / 3", "and the HUD agrees")
	_unload()

	# A level without coins says 0 / 0 at the end and hides the HUD counter.
	data.coins.clear()
	await _load(data)
	hud_label = main.get_node("HUD").get("_coin_label")
	_check(not hud_label.visible, "the HUD counter is hidden in a level without coins")
	player.teleport(Vector3(8, 0.5, 0), true)
	await _frames(5)
	banner = main.get_node("HUD").get("_banner_label")
	_check(banner.text.contains("Coins: 0 / 0"), "and the level-complete screen says \"Coins: 0 / 0\"")
	_unload()

	# Round walls: only the angle and height matter, not how far out the coin is.
	data = LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 4.4)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.5, "height": 10.0, "color": Color.GRAY})
	data.coins.append(Vector3(0, 1.3, 15))  # Straight out from the wall, 15 units away.
	await _load(data)
	_check(main.get("coins_collected") == 0, "a coin far out from a round wall isn't collected in 3D")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped() and main.get("coins_collected") == 1, "but it is once wrapped onto the wall, lined up with it")
	_unload()

	var save := LevelData.new()
	save.coins.append(Vector3(1, 2, 3))
	var path := "user://zz_mechanics_test.json"
	save.save_file(path)
	var loaded := LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(loaded.coins.size() == 1 and loaded.coins[0].is_equal_approx(Vector3(1, 2, 3)), "coins survive a save and reload")


# --- Double jump ---------------------------------------------------------------------------------

## Jumps from the floor, presses jump again `second_after` frames later, and returns the peak height.
func _jump_peak(second_after: int) -> float:
	var floor_y := player.global_position.y
	Input.action_press("jump")
	await _frames(second_after)
	Input.action_release("jump")
	await physics_frame
	Input.action_press("jump")
	var peak := floor_y
	for i in 120:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
		if i > 5 and player.is_on_floor():
			break
	Input.action_release("jump")
	await _frames(5)
	return peak - floor_y


func _test_double_jump() -> void:
	print("\n== double jump power-up ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(20, 1, 6), "color": Color.GRAY})
	data.has_double_jump = true
	data.double_jump_position = Vector3(5, 1.3, -10)  # Far back in depth: only lines up in 2D.
	await _load(data)
	var single := await _jump_peak(18)
	_check(single < 1.6 and not player.has_double_jump, "without the power-up, a second press in mid-air does nothing (peak %.2f)" % single)
	await _frames(20)
	player.teleport(Vector3(5, 0.5, 0), true)
	await _frames(5)
	_check(not player.has_double_jump, "in 3D, a power-up far away in depth isn't picked up")
	rig.yaw = 0.0
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.has_double_jump, "in 2D it only has to line up on screen")
	var badge: Label = main.get_node("HUD").get("_double_jump_label")
	_check(badge.visible, "the HUD shows the double jump badge")
	await _tap("switch_dimension")
	await _frames(45)
	var double := await _jump_peak(18)
	_check(double > single + 1.0, "with it, a second jump in mid-air goes much higher (peak %.2f vs %.2f)" % [double, single])
	# Only one extra jump per trip through the air.
	var floor_y := player.global_position.y
	Input.action_press("jump")
	await _frames(12)
	for k in 3:
		Input.action_release("jump")
		await physics_frame
		Input.action_press("jump")
		await _frames(8)
	var peak := floor_y
	for i in 120:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
		if i > 5 and player.is_on_floor():
			break
	Input.action_release("jump")
	_check(peak - floor_y < double + 0.3, "mashing jump gives only one extra jump (peak %.2f)" % (peak - floor_y))
	await _frames(10)
	_check(not player.air_jump_used, "landing gives the mid-air jump back")
	player.teleport(Vector3(0, -40, 0), true)
	await _frames(10)
	_check(player.has_double_jump, "falling and respawning keeps the power-up")
	_unload()

	var path := "user://zz_mechanics_test.json"
	data.save_file(path)
	var loaded := LevelData.load_file(path)
	_check(loaded.has_double_jump and loaded.double_jump_position.is_equal_approx(Vector3(5, 1.3, -10)), "the power-up survives a save and reload")
	data.has_double_jump = false
	data.save_file(path)
	loaded = LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(not loaded.has_double_jump, "and a level without one saves without one")


# --- Compass -------------------------------------------------------------------------------------

func _test_compass() -> void:
	print("\n== compass ==")
	_check(is_equal_approx(Compass.heading_of(Basis.IDENTITY), 0.0), "a camera looking along -Z faces north (0)")
	_check(is_equal_approx(Compass.heading_of(Basis.from_euler(Vector3(0, -PI * 0.5, 0))), 90.0), "looking along +X faces east (90)")
	_check(is_equal_approx(Compass.heading_of(Basis.from_euler(Vector3(-0.4, PI, 0))), 180.0), "looking down at the south still reads south (180)")
	_check(is_equal_approx(Compass.heading_of(Basis.from_euler(Vector3(0, PI * 0.5, 0))), 270.0), "looking along -X faces west (270)")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.spawn_yaw = -PI * 0.5  # Start out facing east.
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(10, 1, 10), "color": Color.GRAY})
	await _load(data)
	var compass: Compass = main.get_node("HUD").get("compass")
	await _frames(2)
	_check(compass.visible and absf(compass.heading - 90.0) < 1.0, "in game it follows the camera (heading %.0f)" % compass.heading)
	await _tap("switch_dimension")
	await _frames(45)
	await _tap("rotate_left")
	await _frames(30)
	_check(player.is_flat() and absf(wrapf(compass.heading, -180.0, 180.0)) < 1.0,
		"and in 2D, after rotating the view a quarter turn left (heading %.0f)" % compass.heading)
	_unload()


# --- Camera lock fields ----------------------------------------------------------------------------

func _test_camera_lock() -> void:
	print("\n== camera lock fields ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(6, 0, 0), "size": Vector3(30, 1, 10), "color": Color.GRAY})
	data.camera_locks.append({"position": Vector3(0, 2, 0), "size": Vector3(6, 4, 6)})      # Around the spawn.
	data.camera_locks.append({"position": Vector3(14, 2, -20), "size": Vector3(4, 4, 4)})  # Far back in depth.
	await _load(data)
	var hud := main.get_node("HUD") as Hud
	rig.yaw = 0.0
	await _frames(2)
	_check(main.call("camera_locked") and hud.is_camera_lock_shown(), "standing in a field locks the camera and shows the icon")
	await _tap("switch_dimension")
	await _frames(45)
	_check(not player.is_flat(), "F doesn't flatten inside a field")
	player.teleport(Vector3(6, 0.5, 0), true)
	await _frames(3)
	_check(not main.call("camera_locked") and not hud.is_camera_lock_shown(), "walking out unlocks it and hides the icon")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat(), "and F works again")
	# In 2D, a field far away in depth still locks you once it lines up on screen.
	player.teleport(Vector3(14, 0.5, player.global_position.z), true)
	await _frames(3)
	_check(main.call("camera_locked"), "in 2D a field only has to line up on screen")
	var icon := hud.get("_lock_icon") as CameraLockIcon
	_check(icon.caption.ends_with("2D"), "the icon says it's locked to 2D (%s)" % icon.caption)
	var yaw_before := rig.yaw
	await _tap("rotate_left")
	await _frames(30)
	_check(player.is_flat() and is_equal_approx(rig.yaw, yaw_before), "Q can't rotate the 2D view while locked")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat(), "and F can't leave 2D")
	player.teleport(Vector3(6, 0.5, player.global_position.z), true)
	await _frames(3)
	await _tap("switch_dimension")
	await _frames(45)
	player.teleport(Vector3(14, 0.5, 0), true)
	await _frames(3)
	_check(not player.is_flat() and not main.call("camera_locked"), "in 3D that same spot is nowhere near the field")
	_unload()

	# On a round wall only the angle around the wall and the height count.
	data = LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 4.4)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.5, "height": 10.0, "color": Color.GRAY})
	data.camera_locks.append({"position": Vector3(0, 2, 15), "size": Vector3(4, 4, 4)})  # Straight out, 15 away.
	await _load(data)
	_check(not main.call("camera_locked"), "a field far out from a round wall doesn't lock you in 3D")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped() and main.call("camera_locked"), "but does once you're wrapped onto the wall in line with it")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped(), "so F can't leave the wall")
	_unload()

	var path := "user://zz_mechanics_test.json"
	data.save_file(path)
	var loaded := LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(loaded.camera_locks.size() == 1 and (loaded.camera_locks[0]["size"] as Vector3).is_equal_approx(Vector3(4, 4, 4)),
		"camera lock fields survive a save and reload")


# --- Spikes ---------------------------------------------------------------------------------------

func _spike_level() -> LevelData:
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(4, 0, 0), "size": Vector3(30, 1, 8), "color": Color.GRAY})
	return data


func _test_spikes() -> void:
	print("\n== spikes ==")
	# Floor spikes in the way.
	var data := _spike_level()
	data.spikes.append({"position": Vector3(4, 0.75, 0), "size": Vector3(2, 0.5, 2), "direction": Spikes.UP})
	await _load(data)
	rig.yaw = 0.0
	_check(not main.get("dead"), "standing near spikes is fine")
	Input.action_press("move_right")
	for i in 90:
		await physics_frame
		if main.get("dead"):
			break
	Input.action_release("move_right")
	_check(main.get("dead") and not main.get("squished"), "walking into floor spikes kills you (x %.1f)" % player.global_position.x)
	var banner: Label = main.get_node("HUD").get("_banner_label")
	_check(banner.visible and banner.text.contains("Spikes"), "and says so (%s)" % banner.text.split("\n")[0])
	_check(player.frozen, "the player stops moving")
	_unload()

	# Far back in depth: harmless in 3D, deadly in 2D once they line up.
	data = _spike_level()
	data.spikes.append({"position": Vector3(4, 0.75, -3), "size": Vector3(2, 0.5, 1), "direction": Spikes.UP})
	await _load(data)
	rig.yaw = 0.0
	player.teleport(Vector3(4, 0.5, 2.5), true)
	await _frames(10)
	_check(not main.get("dead"), "in 3D, spikes elsewhere in depth don't hurt")
	await _tap("switch_dimension")
	await _frames(40)
	_check(main.get("dead"), "in 2D, lining up with spikes on screen kills you")
	_unload()

	# Wall spikes pointing west, on the face of a wall.
	data = _spike_level()
	data.platforms.append({"position": Vector3(10, 2.5, 0), "size": Vector3(1, 4, 8), "color": Color.GRAY})
	data.spikes.append({"position": Vector3(9.25, 2.5, 0), "size": Vector3(0.5, 4, 8), "direction": Spikes.WEST})
	await _load(data)
	var wall_spikes := main.get_node("Level/Spikes1") as Spikes
	_check(wall_spikes.base_center().is_equal_approx(Vector3(9.5, 2.5, 0)), "wall spikes are fixed to the wall's face")
	player.teleport(Vector3(7, 0.5, 0), true)
	rig.yaw = 0.0
	Input.action_press("move_right")
	for i in 90:
		await physics_frame
		if main.get("dead"):
			break
	Input.action_release("move_right")
	_check(main.get("dead"), "running into wall spikes kills you")
	_unload()

	# Spikes on a moving platform ride along with it.
	data = _spike_level()
	data.platforms.append({"position": Vector3(-8, 3, 0), "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(0, 0, -8), "move_time": 1.5})
	data.spikes.append({"position": Vector3(-8, 3.75, 0), "size": Vector3(3, 0.5, 3), "direction": Spikes.UP})
	data.spikes.append({"position": Vector3(-8, 2.25, 0), "size": Vector3(3, 0.5, 3), "direction": Spikes.DOWN})
	await _load(data)
	var top := main.get_node_or_null("Level/Platform2/Spikes1") as Spikes
	var bottom := main.get_node_or_null("Level/Platform2/Spikes2") as Spikes
	_check(top != null and bottom != null, "spikes touching a moving platform (top and underside) are attached to it")
	if top != null:
		var start := top.global_position
		await _frames(45)
		var plat := _platform("Platform2")
		_check(top.global_position.distance_to(start) > 2.0 and absf(top.global_position.z - plat.global_position.z) < 0.01,
			"and move with it (moved %.1f)" % top.global_position.distance_to(start))
		player.teleport(start + Vector3(0, 0.1, 0), true)  # Where they were: now empty air.
		await _frames(2)
		_check(not main.get("dead"), "their old spot is safe")
		player.teleport(top.global_position + Vector3(0, -0.1, 0), true)
		await _frames(2)
		_check(main.get("dead"), "and where they are now kills (their collision moved too)")
	_check(main.get_node_or_null("Level/Spikes1") == null, "so they're no longer loose in the level")
	_unload()

	# On a round wall only the angle around it and the height count.
	data = LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 4.4)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.5, "height": 10.0, "color": Color.GRAY})
	var far := Vector3(sin(0.7), 0, cos(0.7)) * 14.0
	data.spikes.append({"position": Vector3(far.x, 0.75, far.z), "size": Vector3(1, 0.5, 1), "direction": Spikes.UP})
	await _load(data)
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_wrapped() and not main.get("dead"), "wrapped onto a round wall, away from the spikes' angle")
	var wall := main.get_node("Level/RoundWall1") as RoundWall
	var spot := wall.global_position + Vector3(sin(0.7), 0, cos(0.7)) * player.wrap_radius
	player.teleport(Vector3(spot.x, 0.6, spot.z), true)
	await _frames(3)
	_check(main.get("dead"), "spikes far out but lined up with the wall kill you once you reach their angle")
	_unload()

	var path := "user://zz_mechanics_test.json"
	data.save_file(path)
	var loaded := LevelData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(loaded.spikes.size() == 1 and loaded.spikes[0]["direction"] == Spikes.UP
		and (loaded.spikes[0]["size"] as Vector3).is_equal_approx(Vector3(1, 0.5, 1)), "spikes survive a save and reload")


# --- One-way platforms -----------------------------------------------------------------------------

## Holds jump until the player has gone up and come back down onto something; returns its height.
func _jump_and_land() -> float:
	Input.action_press("jump")
	await _frames(3)
	for i in 120:
		await physics_frame
		if i > 5 and player.is_on_floor():
			break
	Input.action_release("jump")
	await _frames(5)
	return player.global_position.y


func _test_one_way() -> void:
	print("\n== one-way platforms ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(5, 0.6, 0)  # Right under the one-way platform.
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(4, 0, 0), "size": Vector3(30, 1, 8), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(5, 1.25, 0), "size": Vector3(4, 0.5, 4), "color": Color.GRAY, "surface": Platform.ONE_WAY})
	data.platforms.append({"position": Vector3(5, 1.25, -12), "size": Vector3(4, 0.5, 2), "color": Color.GRAY, "surface": Platform.ONE_WAY})
	await _load(data)
	var one_way := _platform("Platform2")
	_check(one_way.is_one_way() and one_way.is_in_group("one_way"), "a platform with the one-way surface")
	_check(not player.is_on_floor() or player.floor_platform != one_way, "standing under it (overlapping it) is fine")
	var landed := await _jump_and_land()
	_check(player.floor_platform == one_way and absf(landed - 1.5) < 0.05, "jumping up through it from below lands on top (y %.2f)" % landed)
	await _frames(60)
	_check(player.floor_platform == one_way and absf(player.global_position.y - 1.5) < 0.05, "and the top stays solid")
	# Its sides don't block you either.
	player.teleport(Vector3(0, 0.5, 0), true)
	rig.yaw = 0.0
	await _frames(5)
	Input.action_press("move_right")
	await _frames(120)
	Input.action_release("move_right")
	_check(player.global_position.x > 8.0 and player.global_position.y < 0.6, "walking into its side passes through (x %.1f)" % player.global_position.x)
	# 2D: a one-way platform far back in depth works the same once it lines up.
	player.teleport(Vector3(5, 0.5, 2.5), true)
	await _frames(5)
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat(), "flattening while overlapping a one-way platform is allowed")
	landed = await _jump_and_land()
	_check(absf(landed - 1.5) < 0.05 and player.is_on_floor(), "in 2D you jump up through it and land on top too (y %.2f)" % landed)
	await _tap("switch_dimension")
	await _frames(45)
	_check(not player.is_flat() and absf(player.global_position.y - 1.5) < 0.1 and player.floor_platform != null and player.floor_platform.is_one_way(),
		"back in 3D you're on top of a one-way platform")
	_unload()

	# A moving one: riding it never drops you, and it passing down through you never squishes.
	data = LevelData.new()
	data.spawn_position = Vector3(0, 2.1, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(14, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(0, 1.75, 0), "size": Vector3(3, 0.5, 3), "color": Color.GRAY, "surface": Platform.ONE_WAY,
		"move_offset": Vector3(0, 3, 0), "move_time": 1.0})
	await _load(data)
	var lift := _platform("Platform2")
	var gaps: Array[float] = []
	for i in 6:
		await _frames(20)
		gaps.append(absf(player.global_position.y - lift.get_world_aabb().end.y))
	_check(gaps.max() < 0.15 and player.floor_platform == lift, "riding a moving one-way platform up and down keeps you on it")
	player.teleport(Vector3(0, 0.5, 0), true)  # Underneath it now.
	await _frames(130)
	_check(not main.get("dead"), "a one-way platform moving down through you doesn't squish you")
	_unload()

	# On a round wall: jump up through its band and land on it.
	data = LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 4.4)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 6), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(0, 1.25, 14), "size": Vector3(2, 0.5, 2), "color": Color.GRAY, "surface": Platform.ONE_WAY})
	data.round_walls.append({"position": Vector3(0, 4, 0), "radius": 3.5, "height": 10.0, "color": Color.GRAY})
	await _load(data)
	await _tap("switch_dimension")
	await _frames(45)
	landed = await _jump_and_land()
	_check(player.is_wrapped() and absf(landed - 1.5) < 0.05 and player.wrap_floor_source == _platform("Platform2"),
		"wrapped onto a round wall, you jump up through a lined-up one-way platform and land on it (y %.2f)" % landed)
	_unload()


# --- Leaving 2D in mid-air ---------------------------------------------------------------------

## Flatten on a front platform, walk in 2D onto a long one far back in depth, jump, and leave 2D
## at the top of the jump: you come back at the far platform's depth (the one you're over), not
## the depth you flattened at (which would drop you into the void, as in level 10).
func _test_unflatten_midair() -> void:
	print("\n== leaving 2D in mid-air lines you up with what you're over ==")
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(50, 50, 50)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(6, 1, 6), "color": Color.GREEN})
	data.platforms.append({"position": Vector3(10, 0, -16), "size": Vector3(18, 1, 2), "color": Color.BLUE})
	await _load(data)
	var back := _platform("Platform2")
	await _tap("switch_dimension")
	await _frames(45)
	_check(player.is_flat(), "flattened on the front platform")
	for dir_x in [12.0, 2.0]:
		var action := "move_right" if player.global_position.x < dir_x else "move_left"
		Input.action_press(action)
		while (player.global_position.x < dir_x) == (action == "move_right"):
			await physics_frame
		Input.action_release(action)
		await _frames(30)
		_check(player.is_flat() and player.is_on_floor(), "walked in 2D to x=%.0f" % dir_x)
		Input.action_press("jump")
		await _frames(14)
		_check(not player.is_on_floor(), "in mid-air")
		await _tap("switch_dimension")
		Input.action_release("jump")
		await _frames(60)
		_check(not player.is_flat() and absf(player.global_position.z - back.global_position.z) < 1.0,
			"back in 3D at the far platform's depth (z %.1f)" % player.global_position.z)
		_check(player.is_on_floor() and player.floor_platform == back, "and landed on it")
		if dir_x == 12.0:
			# Back to 2D for the next case: over both platforms, the one you jumped from wins.
			await _tap("switch_dimension")
			await _frames(45)
	_unload()


# --- Helpers -----------------------------------------------------------------------------------

func _load(data: LevelData) -> void:
	# The previous level shares the physics world until it is actually freed; wait for that so
	# its platforms can't touch the new player.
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
