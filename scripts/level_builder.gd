class_name LevelBuilder
extends RefCounted
## Turns LevelData into nodes (for playing, the editor and thumbnails) and back again.

const SPAWN_NAME: String = "Spawn"


## Builds the level's nodes under `parent`.
## - include_hints: add the tutorial signs (left out of thumbnails).
## - editor_mode: add a visible spawn marker and click targets for the spawn, goal and signs.
static func build(data: LevelData, parent: Node3D, include_hints: bool = true, editor_mode: bool = false) -> void:
	var spawn := Marker3D.new()
	spawn.name = SPAWN_NAME
	spawn.position = data.spawn_position
	spawn.rotation.y = data.spawn_yaw
	parent.add_child(spawn)
	if editor_mode:
		_add_spawn_visual(spawn)
		add_pick_body(spawn, Vector3(0.9, 1.7, 0.9), Vector3(0, 0.85, 0))

	var i := 0
	for p in data.platforms:
		i += 1
		var platform := Platform.new()
		platform.name = "Platform%d" % i
		platform.animate = not editor_mode
		platform.size = p["size"]
		platform.color = p["color"]
		platform.surface = p.get("surface", Platform.NORMAL)
		platform.material = p.get("material", Platform.PLAIN)
		platform.dirt_color = p.get("dirt_color", Platform.DIRT_COLOR)
		platform.move_offset = p.get("move_offset", Vector3.ZERO)
		platform.move_time = p.get("move_time", 3.0)
		platform.position = p["position"]
		parent.add_child(platform)

	i = 0
	for w in data.round_walls:
		i += 1
		var wall := RoundWall.new()
		wall.name = "RoundWall%d" % i
		wall.radius = w["radius"]
		wall.height = w["height"]
		wall.color = w["color"]
		wall.position = w["position"]
		parent.add_child(wall)

	i = 0
	for c in data.coins:
		i += 1
		var coin := Coin.new()
		coin.name = "Coin%d" % i
		coin.position = c
		parent.add_child(coin)
		if editor_mode:
			add_pick_body(coin, Vector3(0.8, 0.8, 0.8), Vector3.ZERO)

	i = 0
	for k in data.spikes:
		i += 1
		var spikes := Spikes.new()
		spikes.name = "Spikes%d" % i
		spikes.size = k["size"]
		spikes.direction = k["direction"]
		spikes.position = k["position"]
		var carrier := moving_carrier(spikes, parent) if not editor_mode else null
		if carrier != null:
			# Ride along: a child of the platform moves with it.
			spikes.position -= carrier.position
			carrier.add_child(spikes)
		else:
			parent.add_child(spikes)
		if editor_mode:
			add_pick_body(spikes, spikes.size, Vector3.ZERO)

	i = 0
	for f in data.camera_locks:
		i += 1
		var field := CameraLockField.new()
		field.name = "CameraLock%d" % i
		field.size = f["size"]
		field.position = f["position"]
		parent.add_child(field)
		if editor_mode:
			add_pick_body(field, field.size, Vector3.ZERO)

	i = 0
	for g in data.gravity_fields:
		i += 1
		var gravity_field := GravityField.new()
		gravity_field.name = "GravityField%d" % i
		gravity_field.size = g["size"]
		gravity_field.direction = g["direction"]
		gravity_field.position = g["position"]
		parent.add_child(gravity_field)
		if editor_mode:
			add_pick_body(gravity_field, gravity_field.size, Vector3.ZERO)

	if data.has_double_jump:
		var power := DoubleJumpPickup.new()
		power.name = "DoubleJump"
		power.position = data.double_jump_position
		parent.add_child(power)
		if editor_mode:
			add_pick_body(power, Vector3(1.0, 1.0, 1.0), Vector3.ZERO)

	var goal := Goal.new()
	goal.name = "Goal"
	goal.position = data.goal_position
	parent.add_child(goal)
	if editor_mode:
		add_pick_body(goal, Vector3(1.2, 1.2, 1.2), Vector3.ZERO)

	if include_hints:
		for h in data.hints:
			var hint := make_hint(h["text"])
			hint.position = h["position"]
			parent.add_child(hint)
			if editor_mode:
				add_pick_body(hint, Vector3(2.5, 0.8, 0.4), Vector3.ZERO)


## The moving platform (among `parent`'s children) whose surface the spikes' base sits on, or
## null. Spikes fixed to a moving platform are carried by it during play.
static func moving_carrier(spikes: Spikes, parent: Node3D) -> Platform:
	const TOUCH: float = 0.05
	var axis := spikes.point_axis()
	var base := spikes.position
	base[axis] -= spikes.point_sign() * spikes.size[axis] * 0.5
	for child in parent.get_children():
		var platform := child as Platform
		if platform == null or not platform.is_moving():
			continue
		var box := AABB(platform.position - platform.size * 0.5, platform.size)
		# The face the spikes would be stuck to, on the side they point away from.
		var face: float = box.end[axis] if spikes.point_sign() > 0.0 else box.position[axis]
		if absf(base[axis] - face) > TOUCH:
			continue
		var overlaps := true
		for other in 3:
			if other == axis:
				continue
			var lo: float = base[other] - spikes.size[other] * 0.5
			var hi: float = base[other] + spikes.size[other] * 0.5
			if hi <= box.position[other] + TOUCH or lo >= box.end[other] - TOUCH:
				overlaps = false
		if overlaps:
			return platform
	return null


## Reads the current nodes under `parent` back into LevelData (used by the editor to save).
static func capture(parent: Node3D, level_name: String) -> LevelData:
	var data := LevelData.new()
	data.name = level_name
	for child in parent.get_children():
		if child.is_queued_for_deletion():
			continue  # Just deleted in the editor (freed at the end of the frame).
		if child is Platform:
			var p := child as Platform
			data.platforms.append({"position": p.position, "size": p.size, "color": p.color,
				"move_offset": p.move_offset, "move_time": p.move_time, "surface": p.surface,
				"material": p.material, "dirt_color": p.dirt_color})
		elif child is RoundWall:
			var w := child as RoundWall
			data.round_walls.append({"position": w.position, "radius": w.radius, "height": w.height, "color": w.color})
		elif child is Coin:
			data.coins.append((child as Coin).position)
		elif child is Spikes:
			var k := child as Spikes
			data.spikes.append({"position": k.position, "size": k.size, "direction": k.direction})
		elif child is CameraLockField:
			var f := child as CameraLockField
			data.camera_locks.append({"position": f.position, "size": f.size})
		elif child is GravityField:
			var g := child as GravityField
			data.gravity_fields.append({"position": g.position, "size": g.size, "direction": g.direction})
		elif child is DoubleJumpPickup:
			data.has_double_jump = true
			data.double_jump_position = (child as DoubleJumpPickup).position
		elif child is Hint:
			var h := child as Hint
			data.hints.append({"position": h.position, "text": h.text})
		elif child is Goal:
			data.goal_position = (child as Goal).position
		elif child is Marker3D and child.name == SPAWN_NAME:
			data.spawn_position = (child as Marker3D).position
			data.spawn_yaw = (child as Marker3D).rotation.y
	return data


## Sky, ambient light and sun, matching the game scene (for the editor and thumbnails).
static func add_environment(parent: Node) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.5, 0.82)
	sky_material.sky_horizon_color = Color(0.72, 0.8, 0.9)
	sky_material.ground_bottom_color = Color(0.2, 0.22, 0.28)
	sky_material.ground_horizon_color = Color(0.72, 0.8, 0.9)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400.0
	parent.add_child(sun)


static func make_hint(text: String) -> Hint:
	var hint := Hint.new()
	hint.text = text
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.pixel_size = 0.008
	hint.font_size = 40
	hint.outline_size = 10
	return hint


## Lowest point of the level, for the "fell off the world" height.
static func lowest_point(data: LevelData) -> float:
	var lowest := data.spawn_position.y
	for p in data.platforms:
		var bottom: float = (p["position"] as Vector3).y - (p["size"] as Vector3).y * 0.5
		lowest = minf(lowest, bottom + minf((p.get("move_offset", Vector3.ZERO) as Vector3).y, 0.0))
	for w in data.round_walls:
		lowest = minf(lowest, (w["position"] as Vector3).y - float(w["height"]) * 0.5)
	return lowest


## Bounding box of everything in the level (for framing thumbnails and the editor camera).
static func bounds(data: LevelData) -> AABB:
	var box := AABB(data.spawn_position, Vector3.ZERO)
	box = box.expand(data.goal_position)
	if data.has_double_jump:
		box = box.expand(data.double_jump_position)
	for p in data.platforms:
		for part in platform_boxes(p):
			box = box.merge(part)
	for w in data.round_walls:
		box = box.merge(round_wall_box(w))
	for k in data.spikes:
		box = box.merge(AABB((k["position"] as Vector3) - (k["size"] as Vector3) * 0.5, k["size"]))
	for f in data.camera_locks:
		box = box.merge(AABB((f["position"] as Vector3) - (f["size"] as Vector3) * 0.5, f["size"]))
	for g in data.gravity_fields:
		box = box.merge(AABB((g["position"] as Vector3) - (g["size"] as Vector3) * 0.5, g["size"]))
	return box


## The boxes a platform's data entry covers: where it starts and, if it moves, where it ends.
static func platform_boxes(p: Dictionary) -> Array[AABB]:
	var size: Vector3 = p["size"]
	var start := AABB((p["position"] as Vector3) - size * 0.5, size)
	var out: Array[AABB] = [start]
	var offset: Vector3 = p.get("move_offset", Vector3.ZERO)
	if offset.length_squared() > 0.0001:
		out.append(AABB(start.position + offset, size))
	return out


## Bounding box of a round wall's data entry.
static func round_wall_box(w: Dictionary) -> AABB:
	var half := Vector3(w["radius"], float(w["height"]) * 0.5, w["radius"])
	return AABB((w["position"] as Vector3) - half, half * 2.0)


static func _add_spawn_visual(spawn: Node3D) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.45, 0.25, 0.6)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	capsule.material = material
	body.mesh = capsule
	body.position.y = 0.8
	spawn.add_child(body)
	# A little arrow showing which way the camera starts out facing.
	var arrow := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.6, 0.8, 0.15)
	prism.material = material
	arrow.mesh = prism
	arrow.position = Vector3(0, 0.1, -0.9)
	arrow.rotation_degrees.x = -90.0
	spawn.add_child(arrow)


## A click target for the level editor on something that has no collision of its own.
static func add_pick_body(node: Node3D, box_size: Vector3, offset: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "EditorPick"
	body.collision_layer = Layers.EDITOR_PICK
	body.collision_mask = 0
	body.set_meta("editor_target", node)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	shape.position = offset
	body.add_child(shape)
	node.add_child(body)
