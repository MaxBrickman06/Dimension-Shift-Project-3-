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
		var focus := target.global_position + Vector3.UP * 1.0
		global_position = global_position.lerp(focus, 1.0 - exp(-follow_speed * delta))
	if wrap_wall != null and is_flat and not _transitioning and target != null:
		yaw = lerp_angle(yaw, wrap_yaw(target.global_position), 1.0 - exp(-wrap_follow_speed * delta))
	if not is_flat and not _transitioning:
		var stick: Vector2 = Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
		yaw -= stick.x * stick_sensitivity * delta
		pitch = clampf(pitch - stick.y * stick_sensitivity * delta, PITCH_MIN, PITCH_MAX)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if is_flat or _transitioning:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		yaw -= motion.relative.x * mouse_sensitivity
		pitch = clampf(pitch - motion.relative.y * mouse_sensitivity, PITCH_MIN, PITCH_MAX)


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
	if target != null:
		global_position = target.global_position + Vector3.UP * 1.0
	_apply()


## Animates from 3D into a flat orthographic side view looking along `target_yaw`.
func transition_to_flat(target_yaw: float) -> void:
	_transitioning = true
	var start_yaw := yaw
	var start_pitch := pitch
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(
		func(k: float) -> void:
			yaw = lerpf(start_yaw, target_yaw, k)
			pitch = lerpf(start_pitch, 0.0, k)
			_fov = lerpf(FOV_3D, FOV_FLAT, k),
		0.0, 1.0, flatten_time)
	await _tween.finished
	yaw = target_yaw
	pitch = 0.0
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
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(
		func(k: float) -> void:
			pitch = lerpf(0.0, PITCH_3D, k)
			_fov = lerpf(FOV_FLAT, FOV_3D, k),
		0.0, 1.0, flatten_time)
	await _tween.finished
	pitch = PITCH_3D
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


func _apply() -> void:
	rotation = Vector3(pitch, yaw, 0.0)
	_camera.fov = _fov
	# Distance that keeps FRAME_HEIGHT world units filling the screen at this field of view.
	var distance := FRAME_HEIGHT / (2.0 * tan(deg_to_rad(_fov) * 0.5))
	_camera.position = Vector3(0.0, 0.0, distance)
