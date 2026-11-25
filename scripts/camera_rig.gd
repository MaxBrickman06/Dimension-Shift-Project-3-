class_name CameraRig
extends Node3D
## Follows the player and handles the 3D <-> 2D camera transitions.
##
## The rig sits at the player and rotates (yaw, then pitch); the camera sits behind it.
## Flattening is a "dolly zoom": the field of view shrinks while the camera backs away so the
## player stays the same size on screen, until the view is nearly parallel and we swap to a
## true orthographic camera. Going back to 3D runs the same thing in reverse.
##
## On a round wall the flat view keeps turning: every frame the camera swings around the wall's
## axis so it stays on the line from the axis through the player, looking straight at the
## wall, like Mario Odyssey's 2D sections on towers.
##
## Gravity fields: yaw and pitch are measured in a "gravity frame" whose up is the player's up.
## In 3D the frame swings smoothly to a new gravity and the camera swings with it, staying behind
## the player like Mario Galaxy's camera. In 2D the frame turns at once and the view is kept
## exactly where it was, then rolls (turns about the view direction) until the new "down" is the
## bottom of the screen. When gravity points into the screen the 2D view is top-down: the frame's
## up is the view direction, so pitch is -90 degrees (looking straight down at the player).

## World units visible from the bottom to the top of the screen, in both modes.
const FRAME_HEIGHT: float = 12.0
const FOV_3D: float = 70.0
const FOV_FLAT: float = 2.5
const PITCH_3D: float = -0.38  # About -22 degrees: looking slightly down at the player.
const PITCH_MIN: float = -1.2
const PITCH_MAX: float = 0.35

@export var follow_speed: float = 10.0
@export var mouse_sensitivity: float = 0.003
@export var stick_sensitivity: float = 2.8
@export var flatten_time: float = 0.45
@export var rotate_time: float = 0.35
## How quickly the camera swings around a round wall to catch up with the player.
@export var wrap_follow_speed: float = 12.0

var target: Node3D
var yaw: float = 0.0
var pitch: float = PITCH_3D
## Turn about the view direction; eases back to zero (used when gravity changes in 2D).
var roll: float = 0.0
## The gravity frame (see the class notes) and the one it's swinging toward.
var frame: Quaternion = Quaternion.IDENTITY
var frame_target: Quaternion = Quaternion.IDENTITY
var is_flat: bool = false
## The round wall being orbited while the player is flattened onto it, or null.
var wrap_wall: RoundWall = null

var _fov: float = FOV_3D
var _transitioning: bool = false
var _tween: Tween
var _camera: Camera3D


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.near = 0.1
	_camera.far = 3000.0
	add_child(_camera)
	_camera.make_current()
	_apply()


func _process(delta: float) -> void:
	if target != null:
		var focus := target.global_position + target.global_basis.y * 1.0
		global_position = global_position.lerp(focus, 1.0 - exp(-follow_speed * delta))
	if wrap_wall != null and is_flat and not _transitioning and target != null:
		yaw = lerp_angle(yaw, wrap_yaw(target.global_position), 1.0 - exp(-wrap_follow_speed * delta))
	if not _transitioning:
		frame = frame.slerp(frame_target, 1.0 - exp(-6.0 * delta)) if not frame.is_equal_approx(frame_target) else frame_target
		roll = lerp_angle(roll, 0.0, 1.0 - exp(-7.0 * delta)) if absf(roll) > 0.001 else 0.0
	if not is_flat and not _transitioning:
		var stick: Vector2 = Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
		yaw -= stick.x * stick_sensitivity * delta
		pitch = _limit_pitch(pitch - stick.y * stick_sensitivity * delta)
		# After gravity turns the camera can be tipped past the normal limits: ease back in.
		pitch = lerpf(pitch, clampf(pitch, PITCH_MIN, PITCH_MAX), 1.0 - exp(-5.0 * delta))
	_apply()


## Clamps pitch to the normal range, but never pushes it further out of range than it already is.
func _limit_pitch(value: float) -> float:
	return clampf(value, minf(PITCH_MIN, pitch), maxf(PITCH_MAX, pitch))


func _unhandled_input(event: InputEvent) -> void:
	if is_flat or _transitioning:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		yaw -= motion.relative.x * mouse_sensitivity
		pitch = _limit_pitch(pitch - motion.relative.y * mouse_sensitivity)


## Instantly returns to the normal 3D view (used on respawn).
func reset_to_3d(new_yaw: float = 0.0) -> void:
	if _tween != null:
		_tween.kill()
	_transitioning = false
	is_flat = false
	wrap_wall = null
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_fov = FOV_3D
	yaw = new_yaw
	pitch = PITCH_3D
	roll = 0.0
	frame = Quaternion.IDENTITY
	frame_target = Quaternion.IDENTITY
	if target != null:
		global_position = target.global_position + Vector3.UP * 1.0
	_apply()


## Animates from 3D into a flat orthographic view looking along `target_yaw` (in the gravity
## frame). `target_pitch` is 0 for a side view, -PI/2 for top-down.
func transition_to_flat(target_yaw: float, target_pitch: float = 0.0) -> void:
	_transitioning = true
	_match_view(view_basis(), frame_target)  # Finish any gravity swing first, without a jump.
	var start_yaw := yaw
	var start_pitch := pitch
	var start_roll := roll
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(
		func(k: float) -> void:
			yaw = lerpf(start_yaw, target_yaw, k)
			pitch = lerpf(start_pitch, target_pitch, k)
			roll = lerpf(start_roll, 0.0, k)
			_fov = lerpf(FOV_3D, FOV_FLAT, k),
		0.0, 1.0, flatten_time)
	await _tween.finished
	yaw = target_yaw
	pitch = target_pitch
	roll = 0.0
	_fov = FOV_FLAT
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = FRAME_HEIGHT
	is_flat = true
	_transitioning = false
	_apply()


## Animates from 3D into the flat view of a round wall, then keeps orbiting it (see _process).
func transition_to_wrap(wall: RoundWall) -> void:
	var out := wall.radial(target.global_position)
	var target_yaw := atan2(out.x, out.z)
	await transition_to_flat(yaw + wrapf(target_yaw - yaw, -PI, PI))
	wrap_wall = wall


## The camera yaw that looks straight at `wrap_wall` through `pos`.
func wrap_yaw(pos: Vector3) -> float:
	var out := wrap_wall.radial(pos) if wrap_wall != null else Vector3.BACK
	return atan2(out.x, out.z)


## Animates from the flat view back to the normal 3D view.
func transition_to_3d() -> void:
	_transitioning = true
	is_flat = false
	wrap_wall = null
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_fov = FOV_FLAT
	_apply()
	var start_pitch := pitch  # 0 from a side view, -90 degrees from top-down.
	var start_roll := roll
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(
		func(k: float) -> void:
			pitch = lerpf(start_pitch, PITCH_3D, k)
			roll = lerpf(start_roll, 0.0, k)
			_fov = lerpf(FOV_FLAT, FOV_3D, k),
		0.0, 1.0, flatten_time)
	await _tween.finished
	pitch = PITCH_3D
	roll = 0.0
	_fov = FOV_3D
	_transitioning = false
	_apply()


## Turns the flat view to a new side, staying orthographic the whole time.
func rotate_flat(target_yaw: float) -> void:
	_transitioning = true
	var start_yaw := yaw
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(
		func(k: float) -> void:
			yaw = lerpf(start_yaw, target_yaw, k),
		0.0, 1.0, rotate_time)
	await _tween.finished
	yaw = target_yaw
	_transitioning = false
	_apply()


## Gravity changed: `new_up` is the player's new up. See the class notes.
func set_gravity(new_up: Vector3) -> void:
	var old_up := Basis(frame_target) * Vector3.UP
	if old_up.is_equal_approx(new_up):
		return
	var current := view_basis()
	var axis := old_up.cross(new_up)
	if axis.length() < 0.001:
		# Flipped upside down: turn about the view direction, so what's ahead stays ahead
		# (and in 2D the view keeps looking the same way).
		axis = -current.z - old_up * (-current.z).dot(old_up)
		if axis.length() < 0.01:
			axis = current.x - old_up * current.x.dot(old_up)
	axis = axis.normalized()
	frame_target = (Quaternion(axis, old_up.signed_angle_to(new_up, axis)) * frame_target).normalized()
	if is_flat:
		# In 2D the frame turns at once and the view stays put; roll eases it.
		_match_view(current, frame_target)


## Sets frame = `new_frame` and picks yaw, pitch and roll so the camera faces exactly as `view`.
## Looking straight along up or down (top-down), any roll is folded into yaw so roll stays 0.
func _match_view(view: Basis, new_frame: Quaternion) -> void:
	frame = new_frame
	var local := Basis(new_frame.inverse()) * view.orthonormalized()
	var euler := local.get_euler(EULER_ORDER_YXZ)
	var new_yaw: float = euler.y
	var new_pitch: float = euler.x
	var new_roll: float = euler.z
	var look := -local.z
	if absf(look.y) > 0.999:
		var s := signf(look.y)
		new_pitch = s * PI * 0.5
		new_yaw = atan2(s * local.y.x, s * local.y.z)
		new_roll = 0.0
	yaw = yaw + wrapf(new_yaw - yaw, -PI, PI)  # Keep yaw continuous (whole turns don't matter).
	pitch = new_pitch
	roll = new_roll
	_apply()


## The camera's orientation in the world.
func view_basis() -> Basis:
	return Basis(frame) * Basis.from_euler(Vector3(pitch, yaw, roll))


## The direction the camera looks.
func look_dir() -> Vector3:
	return -view_basis().z


## The player's up according to the camera (the gravity frame it's heading to).
func up_vector() -> Vector3:
	return Basis(frame_target) * Vector3.UP


func _apply() -> void:
	basis = view_basis()
	_camera.fov = _fov
	# Distance that keeps FRAME_HEIGHT world units filling the screen at this field of view.
	var distance := FRAME_HEIGHT / (2.0 * tan(deg_to_rad(_fov) * 0.5))
	_camera.position = Vector3(0.0, 0.0, _pull_in(distance))


## In 3D under turned gravity the old floor is often right behind the camera (standing on a wall,
## the camera sits "below" you), so if level geometry is between the player and the camera, the
## camera moves in to just in front of it, like Mario Galaxy's. Under normal gravity the camera
## behaves as it always has.
func _pull_in(distance: float) -> float:
	if is_flat or _transitioning or frame.is_equal_approx(Quaternion.IDENTITY) or not is_inside_tree():
		return distance
	const MARGIN: float = 0.3
	var from := global_position
	var to := from + global_basis.z * distance
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.SOLID)
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return distance
	return maxf(from.distance_to(hit["position"]) - MARGIN, 0.6)
