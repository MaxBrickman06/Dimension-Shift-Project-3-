extends SceneTree
## Headless test: plays through every built-in level with simulated input.
## Run: godot --headless -s res://tests/levels_test.gd
## Round walls are played in the flat view (the default); add "-- --curved" for the curved one.

var main: Node
var player: Player
var rig: CameraRig
var failures: int = 0
## With "-- --record-coins": records each route and prints suggested coin spots along it.
var _record: bool = false
var _path: PackedVector3Array = []


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	_record = OS.get_cmdline_user_args().has("--record-coins")
	physics_frame.connect(func() -> void:
		if _record and player != null and is_instance_valid(player):
			_path.append(player.center()))
	await process_frame
	# "-- --curved" plays round walls in the curved view (Settings > Flat round walls off).
	# Set after the first frame, once Settings has loaded the saved settings.
	root.get_node("Settings").set("flat_round_walls", not OS.get_cmdline_user_args().has("--curved"))
	# "-- --only=15" (or "--only=15,16") plays just those levels.
	var only: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			for part in arg.trim_prefix("--only=").split(","):
				only.append(int(part))
	for n in range(1, 31):
		if not only.is_empty() and not only.has(n):
			continue
		var file := "level_%02d.json" % n
		print("\n== %s ==" % file)
		await _load(file)
		_path.clear()
		await call("_route_" + file.get_basename())
		_check(main.get("_won") == true, "reached the goal (pos %s)" % _fmt(player.global_position))
		_check(not main.get("squished"), "never got squished")
		if _record:
			_print_coin_spots(file)
		else:
			var total: int = main.get("coins_total")
			_check(total > 0, "the level has coins (%d)" % total)
			_check(main.get("coins_collected") == total, "collected every coin along the way (%s)" % main.call("coin_summary"))
		main.queue_free()
		await process_frame
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


# --- Routes ------------------------------------------------------------------------------------

func _route_level_01() -> void:  # Starting Line: plain 3D jumping.
	await _hop_to(Vector2(0, -7), "Platform2")
	await _hop_to(Vector2(0, -12), "Platform3")
	await _hop_to(Vector2(5, -12), "Platform4")
	await _hop_to(Vector2(10, -12), "")


func _route_level_02() -> void:  # Paper Thin: one gap that only closes in 2D.
	await _flatten(0)
	await _run_2d(1, "", 300)


func _route_level_03() -> void:  # Hidden Staircase.
	await _flatten(0)
	await _run_2d(1, "", 900)


func _route_level_04() -> void:  # Brick by Brick.
	await _flatten(0)
	await _run_2d(1, "Platform2", 300)
	await _push(1, 60)
	_check(player.global_position.x < 7.5, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(9.6, -8.6))
	await _flatten(0)
	await _run_2d(1, "", 300)


func _route_level_05() -> void:  # Columns (walls + distant pillars as ledges).
	await _flatten(0)
	await _run_2d(1, "Platform2", 300)
	await _push(1, 60)
	_check(player.global_position.x < 7.5, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(9.6, -8.6))
	await _flatten(0)
	await _run_2d(1, "Platform6", 400)
	await _push(1, 90)
	_check(player.global_position.x < 25.5, "the second wall blocks too (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(28.5, -8.6))
	await _flatten(0)
	await _run_2d(1, "", 300)


func _route_level_06() -> void:  # Point of View: flatten facing west, then facing north.
	await _flatten(1)
	await _run_2d(1, "Platform2", 300)
	await _unflatten()
	await _flatten(0)
	await _run_2d(1, "", 300)


func _route_level_07() -> void:  # Quarter Turn.
	await _flatten(0)
	await _run_2d(1, "Platform2", 300)
	await _rotate(1)
	await _run_2d(1, "Platform3", 300)
	await _rotate(-1)
	await _run_2d(-1, "Platform4", 300)
	await _rotate(1)
	await _run_2d(-1, "Platform5", 300)
	await _rotate(-1)
	await _run_2d(1, "", 300)


func _route_level_08() -> void:  # Slip Through: rotate to slip past a wall.
	await _flatten(0)
	await _run_2d(1, "Platform2", 300)
	await _push(1, 60)
	_check(player.global_position.x < 8.0, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _rotate(1)
	await _run_2d(1, "Platform4", 300)
	await _rotate(-1)
	_check(player.global_position.x > 9.0, "rotating put us past the wall (x=%.2f)" % player.global_position.x)
	await _run_2d(1, "", 300)


func _route_level_09() -> void:  # Mid-Air Fold: flatten in mid-air.
	await _tap("switch_dimension")
	await _frames(20)
	_check(not player.is_flat(), "flattening on the ground is refused")
	await _jump_flatten(0)
	await _run_2d(1, "", 400)


func _route_level_10() -> void:  # Crossroads: everything.
	await _tap("switch_dimension")
	await _frames(20)
	_check(not player.is_flat(), "flattening on the ground is refused")
	await _jump_flatten(0)
	await _run_2d(1, "Platform3", 500)
	await _push(1, 60)
	_check(player.global_position.x < 18.5, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(18.0, 14.8))
	await _walk_to(Vector2(20.4, 14.8))
	await _flatten(0)
	await _run_2d(1, "Platform5", 300)
	await _rotate(-1)
	await _run_2d(1, "", 400)


func _route_level_11() -> void:  # Lighthouse: wrap onto a tower and climb blocks lined up with it.
	await _walk_to(Vector2(0.0, 4.4))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "F next to the round wall wraps onto it (%s)" % _fmt(player.global_position))
	await _run_wrap("Platform2", 300)
	await _run_wrap("Platform3", 300)
	await _run_wrap("Platform4", 300)
	await _run_wrap("", 300)


func _route_level_12() -> void:  # Ferry: ride a shuttle across a gap, then a lift up.
	var shuttle := _platform("Platform2")
	var lift := _platform("Platform4")
	await _wait_for(func() -> bool: return shuttle.global_position.x < 4.8, "the shuttle comes to the start")
	await _walk_onto(shuttle)
	await _wait_for(func() -> bool: return shuttle.global_position.x > 12.2, "the shuttle reaches the far side")
	_check(player.floor_platform == shuttle, "rode the shuttle across (%s)" % _fmt(player.global_position))
	await _walk_to(Vector2(16.5, 0.0))
	await _wait_for(func() -> bool: return lift.global_position.y < 0.2, "the lift comes down")
	await _walk_onto(lift)
	await _wait_for(func() -> bool: return lift.global_position.y > 3.8, "the lift reaches the top")
	_check(player.floor_platform == lift and player.global_position.y > 4.0, "rode the lift up (%s)" % _fmt(player.global_position))
	await _hop_to(Vector2(24.5, 0.0), "")


func _route_level_13() -> void:  # Frostbite: brake early on an ice bridge, then turn and jump.
	# No 2D shortcut: the pillar blocks running straight to the goal facing north...
	await _flatten(0)
	await _push(1, 150)
	_check(player.global_position.x < 4.2 and not main.get("_won"), "facing north in 2D, the pillar blocks the way (x %.2f)" % player.global_position.x)
	await _walk_2d_to(0.0)
	await _unflatten()
	_check(absf(player.global_position.z - 1.5) < 0.1, "leaving 2D keeps you on the start platform, at the depth you never left (z %.2f)" % player.global_position.z)
	await _walk_to(Vector2(0.0, 0.0))
	# ...and facing east or west (looking along x, the bridge runs across the screen).
	await _flatten(1)  # Screen-right is now north (-z), along the bridge.
	await _push(1, 150)
	_check(player.is_on_floor() and player.global_position.z > -4.8 and player.global_position.z < -4.0 and not main.get("_won"),
		"facing east in 2D, the pillar blocks the bridge (z %.2f)" % player.global_position.z)
	await _unflatten()
	await _walk_to(Vector2(0.0, 1.5))
	await _frames(20)
	await _slide_to(Vector2(0.0, -14.0))
	_check(player.floor_platform != null and player.floor_platform.surface == Platform.ICE, "stopped at the corner without sliding off")
	await _hop_to(Vector2(12.0, -14.0), "")


func _route_level_14() -> void:  # Sticky Situation: skip the honey by flattening onto distant blocks.
	await _flatten(0)
	await _run_2d(1, "Platform4", 200, true)
	await _run_2d(1, "", 500, true)



func _route_level_15() -> void:  # Briar Patch: 2D over spikes on distant stones, one-way planks up.
	await _flatten(0)
	await _run_2d(1, "Platform5", 600)
	# The goal block is a wall far too high to jump from here...
	var rise := _platform("Platform9").get_world_aabb().end.y - _platform("Platform5").get_world_aabb().end.y
	_check(rise > 2.5, "the goal block is too high to jump onto from the ground (%.1f up)" % rise)
	# ...so climb the stack of one-way planks above, jumping up through each from below.
	await _walk_2d_to(20.0)
	for target in ["Platform6", "Platform7", "Platform8"]:
		var plank := _platform(target)
		_check(player.global_position.y < plank.get_world_aabb().position.y, "standing under %s" % target)
		Input.action_press("jump")
		await _frames(40)
		Input.action_release("jump")
		await _wait_for(func() -> bool: return player.is_on_floor(), "landing")
		await _frames(10)
		_check(_floor_name() == target, "jumped up through %s from below and landed on it (floor %s, %s)" % [target, _floor_name(), _fmt(player.global_position)])
	await _run_2d(1, "", 200)



func _route_level_16() -> void:  # Red Tape: flatten before the lock, ride a distant shuttle, walk round a wall.
	var shuttle := _platform("Platform3")
	await _walk_to(Vector2(4.5, 1.5))
	await _tap("switch_dimension")
	await _settle()
	_check(not player.is_flat() and main.call("camera_locked"), "inside the red box F does nothing")
	await _walk_to(Vector2(0.0, 1.5))
	await _flatten(0)
	await _run_2d(1, "Platform2", 200)
	await _wait_for(func() -> bool: return shuttle.global_position.x < 10.7, "the shuttle comes to the bridge")
	await _walk_2d_onto(shuttle)
	await _wait_for(func() -> bool: return shuttle.global_position.x > 15.3, "the shuttle reaches the far side")
	_check(player.floor_platform == shuttle, "rode the shuttle across in 2D (%s)" % _fmt(player.global_position))
	await _run_2d(1, "Platform4", 100)
	await _push(1, 60)
	_check(player.global_position.x < 22.0, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _hop_to(Vector2(28.0, 0.0), "")



func _route_level_17() -> void:  # Updraft: grab the double jump in 2D, then double jump off honey.
	_check(not player.has_double_jump, "no double jump at the start")
	await _flatten(0)
	await _run_2d(1, "Platform3", 600, true, true)
	_check(player.has_double_jump, "picked up the double jump in 2D")
	await _run_2d(1, "", 300, true, true)



func _route_level_18() -> void:  # Icicle Spire: a spiral of ice and stone ledges around a round wall.
	await _walk_to(Vector2(0.0, 4.4))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	for ledge in ["Platform2", "Platform3", "Platform4", "Platform5", "Platform6"]:
		await _run_wrap(ledge, 300)
	await _run_wrap("", 300)



func _route_level_19() -> void:  # Elevator Pitch: ride a lift up through a one-way plank, step off, then 2D.
	var lift := _platform("Platform2")
	await _wait_for(func() -> bool: return lift.global_position.y < 0.2, "the lift comes down")
	await _walk_onto(lift)
	await _wait_for(func() -> bool: return lift.global_position.y > 3.6, "the lift carries us up through the plank")
	_check(player.floor_platform == lift and not main.get("squished"), "passed up through the one-way plank (%s)" % _fmt(player.global_position))
	await _walk_to(Vector2(8.0, 0.0))
	_check(_floor_name() == "Platform3" and not main.get("dead"), "stepped off onto the plank before the spikes (%s)" % _fmt(player.global_position))
	await _flatten(0)
	await _run_2d(1, "", 500)



func _route_level_20() -> void:  # Black Ice: slide to a stop on ice between two locks, then turn.
	await _flatten(0)
	await _run_2d(1, "Platform2", 200)
	# Ice is very slippery: get onto it slowly, or you slide straight through the gap.
	await _walk_2d_to(3.6)
	Input.action_press("jump")
	Input.action_press("move_right", 0.45)
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform3", "hopped gently onto the ice")
	Input.action_release("move_right")
	Input.action_release("jump")
	await _tap("rotate_left")
	await _frames(35)
	_check(player.flat_axis == Vector3.AXIS_Z, "can't turn at the start of the ice (locked)")
	await _slide_2d_to(10.5)
	_check(not main.call("camera_locked"), "stopped in the gap between the locks (x=%.2f)" % player.global_position.x)
	await _rotate(1)
	await _run_2d(1, "", 400)



func _route_level_21() -> void:  # Beehive: double jumps up a tower of honey ledges and a one-way plank.
	_check_climb("Platform1", "Platform2")
	_check_climb("Platform2", "Platform3")
	_check_climb("Platform3", "Platform4")
	_check_climb("Platform4", "Platform5")
	_check_climb("Platform5", "Platform6")
	await _walk_to(Vector2(0.0, 4.4))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	for ledge in ["Platform2", "Platform3", "Platform4", "Platform5"]:
		await _run_wrap(ledge, 400, true)
	_check(player.has_double_jump, "picked up the double jump on the wall")
	await _run_wrap("", 400, true)



func _route_level_22() -> void:  # Merry-Go-Round: ride a shuttle round a round wall, then a lift up it.
	var shuttle := _platform("Platform3")
	var lift := _platform("Platform5")
	await _walk_to(Vector2(0.0, 3.9))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	await _run_wrap("Platform2", 300)
	var ledge := _platform("Platform2")
	await _wrap_step_onto(ledge)  # Wait in the middle, clear of the shuttle.
	# The shuttle comes closest at the start of its trip; there's a small gap on screen, so hop it.
	var start: Vector3 = shuttle.get("_start_position")
	await _wait_for(func() -> bool: return shuttle.position.distance_to(start) > 0.3, "the shuttle leaves")
	await _wait_for(func() -> bool: return shuttle.position.distance_to(start) < 0.05, "the shuttle swings back by")
	await _run_wrap("Platform3", 120)
	await _wrap_step_onto(shuttle)
	var rest := _platform("Platform4")
	var far_end: Vector3 = shuttle.get("_start_position") + shuttle.move_offset
	await _wait_for(func() -> bool: return shuttle.position.distance_to(far_end) < 0.05, "the shuttle reaches the far ledge")
	_check(player.wrap_floor_source == shuttle, "rode the shuttle round the wall (%s)" % _fmt(player.global_position))
	await _wrap_step_onto(rest)
	await _wait_for(func() -> bool: return lift.global_position.y < 1.2, "the lift comes down")
	await _wrap_step_onto(lift)
	await _wait_for(func() -> bool: return lift.global_position.y > 4.9, "the lift reaches the top")
	await _run_wrap("Platform6", 200)
	await _run_wrap("", 300)


func _route_level_23() -> void:  # Crusher Alley: in a locked 2D corridor, time runs under spiked crushers, then double jump a pit.
	var crusher_1 := _platform("Platform3")
	var crusher_2 := _platform("Platform4")
	await _flatten(0)
	await _walk_2d_to(5.6)
	_check(player.has_double_jump and main.call("camera_locked"), "picked up the double jump; the camera is locked")
	await _wait_for(func() -> bool: return crusher_1.global_position.y > 5.6, "crusher 1 goes up")
	await _walk_2d_to(10.5)
	await _wait_for(func() -> bool: return crusher_2.global_position.y > 5.6, "crusher 2 goes up")
	_check(not main.get("dead"), "made it past crusher 1")
	await _run_2d(1, "", 300, true, true)



func _route_level_24() -> void:  # Summit: ice, a tower climb with double jumps, then a long 2D run.
	_check_climb("Platform3", "Platform4", false)
	_check_climb("Platform4", "Platform5", false)
	_check_climb("Platform5", "Platform6", false)
	await _slide_to(Vector2(0.0, -14.0))
	await _hop_to(Vector2(5.0, -14.0), "Platform3")
	await _walk_to(Vector2(7.7, -14.0))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	await _run_wrap("Platform4", 400, true)
	_check(player.has_double_jump, "picked up the double jump on the tower")
	await _run_wrap("Platform5", 400, true)
	await _run_wrap("Platform6", 400, true)
	await _run_wrap("^top", 300, true)
	_check(not player.is_wrapped() and player.floor_round_wall != null, "jumped over the top onto the tower (%s)" % _fmt(player.global_position))
	await _flatten(0)
	await _walk_2d_to(12.9)
	await _double_jump_2d(1, "Platform7")
	var shuttle := _platform("Platform8")
	await _wait_for(func() -> bool: return shuttle.global_position.x < 21.2, "the shuttle comes back")
	await _walk_2d_onto(shuttle)
	await _wait_for(func() -> bool: return shuttle.global_position.x > 26.8, "the shuttle reaches the far side")
	_check(main.call("camera_locked"), "the camera is locked on the shuttle")
	await _run_2d(1, "", 400)


func _route_level_25() -> void:  # Ceiling Walk: jump into an up field, walk the ceiling over spikes, drop off the end.
	await _walk_to(Vector2(0.0, -3.0))
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.UP), "the jump reaches the field")
	Input.action_release("jump")
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform2", "fell up onto the ceiling")
	await _frames(30)  # The camera turns over.
	await _move_until(Vector3.FORWARD, func() -> bool: return player.global_position.z < -10.3, "walked along the ceiling to the spikes")
	Input.action_press("jump")
	await _move_until(Vector3.FORWARD, func() -> bool: return player.global_position.z < -13.6, "jumped the spikes on the ceiling")
	Input.action_release("jump")
	await _move_until(Vector3.FORWARD, func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.DOWN), "walked out of the field")
	_release_moves()
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform3", "dropped onto the landing")
	await _frames(30)
	await _hop_to(Vector2(0.0, -32.0), "")


func _route_level_26() -> void:  # Wall Run: walk up a wall, step off its side, then a 2D fling east.
	await _walk_to(Vector2(0.0, 0.3))
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.FORWARD), "jumped into the wall's field")
	Input.action_release("jump")
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform2", "fell onto the wall")
	await _frames(30)
	await _move_until(Vector3.UP, func() -> bool: return player.global_position.y > 16.0, "walked up the wall")
	await _move_until(Vector3.RIGHT, func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.DOWN), "stepped off the wall's side")
	_release_moves()
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform3", "landed on the ledge beside the wall")
	await _frames(40)
	await _walk_to(Vector2(8.6, 0.0))
	await _flatten(0)
	Input.action_press("move_right")
	await _wait_for(func() -> bool: return player.global_position.x > 9.2, "ran to the ledge's edge")
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.RIGHT), "jumped into the east field")
	_release_moves()
	await _frames(10)
	Input.action_release("jump")
	await _wait_for(func() -> bool: return main.get("_won") or (player.is_on_floor() and _floor_name() == "Platform4"),
		"fell east across the pit onto the landing")
	await _run_2d(1, "", 200)


func _route_level_27() -> void:  # Overhead: 2D turns top-down inside a field pulling into the screen.
	await _flatten(0)
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.is_top_down(), "jumped up into the field: top-down")
	Input.action_release("jump")
	for point: Vector2 in [Vector2(6.0, 3.5), Vector2(6.0, 7.8), Vector2(-6.8, 7.8), Vector2(-6.8, 11.0),
			Vector2(6.2, 11.0), Vector2(6.2, 16.0)]:
		await _top_down_to(point)
	_check(player.is_top_down(), "still top-down at the top of the maze")
	await _move_until(Vector3.RIGHT, func() -> bool: return not player.is_top_down(), "walked out of the field's right side")
	_release_moves()
	await _run_2d(1, "", 200)


func _route_level_28() -> void:  # Fault Lines: every mechanic, in a line from the start to the sky.
	_check_climb("Platform10", "Platform11", false)
	_check_climb("Platform11", "Platform12")
	_check_climb("Platform12", "Platform13", false)
	_check_climb("Platform8", "Platform9")
	# Ice, then a mid-air flatten onto a bar far behind.
	await _slide_to(Vector2(0.0, -14.0))
	await _hop_to(Vector2(5.0, -14.0), "Platform3")
	await _walk_to(Vector2(7.4, -14.0))
	await _tap("switch_dimension")
	await _frames(20)
	_check(not player.is_flat(), "flattening on the ledge is refused (the bar would be inside you)")
	await _jump_flatten(0)
	# A wall: blocked in 2D, round it in 3D.
	await _run_2d(1, "Platform5", 300)
	await _push(1, 60)
	_check(player.global_position.x < 25.5, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(24.5, -6.5))
	await _walk_to(Vector2(29.5, -6.5))
	await _flatten(0)
	# A shuttle far back, under a camera lock.
	var shuttle := _platform("Platform7")
	await _wait_for(func() -> bool: return shuttle.global_position.x < 31.7, "the shuttle comes back")
	await _walk_2d_onto(shuttle)
	await _wait_for(func() -> bool: return shuttle.global_position.x > 42.3, "the shuttle reaches the far side")
	_check(main.call("camera_locked"), "the camera is locked on the shuttle")
	# Honey with the double jump far behind it, up a step, over spikes.
	await _run_2d(1, "Platform9", 900, true, true)
	_check(player.has_double_jump, "picked up the double jump in 2D")
	await _run_2d(1, "Platform10", 300)
	# The tower: metal, a one-way plank, metal, over the top.
	await _unflatten()
	await _walk_to(Vector2(71.3, -6.0))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	await _run_wrap("Platform11", 400, true)
	await _run_wrap("Platform12", 400, true)
	await _run_wrap("Platform13", 400, true)
	await _run_wrap("^top", 300, true)
	_check(not player.is_wrapped() and player.floor_round_wall != null, "jumped over the top onto the tower (%s)" % _fmt(player.global_position))
	# Turn the view to reach the block that only lines up from the side.
	await _flatten(0)
	await _run_2d(1, "Platform14", 300)
	await _rotate(1)
	await _run_2d(1, "Platform15", 300)
	await _unflatten()
	# Up into the field, along the ceiling over its spikes, out of its end onto the landing.
	await _walk_to(Vector2(95.0, -32.0))
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.UP), "the jump reaches the field")
	Input.action_release("jump")
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform16", "fell up onto the ceiling")
	await _frames(30)
	await _move_until(Vector3.FORWARD, func() -> bool: return player.global_position.z < -39.3, "walked along the ceiling to the spikes")
	Input.action_press("jump")
	await _move_until(Vector3.FORWARD, func() -> bool: return player.global_position.z < -42.6, "jumped the spikes on the ceiling")
	Input.action_release("jump")
	await _move_until(Vector3.FORWARD, func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.DOWN), "walked out of the field")
	_release_moves()
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform17", "dropped onto the landing")
	await _frames(30)
	await _hop_to(Vector2(95.0, -61.0), "")


func _route_level_29() -> void:  # Kaleidoscope: every mechanic, turning every which way.
	_check_climb("Platform10", "Platform11", false)
	_check_climb("Platform11", "Platform12")
	_check_climb("Platform12", "Platform13")
	# Up the wall in its field, off its side, then a 2D fling east across the spiked pit.
	await _walk_to(Vector2(0.0, 0.3))
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.FORWARD), "jumped into the wall's field")
	Input.action_release("jump")
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform2", "fell onto the wall")
	await _frames(30)
	await _move_until(Vector3.UP, func() -> bool: return player.global_position.y > 16.0, "walked up the wall")
	await _move_until(Vector3.RIGHT, func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.DOWN), "stepped off the wall's side")
	_release_moves()
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform3", "landed on the ledge beside the wall")
	await _frames(40)
	await _walk_to(Vector2(8.6, 0.0))
	await _flatten(0)
	Input.action_press("move_right")
	await _wait_for(func() -> bool: return player.global_position.x > 9.2, "ran to the ledge's edge")
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.gravity_dir.is_equal_approx(Vector3.RIGHT), "jumped into the east field")
	_release_moves()
	await _frames(10)
	Input.action_release("jump")
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform4", "fell east across the pit onto the landing")
	# The backstop: a wall in 2D, walked round in 3D.
	await _push(1, 60)
	_check(player.global_position.x < 27.0, "the backstop blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(25.5, 24.0))
	await _walk_to(Vector2(29.5, 25.0))
	# The ice runway between camera locks: stop in the gap, turn the view.
	await _flatten(0)
	await _run_2d(1, "Platform7", 200)
	await _walk_2d_to(34.6)
	Input.action_press("jump")
	Input.action_press("move_right", 0.45)
	await _wait_for(func() -> bool: return player.is_on_floor() and _floor_name() == "Platform8", "hopped gently onto the ice")
	Input.action_release("move_right")
	Input.action_release("jump")
	await _tap("rotate_left")
	await _frames(35)
	_check(player.flat_axis == Vector3.AXIS_Z, "can't turn at the start of the ice (locked)")
	await _slide_2d_to(41.5)
	_check(not main.call("camera_locked"), "stopped in the gap between the locks (x=%.2f)" % player.global_position.x)
	await _rotate(1)
	await _run_2d(1, "Platform10", 400)
	# The tower: the double jump on the wall, honey, a one-way plank, metal, over the top.
	await _unflatten()
	await _walk_to(Vector2(61.0, 7.0))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	await _run_wrap("Platform11", 400, true)
	_check(player.has_double_jump, "picked up the double jump on the tower")
	await _run_wrap("Platform12", 400, true)
	await _run_wrap("Platform13", 400, true)
	await _run_wrap("^top", 300, true)
	_check(not player.is_wrapped() and player.floor_round_wall != null, "jumped over the top onto the tower (%s)" % _fmt(player.global_position))
	# A bar far off lines up with the tower top: flatten in mid-air onto it.
	rig.yaw = 0.0
	await _frames(10)
	await _tap("switch_dimension")
	await _frames(20)
	_check(not player.is_flat(), "flattening on the tower top is refused (the bar would be inside you)")
	await _jump_flatten(0)
	# The lift up through the one-way plank, off before the spikes.
	var lift := _platform("Platform15")
	await _run_2d(1, "Platform14", 100)
	await _walk_2d_to(74.4)
	await _wait_for(func() -> bool: return lift.global_position.y < 23.3, "the lift comes down")
	await _walk_2d_onto(lift)
	await _wait_for(func() -> bool: return lift.global_position.y > 26.7, "the lift carries us up through the plank")
	_check(player.floor_platform == lift and not main.get("squished"), "passed up through the one-way plank (%s)" % _fmt(player.global_position))
	await _walk_2d_to(80.0)
	_check(_floor_name() == "Platform16" and not main.get("dead"), "stepped off onto the plank before the spikes (%s)" % _fmt(player.global_position))
	await _run_2d(1, "", 500)


func _route_level_30() -> void:  # Dimension Shift: the finale, every mechanic.
	_check_climb("Platform2", "Platform3", false)
	_check_climb("Platform3", "Platform4")
	_check_climb("Platform4", "Platform5")
	_check_climb("Platform5", "Platform6")
	# The tower: the double jump on the wall, ice, honey, metal, over the top.
	await _walk_to(Vector2(0.0, 3.6))
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_wrapped(), "wrapped onto the tower (%s)" % _fmt(player.global_position))
	await _run_wrap("Platform2", 400, true)
	_check(player.has_double_jump, "picked up the double jump on the tower")
	for target in ["Platform3", "Platform4", "Platform5", "Platform6"]:
		await _run_wrap(target, 400, true)
	await _run_wrap("^top", 300, true)
	_check(not player.is_wrapped() and player.floor_round_wall != null, "jumped over the top onto the tower (%s)" % _fmt(player.global_position))
	# Jump up into the field far back: top-down 2D. Weave up the maze and walk out of its side.
	await _flatten(0)
	Input.action_press("jump")
	await _wait_for(func() -> bool: return player.is_top_down(), "jumped up into the field: top-down")
	Input.action_release("jump")
	for point: Vector2 in [Vector2(6.0, 11.0), Vector2(6.0, 15.3), Vector2(-6.8, 15.3), Vector2(-6.8, 18.5),
			Vector2(6.2, 18.5), Vector2(6.2, 23.5)]:
		await _top_down_to(point)
	_check(player.is_top_down(), "still top-down at the top of the maze")
	await _move_until(Vector3.RIGHT, func() -> bool: return not player.is_top_down(), "walked out of the field's right side")
	_release_moves()
	await _run_2d(1, "Platform13", 200)
	# Into the camera lock: a shuttle far back, then a wall to walk round in 3D.
	var shuttle := _platform("Platform16")
	await _run_2d(1, "Platform15", 300)
	await _wait_for(func() -> bool: return shuttle.global_position.x < 29.7, "the shuttle comes to the edge")
	await _walk_2d_onto(shuttle)
	_check(main.call("camera_locked"), "the camera is locked on the shuttle")
	await _wait_for(func() -> bool: return shuttle.global_position.x > 34.3, "the shuttle reaches the far side")
	await _run_2d(1, "Platform17", 100)
	await _push(1, 60)
	_check(player.global_position.x < 41.0, "the wall blocks the way in 2D (x=%.2f)" % player.global_position.x)
	await _unflatten()
	await _walk_to(Vector2(40.5, -22.6))
	await _walk_to(Vector2(43.5, -22.6))
	await _hop_to(Vector2(47.0, -24.0), "Platform19")
	# A bar far behind lines up with you: flatten in mid-air onto it.
	await _tap("switch_dimension")
	await _frames(20)
	_check(not player.is_flat(), "flattening here is refused (the bar would be inside you)")
	await _jump_flatten(0)
	# Up the stack of one-way planks.
	await _walk_2d_to(58.0)
	for target in ["Platform21", "Platform22", "Platform23"]:
		var plank := _platform(target)
		_check(player.global_position.y < plank.get_world_aabb().position.y, "standing under %s" % target)
		Input.action_press("jump")
		await _frames(40)
		Input.action_release("jump")
		await _wait_for(func() -> bool: return player.is_on_floor(), "landing")
		await _frames(10)
		_check(_floor_name() == target, "jumped up through %s from below and landed on it (floor %s, %s)" % [target, _floor_name(), _fmt(player.global_position)])
	# Turn the view: the next block only lines up from the side. Then turn back for the goal.
	await _rotate(1)
	await _run_2d(1, "Platform24", 300)
	await _rotate(-1)
	await _run_2d(1, "", 300)


## Holds the controls that move the player along world direction `dir` (under whatever gravity
## and view there is) until `done` is true.
func _move_until(dir: Vector3, done: Callable, what: String, max_frames: int = 600) -> void:
	var ok := false
	for i in max_frames:
		if done.call():
			ok = true
			break
		_steer(dir)
		await physics_frame
	_check(ok, "%s (%s)" % [what, _fmt(player.global_position)])


## Presses the move keys that push the player along world direction `dir`.
func _steer(dir: Vector3) -> void:
	var right: Vector3
	var forward: Vector3
	if player.is_top_down():
		right = player.call("_screen_dir", player.view_basis.x)
		forward = player.call("_screen_dir", player.view_basis.y)
	elif player.is_flat():
		right = player.call("_screen_dir", player.view_basis.x)
		forward = Vector3.ZERO
	else:
		right = player.call("_ground_right")
		forward = player.up().cross(right)
	_set_axis("move_right", "move_left", dir.dot(right))
	_set_axis("move_back", "move_forward", -dir.dot(forward))


## Top-down: walks straight to a point on screen (x across, y up).
func _top_down_to(point: Vector2) -> void:
	var side := Vector3.AXIS_X if player.flat_axis == Vector3.AXIS_Z else Vector3.AXIS_Z
	var reached := false
	for i in 600:
		var c := player.center()
		var d := Vector3.ZERO
		d[side] = point.x - c[side]
		d.y = point.y - c.y
		if d.length() < 0.3:
			reached = true
			break
		_steer(d.normalized())
		await physics_frame
	_release_moves()
	await _frames(10)
	_check(reached and player.is_top_down(), "top-down to %s (center %s)" % [point, _fmt(player.center())])


func _release_moves() -> void:
	for a in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(a)


## Prints coin spots spread evenly along the recorded route (three, at a quarter, half and three
## quarters of the distance travelled; five for the last three levels, which have five coins), at
## the middle of the player's body.
func _print_coin_spots(file: String) -> void:
	var count := 5 if int(file.get_basename().trim_prefix("level_")) >= 28 else 3
	var lengths: PackedFloat32Array = [0.0]
	for i in range(1, _path.size()):
		var step := _path[i].distance_to(_path[i - 1])
		lengths.append(lengths[i - 1] + (step if step < 0.5 else 0.0))  # Skip teleports (leaving 2D).
	var spots: Array = []
	for k in count:
		var target: float = lengths[lengths.size() - 1] * (k + 1.0) / (count + 1.0)
		var i := 0
		while lengths[i] < target:
			i += 1
		var p := _path[i]
		spots.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)])
	print("COINS %s %s" % [file, JSON.stringify(spots)])


# --- Helpers -----------------------------------------------------------------------------------

## Walks in 3D toward an (x, z) point, jumping at platform edges, until standing on `target`
## (or until the level is won when `target` is empty).
func _hop_to(point: Vector2, target: String) -> void:
	rig.yaw = 0.0
	var reached := false
	for i in 600:
		await physics_frame
		if main.get("_won") or (target != "" and player.is_on_floor() and _floor_name() == target):
			reached = true
			break
		var d := point - Vector2(player.global_position.x, player.global_position.z)
		var dir := d.normalized()
		_set_axis("move_right", "move_left", dir.x)
		_set_axis("move_back", "move_forward", dir.y)
		var plat := player.floor_platform
		if plat != null and player.is_on_floor():
			var dir3 := Vector3(dir.x, 0, dir.y)
			var box := plat.get_world_aabb()
			var exit := INF  # Distance along dir3 to the edge of the platform.
			for axis in [0, 2]:
				if absf(dir3[axis]) > 0.01:
					var edge: float = box.end[axis] if dir3[axis] > 0 else box.position[axis]
					exit = minf(exit, (edge - player.global_position[axis]) / dir3[axis])
			if exit < 0.45:
				Input.action_press("jump")
		else:
			Input.action_release("jump")
	for a in ["move_right", "move_left", "move_back", "move_forward", "jump"]:
		Input.action_release(a)
	await _frames(15)
	_check(reached, "hopped to %s (floor %s, %s)" % [target if target != "" else "the goal", _floor_name(), _fmt(player.global_position)])


## Jumps straight up and flattens near the top of the jump.
func _jump_flatten(turns: int) -> void:
	rig.yaw = turns * PI * 0.5
	Input.action_press("jump")
	await _frames(18)
	await _tap("switch_dimension")
	await _settle()
	Input.action_release("jump")
	await _frames(30)
	_check(player.is_flat() and player.is_on_floor(), "flattened in mid-air and landed (%s, floor %s)" % [_fmt(player.global_position), _floor_name()])

func _load(file: String) -> void:
	# The previous level shares the physics world until it is actually freed; wait for that so
	# its platforms can't touch the new player.
	while main != null and is_instance_valid(main):
		await process_frame
	var state := root.get_node("GameState")
	state.current_file = file
	state.play_data = LevelData.load_file(LevelData.path_for(file))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	player = main.get_node("Player")
	rig = main.get_node("CameraRig")
	await _frames(40)
	_check(player.is_on_floor(), "spawned on the floor")


## Waits for a switch between 2D and 3D to finish (the camera and, on a round wall, the unroll
## animations take real time; headless frames are much faster than that).
func _settle() -> void:
	for i in 3:  # Some switches (like popping out over the top of a round wall) start a frame later.
		await physics_frame
	for i in 300:
		if not main.get("_busy"):
			break
		await physics_frame
	await _frames(5)


func _flatten(turns: int) -> void:
	rig.yaw = turns * PI * 0.5
	await _tap("switch_dimension")
	await _settle()
	_check(player.is_flat(), "flattened (%s)" % _fmt(player.global_position))


func _unflatten() -> void:
	await _tap("switch_dimension")
	await _settle()
	_check(not player.is_flat(), "back in 3D (%s)" % _fmt(player.global_position))


func _rotate(direction: int) -> void:
	var before := player.flat_axis
	await _tap("rotate_left" if direction > 0 else "rotate_right")
	await _frames(35)
	_check(player.is_flat() and player.flat_axis != before, "rotated the 2D view (%s)" % _fmt(player.global_position))


## Runs along the screen in 2D, jumping at platform edges, until standing on `target`
## (or until the level is won when `target` is empty).
## With `full_jumps`, jump is held until the top of each jump instead of tapped.
## With `double_jump`, it also jumps again in mid-air as it starts to fall (if it can).
func _run_2d(direction: int, target: String, max_frames: int, full_jumps: bool = false, double_jump: bool = false) -> void:
	var action := "move_right" if direction > 0 else "move_left"
	Input.action_press(action)
	var reached := false
	var hold := 0
	for i in max_frames:
		await physics_frame
		if main.get("_won"):
			reached = true
			break
		if target != "" and player.is_on_floor() and _floor_name() == target:
			reached = true
			break
		var plat := player.floor_platform
		if plat != null and player.is_on_floor():
			var screen_right := Vector3(cos(rig.yaw), 0, -sin(rig.yaw)) * direction
			var box := plat.get_world_aabb()
			var edge := maxf(box.position.dot(screen_right), box.end.dot(screen_right))
			if player.global_position.dot(screen_right) > edge - 0.45:
				Input.action_press("jump")
		elif double_jump and player.has_double_jump and not player.air_jump_used \
				and player.velocity.y < 0.0 and not Input.is_action_pressed("jump"):
			Input.action_press("jump")
			hold = 4  # Keep it held until the double jump has happened.
		elif (not full_jumps or player.velocity.y < 0.0) and hold <= 0:
			Input.action_release("jump")
		hold -= 1
	Input.action_release(action)
	Input.action_release("jump")
	await _frames(15)
	_check(reached, "ran to %s (floor %s, %s)" % [target if target != "" else "the goal", _floor_name(), _fmt(player.global_position)])


## Runs right around a round wall, jumping near the end of whatever it's standing on, until
## standing on (the wrapped copy of) `target`, or until the level is won when `target` is empty.
## With `double_jump`, it holds each jump and jumps again in mid-air as it starts to fall.
## With `target` "^top", it runs until it has jumped over the top of the wall and landed.
func _run_wrap(target: String, max_frames: int, double_jump: bool = false) -> void:
	Input.action_press("move_right")
	var reached := false
	var hold := 0
	for i in max_frames:
		await physics_frame
		if main.get("_won") or (target != "" and player.is_on_floor() and player.wrap_floor_source != null \
				and String(player.wrap_floor_source.name) == target):
			reached = true
			break
		if target == "^top" and not player.is_wrapped():  # Jumped over the top of the wall.
			Input.action_release("move_right")
			await _settle()
			for k in 120:  # Still finishing the jump: wait for the landing.
				if player.is_on_floor():
					break
				await physics_frame
			await _frames(5)
			reached = player.is_on_floor()
			break
		var source := player.wrap_floor_source
		if player.is_on_floor():
			Input.action_press("move_right")
			_left_source = source
		elif _wrap_landing_below() != null and not player.is_on_wall():
			# Over a block: ease off and drop onto it. (Not while pressed against a step on the
			# way up: in the flat view a block far below can line up there too.)
			Input.action_release("move_right")
		if player.is_on_floor() and source is Platform:
			var span := WrapSpace.band_span(player.wrap_wall, (source as Platform).get_world_aabb(), player.wrap_radius)
			var angle := player.wrap_wall.angle_of(player.global_position)
			var to_end := wrapf(span.y - angle, -PI, PI) * player.wrap_radius
			if to_end < 0.45 or player.is_on_wall():  # Edge of the block, or a step up.
				Input.action_press("jump")
		elif double_jump and player.has_double_jump and not player.air_jump_used \
				and player.velocity.y < 0.0 and not Input.is_action_pressed("jump"):
			Input.action_press("jump")
			hold = 4  # Keep it held until the double jump has happened.
		elif (not double_jump or player.velocity.y < 0.0) and hold <= 0:
			Input.action_release("jump")
		hold -= 1
	Input.action_release("move_right")
	Input.action_release("jump")
	await _frames(15)
	var on := String(player.wrap_floor_source.name) if player.wrap_floor_source != null else "<none>"
	_check(reached, "ran around the wall to %s (on %s, %s)" % [target if target != "" else "the goal", on, _fmt(player.global_position)])


## A double jump that a person can time: pressed while still rising at this speed, a little
## before the top of the first jump. The bot's routes double jump right at the top, which
## reaches a bit higher, so a step only that frame-perfect timing clears would still pass
## them; level 21 first shipped with two such steps.
const HUMAN_DOUBLE_JUMP_SPEED: float = 3.0
## Room to spare above a step's top that a double jump has to reach.
const CLIMB_MARGIN: float = 0.15


## Checks that the step up from block `from` to block `to` is climbable with one jump and a
## human-timed double jump (see HUMAN_DOUBLE_JUMP_SPEED), and (with `needs_double`) that a
## single jump is not enough.
func _check_climb(from: String, to: String, needs_double: bool = true) -> void:
	var low := _platform(from)
	var high := _platform(to)
	var step := high.get_world_aabb().end.y - low.get_world_aabb().end.y
	var g := player.gravity
	var first := player.jump_velocity * (player.honey_jump if low.surface == Platform.HONEY else 1.0)
	var second := player.jump_velocity * player.double_jump_strength
	var early := minf(HUMAN_DOUBLE_JUMP_SPEED, first)
	var reach := (first * first - early * early) / (2.0 * g) + second * second / (2.0 * g)
	_check(reach >= step + CLIMB_MARGIN, "%s -> %s (step %.2f) is reachable with a human-timed double jump (%.2f)" % [from, to, step, reach])
	if needs_double:
		_check(first * first / (2.0 * g) < step, "%s -> %s needs the double jump (one jump reaches %.2f)" % [from, to, first * first / (2.0 * g)])


## The block the player last stood on while running round a wall.
var _left_source: Node3D = null


## On a round wall, falling: another block whose band is right under the player (within 3 units
## down), or null. Like a player would, the route eases off over it so as to land on it.
func _wrap_landing_below() -> Platform:
	if player.velocity.y > 0.0:
		return null
	var angle := player.wrap_wall.angle_of(player.global_position)
	for node in main.get_node("Level").get_children():
		var platform := node as Platform
		if platform == null or platform == _left_source:
			continue
		var box := platform.get_world_aabb()
		var top := box.end.y
		if top > player.global_position.y + 0.05 or top < player.global_position.y - 3.0:
			continue
		var span := WrapSpace.band_span(player.wrap_wall, box, player.wrap_radius)
		var inner := Vector2(span.x + 0.3 / player.wrap_radius, span.y - 0.3 / player.wrap_radius)
		if inner.x < inner.y and WrapSpace.span_has(inner, angle):
			return platform
	return null


## The range of angles a platform covers around the round wall the player is on.
func _wrap_span(platform: Platform) -> Vector2:
	return WrapSpace.band_span(player.wrap_wall, platform.get_world_aabb(), player.wrap_radius)


## On a round wall, walks (no jumping) onto a platform's wrapped copy, possibly a moving one,
## until near its middle.
func _wrap_step_onto(platform: Platform) -> void:
	for i in 300:
		await physics_frame
		var span := _wrap_span(platform)
		var mid := (span.x + span.y) * 0.5
		var d := wrapf(mid - player.wrap_wall.angle_of(player.global_position), -PI, PI) * player.wrap_radius
		if player.is_on_floor() and player.wrap_floor_source == platform and absf(d) < 0.3:
			break
		_set_axis("move_right", "move_left", clampf(d / 0.6, -1, 1))
	for a in ["move_right", "move_left"]:
		Input.action_release(a)
	await _frames(5)
	_check(player.wrap_floor_source == platform, "stepped onto %s on the wall (%s)" % [platform.name, _fmt(player.global_position)])


func _platform(node_name: String) -> Platform:
	return main.get_node("Level/" + node_name) as Platform


## Waits (up to 15 s) until `condition` is true.
func _wait_for(condition: Callable, what: String) -> void:
	for i in 900:
		if condition.call():
			return
		await physics_frame
	_check(false, "timed out waiting until " + what)


## Walks in 3D onto a (possibly moving) platform, aiming at its center as it goes.
func _walk_onto(platform: Platform) -> void:
	rig.yaw = 0.0
	for i in 300:
		await physics_frame
		var d := Vector2(platform.global_position.x - player.global_position.x, platform.global_position.z - player.global_position.z)
		if player.is_on_floor() and player.floor_platform == platform and d.length() < 0.4:
			break
		_set_axis("move_right", "move_left", clampf(d.x / 0.6, -1, 1))
		_set_axis("move_back", "move_forward", clampf(d.y / 0.6, -1, 1))
	for a in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(a)
	await _frames(5)
	_check(player.floor_platform == platform, "stepped onto %s (%s)" % [platform.name, _fmt(player.global_position)])


## Moves in 3D to an (x, z) point on a slippery floor, easing off early enough to stop there.
## Aims for the speed from which the player can still stop in time with ice grip.
func _slide_to(target: Vector2) -> void:
	rig.yaw = 0.0
	var brake := player.acceleration * player.ice_grip
	for i in 900:
		await physics_frame
		var d := target - Vector2(player.global_position.x, player.global_position.z)
		var v := Vector2(player.velocity.x, player.velocity.z)
		if d.length() < 0.25 and v.length() < 0.3:
			break
		var top := player.move_speed * player.ice_speed
		var speed := minf(top, sqrt(2.0 * brake * d.length()) * 0.8)
		var want := d.normalized() * _stick(speed / top)
		_set_axis("move_right", "move_left", want.x)
		_set_axis("move_back", "move_forward", want.y)
	for a in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(a)
	await _frames(20)
	var pos := Vector2(player.global_position.x, player.global_position.z)
	_check(pos.distance_to(target) < 0.6, "slid to %s and stopped (at %s)" % [target, _fmt(player.global_position)])


## How far to push a direction key to move at `fraction` of top speed: the input's dead zone
## (0.2) is taken off before the rest is scaled up to 1.
func _stick(fraction: float) -> float:
	return 0.0 if fraction < 0.01 else 0.2 + 0.8 * clampf(fraction, 0.0, 1.0)


## In 2D, walks (no jumping) onto a platform, possibly a moving one, until near its middle.
func _walk_2d_onto(platform: Platform) -> void:
	var right := Vector3(cos(rig.yaw), 0, -sin(rig.yaw))
	for i in 300:
		await physics_frame
		var d := (platform.global_position - player.global_position).dot(right)
		if player.is_on_floor() and player.floor_platform == platform and absf(d) < 0.4:
			break
		_set_axis("move_right", "move_left", clampf(d / 0.6, -1, 1))
	for a in ["move_right", "move_left"]:
		Input.action_release(a)
	await _frames(5)
	_check(player.floor_platform == platform, "stepped onto %s in 2D (%s)" % [platform.name, _fmt(player.global_position)])


## In 2D (looking north), slides along x on a slippery floor to `x`, easing off early enough to
## stop there.
func _slide_2d_to(x: float) -> void:
	var brake := player.acceleration * player.ice_grip
	for i in 900:
		await physics_frame
		var d := x - player.global_position.x
		if absf(d) < 0.25 and absf(player.velocity.x) < 0.3:
			break
		var top := player.move_speed * player.ice_speed
		var speed := minf(top, sqrt(2.0 * brake * absf(d)) * 0.8)
		_set_axis("move_right", "move_left", signf(d) * _stick(speed / top))
	for a in ["move_right", "move_left"]:
		Input.action_release(a)
	await _frames(20)
	_check(absf(player.global_position.x - x) < 0.6, "slid to x=%.1f and stopped (at %s)" % [x, _fmt(player.global_position)])


## In 2D, runs and double jumps (each jump held to its top) until landing on `target`.
func _double_jump_2d(direction: int, target: String) -> void:
	_set_axis("move_right", "move_left", direction)
	Input.action_press("jump")
	await _frames(3)
	await _wait_for(func() -> bool: return player.velocity.y < 0.0, "the top of the jump")
	Input.action_release("jump")
	await _frames(2)
	Input.action_press("jump")
	await _frames(3)
	await _wait_for(func() -> bool: return player.velocity.y < 0.0 or player.is_on_floor(), "the top of the double jump")
	Input.action_release("jump")
	await _wait_for(func() -> bool: return player.is_on_floor(), "landing")
	for a in ["move_right", "move_left"]:
		Input.action_release(a)
	await _frames(5)
	_check(_floor_name() == target, "double jumped onto %s (floor %s, %s)" % [target, _floor_name(), _fmt(player.global_position)])


## In 2D (looking north), walks (no jumping) to `x` and stops there.
func _walk_2d_to(x: float) -> void:
	for i in 300:
		await physics_frame
		var d := x - player.global_position.x
		if absf(d) < 0.15:
			break
		_set_axis("move_right", "move_left", clampf(d / 0.6, -1, 1))
	for a in ["move_right", "move_left"]:
		Input.action_release(a)
	await _frames(5)
	_check(absf(player.global_position.x - x) < 0.4, "walked to x=%.1f in 2D (at %s)" % [x, _fmt(player.global_position)])


## Holds a direction for a while (used to show that a wall blocks the way).
func _push(direction: int, frames: int) -> void:
	var action := "move_right" if direction > 0 else "move_left"
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await _frames(10)


## Walks in 3D to an (x, z) point with the camera facing north.
func _walk_to(target: Vector2) -> void:
	rig.yaw = 0.0
	for i in 600:
		await physics_frame
		var d := target - Vector2(player.global_position.x, player.global_position.z)
		if d.length() < 0.15:
			break
		_set_axis("move_right", "move_left", clampf(d.x / 0.6, -1, 1))
		_set_axis("move_back", "move_forward", clampf(d.y / 0.6, -1, 1))
	for a in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(a)
	await _frames(15)
	var pos := Vector2(player.global_position.x, player.global_position.z)
	_check(pos.distance_to(target) < 0.4, "walked to %s (at %s)" % [target, _fmt(player.global_position)])


func _set_axis(positive: String, negative: String, value: float) -> void:
	Input.action_release(positive)
	Input.action_release(negative)
	if value > 0.05:
		Input.action_press(positive, value)
	elif value < -0.05:
		Input.action_press(negative, -value)


func _floor_name() -> String:
	return String(player.floor_platform.name) if player.floor_platform != null else "<none>"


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
