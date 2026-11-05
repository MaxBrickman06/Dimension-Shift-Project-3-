class_name WrapSpace
extends Node3D
## The collision world the player uses while flattened onto a round wall.
##
## Normal 2D works by stretching every platform endlessly along the depth axis, so anything that
## lines up on screen can be stood on. On a round wall "depth" points straight out from the
## wall's axis, so the same rule becomes: anything that lines up with the wall from the camera
## (same angle around the wall, same height) is solid, however far out it sticks or floats.
##
## This builds that rule as physics: for each platform (and each other round wall) it works out
## which angles around the wall it covers and adds a curved band of collision, hugging the
## circle the player runs along, that spans those angles at the platform's height. Each band
## remembers the object it came from, so leaving 2D can put the player back onto the real thing.
## Bands of moving platforms are rebuilt every physics frame so they follow the platform; the
## player riding one is carried along by Player itself (a reshaped band has no velocity).

## Largest angle one convex piece of a band covers. Smaller = smoother curve, more shapes.
const SEGMENT: float = PI / 24.0
## How far a band reaches in and out from the player's circle. Must exceed Player.RADIUS.
const BAND: float = 0.7

var wall: RoundWall
var radius: float

## [source Platform, band body] for every moving platform, refreshed each physics frame.
var _moving: Array[Array] = []
## source node -> its band body.
var _bands: Dictionary = {}


## Builds the wrapped copy of everything in `sources` (the level's nodes) for `wall`, with the
## player held at distance `circle_radius` from the wall's axis.
static func create(round_wall: RoundWall, sources: Array[Node], circle_radius: float) -> WrapSpace:
	var space := WrapSpace.new()
	space.name = "WrapSpace"
	space.add_to_group("wrap_space")
	space.wall = round_wall
	space.radius = circle_radius
	for node in sources:
		var span := Vector2.ZERO  # Angles (from, to) around the wall.
		var heights := Vector2.ZERO  # World heights (bottom, top).
		if node is Platform:
			var box := (node as Platform).get_world_aabb()
			span = box_span(round_wall, box)
			heights = Vector2(box.position.y, box.end.y)
		elif node is RoundWall and node != round_wall:
			var other := node as RoundWall
			span = disc_span(round_wall, other.global_position, other.radius)
			heights = Vector2(other.bottom(), other.top())
		else:
			continue
		var body := space._add_band(node as Node3D, span, heights)
		if node is Platform and (node as Platform).is_moving():
			space._moving.append([node, body])
	space.set_physics_process(not space._moving.is_empty())
	return space


func _physics_process(_delta: float) -> void:
	for entry in _moving:
		var source := entry[0] as Platform
		var body := entry[1] as StaticBody3D
		if not is_instance_valid(source):
			continue
		var box := source.get_world_aabb()
		var span := box_span(wall, box)
		body.set_meta("wrap_span", span)
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		_fill_band(body, span, Vector2(box.position.y, box.end.y))


## The range of angles around `round_wall` that a box covers, as (from, to) with from <= to.
## A box that surrounds the wall's axis covers the full circle.
static func box_span(round_wall: RoundWall, box: AABB) -> Vector2:
	var c := round_wall.global_position
	if c.x > box.position.x and c.x < box.end.x and c.z > box.position.z and c.z < box.end.z:
		return Vector2(-PI, PI)
	var mid := round_wall.angle_of(box.get_center())
	var lo := INF
	var hi := -INF
	for corner in [Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z),
			Vector2(box.position.x, box.end.z), Vector2(box.end.x, box.end.z)]:
		var a := wrapf(atan2(corner.x - c.x, corner.y - c.z) - mid, -PI, PI)
		lo = minf(lo, a)
		hi = maxf(hi, a)
	return Vector2(mid + lo, mid + hi)


## The range of angles around `round_wall` that a circle (another round wall) covers.
static func disc_span(round_wall: RoundWall, center: Vector3, disc_radius: float) -> Vector2:
	var d := Vector2(center.x - round_wall.global_position.x, center.z - round_wall.global_position.z).length()
	if d <= disc_radius:
		return Vector2(-PI, PI)
	var mid := round_wall.angle_of(center)
	var half := asin(disc_radius / d)
	return Vector2(mid - half, mid + half)


## True if `angle` falls inside a span returned by box_span / disc_span.
static func span_has(span: Vector2, angle: float) -> bool:
	return span.y - span.x >= TAU - 0.001 or absf(wrapf(angle - (span.x + span.y) * 0.5, -PI, PI)) <= (span.y - span.x) * 0.5


func _add_band(source: Node3D, span: Vector2, heights: Vector2) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Wrap_" + String(source.name)
	body.collision_layer = Layers.WRAP
	body.collision_mask = 0
	body.set_meta("wrap_source", source)
	body.set_meta("wrap_span", span)
	add_child(body)
	_bands[source] = body
	_fill_band(body, span, heights)
	return body


## The band built for `source` (a platform or round wall), or null.
func band_for(source: Node3D) -> StaticBody3D:
	return _bands.get(source)


## Adds the convex pieces that make up a band spanning `span` (angles) and `heights`.
func _fill_band(body: StaticBody3D, span: Vector2, heights: Vector2) -> void:
	var c := wall.global_position
	var pieces := maxi(1, ceili((span.y - span.x) / SEGMENT))
	for i in pieces:
		var a0 := lerpf(span.x, span.y, float(i) / pieces)
		var a1 := lerpf(span.x, span.y, float(i + 1) / pieces)
		var points := PackedVector3Array()
		for a in [a0, a1]:
			var dir := Vector3(sin(a), 0.0, cos(a))
			for r in [radius - BAND, radius + BAND]:
				for y in [heights.x, heights.y]:
					points.append(Vector3(c.x, y, c.z) + dir * r)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
