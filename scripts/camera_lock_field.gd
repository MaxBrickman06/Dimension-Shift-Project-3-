@tool
class_name CameraLockField
extends Node3D
## A see-through red box with no collision; things seen through it ripple like heat haze.
## While the player is inside it, the camera is locked: F can't switch between 3D and 2D,
## and in 2D Q / E can't rotate the view. A red camera-and-lock
## icon at the top of the screen shows when this is happening (see Hud).
##
## "Inside" follows the same rules as everything else in this game: in 3D the middle of the
## player's body must be inside the box; in 2D depth doesn't exist, so it only has to line up
## with the box on screen; on a round wall only the angle around the wall and the height count.

const COLOR: Color = Color(1.0, 0.28, 0.28)
const HAZE_SHADER: Shader = preload("res://shaders/heat_haze.gdshader")

@export var size: Vector3 = Vector3(6.0, 4.0, 6.0):
	set(value):
		size = value.max(Vector3(0.5, 0.5, 0.5))
		_rebuild()

var _box: MeshInstance3D
var _edges: MeshInstance3D


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group("camera_lock")


## The field's box in world space.
func get_world_aabb() -> AABB:
	return AABB(global_position - size * 0.5, size)


## True if the player counts as inside the field in their current view (see the class notes).
func contains(player: Player) -> bool:
	var box := get_world_aabb()
	var center := player.center()
	if center.y < box.position.y or center.y > box.end.y:
		return false
	if player.is_wrapped():
		var span := WrapSpace.box_span(player.wrap_wall, box)
		return WrapSpace.span_has(span, player.wrap_wall.angle_of(center))
	for axis in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		if axis == player.flat_axis:
			continue  # Depth doesn't matter in 2D.
		if center[axis] < box.position[axis] or center[axis] > box.end[axis]:
			return false
	return true


func _rebuild() -> void:
	if _box == null:
		_box = MeshInstance3D.new()
		_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_box)
		_edges = MeshInstance3D.new()
		_edges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_edges)
	# A red tint that makes everything seen through the box ripple like heat above a fire
	# (shaders/heat_haze.gdshader), drawn unshaded so it reads the same in sun and shadow.
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := ShaderMaterial.new()
	material.shader = HAZE_SHADER
	material.set_shader_parameter("tint", Color(0.85, 0.08, 0.06))  # A deeper red than the edges, so it tints rather than washes out.
	mesh.material = material
	_box.mesh = mesh

	# Brighter edges, so the box's shape is easy to see.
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
	# The editor's click target (if it has one) follows the size.
	var pick := get_node_or_null("EditorPick")
	if pick != null:
		((pick.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = size
