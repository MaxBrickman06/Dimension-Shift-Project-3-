class_name LevelThumbnail
extends SubViewportContainer
## A miniature render of a level, built from its data in a separate little 3D world.
## Seen from above at an angle with an orthographic camera, like a diorama. Drawn once and
## frozen: the level select shows 30 of these, and redrawing them all every frame only kept
## the coins spinning.

const VIEW_DIRECTION: Vector3 = Vector3(0.55, 0.8, 1.0)


func _init(data: LevelData, thumb_size: Vector2i = Vector2i(320, 180)) -> void:
	stretch = true
	custom_minimum_size = thumb_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = thumb_size
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var world := Node3D.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED  # Nothing in a frozen picture needs to run.
	viewport.add_child(world)
	LevelBuilder.add_environment(world)
	LevelBuilder.build(data, world, false, true)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 1000.0
	world.add_child(camera)
	_frame(camera, _points(data), float(thumb_size.x) / thumb_size.y)


## Every corner of every platform, plus the spawn and goal: what the thumbnail must show.
static func _points(data: LevelData) -> PackedVector3Array:
	var points := PackedVector3Array([data.spawn_position, data.spawn_position + Vector3.UP * 1.6, data.goal_position])
	for p in data.platforms:
		for box in LevelBuilder.platform_boxes(p):
			for i in 8:
				points.append(box.get_endpoint(i))
	for w in data.round_walls:
		var box := LevelBuilder.round_wall_box(w)
		for i in 8:
			points.append(box.get_endpoint(i))
	return points


## Points the camera at the level and sizes the view so it fits snugly on screen.
static func _frame(camera: Camera3D, points: PackedVector3Array, aspect: float) -> void:
	var direction := VIEW_DIRECTION.normalized()
	var basis := Basis.looking_at(-direction, Vector3.UP)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for point in points:
		var screen := Vector2(point.dot(basis.x), point.dot(basis.y))
		lo = lo.min(screen)
		hi = hi.max(screen)
	var mid := (lo + hi) * 0.5
	var extent := hi - lo
	camera.size = maxf(extent.y, extent.x / aspect) * 1.08 + 0.5
	var center := basis.x * mid.x + basis.y * mid.y
	camera.transform = Transform3D(basis, center + direction * 300.0)
