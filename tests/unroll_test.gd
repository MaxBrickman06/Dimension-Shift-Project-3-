extends SceneTree
## Headless test for the flat round-wall view (Unroll): the bend maths, the shader conversion of
## every game shader and material, and opening / closing around wrapping, leaving and respawning.
## (What it looks like is checked by eye with tests/unroll_shots.gd.)
## Run: godot --headless -s res://tests/unroll_test.gd

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_test_bend()
	_test_shaders()
	await _test_in_game()
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _test_bend() -> void:
	print("\n== the bend ==")
	var center := Vector3(2, 0, -1)
	var anchor := 0.3
	var p := center + Vector3(sin(anchor + 0.8), 0, cos(anchor + 0.8)) * 9.0 + Vector3.UP * 4.0
	_check(Unroll.bend_point(p, center, anchor, 4.0, 0.0).is_equal_approx(p), "amount 0 leaves the world alone")
	var flat := Unroll.bend_point(p, center, anchor, 4.0, 1.0)
	var out := Vector3(sin(anchor), 0, cos(anchor))
	var right := Vector3(cos(anchor), 0, -sin(anchor))
	_check(is_equal_approx((flat - center).dot(right), 0.8 * 4.0), "fully flat, sideways = angle x radius (%.3f)" % (flat - center).dot(right))
	_check(is_equal_approx((flat - center).dot(out), 9.0), "fully flat, depth = distance from the axis")
	_check(is_equal_approx(flat.y, 4.0), "height is kept")
	var on_anchor := center + out * 6.0
	for t in [0.25, 0.5, 0.75, 1.0]:
		_check(Unroll.bend_point(on_anchor, center, anchor, 4.0, t).is_equal_approx(on_anchor), "the anchor line stays put (amount %.2f)" % t)
	var near := Unroll.bend_point(p, center, anchor, 4.0, 0.999)
	_check(near.distance_to(flat) < 0.05, "opening ends smoothly in the flat strip (%.3f)" % near.distance_to(flat))


func _test_shaders() -> void:
	print("\n== shader conversion ==")
	for file in DirAccess.get_files_at("res://shaders"):
		if not file.ends_with(".gdshader"):
			continue
		var shader := load("res://shaders/" + file) as Shader
		var code := Unroll.inject(shader.code)
		if shader.get_mode() != Shader.MODE_SPATIAL:
			_check(code == "", "%s isn't spatial, so it's left alone" % file)
			continue
		_check_converted(file, code)
	var materials := {}
	var plain := StandardMaterial3D.new()
	materials["plain"] = plain
	var see_through := StandardMaterial3D.new()
	see_through.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	see_through.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	see_through.cull_mode = BaseMaterial3D.CULL_DISABLED
	see_through.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	see_through.vertex_color_use_as_albedo = true
	materials["see-through"] = see_through
	var glowing := StandardMaterial3D.new()
	glowing.emission_enabled = true
	materials["glowing"] = glowing
	for label: String in materials:
		var code := Unroll.base_material_code(materials[label])
		_check_converted("StandardMaterial3D (%s)" % label, Unroll.inject(code))
	_check(Unroll.base_material_code(see_through).contains("ALPHA = color.a"), "see-through materials keep their alpha")
	_check(Unroll.base_material_code(see_through).contains("* COLOR"), "vertex colours are kept")
	_check(Unroll.inject(Unroll.inject(Unroll.base_material_code(plain))) == "", "a converted shader isn't converted twice")


func _check_converted(what: String, code: String) -> void:
	_check(code != "", "%s converts" % what)
	_check(code.count("void vertex()") == 1 and code.count("void fragment()") == 1, "%s: one vertex() and one fragment()" % what)
	var header := code.find("global uniform float unroll_amount")
	_check(header >= 0 and header < code.find("void "), "%s: the bend is declared before any function" % what)
	var vertex := code.find("void vertex()")
	_check(code.find("unroll_point(", vertex) > vertex, "%s: vertex() bends" % what)
	_check(code.find("discard", code.find("void fragment()")) > 0, "%s: fragment() drops pixels across the back of the wall" % what)
	_check(code.find("unroll_ref(", vertex) > vertex, "%s: vertex() measures angles from the object's centre (no splits at the back)" % what)
	_check(code.find("unroll_dither(", code.find("void fragment()")) > 0, "%s: fragment() fades things near the back of the wall" % what)


func _test_in_game() -> void:
	print("\n== in a level ==")
	root.get_node("Settings").set("flat_round_walls", true)
	var state := root.get_node("GameState")
	state.current_file = "level_11.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_11.json"))
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	var unroll: Unroll = main.get("unroll")
	var player: Player = main.get_node("Player")
	_check(unroll.is_prepared(), "a level with a round wall converts its materials when it loads")
	var platform := main.get_node("Level/Platform2") as Platform
	var converted := 0
	for node in platform.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh != null and mesh.get_surface_override_material(0) != null and mesh.get_surface_override_material(0).has_meta(&"unroll"):
			converted += 1
		elif (node as GeometryInstance3D).material_override != null and (node as GeometryInstance3D).material_override.has_meta(&"unroll"):
			converted += 1
	_check(converted > 0, "a platform's meshes use unrolling materials (%d)" % converted)
	player.teleport(Vector3(0, 0.5, 4.4), true)
	await _frames(10)
	await _tap("switch_dimension")
	await create_timer(1.5).timeout
	_check(player.is_wrapped() and WrapSpace.flat_view, "wrapped, with flat-view collision")
	_check(unroll.wall == player.wrap_wall and is_equal_approx(unroll.amount, 1.0), "the wall is fully unrolled (%.2f)" % unroll.amount)
	_check(is_equal_approx(unroll.radius, player.wrap_radius), "measured along the player's circle")
	await _tap("switch_dimension")
	await create_timer(1.5).timeout
	_check(not player.is_wrapped() and unroll.wall == null and unroll.amount == 0.0, "leaving rolls it back up (%.2f)" % unroll.amount)
	await _tap("switch_dimension")
	await create_timer(1.5).timeout
	main.call("_respawn")
	await _frames(2)
	_check(unroll.wall == null and unroll.amount == 0.0, "respawning puts the world back at once")
	main.queue_free()
	await _frames(2)

	root.get_node("Settings").set("flat_round_walls", false)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(20)
	unroll = main.get("unroll")
	player = main.get_node("Player")
	player.teleport(Vector3(0, 0.5, 4.4), true)
	await _frames(10)
	await _tap("switch_dimension")
	await create_timer(1.5).timeout
	_check(player.is_wrapped() and not WrapSpace.flat_view and unroll.wall == null, "with Flat round walls off, the wall stays curved")
	main.queue_free()
	root.get_node("Settings").set("flat_round_walls", true)
	await _frames(2)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1
