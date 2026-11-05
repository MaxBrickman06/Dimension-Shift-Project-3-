@tool
class_name Coin
extends Node3D
## A collectable coin. Touching it collects it; main.gd counts them and the level-complete
## screen shows how many were found.
## Like the goal, in 2D it only has to line up with the player on screen (depth doesn't
## matter), and on a round wall only the angle around the wall and the height count.

signal collected

## How close the middle of the player's body has to get to the coin.
const REACH_DISTANCE: float = 0.95

var is_collected: bool = false

var _spinner: Node3D


func _ready() -> void:
	_spinner = Node3D.new()
	add_child(_spinner)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.32
	mesh.bottom_radius = 0.32
	mesh.height = 0.08
	mesh.radial_segments = 24
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.8, 0.2)
	material.metallic = 0.9
	material.roughness = 0.25
	material.emission_enabled = true
	material.emission = Color(1.0, 0.7, 0.15)
	material.emission_energy_multiplier = 0.8
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.rotation_degrees.x = 90.0  # Stand the disc up on its edge.
	_spinner.add_child(mesh_instance)
	if not Engine.is_editor_hint():
		add_to_group("coin")


func _process(delta: float) -> void:
	if not is_collected:
		_spinner.rotate_y(delta * 3.0)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_collected:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var offset := player.global_position + Vector3.UP * (Player.HEIGHT * 0.5) - global_position
	if player.is_flat():
		offset[player.flat_axis] = 0.0  # Depth doesn't matter in 2D.
	elif player.is_wrapped():
		var out := player.wrap_wall.radial(player.global_position)
		offset -= out * offset.dot(out)
	if offset.length() < REACH_DISTANCE:
		collect()


func collect() -> void:
	if is_collected:
		return
	is_collected = true
	collected.emit()
	# A quick pop: spin fast, grow and fade out.
	var tween := create_tween().set_parallel()
	tween.tween_property(_spinner, "scale", Vector3.ONE * 1.8, 0.25)
	tween.tween_property(_spinner, "position:y", 0.6, 0.25)
	tween.tween_property(_spinner, "rotation:y", _spinner.rotation.y + TAU * 2.0, 0.25)
	tween.chain().tween_callback(func() -> void: _spinner.visible = false)
