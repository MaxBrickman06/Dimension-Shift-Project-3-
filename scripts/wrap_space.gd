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
##
## Two details keep the collision matching what's on screen:
## - Only the part of a block outside the round wall counts. A block that runs into the tower
##   is partly hidden inside it, and that hidden part must not widen its band.
## - The camera orbits with the player, looking straight in at the wall, so a block far out from
##   the wall looks narrower (in angle) than one close in: a point at distance d from the axis,
##   at angle a, appears d * sin(a - player's angle) from the player on screen. Each band's
##   edges are moved so the player touches a block exactly when they touch it on screen,
##   instead of stopping short of far blocks (or standing on air past their edges).
##   In the flat (unrolled) view the picture is drawn by angle instead, so there the bands span
##   exactly the angles the blocks cover (see flat_view).

## True while round walls are shown unrolled (see Unroll): blocks are then drawn exactly at the
## angles they cover, so each band spans exactly those (no on-screen correction). Set by main.gd
## when the player wraps, from Settings.
static var flat_view: bool = false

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
			span = band_span(round_wall, box, circle_radius)
			heights = Vector2(box.position.y, box.end.y)
		elif node is RoundWall and node != round_wall:
			var other := node as RoundWall
			span = disc_band_span(round_wall, other.global_position, other.radius, circle_radius)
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
		var span := band_span(wall, box, radius)
		body.set_meta("wrap_span", span)
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		_fill_band(body, span, Vector2(box.position.y, box.end.y))


## The range of angles around `round_wall` that a box covers, as (from, to) with from <= to.
## Only the part of the box outside the wall counts (what's inside the tower can't be seen).
## A box that surrounds the wall's axis covers the full circle.
static func box_span(round_wall: RoundWall, box: AABB) -> Vector2:
	var e := _box_extremes(round_wall, box)
	return Vector2(e.x, e.y)


## How many points per side (and around the wall) _box_extremes checks.
const _SAMPLES: int = 48


## The visible part of `box` (outside the wall) seen from the wall's axis: its lowest and highest
## angle, and the distance from the axis of the points at those angles, as (lo, hi, d_lo, d_hi).
## The extremes lie on the boundary of "box minus the wall's disc": the box's sides (where
## they're outside the wall) or the wall's circle (where it's inside the box), so those are sampled.
static func _box_extremes(round_wall: RoundWall, box: AABB) -> Vector4:
	var c := Vector2(round_wall.global_position.x, round_wall.global_position.z)
	var lo_corner := Vector2(box.position.x, box.position.z)
	var hi_corner := Vector2(box.end.x, box.end.z)
	if c.x > lo_corner.x and c.x < hi_corner.x and c.y > lo_corner.y and c.y < hi_corner.y:
		return Vector4(-PI, PI, round_wall.radius, round_wall.radius)
	var mid := round_wall.angle_of(box.get_center())
	var r := round_wall.radius
	var best := Vector4(INF, -INF, 0.0, 0.0)
	var points: Array[Vector2] = []
	var corners: Array[Vector2] = [lo_corner, Vector2(hi_corner.x, lo_corner.y), hi_corner, Vector2(lo_corner.x, hi_corner.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		for i in _SAMPLES + 1:
			points.append(a.lerp(b, float(i) / _SAMPLES))
	for i in _SAMPLES * 4:
		var t := TAU * i / (_SAMPLES * 4)
		points.append(c + Vector2(sin(t), cos(t)) * (r + 0.001))
	for p in points:
		if p.distance_to(c) < r or p.x < lo_corner.x - 0.001 or p.x > hi_corner.x + 0.001 \
				or p.y < lo_corner.y - 0.001 or p.y > hi_corner.y + 0.001:
			continue
		var a := wrapf(atan2(p.x - c.x, p.y - c.y) - mid, -PI, PI)
		if a < best.x:
			best.x = a
			best.z = p.distance_to(c)
		if a > best.y:
			best.y = a
			best.w = p.distance_to(c)
	if best.x > best.y:  # Entirely inside the wall: fall back to its middle.
		return Vector4(mid, mid, r, r)
	return Vector4(mid + best.x, mid + best.y, best.z, best.w)


## The angles a box's collision band spans for a player running at `circle_radius`: the box's
## visible span, with each edge moved so touching the band matches touching the box on screen
## (see the class notes).
static func band_span(round_wall: RoundWall, box: AABB, circle_radius: float) -> Vector2:
	var e := _box_extremes(round_wall, box)
	if e.y - e.x >= TAU - 0.001 or flat_view:
		return Vector2(e.x, e.y)
	return _on_screen(Vector2(e.x, e.y), e.z, e.w, circle_radius)


## Like band_span, for another round wall (a disc at `center`).
static func disc_band_span(round_wall: RoundWall, center: Vector3, disc_radius: float, circle_radius: float) -> Vector2:
	var span := disc_span(round_wall, center, disc_radius)
	if span.y - span.x >= TAU - 0.001 or flat_view:
		return span
	var d := Vector2(center.x - round_wall.global_position.x, center.z - round_wall.global_position.z).length()
	var tangent := sqrt(maxf(d * d - disc_radius * disc_radius, 0.0))
	return _on_screen(span, tangent, tangent, circle_radius)


## Moves the edges of `span` (whose edge points are `d_lo` and `d_hi` from the axis) so a player
## of Player.RADIUS on the circle of `circle_radius` touches it when they touch on screen.
## The player's side is RADIUS / circle_radius away in angle; an edge at distance d is touched on
## screen RADIUS / d (asin) away. Never shrinks a band to less than a sliver.
static func _on_screen(span: Vector2, d_lo: float, d_hi: float, circle_radius: float) -> Vector2:
	var own := Player.RADIUS / circle_radius
	var lo := span.x + own - asin(clampf(Player.RADIUS / maxf(d_lo, 0.001), 0.0, 1.0))
	var hi := span.y - own + asin(clampf(Player.RADIUS / maxf(d_hi, 0.001), 0.0, 1.0))
	if hi - lo < 0.01:
		var middle := (lo + hi) * 0.5
		return Vector2(middle - 0.005, middle + 0.005)
	return Vector2(lo, hi)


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
