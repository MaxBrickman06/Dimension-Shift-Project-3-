@tool
class_name GravityField
extends Node3D
## A see-through purple box full of drifting arrows. While the player is inside it, gravity pulls
## the way the arrows point instead of straight down (like the gravity fields in Mario Galaxy):
## up to walk on ceilings, or north / south / east / west to walk on walls. Leaving every field
## puts gravity back to normal.
##
## "Inside" works like a camera lock field: in 3D the middle of the player's body must be in the
## box; in 2D depth doesn't exist, so it only has to line up on screen. Where fields overlap, the
## smallest one wins, so a small field can carve an exception out of a big one.
## Fields do nothing while the player is wrapped onto a round wall.
##
## In 2D, a field whose arrows point along the screen just turns the side view (the camera rolls
## so "down" is still the bottom of the screen). A field whose arrows point into (or out of) the
## screen turns the 2D view into a top-down game: see Player.is_top_down().

const COLOR: Color = Color(0.62, 0.38, 1.0)
## Gravity directions, in the order the editor lists them (the same names spikes use).
const DIRECTIONS: Array[String] = [Spikes.DOWN, Spikes.UP, Spikes.NORTH, Spikes.SOUTH, Spikes.EAST, Spikes.WEST]
## Roughly how far apart the arrows are.
const ARROW_SPACING: float = 2.0
## How fast the arrows drift along the field, in units per second.
const DRIFT_SPEED: float = 1.2
const MAX_ARROWS: int = 160

@export var size: Vector3 = Vector3(6.0, 6.0, 6.0):
	set(value):
		size = value.max(Vector3(0.5, 0.5, 0.5))
		_rebuild()

## Which way gravity pulls inside: one of DIRECTIONS.
@export var direction: String = Spikes.UP:
	set(value):
		direction = value if DIRECTIONS.has(value) else Spikes.UP
		_rebuild()

var _box: MeshInstance3D
var _edges: MeshInstance3D
var _arrows: MultiMeshInstance3D
## Each arrow's resting spot (local), before drifting.
var _arrow_spots: PackedVector3Array = []
var _time: float = 0.0


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group("gravity_field")


## The unit vector gravity points along for one of DIRECTIONS.
static func vector_for(dir_name: String) -> Vector3:
	match dir_name:
		Spikes.UP:
			return Vector3.UP
		Spikes.NORTH:
			return Vector3.FORWARD  # -Z
		Spikes.SOUTH:
			return Vector3.BACK
		Spikes.EAST:
			return Vector3.RIGHT
		Spikes.WEST:
			return Vector3.LEFT
	return Vector3.DOWN


func gravity() -> Vector3:
	return vector_for(direction)


## The field's box in world space.
func get_world_aabb() -> AABB:
	return AABB(global_position - size * 0.5, size)


func volume() -> float:
	return size.x * size.y * size.z


## True if the player counts as inside the field in their current view (see the class notes).
func contains(player: Player) -> bool:
	if player.is_wrapped():
		return false
	var box := get_world_aabb()
	var center := player.center()
	for axis in 3:
		if axis == player.flat_axis:
			continue  # Depth doesn't matter in 2D.
		if center[axis] < box.position[axis] or center[axis] > box.end[axis]:
			return false
	return true


func _process(delta: float) -> void:
	if _arrows == null or _arrow_spots.is_empty():
		return
	_time += delta
	_place_arrows()


func _rebuild() -> void:
	if _box == null:
		_box = MeshInstance3D.new()
		_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_box)
		_edges = MeshInstance3D.new()
		_edges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_edges)
		_arrows = MultiMeshInstance3D.new()
		_arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_arrows)
	# A faint purple tint, visible from inside too, drawn unshaded so it reads the same in sun and
	# shadow (the same look as the red camera lock box, in a different colour).
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(COLOR, 0.1)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.material = material
	_box.mesh = mesh

	var lines := ImmediateMesh.new()
	var line_material := StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(COLOR, 0.75)
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lines.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
	var local := AABB(-size * 0.5, size)
	for edge in [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		lines.surface_add_vertex(local.get_endpoint(edge[0]))
		lines.surface_add_vertex(local.get_endpoint(edge[1]))
	lines.surface_end()
	_edges.mesh = lines

	_build_arrows()
	# The editor's click target (if it has one) follows the size.
	var pick := get_node_or_null("EditorPick")
	if pick != null:
		((pick.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = size


## Lays out a grid of arrows through the box: rows across it, and a few deep along the direction
## they point, so the field reads from any angle (in 2D looking along the arrows they show as
## round "targets", which is how into-the-screen gravity looks).
func _build_arrows() -> void:
	var dir := gravity()
	var along := _axis_of(dir)
	var counts := Vector3i.ONE
	for axis in 3:
		var spacing := ARROW_SPACING * (1.25 if axis == along else 1.0)
		counts[axis] = maxi(1, floori(size[axis] / spacing))
	while counts.x * counts.y * counts.z > MAX_ARROWS:
		var biggest := 0
		for axis in 3:
			if counts[axis] > counts[biggest]:
				biggest = axis
		counts[biggest] = maxi(1, counts[biggest] - 1)
	_arrow_spots.clear()
	for i in counts.x:
		for j in counts.y:
			for k in counts.z:
				var cell := Vector3((i + 0.5) / counts.x, (j + 0.5) / counts.y, (k + 0.5) / counts.z)
				_arrow_spots.append(-size * 0.5 + cell * size)

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _arrow_mesh()
	multimesh.instance_count = _arrow_spots.size()
	_arrows.multimesh = multimesh
	_place_arrows()


## Moves every arrow along the field (wrapping round at the far side) and fades it in and out
## near the box's ends, so the arrows seem to flow the way gravity pulls.
func _place_arrows() -> void:
	var multimesh := _arrows.multimesh
	if multimesh == null or multimesh.instance_count != _arrow_spots.size():
		return
	var dir := gravity()
	var along := _axis_of(dir)
	var length: float = size[along]
	var spacing := length / maxf(1.0, roundf(length / (ARROW_SPACING * 1.25)))
	var basis := _arrow_basis(dir)
	for n in _arrow_spots.size():
		var spot := _arrow_spots[n]
		var t: float = spot[along] * dir[along] + length * 0.5 + fmod(_time * DRIFT_SPEED, spacing)
		t = fposmod(t, length)  # Distance from the end the arrows come in at.
		spot[along] = (t - length * 0.5) * dir[along]
		var fade := clampf(minf(t, length - t) / minf(1.0, length * 0.5), 0.0, 1.0)
		multimesh.set_instance_transform(n, Transform3D(basis, spot))
		multimesh.set_instance_color(n, Color(COLOR.lightened(0.35), 0.75 * fade))


## One arrow pointing along +Y: a thin shaft and a cone for the head, plus a ring around the base
## of the head so it still reads as an arrow when seen end-on.
static func _arrow_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.07
	shaft.bottom_radius = 0.07
	shaft.height = 0.6
	shaft.radial_segments = 8
	shaft.rings = 1
	tool.append_from(shaft, 0, Transform3D(Basis.IDENTITY, Vector3(0, -0.2, 0)))
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.28
	head.height = 0.42
	head.radial_segments = 12
	head.rings = 1
	tool.append_from(head, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.31, 0)))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.38
	ring.rings = 16
	ring.ring_segments = 6
	tool.append_from(ring, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
	var mesh := tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color.WHITE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.surface_set_material(0, material)
	return mesh


## Turns +Y onto `dir`.
static func _arrow_basis(dir: Vector3) -> Basis:
	if dir.is_equal_approx(Vector3.UP):
		return Basis.IDENTITY
	if dir.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, dir))


static func _axis_of(v: Vector3) -> int:
	var a := v.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector3.AXIS_X
	return Vector3.AXIS_Y if a.y >= a.z else Vector3.AXIS_Z
