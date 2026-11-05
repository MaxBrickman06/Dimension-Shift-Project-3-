class_name Player
extends CharacterBody3D
## The player character. Moves freely in 3D; in 2D its depth is locked and it collides
## with the stretched "flat" copies of every platform instead of the real boxes.

const RADIUS: float = 0.4
const HEIGHT: float = 1.6

@export var move_speed: float = 6.0
@export var acceleration: float = 45.0
@export var jump_velocity: float = 7.5
@export var gravity: float = 22.0
## Grace period after walking off a ledge during which a jump still works.
@export var coyote_time: float = 0.1
## A jump pressed this long before landing still happens on landing.
@export var jump_buffer_time: float = 0.12

## Axis the camera looks along in 2D (Vector3.AXIS_X or AXIS_Z), or -1 while in 3D.
var flat_axis: int = -1
## The player's coordinate along flat_axis, held fixed while in 2D.
var locked_depth: float = 0.0
## Camera yaw, so "forward" and "right" follow the view.
var view_yaw: float = 0.0
## While true the player doesn't move (used during camera transitions).
var frozen: bool = false
## The platform currently under the player, or null when airborne.
var floor_platform: Platform = null

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _probe_shape: CapsuleShape3D

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.SOLID
	# A slightly smaller capsule for "would I be stuck here?" checks, so resting on a floor
	# or brushing a wall doesn't count as overlapping it.
	_probe_shape = CapsuleShape3D.new()
	_probe_shape.radius = RADIUS - 0.05
	_probe_shape.height = HEIGHT - 0.12


func _physics_process(delta: float) -> void:
	if frozen:
		return

	velocity.y -= gravity * delta
	if is_on_floor():
		_coyote = coyote_time
	else:
		_coyote -= delta

	_jump_buffer -= delta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
	if Input.is_action_just_released("jump") and velocity.y > 0.0:
		velocity.y *= 0.5  # Short hop when jump is released early.

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var right := Vector3(cos(view_yaw), 0.0, -sin(view_yaw))
	var forward := Vector3(-sin(view_yaw), 0.0, -cos(view_yaw))
	var wish: Vector3
	if is_flat():
		wish = right * input_dir.x
	else:
		wish = right * input_dir.x - forward * input_dir.y
	wish = wish.limit_length(1.0)

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(wish * move_speed, acceleration * delta)
	var v := Vector3(horizontal.x, velocity.y, horizontal.z)
	if is_flat():
		v[flat_axis] = 0.0
	velocity = v

	move_and_slide()

	if is_flat():
		var p := global_position
		p[flat_axis] = locked_depth
		global_position = p

	_update_floor_platform()
	_face(wish)


func is_flat() -> bool:
	return flat_axis != -1


func enter_flat(axis: int) -> void:
	flat_axis = axis
	locked_depth = global_position[axis]
	collision_mask = Layers.flat_mask(axis)
	var v := velocity
	v[axis] = 0.0
	velocity = v


func exit_flat() -> void:
	flat_axis = -1
	collision_mask = Layers.SOLID


## Moves the player without physics. Keeps velocity unless told otherwise.
func teleport(pos: Vector3, reset_velocity: bool = false) -> void:
	global_position = pos
	if reset_velocity:
		velocity = Vector3.ZERO
	if is_flat():
		locked_depth = pos[flat_axis]


## True if the player's body, placed at `pos`, would be inside anything on `mask`.
func overlaps_at(pos: Vector3, mask: int) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe_shape
	params.transform = Transform3D(Basis.IDENTITY, pos + Vector3.UP * (HEIGHT * 0.5))
	params.collision_mask = mask
	params.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


func _update_floor_platform() -> void:
	if not is_on_floor():
		floor_platform = null
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_normal().y < 0.7:
			continue
		var body := collision.get_collider() as Node
		if body != null and body.get_parent() is Platform:
			floor_platform = body.get_parent() as Platform
			return


func _face(direction: Vector3) -> void:
	if direction.length() < 0.1:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 0.25)
