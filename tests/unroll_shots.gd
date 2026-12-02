extends SceneTree
## Renders the flat (unrolled) round-wall view for a visual check: the wall opening out, the
## flat strip, partway round the tower, and the same spot with the curved view for comparison.
## Run (needs a display, e.g. xvfb-run): godot -s res://tests/unroll_shots.gd -- <out_dir>


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	await process_frame  # Let Settings load first, so what's set below sticks.
	var settings := root.get_node("Settings")
	for flat in [true, false]:
		settings.set("flat_round_walls", flat)
		var tag := "flat" if flat else "curved"
		for file in ["level_21.json", "level_11.json", "level_18.json"]:
			var game := await _start(file)
			var p: Player = game.get_node("Player")
			if flat and file == "level_21.json":
				Engine.time_scale = 0.05  # Slow motion: software rendering draws few frames a second.
			Input.action_press("switch_dimension")
			await _frames(2)
			Input.action_release("switch_dimension")
			if flat and file == "level_21.json":
				# The wall opening out.
				var unroll: Unroll = game.get("unroll")
				for i in 4:
					var at := 0.2 + 0.25 * i
					while unroll.amount < at:
						await process_frame
					await _shot(out, "%s_%s_opening_%d" % [file.get_basename(), tag, i])
				Engine.time_scale = 1.0
			await _frames(60)
			await _shot(out, "%s_%s_wrapped" % [file.get_basename(), tag])
			await _run_right(p, 150)
			await _shot(out, "%s_%s_around" % [file.get_basename(), tag])
			await _run_right(p, 200)
			await _shot(out, "%s_%s_further" % [file.get_basename(), tag])
			if flat and file == "level_21.json":
				Engine.time_scale = 0.05
				Input.action_press("switch_dimension")
				await _frames(2)
				Input.action_release("switch_dimension")
				var unroll: Unroll = game.get("unroll")
				while unroll.amount > 0.5:
					await process_frame
				await _shot(out, "%s_%s_closing" % [file.get_basename(), tag])
				Engine.time_scale = 1.0
				await _frames(50)
				await _shot(out, "%s_%s_back_in_3d" % [file.get_basename(), tag])
			game.queue_free()
			await _frames(3)
	quit()


func _start(file: String) -> Node:
	var state := root.get_node("GameState")
	state.current_file = file
	state.play_data = LevelData.load_file(LevelData.path_for(file))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(10)
	var p: Player = game.get_node("Player")
	var wall := game.level.find_children("*", "RoundWall", false, false)[0] as RoundWall
	var spawn := wall.global_position + Vector3(0, 0, wall.radius + 0.9)
	spawn.y = p.global_position.y
	p.teleport(spawn, true)
	await _frames(20)
	return game


## Runs right around the wall for `frames` physics frames, jumping (and double jumping) at block
## edges and walls.
func _run_right(p: Player, frames: int) -> void:
	Input.action_press("move_right")
	for i in frames:
		await physics_frame
		var source := p.wrap_floor_source
		if p.is_on_floor() and source is Platform:
			var span := WrapSpace.band_span(p.wrap_wall, (source as Platform).get_world_aabb(), p.wrap_radius)
			if wrapf(span.y - p.wrap_wall.angle_of(p.global_position), -PI, PI) * p.wrap_radius < 0.45 or p.is_on_wall():
				Input.action_press("jump")
		elif p.has_double_jump and not p.air_jump_used and p.velocity.y < 0.0 and not Input.is_action_pressed("jump"):
			Input.action_press("jump")
		elif p.velocity.y < 0.0:
			Input.action_release("jump")
	Input.action_release("jump")
	Input.action_release("move_right")
	await _frames(10)


func _shot(out: String, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))
	print("saved ", label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
