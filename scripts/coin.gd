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
	# Like the art design: a gold disc with a raised rim, a second ring inside it, and a diamond
	# in the middle, on both faces. Built lying flat (face along Y), then stood on its edge.
	var face := Node3D.new()
	face.rotation_degrees.x = 90.0
	_spinner.add_child(face)
	var body := _gold(Color(1.0, 0.78, 0.18), 0.6)
	var detail := _gold(Color(1.0, 0.9, 0.45), 1.1)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.32
	disc.bottom_radius = 0.32
	disc.height = 0.06
	disc.radial_segments = 32
	_add_part(face, disc, body, Transform3D.IDENTITY)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.27
	rim.outer_radius = 0.34
	rim.rings = 32
	_add_part(face, rim, detail, Transform3D.IDENTITY)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.215
	ring.rings = 32
	ring.ring_segments = 8
	var diamond := BoxMesh.new()
	diamond.size = Vector3(0.13, 0.05, 0.13)
	for side: float in [1.0, -1.0]:
		var squash := Basis.IDENTITY.scaled(Vector3(1.0, 0.6, 1.0))
		_add_part(face, ring, detail, Transform3D(squash, Vector3(0, 0.025 * side, 0)))
		_add_part(face, diamond, detail, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.035 * side, 0)))
	if not Engine.is_editor_hint():
		add_to_group("coin")


static func _gold(c: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = c
	material.metallic = 0.9
	material.roughness = 0.25
	material.emission_enabled = true
	material.emission = Color(1.0, 0.7, 0.15)
	material.emission_energy_multiplier = glow
	return material


static func _add_part(parent: Node3D, mesh: Mesh, material: Material, xform: Transform3D) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.transform = xform
	parent.add_child(part)


func _process(delta: float) -> void:
	if not is_collected:
		_spinner.rotate_y(delta * 3.0)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_collected:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	# screen_offset ignores depth the way the current view does (see Player.screen_offset).
	if player.screen_offset(global_position).length() < REACH_DISTANCE:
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
