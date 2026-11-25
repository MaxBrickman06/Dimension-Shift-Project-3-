extends Node3D
## In-game level editor.
##
## Click to select a platform, sign, the spawn point or the goal, then drag it around or type
## exact values in the inspector. The N/S and E/W buttons show the level flattened exactly as the
## player sees it in 2D, which is the easiest way to line platforms up.

const SNAP: float = 0.5
const PALETTE: Array[Color] = [
	Color("#6f8fd1"), Color("#7f7fd6"), Color("#9a76d1"), Color("#b86fc4"),
	Color("#73b373"), Color("#d16666"), Color("#e6bf59"), Color("#8c99b3"),
]
## While dragging in 3D, a camera looking down more steeply than this (sine of the angle below
## the horizon, 0.5 = 30°) moves things across the floor; a flatter camera moves them up/down and
## sideways instead, on the upright plane that faces it best.
const DRAG_STEEP: float = 0.5
## Ctrl-dragging along an axis that points almost straight into the screen follows the mouse's
## up/down movement instead (the cursor can't slide along a line seen end-on).
const DRAG_END_ON: float = 0.9
## How many steps Ctrl+Z can go back.
const UNDO_LIMIT: int = 200
## Changes to the same field of the same thing closer together than this (ms) are one undo
## step, so typing "12" in a box or holding an arrow key isn't undone a character at a time.
const MERGE_MS: int = 1000
const AXIS_NAMES: Array[String] = ["X", "Y", "Z"]
const HELP_TEXT: String = "Left-click: select  ·  Drag: move  ·  Ctrl+drag: toward/away from camera  ·  " \
	+ "Shift+drag: one axis only\n" \
	+ "Right-drag: orbit  ·  Middle-drag: pan  ·  Wheel: zoom  ·  WASD: move view  ·  " \
	+ "Arrows / PgUp / PgDn: nudge  ·  Del: delete  ·  Ctrl+Z / Ctrl+Y: undo / redo  ·  Ctrl+D: duplicate  ·  Ctrl+S: save  ·  F: focus selection  ·  F11: fullscreen"

enum View { PERSPECTIVE, NORTH, WEST }

var level_root: Node3D
var selected: Node3D

var _dirty: bool = false
var _level_name: String = ""
var _palette_index: int = 0

# Camera
var _camera: Camera3D
var _focus: Vector3 = Vector3.ZERO
var _yaw: float = 0.6
var _pitch: float = -0.65
var _distance: float = 30.0
var _view: View = View.PERSPECTIVE

# Mouse interaction
var _pressing: bool = false
var _dragging: bool = false
var _press_mouse: Vector2
var _drag_plane: Plane
## Where the cursor grabbed the selection, relative to its position (kept for the whole drag).
var _drag_offset: Vector3
## The selection's position when the current drag segment began. A segment restarts whenever
## Ctrl is pressed or released mid-drag, so switching modes carries on from where things are.
var _drag_start: Vector3
## The world axis that faces the camera best: the drag plane's normal, and the Ctrl axis.
var _drag_normal: Vector3
var _drag_along_axis: bool = false
var _drag_end_on: bool = false
var _drag_t0: float
var _drag_hit0: Vector3
var _drag_mouse0: Vector2
var _last_mouse: Vector2
var _drag_announced: String = ""
var _drag_count: int = 0

# Undo (Ctrl+Z) and redo (Ctrl+Y / Ctrl+Shift+Z). Every change records a snapshot of the whole
# level (LevelData), and undoing rebuilds the level from the one before. The stacks live in
# GameState so they survive a playtest.
## The level as it is now (after the latest change): {"data", "name", "select"}.
var _snapshot: Dictionary
var _last_merge: String = ""
var _last_change_ms: int = 0
## The level as saved on disk, as JSON, so undoing back to it shows "Saved" again.
var _saved_json: String = ""
var _restoring: bool = false
var _orbiting: bool = false
var _panning: bool = false

# Visual helpers
var _highlight: MeshInstance3D
var _compass: Array[Label3D] = []
var _highlight_mesh: ImmediateMesh

# UI
var _ui: Control
var _name_edit: LineEdit
var _view_buttons: Array[Button] = []
var _inspector_title: Label
var _inspector_hint: Label
var _rows: Dictionary = {}
var _pos_spins: Array[SpinBox] = []
var _size_spins: Array[SpinBox] = []
var _wall_spins: Array[SpinBox] = []
var _move_spins: Array[SpinBox] = []
var _time_spin: SpinBox
var _surface: OptionButton
var _points: OptionButton
## A normal platform's look (grass, metal, brick, plain) and the dirt colour under grass.
var _material: OptionButton
var _dirt_button: ColorPickerButton
## Which way gravity pulls in the selected gravity field.
var _pull: OptionButton
var _color_button: ColorPickerButton
var _text_edit: TextEdit
var _facing: OptionButton
var _toast: Label
var _toast_tween: Tween
var _save_button: Button
var _syncing: bool = false
var _confirm_exit: ConfirmationDialog
var _confirm_delete: ConfirmationDialog
var _add_menu: MenuButton
var _add_items: Array[Callable] = []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var data: LevelData = GameState.editor_data
	if data == null:
		data = LevelData.starter()
		GameState.current_file = LevelData.next_file_name()
	_level_name = data.name
	_dirty = GameState.editor_dirty

	LevelBuilder.add_environment(self)
	level_root = Node3D.new()
	level_root.name = "Level"
	add_child(level_root)
	LevelBuilder.build(data, level_root, true, true)
	_palette_index = data.platforms.size()

	_add_grid()
	_add_highlight()

	_camera = Camera3D.new()
	_camera.far = 2000.0
	add_child(_camera)
	_camera.make_current()
	var box := LevelBuilder.bounds(data)
	_focus = box.get_center()
	_distance = clampf(box.get_longest_axis_size() * 1.1, 12.0, 120.0)
	if not GameState.editor_view.is_empty():
		_focus = GameState.editor_view["focus"]
		_yaw = GameState.editor_view["yaw"]
		_pitch = GameState.editor_view["pitch"]
		_distance = GameState.editor_view["distance"]
	_update_camera()

	_build_ui()
	select_node(null)
	_snapshot = _make_snapshot()
	_saved_json = _disk_json()
	_update_save_state()


# --- Selection ---------------------------------------------------------------------------------

func select_node(node: Node3D) -> void:
	selected = node
	_refresh_inspector()
	_update_highlight()


func _kind(node: Node) -> String:
	if node is Platform:
		return "Platform"
	if node is RoundWall:
		return "Round wall"
	if node is Coin:
		return "Coin"
	if node is DoubleJumpPickup:
		return "Double jump"
	if node is CameraLockField:
		return "Camera lock"
	if node is GravityField:
		return "Gravity field"
	if node is Spikes:
		return "Spikes"
	if node is Hint:
		return "Sign"
	if node is Goal:
		return "Goal"
	if node is Marker3D:
		return "Spawn point"
	return ""


func _pick(mouse: Vector2) -> Dictionary:
	var from := _camera.project_ray_origin(mouse)
	var dir := _camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 3000.0, Layers.SOLID | Layers.EDITOR_PICK)
	# Camera lock and gravity fields are see-through boxes that often surround other things, so a
	# click goes through them to whatever is behind; a field is only picked when nothing else is hit.
	var field_hit := {}
	for attempt in 16:
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return field_hit
		var collider := hit["collider"] as Node
		var target: Node3D = null
		if collider.has_meta("editor_target"):
			target = collider.get_meta("editor_target")
		elif collider.get_parent() is Platform or collider.get_parent() is RoundWall:
			target = collider.get_parent()
		if target is CameraLockField or target is GravityField:
			if field_hit.is_empty():
				field_hit = {"node": target, "point": hit["position"]}
			query.exclude = query.exclude + [hit["rid"]]
			continue
		return {"node": target, "point": hit["position"]} if target != null else field_hit
	return field_hit


# --- Editing -----------------------------------------------------------------------------------

func _add_platform() -> void:
	var platform := Platform.new()
	platform.size = Vector3(4, 1, 4)
	# New platforms are grass, like most of the built-in levels.
	platform.material = Platform.GRASS
	platform.color = Platform.GRASS_COLOR
	platform.dirt_color = Platform.DIRT_COLOR
	platform.position = Vector3(snappedf(_focus.x, SNAP), 0.0, snappedf(_focus.z, SNAP))
	level_root.add_child(platform)
	_mark_dirty()
	select_node(platform)


func _add_round_wall() -> void:
	var wall := RoundWall.new()
	wall.radius = 2.5
	wall.height = 6.0
	wall.color = Color("#9e94b8")
	# Standing on the grid floor (y = -0.5), like a tower rising from the ground.
	wall.position = Vector3(snappedf(_focus.x, SNAP), wall.height * 0.5 - 0.5, snappedf(_focus.z, SNAP))
	level_root.add_child(wall)
	_mark_dirty()
	select_node(wall)


func _add_coin() -> void:
	var coin := Coin.new()
	coin.position = Vector3(snappedf(_focus.x, SNAP), snappedf(_focus.y, SNAP) + 1.0, snappedf(_focus.z, SNAP))
	level_root.add_child(coin)
	_add_coin_pick(coin)
	_mark_dirty()
	select_node(coin)


func _add_coin_pick(coin: Coin) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.EDITOR_PICK
	body.collision_mask = 0
	body.set_meta("editor_target", coin)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.8, 0.8)
	shape.shape = box
	body.add_child(shape)
	coin.add_child(body)


func _add_spikes() -> void:
	var spikes := Spikes.new()
	spikes.size = Vector3(2, 0.5, 2)
	# Sitting on top of a standard platform whose top is at y = 0.5.
	spikes.position = Vector3(snappedf(_focus.x, SNAP), snappedf(_focus.y, SNAP) + 0.75, snappedf(_focus.z, SNAP))
	level_root.add_child(spikes)
	LevelBuilder.add_pick_body(spikes, spikes.size, Vector3.ZERO)
	_mark_dirty()
	select_node(spikes)


func _add_camera_lock() -> void:
	var field := CameraLockField.new()
	field.size = Vector3(6, 4, 6)
	field.position = Vector3(snappedf(_focus.x, SNAP), snappedf(_focus.y, SNAP) + 2.0, snappedf(_focus.z, SNAP))
	level_root.add_child(field)
	LevelBuilder.add_pick_body(field, field.size, Vector3.ZERO)
	_mark_dirty()
	select_node(field)


func _add_gravity_field() -> void:
	var field := GravityField.new()
	field.size = Vector3(6, 6, 6)
	field.direction = Spikes.UP
	field.position = Vector3(snappedf(_focus.x, SNAP), snappedf(_focus.y, SNAP) + 3.5, snappedf(_focus.z, SNAP))
	level_root.add_child(field)
	LevelBuilder.add_pick_body(field, field.size, Vector3.ZERO)
	_mark_dirty()
	select_node(field)


## Adds the level's double jump power-up, or selects it if there already is one.
func _add_double_jump() -> void:
	var existing := _double_jump()
	if existing != null:
		select_node(existing)
		_show_toast("A level can only have one double jump power-up.")
		return
	var power := DoubleJumpPickup.new()
	power.name = "DoubleJump"
	power.position = Vector3(snappedf(_focus.x, SNAP), snappedf(_focus.y, SNAP) + 1.5, snappedf(_focus.z, SNAP))
	level_root.add_child(power)
	LevelBuilder.add_pick_body(power, Vector3(1.0, 1.0, 1.0), Vector3.ZERO)
	_mark_dirty()
	select_node(power)


func _double_jump() -> DoubleJumpPickup:
	for child in level_root.get_children():
		if child is DoubleJumpPickup and not child.is_queued_for_deletion():
			return child
	return null


func _add_sign() -> void:
	var hint := LevelBuilder.make_hint("New sign.\nDouble-check the text in the inspector.")
	hint.position = Vector3(snappedf(_focus.x, SNAP), snappedf(_focus.y, SNAP) + 2.5, snappedf(_focus.z, SNAP))
	level_root.add_child(hint)
	_add_pick_to(hint)
	_mark_dirty()
	select_node(hint)


func _duplicate_selected() -> void:
	if selected is Platform:
		var src := selected as Platform
		var copy := Platform.new()
		copy.size = src.size
		copy.color = src.color
		copy.surface = src.surface
		copy.material = src.material
		copy.dirt_color = src.dirt_color
		copy.move_offset = src.move_offset
		copy.move_time = src.move_time
		copy.position = src.position + Vector3(src.size.x + 1.0, 0, 0)
		level_root.add_child(copy)
		_mark_dirty()
		select_node(copy)
	elif selected is RoundWall:
		var src_wall := selected as RoundWall
		var wall_copy := RoundWall.new()
		wall_copy.radius = src_wall.radius
		wall_copy.height = src_wall.height
		wall_copy.color = src_wall.color
		wall_copy.position = src_wall.position + Vector3(src_wall.radius * 2.0 + 1.0, 0, 0)
		level_root.add_child(wall_copy)
		_mark_dirty()
		select_node(wall_copy)
	elif selected is Spikes:
		var src_spikes := selected as Spikes
		var spikes_copy := Spikes.new()
		spikes_copy.size = src_spikes.size
		spikes_copy.direction = src_spikes.direction
		spikes_copy.position = src_spikes.position + Vector3(src_spikes.size.x, 0, 0)
		level_root.add_child(spikes_copy)
		LevelBuilder.add_pick_body(spikes_copy, spikes_copy.size, Vector3.ZERO)
		_mark_dirty()
		select_node(spikes_copy)
	elif selected is CameraLockField:
		var src_field := selected as CameraLockField
		var field_copy := CameraLockField.new()
		field_copy.size = src_field.size
		field_copy.position = src_field.position + Vector3(src_field.size.x + 1.0, 0, 0)
		level_root.add_child(field_copy)
		LevelBuilder.add_pick_body(field_copy, field_copy.size, Vector3.ZERO)
		_mark_dirty()
		select_node(field_copy)
	elif selected is GravityField:
		var src_gravity := selected as GravityField
		var gravity_copy := GravityField.new()
		gravity_copy.size = src_gravity.size
		gravity_copy.direction = src_gravity.direction
		gravity_copy.position = src_gravity.position + Vector3(src_gravity.size.x + 1.0, 0, 0)
		level_root.add_child(gravity_copy)
		LevelBuilder.add_pick_body(gravity_copy, gravity_copy.size, Vector3.ZERO)
		_mark_dirty()
		select_node(gravity_copy)
	elif selected is Coin:
		var coin := Coin.new()
		coin.position = selected.position + Vector3(1.5, 0, 0)
		level_root.add_child(coin)
		_add_coin_pick(coin)
		_mark_dirty()
		select_node(coin)
	elif selected is Hint:
		var hint := LevelBuilder.make_hint((selected as Hint).text)
		hint.position = selected.position + Vector3(3, 0, 0)
		level_root.add_child(hint)
		_add_pick_to(hint)
		_mark_dirty()
		select_node(hint)
	elif selected != null:
		_show_toast("There can only be one %s." % _kind(selected).to_lower())


func _delete_selected() -> void:
	if selected == null:
		return
	if selected is Goal or selected is Marker3D:
		_show_toast("Every level needs its %s, so it can't be deleted." % _kind(selected).to_lower())
		return
	selected.queue_free()
	_mark_dirty()
	select_node(null)


func _nudge(delta: Vector3) -> void:
	if selected == null:
		return
	selected.position += delta
	_after_move("nudge")


func _after_move(merge: String = "") -> void:
	_mark_dirty(merge)
	_sync_inspector_values()
	_update_highlight()


func _add_pick_to(hint: Hint) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.EDITOR_PICK
	body.collision_mask = 0
	body.set_meta("editor_target", hint)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 0.8, 0.4)
	shape.shape = box
	body.add_child(shape)
	hint.add_child(body)


func _capture() -> LevelData:
	return LevelBuilder.capture(level_root, _level_name)


func _save() -> bool:
	var data := _capture()
	var path := LevelData.save_dir().path_join(GameState.current_file)
	var err := data.save_file(path)
	if err != OK:
		_show_toast("Couldn't save (%s)" % error_string(err))
		return false
	GameState.editor_data = data
	_saved_json = JSON.stringify(data.to_dict())
	_dirty = false
	_update_save_state()
	_show_toast("Saved as Level %d" % GameState.level_number(GameState.current_file))
	return true


func _ask_delete_level() -> void:
	_confirm_delete.dialog_text = "Delete Level %d, \"%s\"?\nIts file is removed, so this can't be undone." \
		% [GameState.level_number(GameState.current_file), _level_name]
	_confirm_delete.popup_centered()


## Deletes this level's file and returns to the level select. Returns false if it couldn't.
func _delete_level() -> bool:
	var err := LevelData.delete_file(GameState.current_file)
	if err == ERR_UNAUTHORIZED:
		_show_toast("Built-in levels can only be deleted from the Godot project.")
		return false
	if err != OK:
		_show_toast("Couldn't delete the level (%s)" % error_string(err))
		return false
	GameState.to_level_select()
	return true


func _playtest() -> void:
	_remember_view()
	GameState.playtest(_capture(), _dirty)


func _back() -> void:
	if _dirty:
		_confirm_exit.popup_centered()
	else:
		GameState.to_level_select()


## Call after every change to the level. Changes with the same non-empty `merge` key, made to the
## same thing within MERGE_MS of each other (or during one drag), are undone together.
func _mark_dirty(merge: String = "") -> void:
	_record_change(merge)
	_dirty = true
	_update_save_state()


# --- Undo / redo -------------------------------------------------------------------------------

func _record_change(merge: String) -> void:
	if _restoring:
		return
	if merge != "" and selected != null:
		merge += ":%d" % selected.get_instance_id()
	var now := Time.get_ticks_msec()
	var merging := merge != "" and merge == _last_merge \
		and (merge.begins_with("drag") or now - _last_change_ms < MERGE_MS)
	if not merging:
		var entry := _snapshot.duplicate()
		entry["select"] = _node_ref(selected)  # Undoing selects what was changed.
		GameState.editor_undo.append(entry)
		if GameState.editor_undo.size() > UNDO_LIMIT:
			GameState.editor_undo.pop_front()
		GameState.editor_redo.clear()
	_snapshot = _make_snapshot()
	_last_merge = merge
	_last_change_ms = now


func _undo() -> void:
	if GameState.editor_undo.is_empty():
		_show_toast("Nothing to undo")
		return
	GameState.editor_redo.append(_make_snapshot())
	_restore(GameState.editor_undo.pop_back())
	_show_toast("Undo")


func _redo() -> void:
	if GameState.editor_redo.is_empty():
		_show_toast("Nothing to redo")
		return
	GameState.editor_undo.append(_make_snapshot())
	_restore(GameState.editor_redo.pop_back())
	_show_toast("Redo")


func _make_snapshot() -> Dictionary:
	return {"data": _capture(), "name": _level_name, "select": _node_ref(selected)}


## Rebuilds the level from a snapshot and selects what it names.
func _restore(entry: Dictionary) -> void:
	_restoring = true
	_pressing = false
	_dragging = false
	for child in level_root.get_children():
		level_root.remove_child(child)
		child.queue_free()
	LevelBuilder.build(entry["data"], level_root, true, true)
	_level_name = entry["name"]
	_name_edit.text = _level_name
	_snapshot = entry
	_last_merge = ""
	select_node(_node_from_ref(entry["select"]))
	_dirty = JSON.stringify(_capture().to_dict()) != _saved_json
	_update_save_state()
	_restoring = false


## Names a level object in a way that survives a rebuild: its kind and its index among things of
## that kind (the builder recreates them in the same order).
func _node_ref(node: Node3D) -> Array:
	if node == null or not is_instance_valid(node) or node.get_parent() != level_root:
		return []
	var kind := _kind(node)
	var index := 0
	for child in level_root.get_children():
		if child == node:
			return [kind, index]
		if _kind(child) == kind and not child.is_queued_for_deletion():
			index += 1
	return []


func _node_from_ref(ref: Array) -> Node3D:
	if ref.is_empty():
		return null
	var index := 0
	for child in level_root.get_children():
		if _kind(child) == ref[0]:
			if index == ref[1]:
				return child as Node3D
			index += 1
	return null


func _disk_json() -> String:
	var path := LevelData.path_for(GameState.current_file)
	if GameState.current_file == "" or not FileAccess.file_exists(path):
		return ""
	var data := LevelData.load_file(path)
	return JSON.stringify(data.to_dict()) if data != null else ""


func _update_save_state() -> void:
	if _save_button != null:
		_save_button.text = "Save*" if _dirty else "Saved"
		_save_button.disabled = not _dirty


func _remember_view() -> void:
	GameState.editor_view = {"focus": _focus, "yaw": _yaw, "pitch": _pitch, "distance": _distance}


# --- Input -------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_on_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_on_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if _dragging and key.keycode in [KEY_CTRL, KEY_META, KEY_SHIFT]:
			_update_drag(_last_mouse)  # Holding or letting go of a modifier takes effect at once.
		elif key.pressed:
			_on_key(key)


func _on_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				get_viewport().gui_release_focus()
				var hit := _pick(event.position)
				select_node(hit.get("node"))
				_pressing = selected != null
				_dragging = false
				if _pressing:
					_begin_drag(event.position, hit["point"])
			else:
				_pressing = false
				_dragging = false
		MOUSE_BUTTON_RIGHT:
			_orbiting = event.pressed
			if event.pressed and _view != View.PERSPECTIVE:
				_set_view(View.PERSPECTIVE)
		MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_distance = maxf(_distance * 0.88, 3.0)
				_update_camera()
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_distance = minf(_distance * 1.12, 400.0)
				_update_camera()


func _begin_drag(mouse: Vector2, point: Vector3) -> void:
	_press_mouse = mouse
	_last_mouse = mouse
	_drag_offset = selected.position - point
	_drag_normal = _view_normal()
	_drag_announced = ""
	_drag_count += 1
	_start_drag_segment(mouse)


## The world axis that faces the camera best. In the 2D views it's the depth axis. In 3D it's
## up when looking down at the level, otherwise X or Z, whichever the camera looks along more,
## so a level-ish camera drags things up and down (that's how Y is reached without Ctrl).
func _view_normal() -> Vector3:
	if _view == View.NORTH:
		return Vector3.BACK
	if _view == View.WEST:
		return Vector3.RIGHT
	var forward := -_camera.global_basis.z
	if absf(forward.y) >= DRAG_STEEP:
		return Vector3.UP
	return Vector3.RIGHT if absf(forward.x) > absf(forward.z) else Vector3.BACK


## Starts (or restarts) a drag segment from the selection's current position.
func _start_drag_segment(mouse: Vector2) -> void:
	_drag_start = selected.position
	_drag_mouse0 = mouse
	_drag_along_axis = _ctrl_held()
	var grab := selected.position - _drag_offset
	if _drag_along_axis:
		var ray := _camera.project_ray_normal(mouse)
		_drag_end_on = absf(ray.dot(_drag_normal)) > DRAG_END_ON
		_drag_t0 = _axis_param(mouse)
	else:
		_drag_plane = Plane(_drag_normal, grab)
		var hit: Variant = _drag_plane.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
		_drag_hit0 = hit if hit != null else grab


## Position along the Ctrl axis (through the grab point) that best matches the cursor.
func _axis_param(mouse: Vector2) -> float:
	var grab := _drag_start - _drag_offset
	if _drag_end_on:
		# The axis is seen end-on: moving the mouse up pushes things away from the camera.
		var away := signf(_camera.project_ray_normal(mouse).dot(_drag_normal))
		return -mouse.y * _world_per_pixel(grab) * away
	# Closest point between the line grab + axis * t and the mouse ray.
	var origin := _camera.project_ray_origin(mouse)
	var ray := _camera.project_ray_normal(mouse)
	var w0 := grab - origin
	var b := _drag_normal.dot(ray)
	return (b * ray.dot(w0) - _drag_normal.dot(w0)) / maxf(1.0 - b * b, 0.0001)


## How many world units one pixel covers at `point`'s distance from the camera.
func _world_per_pixel(point: Vector3) -> float:
	var height := get_viewport().get_visible_rect().size.y
	if _camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return _camera.size / height
	var depth := maxf((point - _camera.global_position).dot(-_camera.global_basis.z), 0.5)
	return 2.0 * depth * tan(deg_to_rad(_camera.fov) * 0.5) / height


func _ctrl_held() -> bool:
	return Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)


## Moves the selection to follow the cursor, honoring Ctrl (along the axis facing the camera)
## and Shift (only the axis that has moved the most).
func _update_drag(mouse: Vector2) -> void:
	if _ctrl_held() != _drag_along_axis:
		_start_drag_segment(mouse)
	var delta := Vector3.ZERO
	if _drag_along_axis:
		delta = _drag_normal * (_axis_param(mouse) - _drag_t0)
	else:
		var hit: Variant = _drag_plane.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
		if hit == null:
			return
		delta = (hit as Vector3) - _drag_hit0
		delta -= _drag_normal * delta.dot(_drag_normal)  # Stay exactly on the plane.
		if Input.is_key_pressed(KEY_SHIFT):
			var axis := delta.abs().max_axis_index()
			var only := Vector3.ZERO
			only[axis] = delta[axis]
			delta = only
	_announce_drag(delta)
	var target := (_drag_start + delta).snapped(Vector3(SNAP, SNAP, SNAP))
	if not target.is_equal_approx(selected.position):
		selected.position = target
		_after_move("drag%d" % _drag_count)  # A whole drag is one undo step.


## Says which axes the drag is moving along, once per change, so the modifiers are discoverable.
func _announce_drag(delta: Vector3) -> void:
	var axes: Array[String] = []
	if _drag_along_axis:
		axes.append(AXIS_NAMES[_drag_normal.abs().max_axis_index()])
	elif Input.is_key_pressed(KEY_SHIFT):
		axes.append(AXIS_NAMES[delta.abs().max_axis_index()])
	else:
		for i in 3:
			if is_zero_approx(_drag_normal[i]):
				axes.append(AXIS_NAMES[i])
	var text := "Moving along " + " and ".join(axes)
	if text == _drag_announced:
		return
	_drag_announced = text
	if not _drag_along_axis:
		text += "  ·  Ctrl: %s" % AXIS_NAMES[_drag_normal.abs().max_axis_index()]
	if not Input.is_key_pressed(KEY_SHIFT) and not _drag_along_axis:
		text += "  ·  Shift: one axis"
	_show_toast(text)


func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	if _orbiting:
		_yaw -= event.relative.x * 0.006
		_pitch = clampf(_pitch - event.relative.y * 0.006, -1.5, 0.2)
		_update_camera()
	elif _panning:
		var k := _distance * 0.0016 if _view == View.PERSPECTIVE else _camera.size / get_viewport().get_visible_rect().size.y
		_focus += (-_camera.global_basis.x * event.relative.x + _camera.global_basis.y * event.relative.y) * k
		_update_camera()
	elif _pressing and selected != null:
		_last_mouse = event.position
		if not _dragging and event.position.distance_to(_press_mouse) < 4.0:
			return
		_dragging = true
		_update_drag(event.position)


func _on_key(event: InputEventKey) -> void:
	var ctrl := event.ctrl_pressed or event.meta_pressed
	var step := SNAP
	var right := _flat_dir(_camera.global_basis.x)
	var forward := _flat_dir(-_camera.global_basis.z)
	match event.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			_delete_selected()
		KEY_Z when ctrl and event.shift_pressed:
			_redo()
		KEY_Z when ctrl:
			_undo()
		KEY_Y when ctrl:
			_redo()
		KEY_D when ctrl:
			_duplicate_selected()
		KEY_S when ctrl:
			_save()
		KEY_F:
			if selected != null:
				_focus = selected.global_position
				_update_camera()
		KEY_ESCAPE:
			select_node(null)
		KEY_LEFT:
			_nudge(-right * step)
		KEY_RIGHT:
			_nudge(right * step)
		KEY_UP:
			_nudge(forward * step)
		KEY_DOWN:
			_nudge(-forward * step)
		KEY_PAGEUP:
			_nudge(Vector3.UP * step)
		KEY_PAGEDOWN:
			_nudge(Vector3.DOWN * step)


## The world axis (X or Z, either sign) closest to a direction, so nudges stay on the grid.
func _flat_dir(v: Vector3) -> Vector3:
	var flat := Vector3(v.x, 0, v.z)
	if absf(flat.x) >= absf(flat.z):
		return Vector3(signf(flat.x), 0, 0)
	return Vector3(0, 0, signf(flat.z))


func _process(delta: float) -> void:
	# WASD flies the view around (only when not typing in a text field).
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit \
			or get_viewport().gui_get_focus_owner() is SpinBox:
		return
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
		return
	var move := Vector3.ZERO
	var right := _camera.global_basis.x
	var forward := Vector3(-_camera.global_basis.z.x, 0, -_camera.global_basis.z.z).normalized()
	if _view != View.PERSPECTIVE:
		forward = Vector3.UP
	if Input.is_key_pressed(KEY_W):
		move += forward
	if Input.is_key_pressed(KEY_S):
		move -= forward
	if Input.is_key_pressed(KEY_D):
		move += right
	if Input.is_key_pressed(KEY_A):
		move -= right
	if Input.is_key_pressed(KEY_E):
		move += Vector3.UP
	if Input.is_key_pressed(KEY_Q):
		move -= Vector3.UP
	if move != Vector3.ZERO:
		_focus += move.normalized() * _distance * 0.9 * delta
		_update_camera()


# --- Camera ------------------------------------------------------------------------------------

func _set_view(view: View) -> void:
	_view = view
	for i in _view_buttons.size():
		_view_buttons[i].button_pressed = i == int(view)
	for label in _compass:
		label.visible = view == View.PERSPECTIVE  # They'd float in front of the level in 2D.
	if view != View.PERSPECTIVE:
		# Fit the whole level on screen, leaving room for the inspector on the right.
		var box := LevelBuilder.bounds(_capture())
		_focus = box.get_center() + Vector3.UP * 1.0
		var across := box.size.x if view == View.NORTH else box.size.z
		var aspect := get_viewport().get_visible_rect().size.aspect()
		_distance = maxf((box.size.y + 6.0) / 0.9, (across + 4.0) / (0.9 * aspect * 0.72))
		var shift := across * 0.14  # Nudge the level left, away from the inspector panel.
		_focus += (Vector3.RIGHT if view == View.NORTH else Vector3.FORWARD) * shift
	_update_camera()


func _update_camera() -> void:
	if _view == View.PERSPECTIVE:
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		_camera.fov = 60.0
		var b := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
		_camera.transform = Transform3D(b, _focus + b.z * _distance)
	else:
		var view_yaw := 0.0 if _view == View.NORTH else PI * 0.5
		var b := Basis.from_euler(Vector3(0.0, view_yaw, 0.0))
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = _distance * 0.9
		_camera.transform = Transform3D(b, _focus + b.z * 500.0)


# --- Scene helpers -----------------------------------------------------------------------------

func _add_grid() -> void:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	const EXTENT: int = 60
	const Y: float = -0.5
	for i in range(-EXTENT, EXTENT + 1):
		var c := Color(1, 1, 1, 0.22 if i % 5 == 0 else 0.08)
		var cx := Color(0.95, 0.4, 0.4, 0.7) if i == 0 else c
		var cz := Color(0.4, 0.6, 1.0, 0.7) if i == 0 else c
		mesh.surface_set_color(cx)
		mesh.surface_add_vertex(Vector3(-EXTENT, Y, i))
		mesh.surface_add_vertex(Vector3(EXTENT, Y, i))
		mesh.surface_set_color(cz)
		mesh.surface_add_vertex(Vector3(i, Y, -EXTENT))
		mesh.surface_add_vertex(Vector3(i, Y, EXTENT))
	mesh.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = mesh
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid)

	# Compass letters, since the 2D views are "looking north" and "looking west".
	var letters := {"N": Vector3(0, 0, -EXTENT - 2), "S": Vector3(0, 0, EXTENT + 2),
		"E": Vector3(EXTENT + 2, 0, 0), "W": Vector3(-EXTENT - 2, 0, 0)}
	for letter: String in letters:
		var label := Label3D.new()
		label.text = letter
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 160
		label.pixel_size = 0.03
		label.modulate = Color(1, 1, 1, 0.5)
		label.position = letters[letter]
		add_child(label)
		_compass.append(label)


func _add_highlight() -> void:
	_highlight_mesh = ImmediateMesh.new()
	_highlight = MeshInstance3D.new()
	_highlight.mesh = _highlight_mesh
	_highlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = UiStyle.ACCENT
	material.no_depth_test = true
	_highlight.material_override = material
	add_child(_highlight)


func _update_highlight() -> void:
	_highlight_mesh.clear_surfaces()
	if selected == null or not is_instance_valid(selected):
		return
	var box := _local_box(selected).grow(0.06)
	_highlight.global_position = selected.global_position
	_highlight_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for edge in [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		_highlight_mesh.surface_add_vertex(box.get_endpoint(edge[0]))
		_highlight_mesh.surface_add_vertex(box.get_endpoint(edge[1]))
	_highlight_mesh.surface_end()


func _local_box(node: Node3D) -> AABB:
	if node is Platform or node is CameraLockField or node is GravityField or node is Spikes:
		var s: Vector3 = node.get("size")
		return AABB(-s * 0.5, s)
	if node is Goal:
		return AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 1.2, 1.2))
	if node is Hint:
		return AABB(Vector3(-1.25, -0.4, -0.2), Vector3(2.5, 0.8, 0.4))
	if node is Coin:
		return AABB(Vector3(-0.4, -0.4, -0.4), Vector3(0.8, 0.8, 0.8))
	if node is DoubleJumpPickup:
		return AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
	if node is RoundWall:
		var w := node as RoundWall
		return AABB(Vector3(-w.radius, -w.height * 0.5, -w.radius), Vector3(w.radius * 2.0, w.height, w.radius * 2.0))
	return AABB(Vector3(-0.45, 0, -0.45), Vector3(0.9, 1.7, 0.9))


# --- UI ----------------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.theme = UiStyle.theme()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)

	_build_toolbar()
	_build_inspector()

	var help := Label.new()
	help.text = HELP_TEXT
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	help.add_theme_constant_override("outline_size", 5)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(16, -48)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ui.add_child(help)

	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 80
	_toast.modulate.a = 0.0
	_ui.add_child(_toast)

	_confirm_exit = ConfirmationDialog.new()
	_confirm_exit.title = "Unsaved changes"
	_confirm_exit.dialog_text = "This level has changes that aren't saved yet."
	_confirm_exit.ok_button_text = "Save and exit"
	_confirm_exit.cancel_button_text = "Keep editing"
	_confirm_exit.add_button("Discard changes", true, "discard")
	_confirm_exit.confirmed.connect(func() -> void:
		if _save():
			GameState.to_level_select())
	_confirm_exit.custom_action.connect(func(action: StringName) -> void:
		if action == &"discard":
			GameState.to_level_select())
	_ui.add_child(_confirm_exit)

	_confirm_delete = ConfirmationDialog.new()
	_confirm_delete.title = "Delete level"
	_confirm_delete.ok_button_text = "Delete level"
	_confirm_delete.cancel_button_text = "Cancel"
	_confirm_delete.confirmed.connect(func() -> void: _delete_level())
	_ui.add_child(_confirm_delete)


func _build_toolbar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var style := UiStyle.card_box(Color(0.09, 0.1, 0.15, 0.95))
	style.set_corner_radius_all(0)
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", style)
	_ui.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.theme = UiStyle.theme()
	bar.theme.default_font_size = 15
	# Slimmer buttons than the menus, so the whole toolbar fits in a 1280-wide window.
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := bar.theme.get_stylebox(state, "Button") as StyleBoxFlat
		box.content_margin_left = 9
		box.content_margin_right = 9
	bar.add_child(row)

	_button(row, "←", _back).tooltip_text = "Back to level select"

	var badge := Label.new()
	badge.text = "  LEVEL %d  " % GameState.level_number(GameState.current_file)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", Color(0.1, 0.06, 0.03))
	var badge_style := UiStyle.card_box(UiStyle.ACCENT)
	badge_style.content_margin_top = 4
	badge_style.content_margin_bottom = 4
	badge_style.set_corner_radius_all(8)
	badge.add_theme_stylebox_override("normal", badge_style)
	row.add_child(badge)

	_name_edit = LineEdit.new()
	_name_edit.text = _level_name
	_name_edit.placeholder_text = "Level name"
	_name_edit.custom_minimum_size = Vector2(150, 0)
	_name_edit.text_changed.connect(func(t: String) -> void:
		_level_name = t
		_mark_dirty("name"))
	row.add_child(_name_edit)

	row.add_child(VSeparator.new())
	# Everything that can be added lives in one menu, so the toolbar fits in a 1280-wide window.
	_add_menu = MenuButton.new()
	_add_menu.text = "+ Add  ▾"
	_add_menu.flat = false
	_add_menu.tooltip_text = "Add something to the level"
	for state: String in ["normal", "hover", "pressed"]:
		_add_menu.add_theme_stylebox_override(state, bar.theme.get_stylebox(state, "Button"))
	row.add_child(_add_menu)
	_add_items.clear()
	_add_menu_item("Platform", _add_platform)
	_add_menu_item("Round wall  (F next to it wraps onto its surface)", _add_round_wall)
	_add_menu_item("Coin", _add_coin)
	_add_menu_item("Double jump power-up  (one per level)", _add_double_jump)
	_add_menu_item("Spikes  (deadly; set which way they point)", _add_spikes)
	_add_menu_item("Camera lock field  (no switching or rotating inside)", _add_camera_lock)
	_add_menu_item("Gravity field  (gravity pulls the way its arrows point)", _add_gravity_field)
	_add_menu_item("Sign", _add_sign)
	_add_menu.get_popup().id_pressed.connect(func(id: int) -> void: _add_items[id].call())
	_button(row, "Copy", _duplicate_selected).tooltip_text = "Duplicate (Ctrl+D)"
	_button(row, "Delete", _delete_selected)
	row.add_child(VSeparator.new())

	var group := ButtonGroup.new()
	for entry in [["3D", View.PERSPECTIVE], ["2D N/S", View.NORTH], ["2D E/W", View.WEST]]:
		var b := Button.new()
		b.text = entry[0]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = entry[1] == View.PERSPECTIVE
		b.tooltip_text = "Preview the level flattened, exactly as the player sees it in 2D." if entry[1] != View.PERSPECTIVE else "Free 3D view."
		var view_value: View = entry[1]
		b.pressed.connect(func() -> void: _set_view(view_value))
		row.add_child(b)
		_view_buttons.append(b)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var delete_level := _button(row, "Delete level", _ask_delete_level)
	delete_level.tooltip_text = "Delete this level's file (asks first)"
	delete_level.add_theme_color_override("font_color", Color(1.0, 0.62, 0.58))
	delete_level.add_theme_color_override("font_hover_color", Color(1.0, 0.75, 0.72))
	_button(row, "▶ Play", _playtest).tooltip_text = "Playtest (unsaved changes included)"
	_save_button = UiStyle.accent(_button(row, "Save", func() -> void: _save()))


func _build_inspector() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.card_box(Color(0.09, 0.1, 0.15, 0.95)))
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-292, 70)
	panel.custom_minimum_size = Vector2(276, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ui.add_child(panel)
	# Keep it pinned to the right edge whatever the window size.
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -292
	panel.offset_right = -16
	panel.offset_top = 70

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	_inspector_title = Label.new()
	_inspector_title.add_theme_font_size_override("font_size", 22)
	box.add_child(_inspector_title)

	_inspector_hint = Label.new()
	_inspector_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_hint.custom_minimum_size = Vector2(250, 0)
	_inspector_hint.add_theme_font_size_override("font_size", 14)
	_inspector_hint.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	box.add_child(_inspector_hint)

	_rows["position"] = _vector_row(box, "Position", _pos_spins, -500.0, func() -> void:
		selected.position = Vector3(_pos_spins[0].value, _pos_spins[1].value, _pos_spins[2].value))
	_rows["size"] = _vector_row(box, "Size", _size_spins, SNAP, func() -> void:
		selected.set("size", Vector3(_size_spins[0].value, _size_spins[1].value, _size_spins[2].value)))
	var points_row := _row(box, "Points")
	_points = OptionButton.new()
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for direction_name in Spikes.DIRECTIONS:
		_points.add_item(direction_name.capitalize())
	_points.item_selected.connect(func(index: int) -> void:
		if _syncing or not selected is Spikes:
			return
		(selected as Spikes).direction = Spikes.DIRECTIONS[index]
		_mark_dirty())
	points_row.add_child(_points)
	_rows["points"] = points_row
	var pull_row := _row(box, "Gravity")
	_pull = OptionButton.new()
	_pull.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pull.tooltip_text = "Which way gravity pulls inside the field (the way its arrows point)"
	for direction_name in GravityField.DIRECTIONS:
		_pull.add_item(direction_name.capitalize())
	_pull.item_selected.connect(func(index: int) -> void:
		if _syncing or not selected is GravityField:
			return
		(selected as GravityField).direction = GravityField.DIRECTIONS[index]
		_mark_dirty())
	pull_row.add_child(_pull)
	_rows["pull"] = pull_row
	var surface_row := _row(box, "Surface")
	_surface = OptionButton.new()
	_surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for surface_name in Platform.SURFACES:
		_surface.add_item(surface_name.capitalize())
	_surface.item_selected.connect(func(index: int) -> void:
		if _syncing or not selected is Platform:
			return
		(selected as Platform).surface = Platform.SURFACES[index]
		_refresh_inspector()  # Material and colour rows depend on the surface.
		_mark_dirty())
	surface_row.add_child(_surface)
	_rows["surface"] = surface_row
	var material_row := _row(box, "Material")
	_material = OptionButton.new()
	_material.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_material.tooltip_text = "How a normal platform looks: grass over dirt (with tufts and flowers), " \
		+ "a metal beam, bricks with vines, or a plain colour"
	for material_name in Platform.MATERIALS:
		_material.add_item(material_name.capitalize())
	_material.item_selected.connect(func(index: int) -> void:
		if _syncing or not selected is Platform:
			return
		var p := selected as Platform
		p.material = Platform.MATERIALS[index]
		# Start each material in its own colour; pick another below if you like.
		match p.material:
			Platform.GRASS:
				p.color = Platform.GRASS_COLOR
				p.dirt_color = Platform.DIRT_COLOR
			Platform.METAL:
				p.color = Platform.METAL_COLOR
			Platform.BRICK:
				p.color = Platform.BRICK_COLOR
		_refresh_inspector()
		_mark_dirty())
	material_row.add_child(_material)
	_rows["material"] = material_row
	_rows["move"] = _vector_row(box, "Moves by", _move_spins, -500.0, func() -> void:
		(selected as Platform).move_offset = Vector3(_move_spins[0].value, _move_spins[1].value, _move_spins[2].value)
		_rows["time"].visible = (selected as Platform).is_moving())
	_rows["move"].tooltip_text = "How far the platform slides during play (0, 0, 0 = it stays put). " \
		+ "The see-through copy shows where it ends up."
	var time_row := _row(box, "Time (s)")
	_time_spin = SpinBox.new()
	_time_spin.min_value = 0.5
	_time_spin.max_value = 30.0
	_time_spin.step = 0.5
	_time_spin.suffix = "s one way"
	_time_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_spin.value_changed.connect(func(v: float) -> void:
		if _syncing or not selected is Platform:
			return
		(selected as Platform).move_time = v
		_mark_dirty("time"))
	time_row.add_child(_time_spin)
	_rows["time"] = time_row
	_rows["wall"] = _vector_row(box, "Shape", _wall_spins, SNAP, func() -> void:
		var wall := selected as RoundWall
		wall.radius = _wall_spins[0].value
		wall.height = _wall_spins[1].value, ["R", "H"])

	var color_row := _row(box, "Color")
	_color_button = ColorPickerButton.new()
	_color_button.custom_minimum_size = Vector2(0, 32)
	_color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_color_button.edit_alpha = false
	_color_button.color_changed.connect(func(c: Color) -> void:
		if _syncing or not (selected is Platform or selected is RoundWall):
			return
		selected.set("color", c)
		_mark_dirty("color"))
	color_row.add_child(_color_button)
	_rows["color"] = color_row
	var dirt_row := _row(box, "Dirt")
	_dirt_button = ColorPickerButton.new()
	_dirt_button.custom_minimum_size = Vector2(0, 32)
	_dirt_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dirt_button.edit_alpha = false
	_dirt_button.color_changed.connect(func(c: Color) -> void:
		if _syncing or not selected is Platform:
			return
		(selected as Platform).dirt_color = c
		_mark_dirty("dirt"))
	dirt_row.add_child(_dirt_button)
	_rows["dirt"] = dirt_row

	var text_row := VBoxContainer.new()
	var text_label := Label.new()
	text_label.text = "Text"
	text_label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	text_row.add_child(text_label)
	_text_edit = TextEdit.new()
	_text_edit.custom_minimum_size = Vector2(0, 90)
	_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text_edit.text_changed.connect(func() -> void:
		if _syncing or not selected is Hint:
			return
		(selected as Hint).text = _text_edit.text
		_mark_dirty("text"))
	text_row.add_child(_text_edit)
	box.add_child(text_row)
	_rows["text"] = text_row

	var facing_row := _row(box, "Camera faces")
	_facing = OptionButton.new()
	_facing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for dir_name in ["North", "West", "South", "East"]:
		_facing.add_item(dir_name)
	_facing.item_selected.connect(func(index: int) -> void:
		if _syncing or not selected is Marker3D:
			return
		selected.rotation.y = index * PI * 0.5
		_mark_dirty())
	facing_row.add_child(_facing)
	_rows["facing"] = facing_row


func _refresh_inspector() -> void:
	var kind := _kind(selected) if selected != null else ""
	_inspector_title.text = kind if kind != "" else "Nothing selected"
	match kind:
		"Platform":
			_inspector_hint.text = "In 2D, a platform's collision stretches forever along the view direction. " \
				+ "Set \"Moves by\" to make it a moving platform. Ice is slippery; honey is slow and weakens jumps; one way can be jumped through from below. " \
				+ "Material is just the look of a normal platform: grass (pick grass and dirt colours), metal or brick."
		"Round wall":
			_inspector_hint.text = "Next to it, F flattens the player onto its curved surface and the camera " \
				+ "orbits with them. Anything lined up with the wall from the camera counts as a ledge."
		"Coin":
			_inspector_hint.text = "Touch it to collect it. Like the goal, in 2D it only has to line up on " \
				+ "screen. The level-complete screen shows how many coins were found."
		"Spikes":
			_inspector_hint.text = "Touching them kills the player (the level restarts). Size along the " \
				+ "direction they point is their height. Spikes touching a moving platform ride along with it."
		"Camera lock":
			_inspector_hint.text = "While the player is inside, F can't switch 3D/2D and Q / E can't rotate " \
				+ "the 2D view. No collision. In 2D it only has to line up on screen, like everything else."
		"Gravity field":
			_inspector_hint.text = "Inside it, gravity pulls the way the arrows point (pick it under Gravity): " \
				+ "up for ceilings, north / south / east / west for walls. No collision. In 2D it only has to line " \
				+ "up on screen; gravity pointing into or out of the screen turns 2D into a top-down maze. " \
				+ "Where fields overlap the smallest wins."
		"Double jump":
			_inspector_hint.text = "Picking this up lets the player jump once more in mid-air for the rest " \
				+ "of the level. A level can have at most one, and doesn't need one."
		"Sign":
			_inspector_hint.text = "Signs appear when the player is within 7 units (real 3D distance)."
		"Goal":
			_inspector_hint.text = "Touching this ends the level. In 2D it only has to line up on screen."
		"Spawn point":
			_inspector_hint.text = "Where the player starts, and which way the camera faces at first."
		_:
			_inspector_hint.text = "Click something to edit it, or add a platform.\n\n" \
				+ "Tip: use the 2D N/S and 2D E/W views to see what lines up when the world is flattened."
	_rows["position"].visible = selected != null
	_rows["size"].visible = kind in ["Platform", "Camera lock", "Gravity field", "Spikes"]
	_rows["points"].visible = kind == "Spikes"
	_rows["pull"].visible = kind == "Gravity field"
	_rows["move"].visible = kind == "Platform"
	_rows["surface"].visible = kind == "Platform"
	_rows["time"].visible = kind == "Platform" and (selected as Platform).is_moving()
	_rows["wall"].visible = kind == "Round wall"
	_rows["color"].visible = kind == "Round wall" \
		or (kind == "Platform" and (selected as Platform).surface in [Platform.NORMAL, Platform.ONE_WAY])
	_rows["material"].visible = kind == "Platform" and (selected as Platform).surface == Platform.NORMAL
	var grass := kind == "Platform" and (selected as Platform).shown_material() == Platform.GRASS
	_rows["dirt"].visible = grass
	(_rows["color"].get_child(0) as Label).text = "Grass" if grass else "Color"
	_rows["text"].visible = kind == "Sign"
	_rows["facing"].visible = kind == "Spawn point"
	_sync_inspector_values()


func _sync_inspector_values() -> void:
	if selected == null:
		return
	_syncing = true
	for i in 3:
		_pos_spins[i].set_value_no_signal(selected.position[i])
	if selected is Platform:
		var p := selected as Platform
		for i in 3:
			_size_spins[i].set_value_no_signal(p.size[i])
			_move_spins[i].set_value_no_signal(p.move_offset[i])
		_time_spin.set_value_no_signal(p.move_time)
		_surface.select(maxi(Platform.SURFACES.find(p.surface), 0))
		_material.select(maxi(Platform.MATERIALS.find(p.material), 0))
		_color_button.color = p.color
		_dirt_button.color = p.dirt_color
	if selected is CameraLockField or selected is GravityField or selected is Spikes:
		for i in 3:
			_size_spins[i].set_value_no_signal((selected.get("size") as Vector3)[i])
	if selected is GravityField:
		_pull.select(maxi(GravityField.DIRECTIONS.find((selected as GravityField).direction), 0))
	if selected is Spikes:
		_points.select(maxi(Spikes.DIRECTIONS.find((selected as Spikes).direction), 0))
	if selected is RoundWall:
		var w := selected as RoundWall
		_wall_spins[0].set_value_no_signal(w.radius)
		_wall_spins[1].set_value_no_signal(w.height)
		_color_button.color = w.color
	if selected is Hint and _text_edit.text != (selected as Hint).text:
		_text_edit.text = (selected as Hint).text
	if selected is Marker3D:
		_facing.select(posmod(roundi(selected.rotation.y / (PI * 0.5)), 4))
	_syncing = false


func _vector_row(parent: Control, label: String, spins: Array[SpinBox], min_value: float, apply: Callable,
		axes: Array = ["X", "Y", "Z"]) -> Control:
	var row := _row(parent, label)
	for axis: String in axes:
		var spin := SpinBox.new()
		spin.step = SNAP
		spin.min_value = min_value
		spin.max_value = 500.0
		spin.allow_greater = true
		spin.allow_lesser = min_value < 0.0
		spin.prefix = axis
		spin.custom_minimum_size = Vector2(70, 0)
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.value_changed.connect(func(_v: float) -> void:
			if _syncing or selected == null:
				return
			apply.call()
			_mark_dirty("spin:" + label)
			_update_highlight())
		row.add_child(spin)
		spins.append(spin)
	return row


func _row(parent: Control, label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(66, 0)
	l.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	l.add_theme_font_size_override("font_size", 14)
	row.add_child(l)
	parent.add_child(row)
	return row


func _add_menu_item(text: String, action: Callable) -> void:
	_add_menu.get_popup().add_item(text, _add_items.size())
	_add_items.append(action)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.reset_size()
	_toast.position.x = (get_viewport().get_visible_rect().size.x - _toast.size.x) * 0.5
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
