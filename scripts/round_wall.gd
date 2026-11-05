@tool
class_name RoundWall
extends Node3D
## A round wall (an upright cylinder). Pressing F right next to one flattens the player onto its
## curved surface instead of into the usual flat 2D view: the player then runs around the wall
## and the camera orbits with them (see WrapSpace and main.gd).
##
## In 3D it is a solid cylinder. In the normal flat 2D view it behaves like any platform: its
## side-on silhouette (a rectangle) is stretched endlessly along the depth axis.

@export var radius: float = 2.5:
	set(value):
		radius = maxf(value, 0.5)
		_rebuild_mesh()
		_update_shapes()

@export var height: float = 6.0:
	set(value):
		height = maxf(value, 0.5)
		_rebuild_mesh()
		_update_shapes()

@export var color: Color = Color(0.62, 0.58, 0.72):
	set(value):
		color = value
		_rebuild_mesh()

var _mesh_instance: MeshInstance3D
var _solid_shape: CylinderShape3D
var _flat_z_shape: BoxShape3D
var _flat_x_shape: BoxShape3D


func _ready() -> void:
	_rebuild_mesh()
	if Engine.is_editor_hint():
		return
	var solid := _add_body("Solid", Layers.SOLID)
	_solid_shape = CylinderShape3D.new()
	(solid.get_child(0) as CollisionShape3D).shape = _solid_shape
	_flat_z_shape = BoxShape3D.new()
	(_add_body("FlatZ", Layers.FLAT_Z).get_child(0) as CollisionShape3D).shape = _flat_z_shape
	_flat_x_shape = BoxShape3D.new()
	(_add_body("FlatX", Layers.FLAT_X).get_child(0) as CollisionShape3D).shape = _flat_x_shape
	_update_shapes()


## Height of the bottom and top faces, in world space.
func bottom() -> float:
	return global_position.y - height * 0.5


func top() -> float:
	return global_position.y + height * 0.5


## The wall's bounding box in world space.
func get_world_aabb() -> AABB:
	var half := Vector3(radius, height * 0.5, radius)
	return AABB(global_position - half, half * 2.0)


## Horizontal unit vector pointing from the wall's axis out toward `pos`.
func radial(pos: Vector3) -> Vector3:
	var d := Vector3(pos.x - global_position.x, 0.0, pos.z - global_position.z)
	return d.normalized() if d.length() > 0.001 else Vector3.BACK


## Angle of `pos` around the wall, in radians: 0 is south (+Z), PI/2 is east (+X).
func angle_of(pos: Vector3) -> float:
	return atan2(pos.x - global_position.x, pos.z - global_position.z)


## How far `pos` is from the wall's surface, measured horizontally (negative = inside it).
func surface_distance(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length() - radius


## `pos` moved straight toward or away from the axis so it sits at distance `r` from it.
func project_to_radius(pos: Vector3, r: float) -> Vector3:
	var out := global_position + radial(pos) * r
	out.y = pos.y
	return out


func _add_body(body_name: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	body.add_child(CollisionShape3D.new())
	add_child(body)
	return body


func _update_shapes() -> void:
	if _solid_shape == null:
		return
	_solid_shape.radius = radius
	_solid_shape.height = height
	_flat_z_shape.size = Vector3(radius * 2.0, height, Platform.FLAT_EXTENT)
	_flat_x_shape.size = Vector3(Platform.FLAT_EXTENT, height, radius * 2.0)


func _rebuild_mesh() -> void:
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 48
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	mesh.material = material
	_mesh_instance.mesh = mesh
