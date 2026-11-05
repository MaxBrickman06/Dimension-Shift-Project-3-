@tool
class_name Platform
extends Node3D
## An axis-aligned box the player can stand on, in both 3D and 2D.
##
## At runtime it builds three collision bodies (see Layers) so the dimension switch works
## automatically, and keeps them in sync if the size changes (the level editor resizes live).
## Keep platforms unrotated: the 2D collision and depth logic assume axis-aligned boxes.

## How far the 2D collision is stretched along the depth axis. Large enough to cover any level.
const FLAT_EXTENT: float = 1000.0

@export var size: Vector3 = Vector3(4.0, 1.0, 4.0):
	set(value):
		size = value.max(Vector3(0.25, 0.25, 0.25))
		_rebuild_mesh()
		_update_shapes()

@export var color: Color = Color(0.55, 0.6, 0.7):
	set(value):
		color = value
		_rebuild_mesh()

var _mesh_instance: MeshInstance3D
var _solid_shape: BoxShape3D
var _flat_z_shape: BoxShape3D
var _flat_x_shape: BoxShape3D


func _ready() -> void:
	_rebuild_mesh()
	if Engine.is_editor_hint():
		return
	_solid_shape = _add_body("Solid", Layers.SOLID)
	_flat_z_shape = _add_body("FlatZ", Layers.FLAT_Z)
	_flat_x_shape = _add_body("FlatX", Layers.FLAT_X)
	_update_shapes()


## The platform's box in world space.
func get_world_aabb() -> AABB:
	return AABB(global_position - size * 0.5, size)


func _add_body(body_name: String, layer: int) -> BoxShape3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	return box


func _update_shapes() -> void:
	if _solid_shape == null:
		return
	_solid_shape.size = size
	_flat_z_shape.size = Vector3(size.x, size.y, FLAT_EXTENT)
	_flat_x_shape.size = Vector3(FLAT_EXTENT, size.y, size.z)


func _rebuild_mesh() -> void:
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance)
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	mesh.material = material
	_mesh_instance.mesh = mesh
