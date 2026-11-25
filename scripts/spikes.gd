@tool
class_name Spikes
extends Node3D
## A strip of grey steel spikes. Touching them kills the player (the level restarts, like being squished).
##
## The strip fills an axis-aligned box (`size`, in world axes) with a grid of pyramids that all
## point the same way (`direction`): up for a floor, down for a ceiling, or north / south / east /
## west for a wall. Along the pointing axis the box's size is how tall the spikes are.
## Seen from the side in 2D a pyramid is a triangle, so in 2D spikes look and kill like triangles.
##
## Collision works like platforms' (see Layers): one body with the real pyramids for 3D, and one
## per flat view with each pyramid stretched endlessly along the depth axis, so in 2D anything
## that lines up on screen with a spike touches it. These are on their own HAZARD layers, so
## spikes are never solid: you don't stand on them, you die on them. On a round wall the angle
## and height range the strip covers is checked instead (see Player.touching_hazard()).
##
## Spikes touching a moving platform are carried by it during play (LevelBuilder attaches them).

const UP: String = "up"
const DOWN: String = "down"
const NORTH: String = "north"
const SOUTH: String = "south"
const EAST: String = "east"
const WEST: String = "west"
## Every direction, in the order the editor lists them.
const DIRECTIONS: Array[String] = [UP, DOWN, NORTH, SOUTH, EAST, WEST]
## The red the player flashes when spikes kill them (the spikes themselves are grey steel).
const COLOR: Color = Color(0.86, 0.08, 0.08)
const SHADER: Shader = preload("res://shaders/spikes.gdshader")
## Roughly how wide each spike's base is; the strip is divided evenly into spikes about this wide.
const SPIKE_WIDTH: float = 0.5

@export var size: Vector3 = Vector3(2.0, 0.5, 2.0):
	set(value):
		size = value.max(Vector3(0.25, 0.25, 0.25))
		_rebuild()

## Which way the points face: one of DIRECTIONS.
@export var direction: String = UP:
	set(value):
		direction = value if DIRECTIONS.has(value) else UP
		_rebuild()

var _mesh_instance: MeshInstance3D
var _bodies: Dictionary = {}  # layer -> StaticBody3D


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group("spikes")


## The strip's box in world space.
func get_world_aabb() -> AABB:
	return AABB(global_position - size * 0.5, size)


## The axis the spikes point along (Vector3.AXIS_*) and +1 / -1 for which way.
func point_axis() -> int:
	match direction:
		EAST, WEST:
			return Vector3.AXIS_X
		NORTH, SOUTH:
			return Vector3.AXIS_Z
	return Vector3.AXIS_Y


func point_sign() -> float:
	return -1.0 if direction in [DOWN, NORTH, WEST] else 1.0


## The base face's center in world space: where the spikes are fixed to a floor, wall or ceiling.
func base_center() -> Vector3:
	var p := global_position
	p[point_axis()] -= point_sign() * size[point_axis()] * 0.5
	return p


## Each spike as five local points: four base corners, then the tip.
func pyramids() -> Array[PackedVector3Array]:
	var axis := point_axis()
	var s := point_sign()
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var count_u := maxi(1, roundi(size[u] / SPIKE_WIDTH))
	var count_v := maxi(1, roundi(size[v] / SPIKE_WIDTH))
	var step_u := size[u] / count_u
	var step_v := size[v] / count_v
	var base := -s * size[axis] * 0.5
	var tip := s * size[axis] * 0.5
	var out: Array[PackedVector3Array] = []
	for i in count_u:
		for j in count_v:
			var u0 := -size[u] * 0.5 + i * step_u
			var v0 := -size[v] * 0.5 + j * step_v
			var points := PackedVector3Array()
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p := Vector3.ZERO
				p[axis] = base
				p[u] = u0 + corner.x * step_u
				p[v] = v0 + corner.y * step_v
				points.append(p)
			var apex := Vector3.ZERO
			apex[axis] = tip
			apex[u] = u0 + step_u * 0.5
			apex[v] = v0 + step_v * 0.5
			points.append(apex)
			out.append(points)
	return out


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var spikes := pyramids()
	_build_mesh(spikes)
	if Engine.is_editor_hint():
		return
	_set_shapes(Layers.HAZARD, spikes, -1)
	_set_shapes(Layers.HAZARD_FLAT_Z, spikes, Vector3.AXIS_Z)
	_set_shapes(Layers.HAZARD_FLAT_X, spikes, Vector3.AXIS_X)
	# The editor's click target (if it has one) follows the size.
	var pick := get_node_or_null("EditorPick")
	if pick != null:
		((pick.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = size


func _build_mesh(spikes: Array[PackedVector3Array]) -> void:
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in spikes:
		var apex := p[4]
		var center := (p[0] + p[2]) * 0.5
		for k in 4:
			var a := p[k]
			var b := p[(k + 1) % 4]
			# Wind each side so it faces outward (away from the base's center).
			var outward := ((a + b) * 0.5 - center)
			# UVs: base corners at (0, 0) and (1, 0), tip at (0.5, 1), for the shine streak.
			var first := a
			var second := b
			if (b - a).cross(apex - a).dot(outward) < 0.0:
				first = b
				second = a
			st.set_uv(Vector2(0, 0))
			st.add_vertex(first)
			st.set_uv(Vector2(1, 0))
			st.add_vertex(second)
			st.set_uv(Vector2(0.5, 1))
			st.add_vertex(apex)
	st.generate_normals()
	var mesh := st.commit()
	var steel := ShaderMaterial.new()
	steel.shader = SHADER
	mesh.surface_set_material(0, steel)
	_mesh_instance.mesh = mesh


## One hazard body per layer: the pyramids as they are (depth_axis -1), or each one stretched
## endlessly along `depth_axis` for the flat 2D views.
func _set_shapes(layer: int, spikes: Array[PackedVector3Array], depth_axis: int) -> void:
	var body: StaticBody3D = _bodies.get(layer)
	if body == null:
		body = StaticBody3D.new()
		body.name = "Hazard%d" % layer
		body.collision_layer = layer
		body.collision_mask = 0
		add_child(body)
		_bodies[layer] = body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	for p in spikes:
		var points := PackedVector3Array()
		if depth_axis == -1:
			points = p
		else:
			for q in p:
				for k: float in [-1.0, 1.0]:
					var stretched := q
					stretched[depth_axis] = k * Platform.FLAT_EXTENT
					points.append(stretched)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
