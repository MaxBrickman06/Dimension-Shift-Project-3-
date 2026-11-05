@tool
class_name Platform
extends Node3D
## An axis-aligned box the player can stand on, in both 3D and 2D.
##
## At runtime it builds three collision bodies (see Layers) so the dimension switch works
## automatically, and keeps them in sync if the size changes (the level editor resizes live).
## Keep platforms unrotated: the 2D collision and depth logic assume axis-aligned boxes.
##
## A platform with a non-zero `move_offset` is a moving platform: during play it slides from its
## start position to start + move_offset and back, taking `move_time` seconds each way and easing
## in and out at the ends. Its collision bodies are then AnimatableBody3Ds, so the physics engine
## carries a player standing on it (in 3D and in the flat 2D view). In the level editor and in
## thumbnails it stays put and shows a see-through "ghost" at the far end of its path instead.

## How far the 2D collision is stretched along the depth axis. Large enough to cover any level.
const FLAT_EXTENT: float = 1000.0

@export var size: Vector3 = Vector3(4.0, 1.0, 4.0):
	set(value):
		size = value.max(Vector3(0.25, 0.25, 0.25))
		_rebuild_mesh()
		_rebuild_ghost()
		_update_shapes()

@export var color: Color = Color(0.55, 0.6, 0.7):
	set(value):
		color = value
		_rebuild_mesh()
		_rebuild_ghost()

## How far the platform travels from its start position (zero = it doesn't move).
@export var move_offset: Vector3 = Vector3.ZERO:
	set(value):
		move_offset = value
		_rebuild_ghost()

## Seconds to travel one way along move_offset.
@export var move_time: float = 3.0:
	set(value):
		move_time = maxf(value, 0.2)

## True while the level is being played (set by LevelBuilder before the platform is added).
## Moving platforms only move when this is on.
var animate: bool = false
## How far the platform moved in its latest physics step (zero for platforms that don't move).
var last_delta: Vector3 = Vector3.ZERO

var _start_position: Vector3
var _time: float = 0.0
var _mesh_instance: MeshInstance3D
var _ghost: MeshInstance3D
var _solid_shape: BoxShape3D
var _flat_z_shape: BoxShape3D
var _flat_x_shape: BoxShape3D


func _ready() -> void:
	_rebuild_mesh()
	_rebuild_ghost()
	_start_position = position
	set_physics_process(animate and is_moving())
	if Engine.is_editor_hint():
		return
	_solid_shape = _add_body("Solid", Layers.SOLID)
	_flat_z_shape = _add_body("FlatZ", Layers.FLAT_Z)
	_flat_x_shape = _add_body("FlatX", Layers.FLAT_X)
	_update_shapes()


func is_moving() -> bool:
	return move_offset.length_squared() > 0.0001


## Where the platform is `seconds` into its back-and-forth trip, relative to its start.
func offset_at(seconds: float) -> Vector3:
	var phase := fmod(seconds, move_time * 2.0) / move_time  # 0..2: there and back.
	var k := phase if phase <= 1.0 else 2.0 - phase
	return move_offset * (0.5 - 0.5 * cos(PI * k))  # Eases in and out at both ends.


func _physics_process(delta: float) -> void:
	_time += delta
	var before := global_position
	position = _start_position + offset_at(_time)
	last_delta = global_position - before


## The platform's box in world space.
func get_world_aabb() -> AABB:
	return AABB(global_position - size * 0.5, size)


func _add_body(body_name: String, layer: int) -> BoxShape3D:
	# Moving platforms use AnimatableBody3D so the physics engine knows their velocity and
	# carries whoever stands on them; sync_to_physics moves them in step with the physics frame.
	var body: PhysicsBody3D
	if animate and is_moving():
		var animatable := AnimatableBody3D.new()
		animatable.sync_to_physics = false
		body = animatable
	else:
		body = StaticBody3D.new()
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


## The see-through copy at the far end of a moving platform's path, with a line along the path.
## Only shown while not animating (the level editor and thumbnails).
func _rebuild_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if animate or not is_moving() or not is_inside_tree():
		return
	_ghost = MeshInstance3D.new()
	_ghost.name = "MoveGhost"
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color, 0.35)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = material
	_ghost.mesh = box
	_ghost.position = move_offset
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var line := ImmediateMesh.new()
	var line_material := StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(1, 1, 1, 0.8)
	line_material.no_depth_test = true
	line.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
	line.surface_add_vertex(-move_offset)
	line.surface_add_vertex(Vector3.ZERO)
	line.surface_end()
	var line_instance := MeshInstance3D.new()
	line_instance.mesh = line
	_ghost.add_child(line_instance)
	add_child(_ghost)
