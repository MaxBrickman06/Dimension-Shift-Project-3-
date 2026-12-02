extends Node3D
## Runs a level: builds it from data, decides when switching dimensions is allowed, coordinates
## the player and camera during a switch, and handles respawning, pausing and finishing.
##
## The rules of the switch:
## - 3D -> 2D: the camera snaps to the nearest side (north/east/south/west). Refused if the
##   player would end up inside something once the world is flattened.
## - 2D -> 3D: the player needs a real depth to land at. If they're standing on a platform,
##   they're moved onto it; otherwise we look for the nearest free spot along the depth axis.
## - Rotating in 2D (Q/E) is a quick "back to 3D, turn 90 degrees, flatten again".
## - Next to a round wall, F flattens you onto its curved surface instead ("wrapping"):
##   you run around the wall, the camera orbits with you, and anything lined up with the wall
##   from the camera counts as solid (see WrapSpace). Leaving moves you onto whatever you were
##   standing on, the same way normal 2D does. Jumping above the top of the wall pops you out
##   onto its top; falling below its bottom drops you back into 3D.
##   With Settings' "flat round walls" on (the default) the wall is also drawn unrolled into a
##   flat strip while you're on it (see Unroll), and the blocks' collision follows that picture.
## - Gravity fields (see GravityField) turn gravity while you're inside them. Under turned gravity
##   F flattens to the side view the camera is nearest to, as usual; if that view would look
##   along "up" (gravity sideways, camera looking along the wall you stand on) it takes the
##   nearest side view that doesn't. Top-down 2D only comes from a field pulling into the screen
##   while already in 2D: flattening along gravity from 3D would always be blocked, since what
##   you stand on lines up with you. Q / E turn the 2D view about the player's up (refused if that
##   would look along "up"); in top-down they spin the picture instead. Round walls only work
##   under normal gravity.

## How close (to the surface, horizontally) the player must be for F to wrap onto a round wall.
const WRAP_REACH: float = 1.3
## Standing at the wall-facing edge of a block that leads up to a round wall, F wraps from up to
## this far away. A square block can't hug a curved wall, so beside its middle there are gaps
## between its front edge and the wall; this lets you wrap from anywhere along that edge.
const WRAP_EDGE_REACH: float = 3.0
## How close to a block's edge (along the line toward the wall's axis) counts as "at the edge".
const WRAP_EDGE_MARGIN: float = 0.6
## If the spot straight in from the player is taken when wrapping, look this far along the wall
## (either way) for a free one.
const WRAP_SLIDE: float = 1.5
## Gap kept between the player's body and the round wall while wrapped.
const WRAP_GAP: float = 0.05

var kill_height: float = -25.0
## In levels with gravity fields you can fall in any direction, so leaving this box (everything in
## the level, plus a wide margin) also counts as falling off the world.
var _world_box: AABB
var _has_gravity_fields: bool = false
## Sounds: whether the falling whistle has played for this fall, and whether the camera was
## locked last frame (the latch sound plays on the way in).
var _fall_sounded: bool = false
var _was_locked: bool = false
## How far outside the level counts as fallen off, in levels with gravity fields.
const FALL_MARGIN: float = 30.0

var _busy: bool = false
var _won: bool = false
var _view_turns: int = 0  # Which side the 2D camera faces, in quarter turns.
var _data: LevelData
var _wrap_space: WrapSpace
## True from the moment the player is squished until the level restarts.
var squished: bool = false
## True from the moment the player dies (squished or spiked) until the level restarts.
var dead: bool = false
## Coins picked up so far, and how many the level has. Falling and respawning keeps them;
## restarting the level (R) starts over.
var coins_collected: int = 0
var coins_total: int = 0

@onready var player: Player = $Player
@onready var rig: CameraRig = $CameraRig
@onready var hud: Hud = $HUD
@onready var pause_menu: PauseMenu = $PauseMenu
## Draws round walls unrolled (see Unroll). Created in _ready.
## Seconds spent playing this attempt (see _physics_process); restarting starts over.
var play_time: float = 0.0
var unroll: Unroll

var level: Node3D


func _ready() -> void:
	_data = GameState.play_data
	if _data == null:
		# Started this scene directly (F6 in the editor): play the first level.
		GameState.current_file = LevelData.list_files()[0]
		_data = LevelData.load_file(LevelData.path_for(GameState.current_file))
		GameState.play_data = _data

	level = Node3D.new()
	level.name = "Level"
	add_child(level)
	LevelBuilder.build(_data, level)
	kill_height = LevelBuilder.lowest_point(_data) - 20.0
	_has_gravity_fields = not _data.gravity_fields.is_empty()
	_world_box = LevelBuilder.bounds(_data).grow(FALL_MARGIN)
	unroll = Unroll.new()
	unroll.name = "Unroll"
	unroll.rig = rig
	add_child(unroll)
	if not _data.round_walls.is_empty() and _flat_round_walls():
		# Convert the materials now (once everything has built its meshes), so their shaders
		# compile while the level loads rather than with a stutter on the first wrap.
		unroll.prepare.call_deferred(self)

	rig.target = player
	for goal: Goal in get_tree().get_nodes_in_group("goal"):
		goal.reached.connect(_on_goal_reached)
	# Only this level's coins (a level being unloaded may still be in the tree for a frame).
	for coin: Coin in level.find_children("*", "Coin", false, false):
		coin.collected.connect(_on_coin_collected.bind(coins_total))
		coins_total += 1
	hud.show_coins(0, coins_total)
	for power: DoubleJumpPickup in level.find_children("*", "DoubleJumpPickup", false, false):
		power.collected.connect(_on_double_jump_collected)

	var title := "Playtest" if GameState.playtesting \
		else "Level %d" % GameState.level_number(GameState.current_file)
	hud.show_level_title("%s  ·  %s" % [title, _data.name])
	pause_menu.setup(GameState.playtesting)
	pause_menu.resumed.connect(_on_resumed)
	pause_menu.restart_requested.connect(_restart)
	pause_menu.exit_requested.connect(_exit_level)

	_respawn()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()
	elif _won and event.is_action_pressed("next_level"):
		_continue_after_win()
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	player.view_basis = rig.view_basis()
	if not _won:
		play_time += delta  # Stops while paused (the tree is paused) and once you've won.
	if dead:
		return
	# Checked even mid-transition: a platform can come down on you while the view flattens,
	# and flattening can line you up with spikes.
	if not _won and player.is_crushed():
		_squish()
		return
	if not _won and player.touching_hazard():
		_spiked()
		return
	if _busy:
		return
	# Falling off: the whistle starts a little below the level, and you respawn further down.
	if not _fall_sounded and player.global_position.y < kill_height + 16.0:
		_fall_sounded = true
		_sound("fall")
	if player.global_position.y < kill_height \
			or (_has_gravity_fields and not _world_box.has_point(player.center())):
		if not _fall_sounded:
			_sound("fall")
		_respawn()
		return
	_update_gravity()
	if _won:
		return
	var locked := camera_locked()
	if locked and not _was_locked:
		_sound("camera_lock", -2.0)
	_was_locked = locked
	hud.show_camera_lock(locked, player.is_flat() or player.is_wrapped())
	if locked and Input.is_action_just_pressed("switch_dimension"):
		hud.flash("The camera is locked here: you can't switch to %s" % ("3D" if player.is_flat() or player.is_wrapped() else "2D"))
	elif locked and player.is_flat() and (Input.is_action_just_pressed("rotate_left") or Input.is_action_just_pressed("rotate_right")):
		hud.flash("The camera is locked here: you can't rotate the view")
	elif locked and player.is_wrapped():
		pass  # Stays on the wall: no popping over its top or dropping off its bottom into 3D.
	elif Input.is_action_just_pressed("switch_dimension"):
		if player.is_wrapped():
			_exit_wrap()
		elif player.is_flat():
			_exit_flat()
		else:
			var wall := nearest_round_wall() if _normal_gravity() else null
			if wall == null and _normal_gravity() and _flatten_blocked():
				# A little too far from a round wall to wrap, and the normal flatten is blocked
				# (by the wall's own silhouette, or something lined up behind it): the player
				# clearly means the wall, so attach to it rather than refusing.
				wall = nearest_round_wall(WRAP_EDGE_REACH)
			if wall != null:
				_enter_wrap(wall)
			else:
				_enter_flat()
	elif player.is_wrapped():
		var wall := player.wrap_wall
		if player.global_position.y > wall.top() + 0.05:
			_exit_wrap(true)
		elif player.global_position.y + Player.HEIGHT < wall.bottom() - 0.5:
			_exit_wrap()
		elif Input.is_action_just_pressed("rotate_left") or Input.is_action_just_pressed("rotate_right"):
			hud.flash("On a round wall the view turns by itself")
	elif player.is_flat():
		if Input.is_action_just_pressed("rotate_left"):
			_rotate_view(1)
		elif Input.is_action_just_pressed("rotate_right"):
			_rotate_view(-1)


## True if flattening into the normal 2D view right now would put the player inside something.
func _flatten_blocked() -> bool:
	var axis := _view_axis(_flat_turns())
	return player.overlaps_at(player.global_position, Layers.flat_mask(axis))


func _normal_gravity() -> bool:
	return player.gravity_dir.is_equal_approx(Vector3.DOWN)


## Which side view F flattens to, in quarter turns of the gravity frame: the one the camera faces,
## unless that looks along the world's up / down (gravity sideways), then the neighbour closest
## to where the camera looks.
func _flat_turns() -> int:
	var turns := roundi(rig.yaw / (PI * 0.5))
	if _view_axis(turns) != Vector3.AXIS_Y:
		return turns
	var look := rig.look_dir()
	var left := Basis(rig.frame_target) * Basis.from_euler(Vector3(0.0, (turns + 1) * PI * 0.5, 0.0)) * Vector3.FORWARD
	return turns + 1 if left.dot(look) >= 0.0 else turns - 1


## The world axis the camera looks along (pitch 0) at `turns` quarter turns in the gravity frame.
func _view_axis(turns: int) -> int:
	var look := Basis(rig.frame_target) * Basis.from_euler(Vector3(0.0, turns * PI * 0.5, 0.0)) * Vector3.FORWARD
	return GravityField._axis_of(look)


func _enter_flat() -> void:
	var turns := _flat_turns()
	var axis := _view_axis(turns)
	if player.overlaps_at(player.global_position, Layers.flat_mask(axis)):
		hud.flash("Can't flatten here: something would be in the way")
		return
	_busy = true
	player.frozen = true
	_view_turns = turns
	_sound("flatten", -4.0)
	await rig.transition_to_flat(turns * PI * 0.5)
	player.enter_flat(axis)
	_show_flat_hud()
	player.frozen = false
	_busy = false


## The HUD's mode line for the current 2D view: which way it faces, or top-down.
func _show_flat_hud() -> void:
	if player.is_top_down():
		hud.show_top_down()
		return
	var look := rig.look_dir()
	var turns := 0
	if absf(look.x) > absf(look.z):
		turns = 1 if look.x < 0.0 else 3
	else:
		turns = 0 if look.z < 0.0 else 2
	hud.show_flat(turns)


## Picks gravity from the gravity fields the player is in (the smallest wins; normal gravity
## outside them all) and turns the player and camera if it changed.
func _update_gravity() -> void:
	if player.is_wrapped():
		return
	var dir := Vector3.DOWN
	var best := INF
	for node in level.get_children():
		var field := node as GravityField
		if field != null and field.volume() < best and field.contains(player):
			best = field.volume()
			dir = field.gravity()
	if dir.is_equal_approx(player.gravity_dir):
		return
	var was_top_down := player.is_top_down()
	# Into a field: a deep whoom; back to normal gravity: the same, lower and quieter.
	_sound("gravity_field", 0.0 if not dir.is_equal_approx(Vector3.DOWN) else -6.0, 1.0 if not dir.is_equal_approx(Vector3.DOWN) else 0.75)
	player.set_gravity(dir)
	rig.set_gravity(player.up())
	if player.is_flat():
		_view_turns = roundi(rig.yaw / (PI * 0.5))
		if player.is_top_down() != was_top_down or player.is_top_down():
			_show_flat_hud()


func _exit_flat() -> void:
	var axis := player.flat_axis
	var depth := _find_depth(axis)
	if is_nan(depth):
		hud.flash("Nowhere to stand in 3D from here")
		return
	_busy = true
	player.frozen = true
	var p := player.global_position
	p[axis] = depth
	player.exit_flat()
	player.teleport(p)
	_sound("flatten", -4.0, 0.8)
	await rig.transition_to_3d()
	hud.show_3d()
	player.frozen = false
	_busy = false


func _rotate_view(direction: int) -> void:
	if player.is_top_down():
		# Top-down: spin the picture about the view direction. Depth stays the same axis.
		_busy = true
		player.frozen = true
		_view_turns += direction
		await rig.rotate_flat(_view_turns * PI * 0.5)
		player.frozen = false
		_busy = false
		return
	var new_turns := _view_turns + direction
	if _view_axis(new_turns) == Vector3.AXIS_Y:
		hud.flash("Can't turn the view while gravity points sideways")
		return
	var old_axis := player.flat_axis
	var depth := _find_depth(old_axis)
	if is_nan(depth):
		hud.flash("Can't turn here")
		return
	var p := player.global_position
	p[old_axis] = depth
	var new_axis := _view_axis(new_turns)
	if player.overlaps_at(p, Layers.flat_mask(new_axis)):
		hud.flash("Can't turn here: something would be in the way")
		return
	_busy = true
	player.frozen = true
	player.exit_flat()
	player.teleport(p)
	player.enter_flat(new_axis)
	_view_turns = new_turns
	await rig.rotate_flat(new_turns * PI * 0.5)
	_show_flat_hud()
	player.frozen = false
	_busy = false


## True while the player is inside a camera lock field: no switching 3D <-> 2D, no rotating the
## 2D view (see CameraLockField).
func camera_locked() -> bool:
	for node in level.get_children():
		var field := node as CameraLockField
		if field != null and field.contains(player):
			return true
	return false


## The round wall the player is close enough to wrap onto (the closest one), or null.
## `reach`: how far from the wall's surface still counts (WRAP_REACH normally).
func nearest_round_wall(reach: float = WRAP_REACH) -> RoundWall:
	var best: RoundWall = null
	var best_distance := INF
	var pos := player.global_position
	for node in level.get_children():
		var wall := node as RoundWall
		if wall == null:
			continue
		var d := wall.surface_distance(pos)
		if d < -0.1 or d >= best_distance:
			continue
		if d > reach and not (d <= WRAP_EDGE_REACH and _at_edge_facing(wall)):
			continue
		if pos.y > wall.top() or pos.y + Player.HEIGHT < wall.bottom():
			continue
		best = wall
		best_distance = d
	return best


## True if the player is standing at the edge of a block that leads up to `wall`: the block
## comes within WRAP_REACH of the wall, the player can't walk much further toward the wall's
## axis without stepping off it, and the spot on the wall they'd wrap to is over the block's
## wrapped copy (so they land on it rather than dropping into the gap).
func _at_edge_facing(wall: RoundWall) -> bool:
	var platform := player.floor_platform
	if platform == null or not player.is_on_floor():
		return false
	var box := platform.get_world_aabb()
	var c := wall.global_position
	var nearest := Vector2(clampf(c.x, box.position.x, box.end.x), clampf(c.z, box.position.z, box.end.z))
	if nearest.distance_to(Vector2(c.x, c.z)) - wall.radius > WRAP_REACH:
		return false
	var pos := player.global_position
	var toward := -wall.radial(pos)
	var along := _ray_box(box, pos, toward, 0.0)
	if along.x > along.y or along.y > WRAP_EDGE_MARGIN:
		return false
	return WrapSpace.span_has(WrapSpace.box_span(wall, box), wall.angle_of(pos))


## Whether round walls are shown unrolled (Settings > Flat round walls).
func _flat_round_walls() -> bool:
	var settings := get_node_or_null("/root/Settings")
	return settings == null or bool(settings.get("flat_round_walls"))


func _enter_wrap(wall: RoundWall) -> void:
	_busy = true
	var radius := wall.radius + Player.RADIUS + WRAP_GAP
	var flat := _flat_round_walls()
	WrapSpace.flat_view = flat  # The collision follows the picture (see WrapSpace).
	_clear_wrap_space()
	_wrap_space = WrapSpace.create(wall, level.get_children(), radius)
	add_child(_wrap_space)
	await get_tree().physics_frame  # Let the new collision shapes register before querying them.
	var spot := _find_wrap_spot(wall, radius)
	if is_nan(spot.x):
		_clear_wrap_space()
		hud.flash("Can't flatten here: something would be in the way")
		_busy = false
		return
	player.frozen = true
	player.teleport(spot)
	player.enter_wrap(wall, radius)
	_sound("flatten", -4.0)
	if flat:
		# The wall opens out into a flat strip while the camera flattens.
		unroll.prepare(self)
		unroll.open(wall, radius, wall.angle_of(player.global_position))
	await rig.transition_to_wrap(wall)
	while unroll.wall != null and unroll.amount < 1.0:
		await get_tree().process_frame
	hud.show_wrap()
	player.frozen = false
	_busy = false


## Where on the wall's circle (at distance `radius` from its axis) the player lands when wrapping:
## straight in from where they stand, or if something lines up with them there (a block floating
## further out at the same angle, say), the nearest free spot along the circle, up to
## WRAP_SLIDE either way. NAN if there's none.
func _find_wrap_spot(wall: RoundWall, radius: float) -> Vector3:
	var base := wall.angle_of(player.global_position)
	const STEP: float = 0.1
	for i in roundi(WRAP_SLIDE / STEP) * 2 + 1:
		var arc: float = ceili(i / 2.0) * STEP * (1.0 if i % 2 == 0 else -1.0)
		var a := base + arc / radius
		var test := wall.global_position + Vector3(sin(a), 0.0, cos(a)) * radius
		test.y = player.global_position.y
		if not player.overlaps_at(test, Layers.WRAP):
			return test
	return Vector3(NAN, NAN, NAN)


## Leaves a round wall. `over_top`: the player jumped above it, so put them on its top.
func _exit_wrap(over_top: bool = false) -> void:
	var wall := player.wrap_wall
	var pos := player.global_position
	if over_top:
		pos = wall.project_to_radius(pos, maxf(wall.radius - Player.RADIUS - 0.1, 0.0))
	else:
		pos = _find_wrap_landing()
		if is_nan(pos.x):
			hud.flash("Nowhere to stand in 3D from here")
			return
	_busy = true
	player.frozen = true
	player.exit_wrap()
	player.teleport(pos)
	_clear_wrap_space()
	_sound("flatten", -4.0, 0.8)
	if unroll.wall != null:
		unroll.close()  # Rolls the world back up while the camera returns to 3D.
	await rig.transition_to_3d()
	while unroll.wall != null:
		await get_tree().process_frame
	hud.show_3d()
	player.frozen = false
	_busy = false


## Picks where the player should really be when leaving a round wall. Standing on (the wrapped
## copy of) something: moved straight out along the line from the wall's axis onto the real
## thing, the same way leaving normal 2D moves you onto what you stand on. If that line only
## grazes it (standing right at its edge), the line is turned toward it until it fits.
## In mid-air: stays put. Either way the spot must be free; returns NAN if none is nearby.
func _find_wrap_landing() -> Vector3:
	var wall := player.wrap_wall
	var pos := player.global_position
	var min_r := wall.radius + Player.RADIUS + WRAP_GAP
	var angle := wall.angle_of(pos)
	var r := player.wrap_radius
	var source := player.wrap_floor_source if player.is_on_floor() else null
	if source is Platform or source is RoundWall:
		var span := WrapSpace.box_span(wall, (source as Platform).get_world_aabb()) if source is Platform \
			else WrapSpace.disc_span(wall, source.global_position, (source as RoundWall).radius)
		var mid := (span.x + span.y) * 0.5
		var start := mid + wrapf(angle - mid, -PI, PI)
		for k in 21:
			var a := lerpf(start, mid, k / 20.0)
			var along := _source_stretch(source as Node3D, wall.global_position, Vector3(sin(a), 0.0, cos(a)))
			if along.x <= along.y and along.y >= min_r:
				angle = a
				r = clampf(r, maxf(along.x, min_r), along.y)
				break

	var out := Vector3(sin(angle), 0.0, cos(angle))
	const STEP: float = 0.25
	const MAX_STEPS: int = 320  # Up to 40 units each way.
	for i in MAX_STEPS + 1:
		var test_r: float = r + ceili(i / 2.0) * STEP * (1.0 if i % 2 == 0 else -1.0)
		if test_r < min_r:
			continue
		var test := wall.global_position + out * test_r
		test.y = pos.y
		if not player.overlaps_at(test, Layers.SOLID):
			return test
	return Vector3(NAN, NAN, NAN)


## The stretch (enter, exit distances) of the line from `origin` along `dir` that runs over
## `source` with room for the player to stand. enter > exit means it misses.
func _source_stretch(source: Node3D, origin: Vector3, dir: Vector3) -> Vector2:
	if source is Platform:
		return _ray_box((source as Platform).get_world_aabb(), origin, dir, Player.RADIUS)
	var other := source as RoundWall
	return _ray_disc(other.global_position, other.radius - Player.RADIUS, origin, dir)


## Where a horizontal line from `origin` along `dir` crosses `box` shrunk by `margin` on each
## side, as distances (enter, exit). enter > exit means it misses.
static func _ray_box(box: AABB, origin: Vector3, dir: Vector3, margin: float) -> Vector2:
	var t0 := -INF
	var t1 := INF
	for axis in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var lo: float = box.position[axis] + margin
		var hi: float = box.end[axis] - margin
		if absf(dir[axis]) < 0.0001:
			if origin[axis] < lo or origin[axis] > hi:
				return Vector2(1.0, -1.0)
			continue
		var a: float = (lo - origin[axis]) / dir[axis]
		var b: float = (hi - origin[axis]) / dir[axis]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	return Vector2(t0, t1)


## Where a horizontal line from `origin` along `dir` crosses a circle, as distances (enter, exit).
static func _ray_disc(center: Vector3, disc_radius: float, origin: Vector3, dir: Vector3) -> Vector2:
	var to_center := Vector2(center.x - origin.x, center.z - origin.z)
	var d := Vector2(dir.x, dir.z)
	var along := to_center.dot(d)
	var miss_sq := to_center.length_squared() - along * along
	if disc_radius <= 0.0 or miss_sq > disc_radius * disc_radius:
		return Vector2(1.0, -1.0)
	var half := sqrt(disc_radius * disc_radius - miss_sq)
	return Vector2(along - half, along + half)


func _clear_wrap_space() -> void:
	if _wrap_space != null:
		_wrap_space.queue_free()
		_wrap_space = null


## Picks where along `axis` the player should really be when leaving the current flat view.
## Returns NAN if there's no free spot nearby.
func _find_depth(axis: int) -> float:
	var pos := player.global_position
	var depth: float = pos[axis]

	# Standing on something: move onto it (the closest point of it along the depth axis).
	var platform := player.floor_platform
	if platform != null:
		var box := platform.get_world_aabb()
		var lo: float = box.position[axis] + Player.RADIUS
		var hi: float = box.end[axis] - Player.RADIUS
		depth = clampf(depth, lo, hi) if lo <= hi else box.get_center()[axis]
	# Standing on top of a round wall: move onto its top, within the circle.
	var round_wall := player.floor_round_wall
	if platform == null and round_wall != null:
		var center := round_wall.global_position
		var side := Vector3.AXIS_X if axis == Vector3.AXIS_Z else Vector3.AXIS_Z
		var off: float = pos[side] - center[side]
		var half := sqrt(maxf(round_wall.radius * round_wall.radius - off * off, 0.0)) - Player.RADIUS
		depth = clampf(depth, center[axis] - maxf(half, 0.0), center[axis] + maxf(half, 0.0))
	# In mid-air: line up with whatever the player is above on screen, so jumping off a far-back
	# platform and unflattening keeps you over that platform instead of snapping back to the
	# depth you flattened at (which can leave you over the void).
	if platform == null and round_wall == null and not player.is_on_floor() and _normal_gravity():
		var below := _depth_range_below(axis)
		if below.x <= below.y:
			depth = clampf(depth, below.x, below.y)

	# Make sure that spot isn't inside solid geometry; if it is, search outward for a free one.
	const STEP: float = 0.25
	const MAX_STEPS: int = 320  # Up to 40 units each way.
	for i in MAX_STEPS + 1:
		var offset: float = ceili(i / 2.0) * STEP * (1.0 if i % 2 == 0 else -1.0)
		var test := pos
		test[axis] = depth + offset
		if not player.overlaps_at(test, Layers.SOLID):
			return test[axis]
	return NAN


## In 2D and in mid-air: the depth range (lo, hi along `axis`) of the thing the player would land
## on if they kept falling in 2D, i.e. the highest platform (or round-wall top) under their feet
## on screen. Ties at the same height go to the platform they last stood on, then to the one
## nearest their current depth. Falls back to the last platform they stood on. lo > hi: nothing.
func _depth_range_below(axis: int) -> Vector2:
	var pos := player.global_position
	var side := Vector3.AXIS_X if axis == Vector3.AXIS_Z else Vector3.AXIS_Z
	var reach := Player.RADIUS - 0.05
	var last := player.last_floor_platform if is_instance_valid(player.last_floor_platform) else null
	var best := Vector2(1.0, -1.0)
	var best_top := -INF
	var best_score := INF
	for node in level.get_children():
		var top: float
		var lo: float
		var hi: float
		var side_lo: float
		var side_hi: float
		if node is Platform:
			var box := (node as Platform).get_world_aabb()
			top = box.end.y
			side_lo = box.position[side]
			side_hi = box.end[side]
			lo = box.position[axis] + Player.RADIUS
			hi = box.end[axis] - Player.RADIUS
			if lo > hi:
				lo = box.get_center()[axis]
				hi = lo
		elif node is RoundWall:
			var wall := node as RoundWall
			var c := wall.global_position
			var r := wall.radius
			var off: float = pos[side] - c[side]
			if absf(off) > r:
				continue
			top = wall.top()
			side_lo = c[side] - r
			side_hi = c[side] + r
			var half := maxf(sqrt(r * r - off * off) - Player.RADIUS, 0.0)
			lo = c[axis] - half
			hi = c[axis] + half
		else:
			continue
		if top > pos.y + 0.05 or pos[side] < side_lo - reach or pos[side] > side_hi + reach:
			continue
		var score := absf(clampf(pos[axis], lo, hi) - pos[axis])
		if node == last:
			score = -1.0
		if top > best_top + 0.05 or (absf(top - best_top) <= 0.05 and score < best_score):
			best = Vector2(lo, hi)
			best_top = maxf(top, best_top)
			best_score = score
	if best.x > best.y and last != null:
		var box := last.get_world_aabb()
		best = Vector2(box.position[axis] + Player.RADIUS, box.end[axis] - Player.RADIUS)
		if best.x > best.y:
			best = Vector2(box.get_center()[axis], box.get_center()[axis])
	return best


func _axis_for(turns: int) -> int:
	return Vector3.AXIS_Z if posmod(turns, 2) == 0 else Vector3.AXIS_X


func _respawn() -> void:
	var spawn := level.get_node_or_null(LevelBuilder.SPAWN_NAME) as Node3D
	var pos := spawn.global_position if spawn != null else Vector3(0.0, 1.0, 0.0)
	var spawn_yaw := spawn.global_rotation.y if spawn != null else 0.0
	player.frozen = false
	player.exit_flat()
	player.exit_wrap()
	_clear_wrap_space()
	if unroll != null:
		unroll.reset()
	player.reset_gravity()
	player.teleport(pos, true)
	_fall_sounded = false
	player.floor_platform = null
	player.floor_round_wall = null
	rig.reset_to_3d(spawn_yaw)
	_view_turns = 0
	_busy = false
	hud.show_3d()
	hud.show_camera_lock(false)


## The player was crushed by a moving platform: flatten them, say so, then restart the level.
## Plays a sound effect through the Sfx autoload (if there is one).
func _sound(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(sound_name, volume_db, pitch)


func _squish() -> void:
	squished = true
	_sound("squish")
	_die(Vector3(1.5, 0.15, 1.5), "Squished!")


## The player touched spikes: they pop, then the level restarts like being squished.
func _spiked() -> void:
	_sound("spikes")
	var red := StandardMaterial3D.new()
	red.albedo_color = Spikes.COLOR
	red.emission_enabled = true
	red.emission = Spikes.COLOR
	player.tint(red)
	_die(Vector3(1.3, 1.3, 1.3), "Ouch! Spikes!")


## Freezes the player, squashes their body to `pose`, shows `what`, and restarts the level.
func _die(pose: Vector3, what: String) -> void:
	dead = true
	player.frozen = true
	player.velocity = Vector3.ZERO
	var visual := player.get_node("Visual") as Node3D
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "scale", pose, 0.15)
	hud.banner("%s\nRestarting the level..." % what)
	await get_tree().create_timer(1.2).timeout
	if is_inside_tree() and get_tree().current_scene == self:
		_restart()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Coin number `index` in the level: counted for the Store (once ever, and not in playtests).
func _on_coin_collected(index: int) -> void:
	_sound("coin", -2.0)
	coins_collected += 1
	var settings := get_node_or_null("/root/Settings")
	if settings != null and not GameState.playtesting:
		settings.find_coin("%s#%d" % [GameState.current_file, index])
	hud.show_coins(coins_collected, coins_total)


func _on_double_jump_collected() -> void:
	_sound("powerup")
	player.has_double_jump = true
	hud.show_double_jump(true)
	hud.flash("Double jump! Press %s again in mid-air" % get_node("/root/GameInput").binding_text("jump"))


## The coin tally shown when the level is finished, e.g. "Coins: 2 / 3".
func coin_summary() -> String:
	return "Coins: %d / %d" % [coins_collected, coins_total]


## "Time: 1:23.45", and whether it's a new best, for the level-complete banner. Records the clear
## (not in playtests).
func _time_summary() -> String:
	var text := "Time: %s" % Settings.format_time(play_time)
	var settings := get_node_or_null("/root/Settings")
	if settings == null or GameState.playtesting:
		return text
	if settings.record_clear(GameState.current_file, play_time):
		return text + "  ·  New best!"
	return text + "  ·  Best: %s" % Settings.format_time(settings.best_times[GameState.current_file])


func _on_goal_reached() -> void:
	_won = true
	_sound("goal", -2.0)
	var summary := "%s  ·  %s" % [coin_summary(), _time_summary()]
	if GameState.playtesting:
		hud.banner("Level complete!\n%s\nEnter: back to the editor  ·  R: play again" % summary)
	elif GameState.next_file() != "":
		hud.banner("Level complete!\n%s\nEnter: next level  ·  R: play again  ·  Esc: menu" % summary)
	else:
		hud.banner("You beat every level!\n%s\nEnter: level select  ·  R: play again" % summary)


func _continue_after_win() -> void:
	if GameState.playtesting:
		GameState.back_to_editor()
	elif GameState.next_file() != "":
		GameState.play(GameState.next_file())
	else:
		GameState.to_level_select()


func _on_resumed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_level() -> void:
	if GameState.playtesting:
		GameState.back_to_editor()
	else:
		GameState.to_level_select()
