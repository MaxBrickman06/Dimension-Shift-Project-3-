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
## On ice, speeding up and slowing down happen this many times as fast as normal: you take
## ages to get going, can barely steer, and slide a long way after letting go.
@export var ice_grip: float = 0.04
## On ice, top speed is this many times normal (slipping and sliding, you go faster).
@export var ice_speed: float = 1.25
## On honey, top speed is this fraction of normal.
@export var honey_speed: float = 0.3
## Jumping from honey launches at this fraction of the normal jump speed
## (height goes with its square: 0.55 gives about 30% of the height).
@export var honey_jump: float = 0.55
## Landing on honey keeps only this fraction of your speed along the ground: it grabs you.
@export var honey_landing_keep: float = 0.2
## A one-way platform is solid only while the player's feet are no more than this far below
## its top (so standing on one that's rising doesn't drop you through it).
const ONE_WAY_TOLERANCE: float = 0.12

## The mid-air jump from the double jump power-up launches at this fraction of a normal jump.
@export var double_jump_strength: float = 0.95

signal double_jumped

## Axis the camera looks along in 2D (Vector3.AXIS_X or AXIS_Z), or -1 while in 3D.
var flat_axis: int = -1
## The player's coordinate along flat_axis, held fixed while in 2D.
var locked_depth: float = 0.0
## The camera's orientation (world space), so "forward" and "right" follow the view. Main copies
## it from the CameraRig every physics frame.
var view_basis: Basis = Basis.IDENTITY
## Which way gravity pulls: a unit vector along a world axis. Normally straight down; gravity
## fields change it (see GravityField and set_gravity()). The body turns so its feet point this way.
var gravity_dir: Vector3 = Vector3.DOWN
## While true the player doesn't move (used during camera transitions).
var frozen: bool = false
## The platform currently under the player, or null when airborne.
var floor_platform: Platform = null
## The last platform the player stood on (kept in mid-air). Leaving 2D in mid-air uses it to
## pick which depth to come back at when several platforms line up under the player.
var last_floor_platform: Platform = null
## The round wall currently under the player (standing on its top), or null.
var floor_round_wall: RoundWall = null

## The round wall the player is flattened onto, or null. See WrapSpace.
var wrap_wall: RoundWall = null
## While wrapped, the player is held at this distance from the wall's axis.
var wrap_radius: float = 0.0
## While wrapped, the real platform (or round wall) whose wrapped copy the player stands on.
var wrap_floor_source: Node3D = null
## True once the double jump power-up has been picked up (for the rest of the level).
var has_double_jump: bool = false
## True after the mid-air jump has been used; landing gives it back.
var air_jump_used: bool = false

var _coyote: float = 0.0
## Surface of the last thing stood on, so a coyote-time jump just off honey is still weak.
var _last_floor_surface: String = Platform.NORMAL
var _jump_buffer: float = 0.0
var _was_on_floor: bool = false
## Sounds: the looping hiss of sliding on ice, and time until the next squelch on honey.
var _ice_hiss: AudioStreamPlayer
var _honey_step_timer: float = 0.0
## Honey squelches come this often while moving on it (seconds).
const HONEY_STEP_TIME: float = 0.3
var _probe_shape: CapsuleShape3D
## The middle of the body, well inside the capsule's surface: a moving platform reaching this
## far into the player means they're being crushed, not just stood on or brushed against.
var _core_shape: CapsuleShape3D
## Leftover tilt of the body's look after gravity turns, eased away so the turn looks smooth
## (the collision turns at once).
var _tilt: Quaternion = Quaternion.IDENTITY
var _face_yaw: float = 0.0
## The body colour from apply_look (mask holes show it).
var _body_color: Color = Color(0.95, 0.45, 0.25)

@onready var _visual: Node3D = $Visual
@onready var _face_label: Label3D = $Visual/Head/Face


func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.SOLID
	# A slightly smaller capsule for "would I be stuck here?" checks, so resting on a floor
	# or brushing a wall doesn't count as overlapping it.
	_probe_shape = CapsuleShape3D.new()
	_probe_shape.radius = RADIUS - 0.05
	_probe_shape.height = HEIGHT - 0.12
	_core_shape = CapsuleShape3D.new()
	_core_shape.radius = RADIUS - 0.2
	_core_shape.height = HEIGHT - 0.3
	up_direction = up()
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		apply_look(settings.face, settings.face_turns, settings.player_color)
		apply_outfits(settings.equipped, settings.item_colors, settings.cap_letter)


## The player's look from the Character menu: `face` (up to 3 characters) written on the front of
## the head, turned `turns` quarter turns clockwise, and the body and head in `body_color`.
func apply_look(face: String, turns: int, body_color: Color) -> void:
	_face_label.text = face
	# Three characters don't fit across the head at full size.
	_face_label.pixel_size = 0.0055 if face.length() <= 2 else 0.0042
	_face_label.rotation.z = -posmod(turns, 4) * PI * 0.5
	_body_color = body_color
	var material := StandardMaterial3D.new()
	material.albedo_color = body_color
	material.roughness = 0.6
	for part: MeshInstance3D in [$Visual/Body, $Visual/Head]:
		part.material_override = material
	# A light face colour on a dark body, so it can always be read.
	_face_label.modulate = Color(0.95, 0.95, 0.95) if body_color.get_luminance() < 0.33 else Color(0.08, 0.08, 0.1)


## Dresses the player in the Store items `ids` (see Outfits), replacing what they wore before,
## in their `colors` (item id -> colours; defaults otherwise) with the letter cap's `letter`.
## A mask replaces the face; mask holes show the body colour (call apply_look first).
func apply_outfits(ids: PackedStringArray, colors: Dictionary = {}, letter: String = Outfits.DEFAULT_LETTER) -> void:
	_face_label.visible = not Array(ids).any(func(id: String) -> bool: return Outfits.ITEMS[id]["slot"] == "mask")
	for old in $Visual.get_children():
		if old.is_in_group(&"outfit"):
			old.queue_free()
	for id in ids:
		var item := Outfits.build(id, colors.get(id, []), _body_color, letter)
		item.add_to_group(&"outfit")
		$Visual.add_child(item)


## Paints the whole body (head included) with `material` (used for the red flash on spikes).
func tint(material: Material) -> void:
	for part: MeshInstance3D in [$Visual/Body, $Visual/Head]:
		part.material_override = material


func _physics_process(delta: float) -> void:
	if frozen:
		# Camera transitions freeze the player; keep riding a moving platform meanwhile.
		if floor_platform != null and is_instance_valid(floor_platform):
			global_position += floor_platform.last_delta
		_update_ice_hiss(0.0, delta)
		return

	if is_wrapped():
		_ride_wrapped_platform()

	var up_dir := up()
	var top_down := is_top_down()
	# Top-down (in 2D with gravity pulling into the screen): nothing pulls you around the screen,
	# every wall is a wall, and there's nothing to jump off.
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if top_down else CharacterBody3D.MOTION_MODE_GROUNDED
	if not top_down:
		velocity += gravity_dir * gravity * delta
	if is_on_floor():
		_coyote = coyote_time
		_last_floor_surface = floor_surface()
		air_jump_used = false
	else:
		_coyote -= delta

	_jump_buffer -= delta
	if top_down:
		_jump_buffer = 0.0
		_coyote = 0.0
	elif Input.is_action_just_pressed("jump"):
		if _coyote <= 0.0 and has_double_jump and not air_jump_used:
			# Double jump: a fresh, full-strength jump in mid-air (honey doesn't weaken it).
			_set_rise(jump_velocity * double_jump_strength)
			_sound("double_jump", -2.0, 0.05)
			air_jump_used = true
			_jump_buffer = 0.0
			_double_jump_puff()
			double_jumped.emit()
		else:
			_jump_buffer = jump_buffer_time
	if _jump_buffer > 0.0 and _coyote > 0.0:
		_set_rise(jump_velocity * (honey_jump if _last_floor_surface == Platform.HONEY else 1.0))
		if _last_floor_surface == Platform.HONEY:
			_sound("honey_jump", 0.0, 0.08)
		else:
			_sound("jump", -4.0, 0.06)
		_jump_buffer = 0.0
		_coyote = 0.0
	if Input.is_action_just_released("jump") and velocity.dot(up_dir) > 0.0 and not top_down:
		_set_rise(velocity.dot(up_dir) * 0.5)  # Short hop when jump is released early.

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish: Vector3
	if is_wrapped():
		wish = wrap_tangent() * input_dir.x
	elif top_down:
		# Left / right and up / down on screen.
		wish = _screen_dir(view_basis.x) * input_dir.x - _screen_dir(view_basis.y) * input_dir.y
	elif is_flat():
		wish = _screen_dir(view_basis.x) * input_dir.x
	else:
		var right := _ground_right()
		var forward := up_dir.cross(right)
		wish = right * input_dir.x + forward * -input_dir.y
	wish = wish.limit_length(1.0)

	var accel := acceleration * surface_grip()
	var top_speed := move_speed * surface_speed()
	if is_wrapped():
		# Only speed along the wall matters; its direction is re-aimed every frame so the
		# player follows the curve instead of flying off along a straight line.
		var tangent := wrap_tangent()
		var speed := Vector3(velocity.x, 0.0, velocity.z).dot(tangent)
		speed = move_toward(speed, input_dir.x * top_speed, accel * delta)
		velocity = tangent * speed + Vector3.UP * velocity.y
	elif top_down:
		var planar := velocity
		planar[flat_axis] = 0.0
		velocity = planar.move_toward(wish * top_speed, accel * delta)
	else:
		# Split into "along the ground" and "up / down" (whichever way gravity points).
		var rise := velocity.dot(up_dir)
		var horizontal := velocity - up_dir * rise
		horizontal = horizontal.move_toward(wish * top_speed, accel * delta)
		var v := horizontal + up_dir * rise
		if is_flat():
			v[flat_axis] = 0.0
		velocity = v

	_update_one_way(bottom_y())
	var landing_speed := -velocity.dot(up())  # How fast we're falling, for the landing thump.
	move_and_slide()

	if is_flat():
		var p := global_position
		p[flat_axis] = locked_depth
		global_position = p
	elif is_wrapped():
		global_position = wrap_wall.project_to_radius(global_position, wrap_radius)

	_update_floor_platform()
	if is_on_floor() and not _was_on_floor and landing_speed > 3.0:
		if floor_surface() == Platform.HONEY:
			_sound("honey_step_%d" % (randi() % 3), 0.0, 0.05)
		else:
			_sound("land", linear_to_db(clampf(landing_speed / 14.0, 0.3, 1.0)) - 3.0, 0.08)
	_play_surface_sounds(delta)
	if is_on_floor() and not _was_on_floor and floor_surface() == Platform.HONEY:
		# Honey grabs you as you land: most of your speed along the ground is gone at once.
		var rise_now := velocity.dot(up())
		velocity = (velocity - up() * rise_now) * honey_landing_keep + up() * rise_now
	_was_on_floor = is_on_floor()
	_face(wish)
	_tilt = _tilt.slerp(Quaternion.IDENTITY, 1.0 - exp(-10.0 * delta))
	_apply_visual()


## Plays a sound effect through the Sfx autoload (if there is one).
func _sound(sound_name: String, volume_db: float = 0.0, pitch_jitter: float = 0.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(sound_name, volume_db, 1.0, pitch_jitter)


## Sounds of the ground underfoot: the ice hiss follows how fast you slide on ice, and honey
## squelches every so often while you move on it.
func _play_surface_sounds(delta: float) -> void:
	var speed := (velocity - up() * velocity.dot(up())).length()
	var surface := floor_surface()
	_update_ice_hiss(speed if surface == Platform.ICE else 0.0, delta)
	if surface == Platform.HONEY and speed > 0.3:
		_honey_step_timer -= delta
		if _honey_step_timer <= 0.0:
			_honey_step_timer = HONEY_STEP_TIME
			_sound("honey_step_%d" % (randi() % 3), -5.0, 0.1)
	else:
		_honey_step_timer = 0.0


## Fades the ice-sliding hiss toward the loudness and pitch that go with `speed`.
func _update_ice_hiss(speed: float, delta: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	if _ice_hiss == null:
		if speed <= 0.2:
			return
		_ice_hiss = sfx.loop_player("ice_slide", -80.0)
		add_child(_ice_hiss)
		_ice_hiss.play()
	var target := clampf(speed / (move_speed * ice_speed), 0.0, 1.0)
	var current := db_to_linear(_ice_hiss.volume_db)
	var level := move_toward(current, target * 0.9, delta * 3.0)
	_ice_hiss.volume_db = linear_to_db(maxf(level, 0.0001))
	_ice_hiss.pitch_scale = 0.8 + 0.4 * target


## "Up" for the player: the opposite of gravity.
func up() -> Vector3:
	return -gravity_dir


## The middle of the player's body.
func center() -> Vector3:
	return global_position + up() * (HEIGHT * 0.5)


## The lowest point of the body in world height (the feet, unless gravity is turned).
func bottom_y() -> float:
	var u := up()
	return center().y - absf(u.y) * HEIGHT * 0.5 - (1.0 - absf(u.y)) * RADIUS


## True in 2D while gravity pulls into (or out of) the screen: the flat view becomes a top-down
## game. You move freely around the screen; platforms and walls seen from the side are the walls
## of a maze, and the empty background is the ground you walk on. There's no jumping.
func is_top_down() -> bool:
	return is_flat() and absf(gravity_dir[flat_axis]) > 0.5


## Turns gravity to `dir` (a unit vector along a world axis). The body swings round its middle so
## its feet point the new way, keeping its speed (like jumping into a gravity field in Mario Galaxy).
func set_gravity(dir: Vector3) -> void:
	if dir.is_equal_approx(gravity_dir):
		return
	var middle := center()
	var old_basis := global_basis
	gravity_dir = dir
	up_direction = up()
	global_basis = basis_for_up(up())
	global_position = middle - up() * (HEIGHT * 0.5)
	if is_flat():
		locked_depth = global_position[flat_axis]
	# Look the way it did a moment ago, then ease into the new pose.
	_tilt = (global_basis.inverse() * old_basis).get_rotation_quaternion() * _tilt
	_coyote = 0.0
	floor_platform = null
	floor_round_wall = null
	_apply_visual()


## Back to normal gravity at once, with no easing (used when respawning).
func reset_gravity() -> void:
	set_gravity(Vector3.DOWN)
	_tilt = Quaternion.IDENTITY
	_apply_visual()


## A rotation whose +Y points along `up_vec` (a unit vector along a world axis).
static func basis_for_up(up_vec: Vector3) -> Basis:
	if up_vec.is_equal_approx(Vector3.UP):
		return Basis.IDENTITY
	if up_vec.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, up_vec))


## Sets the speed along "up" (whichever way that is), keeping the rest.
func _set_rise(speed: float) -> void:
	var u := up()
	velocity += u * (speed - velocity.dot(u))


## In 3D: the camera's "right", laid flat on the ground the player stands on.
func _ground_right() -> Vector3:
	var u := up()
	var right := view_basis.x - u * view_basis.x.dot(u)
	if right.length() < 0.1:
		# Looking along the ground's "right": use the camera's up instead.
		right = u.cross(view_basis.y - u * view_basis.y.dot(u))
	return right.normalized() if right.length() > 0.001 else Vector3.RIGHT


## In 2D: the world axis (either way) closest to a camera direction `v`, leaving out the depth axis
## and, unless top-down, the up / down axis.
func _screen_dir(v: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_dot := 0.0
	for axis in 3:
		if axis == flat_axis or (not is_top_down() and absf(gravity_dir[axis]) > 0.5):
			continue
		var unit := Vector3.ZERO
		unit[axis] = 1.0
		var d := v.dot(unit)
		if absf(d) > absf(best_dot):
			best_dot = d
			best = unit * signf(d)
	return best


## The surface of whatever the player is standing on (Platform.NORMAL when not on a platform),
## or "" in mid-air. In 2D and on round walls this is the platform whose copy is underfoot.
func floor_surface() -> String:
	if not is_on_floor():
		return ""
	var source: Node = wrap_floor_source if is_wrapped() else floor_platform
	if not is_instance_valid(source):  # Freed when the level is being unloaded.
		return Platform.NORMAL
	return (source as Platform).surface if source is Platform else Platform.NORMAL


## Top speed on the current surface, as a fraction of normal (slower on honey, faster on ice).
func surface_speed() -> float:
	match floor_surface():
		Platform.HONEY:
			return honey_speed
		Platform.ICE:
			return ice_speed
	return 1.0


## How much grip the current surface gives (1 = normal). Mid-air control is normal.
func surface_grip() -> float:
	return ice_grip if floor_surface() == Platform.ICE else 1.0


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


func is_wrapped() -> bool:
	return wrap_wall != null


## Flattens onto a round wall: the player runs around it at distance `radius` from its axis and
## collides with the wall's WrapSpace instead of the real level.
func enter_wrap(wall: RoundWall, radius: float) -> void:
	wrap_wall = wall
	wrap_radius = radius
	collision_mask = Layers.WRAP
	global_position = wall.project_to_radius(global_position, radius)
	var tangent := wrap_tangent()
	velocity = tangent * Vector3(velocity.x, 0.0, velocity.z).dot(tangent) + Vector3.UP * velocity.y


func exit_wrap() -> void:
	wrap_wall = null
	wrap_floor_source = null
	collision_mask = Layers.SOLID


## While wrapped and standing on a moving platform's band, moves the player around the wall
## and up or down by as much as the platform moved, so they ride it like in 3D.
func _ride_wrapped_platform() -> void:
	var source := wrap_floor_source as Platform
	if source == null or not is_on_floor() or not source.is_moving():
		return
	var center := source.get_world_aabb().get_center()
	var turn := wrapf(wrap_wall.angle_of(center) - wrap_wall.angle_of(center - source.last_delta), -PI, PI)
	var angle := wrap_wall.angle_of(global_position) + turn
	var pos := wrap_wall.global_position + Vector3(sin(angle), 0.0, cos(angle)) * wrap_radius
	pos.y = global_position.y + source.last_delta.y
	global_position = pos


## While wrapped: the direction along the wall that is "right" on screen.
func wrap_tangent() -> Vector3:
	return Vector3.UP.cross(wrap_wall.radial(global_position))


## The gap from the middle of the player's body to `point`, ignoring depth the way the current
## view does: in 2D the depth axis doesn't count, and on a round wall only the angle around the
## wall and the height count. Pickups, the goal and fields use it to decide "touching".
##
## On a round wall the sideways part is the distance *around* the wall (angle difference times
## the player's circle), not a straight line: something on the far side of the cylinder is half a
## lap away, so it can't be reached through the wall.
func screen_offset(point: Vector3) -> Vector3:
	var offset := center() - point
	if is_flat():
		offset[flat_axis] = 0.0
	elif is_wrapped():
		var turn := wrapf(wrap_wall.angle_of(global_position) - wrap_wall.angle_of(point), -PI, PI)
		offset = wrap_tangent() * (turn * wrap_radius) + Vector3.UP * offset.y
	return offset


## A ring of air that bursts out under the player's feet on a double jump.
func _double_jump_puff() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.35
	torus.outer_radius = 0.45
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(DoubleJumpPickup.COLOR, 0.8)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	torus.material = material
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_basis = global_basis  # Flat against whatever counts as the ground.
	ring.global_position = global_position + up() * 0.1
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(2.5, 1.0, 2.5), 0.35)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(ring.queue_free)


## Moves the player without physics. Keeps velocity unless told otherwise.
func teleport(pos: Vector3, reset_velocity: bool = false) -> void:
	global_position = pos
	if reset_velocity:
		velocity = Vector3.ZERO
	if is_flat():
		locked_depth = pos[flat_axis]


## True if a moving platform (or, while wrapped onto a round wall, its wrapped copy) has pushed
## into the middle of the player's body: they're being squished. Only moving platforms count, so
## standing still next to scenery never triggers it.
func is_crushed() -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _core_shape
	params.transform = Transform3D(global_basis, center())
	params.collision_mask = collision_mask
	params.exclude = [get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(params, 8):
		var body := hit["collider"] as Node
		if body == null:
			continue
		var source: Variant = body.get_meta("wrap_source") if body.has_meta("wrap_source") else body.get_parent()
		if source is Platform and is_instance_valid(source) and (source as Platform).is_moving():
			# A moving one-way platform passes through you unless you're on top of it.
			if (source as Platform).is_one_way() and not one_way_solid(source as Platform, bottom_y()):
				continue
			return true
	return false


## True if the player is touching spikes, in whatever view they're in: the real spikes in 3D,
## anything lined up on screen in 2D, and on a round wall anything lined up with the wall (same
## angle around it and height), however far out it is.
func touching_hazard() -> bool:
	if is_wrapped():
		return _touching_wrapped_spikes()
	var mask := Layers.hazard_flat_mask(flat_axis) if is_flat() else Layers.HAZARD
	return overlaps_at(global_position, mask)


## On a round wall: does the player's body (as an angle range and height range) overlap the
## angle range and height range some spikes cover? The strip counts as its whole box here.
func _touching_wrapped_spikes() -> bool:
	const MARGIN: float = 0.08  # Brushing the very edge doesn't count.
	var angle := wrap_wall.angle_of(global_position)
	var half_width := asin(clampf((RADIUS - MARGIN) / wrap_radius, 0.0, 1.0))
	for node in get_tree().get_nodes_in_group("spikes"):
		var spikes := node as Spikes
		var box := spikes.get_world_aabb()
		if global_position.y + HEIGHT - MARGIN < box.position.y or global_position.y + MARGIN > box.end.y:
			continue
		var span := WrapSpace.box_span(wrap_wall, box)
		var mid := (span.x + span.y) * 0.5
		if absf(wrapf(angle - mid, -PI, PI)) <= (span.y - span.x) * 0.5 + half_width:
			return true
	return false


## One-way platforms: each is solid only while the player's feet (at height `feet`) are at or
## above its top. Otherwise the player passes through it, from below or from the side, by
## ignoring its collision bodies (its 3D box, its flat copies and its band on a round wall).
func _update_one_way(feet: float) -> void:
	for node in get_tree().get_nodes_in_group("one_way"):
		var platform := node as Platform
		var solid := one_way_solid(platform, feet)
		for body in _one_way_bodies(platform):
			if solid:
				remove_collision_exception_with(body)
			else:
				add_collision_exception_with(body)


## True if a one-way platform holds up feet at height `feet`. On the way up it only catches
## you once your feet are clear of its top; standing or falling, a little below still counts, so
## riding one that moves up never drops you through it.
func one_way_solid(platform: Platform, feet: float) -> bool:
	var top := platform.get_world_aabb().end.y
	if velocity.y > 0.5 and not is_on_floor():
		return feet >= top - 0.02
	return feet >= top - ONE_WAY_TOLERANCE - absf(platform.last_delta.y)


## A one-way platform's collision bodies, including its band on the round wall the player is on.
func _one_way_bodies(platform: Platform) -> Array[PhysicsBody3D]:
	var out: Array[PhysicsBody3D] = platform.bodies.duplicate()
	var space := get_tree().get_first_node_in_group("wrap_space") as WrapSpace
	if space != null and not space.is_queued_for_deletion():
		var band := space.band_for(platform)
		if band != null:
			out.append(band)
	return out


## RIDs of the one-way platforms a body with its feet at `feet` would pass through.
func _passable_rids(feet: float) -> Array[RID]:
	var out: Array[RID] = []
	for node in get_tree().get_nodes_in_group("one_way"):
		var platform := node as Platform
		if not one_way_solid(platform, feet):
			for body in _one_way_bodies(platform):
				out.append(body.get_rid())
	return out


## True if the player's body, placed at `pos`, would be inside anything on `mask`.
## One-way platforms the player would pass through there don't count.
func overlaps_at(pos: Vector3, mask: int) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe_shape
	params.transform = Transform3D(global_basis, pos + up() * (HEIGHT * 0.5))
	params.collision_mask = mask
	var exclude: Array[RID] = [get_rid()]
	exclude.append_array(_passable_rids(pos.y + bottom_y() - global_position.y))
	params.exclude = exclude
	return not get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


func _update_floor_platform() -> void:
	if not is_on_floor():
		floor_platform = null
		floor_round_wall = null
		wrap_floor_source = null
		return
	# In 2D, the flat copies of platforms at different depths can overlap underfoot, and which
	# one the physics reports is arbitrary. Pick deliberately, since it decides which depth you
	# come back at in 3D: stick with the one already stood on while it's still underfoot, and
	# otherwise take the one nearest your real depth.
	if is_flat():
		var best: Platform = null
		var best_gap := INF
		for node in get_tree().get_nodes_in_group("platforms"):
			var platform := node as Platform
			if not _still_under_feet_2d(platform):
				continue
			if platform == last_floor_platform:
				best = platform
				break
			var box := platform.get_world_aabb()
			var gap := absf(clampf(locked_depth, box.position[flat_axis], box.end[flat_axis]) - locked_depth)
			if gap < best_gap:
				best = platform
				best_gap = gap
		if best != null:
			floor_platform = best
			last_floor_platform = best
			floor_round_wall = null
			return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_normal().dot(up()) < 0.7:
			continue
		var body := collision.get_collider() as Node
		if body == null:
			continue
		if body.has_meta("wrap_source"):
			wrap_floor_source = body.get_meta("wrap_source")
			return
		if body.get_parent() is Platform:
			floor_platform = body.get_parent() as Platform
			last_floor_platform = floor_platform
			floor_round_wall = null
			return
		if body.get_parent() is RoundWall:
			floor_round_wall = body.get_parent() as RoundWall
			floor_platform = null
			return


## In 2D: is `platform`'s top (its face toward "up", whichever way gravity points) right at the
## player's feet, and its flat copy under them on screen?
func _still_under_feet_2d(platform: Platform) -> bool:
	if not is_instance_valid(platform) or is_top_down():
		return false
	var box := platform.get_world_aabb()
	var up_axis := GravityField._axis_of(gravity_dir)
	var face: float = box.position[up_axis] if gravity_dir[up_axis] > 0.0 else box.end[up_axis]
	var side := 3 - flat_axis - up_axis  # The axis that's left: across the screen.
	var x: float = global_position[side]
	return absf(face - global_position[up_axis]) < 0.1 and x > box.position[side] - RADIUS + 0.05 \
		and x < box.end[side] + RADIUS - 0.05


func _face(direction: Vector3) -> void:
	if direction.length() < 0.1:
		return
	var local := global_basis.inverse() * direction  # Turn about the body's own up.
	if Vector2(local.x, local.z).length() < 0.05:
		return
	var target_yaw := atan2(-local.x, -local.z)
	_face_yaw = lerp_angle(_face_yaw, target_yaw, 0.25)


## Points the visible body: facing `_face_yaw`, tilted by `_tilt` around the middle of the body.
func _apply_visual() -> void:
	var middle := Vector3.UP * (HEIGHT * 0.5)
	_visual.basis = Basis(_tilt * Quaternion(Vector3.UP, _face_yaw))
	_visual.position = middle - Basis(_tilt) * middle
