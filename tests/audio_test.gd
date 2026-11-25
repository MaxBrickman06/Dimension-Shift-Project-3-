extends SceneTree
## Tests the sounds: every file loads, the game's events play their sounds, the loops run, and
## everything goes through the SFX or Music bus so the volume sliders control it all.
## Run: godot --headless -s res://tests/audio_test.gd

var main: Node
var player: Player
var rig: CameraRig
var sfx: Node
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	sfx = root.get_node("Sfx")
	var files: Array = Array(DirAccess.get_files_at("res://sounds")).filter(func(f: String) -> bool: return f.ends_with(".ogg"))
	var broken: Array = []
	for f: String in files:
		var s := load("res://sounds/" + f) as AudioStream
		if s == null or s.get_length() <= 0.0:
			broken.append(f)
	_check(files.size() >= 20 and broken.is_empty(), "all %d sounds load (%s)" % [files.size(), broken])
	_check(sfx.wind.playing and sfx.wind.bus == "SFX" and (sfx.wind.stream as AudioStreamOggVorbis).loop,
		"the ambient wind loops on the SFX bus")
	_check(sfx.music.playing and sfx.music.bus == "Music" and (sfx.music.stream as AudioStreamOggVorbis).loop,
		"the music loops on the Music bus")

	# A level with a coin, the double jump, a moving platform, ice, honey, a gravity field,
	# a camera lock and spikes.
	var data := LevelData.new()
	data.spawn_position = Vector3(0, 0.6, 0)
	data.goal_position = Vector3(0, 1.6, -40)
	data.platforms.append({"position": Vector3(0, 0, 0), "size": Vector3(6, 1, 6), "color": Color.GRAY})
	data.platforms.append({"position": Vector3(10, 0, 0), "size": Vector3(10, 1, 6), "color": Color.GRAY, "surface": "ice"})
	data.platforms.append({"position": Vector3(-10, 0, 0), "size": Vector3(10, 1, 6), "color": Color.GRAY, "surface": "honey"})
	data.platforms.append({"position": Vector3(0, 0, -12), "size": Vector3(3, 1, 3), "color": Color.GRAY,
		"move_offset": Vector3(4, 0, 0), "move_time": 2.0})
	data.platforms.append({"position": Vector3(0, 0, -40), "size": Vector3(4, 1, 4), "color": Color.GRAY})
	data.coins.append(Vector3(0, 1.4, -3))
	data.has_double_jump = true
	data.double_jump_position = Vector3(3, 1.4, -2)
	data.gravity_fields.append({"position": Vector3(0, 4, 20), "size": Vector3(4, 4, 4), "direction": "up"})
	data.camera_locks.append({"position": Vector3(0, 2, 30), "size": Vector3(4, 4, 4)})
	data.spikes.append({"position": Vector3(0, 0.75, 50), "size": Vector3(2, 0.5, 2), "direction": "up"})
	data.platforms.append({"position": Vector3(0, 0, 50), "size": Vector3(4, 1, 4), "color": Color.GRAY})
	await _load(data)

	var hum := main.get_node("Level/Platform4").get_node_or_null("Hum") as AudioStreamPlayer3D
	_check(hum != null and hum.playing and hum.bus == "SFX", "a moving platform hums, on the SFX bus")

	await _expect("jump", func() -> void:
		Input.action_press("jump")
		await _frames(5)
		Input.action_release("jump"), "jumping")
	await _frames(60)
	_check(sfx.played.has("land"), "landing makes a thump")
	await _expect("coin", func() -> void:
		player.teleport(Vector3(0, 0.6, -3), true)
		await _frames(5), "collecting a coin")
	await _expect("powerup", func() -> void:
		player.teleport(Vector3(3, 0.6, -2), true)
		await _frames(5), "picking up the power-up")
	player.teleport(Vector3(3, 0.6, 0), true)
	await _frames(20)
	await _expect("double_jump", func() -> void:
		Input.action_press("jump")
		await _frames(12)
		Input.action_release("jump")
		await _frames(2)
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump"), "double jumping")
	await _frames(60)

	# Ice: sliding hisses, louder the faster you go.
	player.teleport(Vector3(6.5, 0.6, 0), true)
	await _frames(10)
	Input.action_press("move_right")
	await _frames(90)
	Input.action_release("move_right")
	var hiss := player.get("_ice_hiss") as AudioStreamPlayer
	_check(hiss != null and hiss.playing and hiss.volume_db > -12.0 and hiss.bus == "SFX",
		"sliding on ice hisses (%.1f dB)" % (hiss.volume_db if hiss != null else -99.0))
	player.teleport(Vector3(0, 0.6, 0), true)
	await _frames(60)
	_check(hiss.volume_db < -30.0, "and the hiss fades away off the ice (%.1f dB)" % hiss.volume_db)

	# Honey: squelches while moving, and a sticky jump.
	player.teleport(Vector3(-8, 0.6, 0), true)
	await _frames(10)
	sfx.played.clear()
	Input.action_press("move_left")
	await _frames(60)
	Input.action_release("move_left")
	_check(sfx.played.any(func(n: String) -> bool: return n.begins_with("honey_step")), "moving on honey squelches")
	await _expect("honey_jump", func() -> void:
		Input.action_press("jump")
		await _frames(4)
		Input.action_release("jump"), "jumping off honey")
	await _frames(40)

	await _expect("flatten", func() -> void:
		await _tap("switch_dimension")
		await _frames(45), "switching to 2D")
	await _tap("switch_dimension")
	await _frames(45)
	await _expect("gravity_field", func() -> void:
		player.teleport(Vector3(0, 3, 20), true)
		await _frames(3), "going into a gravity field")
	await _expect("camera_lock", func() -> void:
		player.teleport(Vector3(0, 1.5, 30), true)
		await _frames(3), "going into a camera lock field")
	await _expect("fall", func() -> void:
		player.teleport(Vector3(0, -30, 20), true)
		await _frames(10), "falling out of the world")
	await _frames(10)
	await _expect("spikes", func() -> void:
		player.teleport(Vector3(0, 0.5, 50), true)
		await _frames(3), "landing on spikes")
	_unload()

	await _load(data)
	await _expect("goal", func() -> void:
		player.teleport(Vector3(0, 0.6, -40), true)
		await _frames(5), "reaching the goal")
	data.platforms[3]["move_offset"] = Vector3(0, -3, 0)  # A crusher: comes down on the start.
	data.platforms[3]["position"] = Vector3(0, 3.2, 0)
	_unload()
	await _load(data)
	await _frames(90)
	_check(sfx.played.has("squish"), "being squished")

	# Every sound in the game is on the SFX or Music bus, so the sliders cover them all.
	var buses: Dictionary = {}
	for node in root.find_children("*", "", true, false):
		if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
			buses[node.get("bus")] = true
	_check(buses.keys().all(func(b: String) -> bool: return b in ["SFX", "Music"]), "every sound plays on SFX or Music (%s)" % [buses.keys()])
	var settings := root.get_node("Settings")
	var before: float = settings.sfx_volume
	settings.call("set_sfx_volume", 0.0)
	var bus := AudioServer.get_bus_index("SFX")
	_check(AudioServer.get_bus_volume_db(bus) < -60.0 or AudioServer.is_bus_mute(bus), "the Sound effects slider at 0 silences them")
	settings.call("set_sfx_volume", before)
	_unload()
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


## Runs `action` and checks that it played the sound `sound_name`.
func _expect(sound_name: String, action: Callable, what: String) -> void:
	sfx.played.clear()
	await action.call()
	_check(sfx.played.has(sound_name), "%s plays \"%s\" (%s)" % [what, sound_name, sfx.played])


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
	rig.yaw = 0.0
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
