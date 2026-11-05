@tool
class_name Goal
extends Node3D
## The level exit. Touching it finishes the level.
## In 2D it only needs to line up with the player on screen, like everything else.

signal reached

const REACH_DISTANCE: float = 1.3

var _done: bool = false
var _spinner: Node3D


func _ready() -> void:
	_spinner = Node3D.new()
	add_child(_spinner)
	var mesh_instance := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.8, 0.9, 0.8)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.85, 0.3)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.75, 0.2)
	material.emission_energy_multiplier = 1.5
	mesh.material = material
	mesh_instance.mesh = mesh
	_spinner.add_child(mesh_instance)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.5)
	light.omni_range = 5.0
	add_child(light)
	if not Engine.is_editor_hint():
		add_to_group("goal")


func _process(delta: float) -> void:
	_spinner.rotate_y(delta * 1.5)
	_spinner.position.y = sin(Time.get_ticks_msec() * 0.003) * 0.15


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _done:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var offset := player.global_position + Vector3.UP * (Player.HEIGHT * 0.5) - global_position
	if player.is_flat():
		offset[player.flat_axis] = 0.0  # Depth doesn't matter in 2D.
	elif player.is_wrapped():
		# On a round wall, depth is the distance out from the wall: only angle and height count.
		var out := player.wrap_wall.radial(player.global_position)
		offset -= out * offset.dot(out)
	if offset.length() < REACH_DISTANCE:
		_done = true
		reached.emit()
