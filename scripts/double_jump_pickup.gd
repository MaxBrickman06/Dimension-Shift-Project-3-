@tool
class_name DoubleJumpPickup
extends Node3D
## The double jump power-up. Touching it lets the player jump once more in mid-air for the rest
## of the level (falling and respawning keeps it; restarting the level takes it away).
## A level has at most one, and doesn't need one at all.
## Like coins, in 2D it only has to line up with the player on screen, and on a round wall only
## the angle around the wall and the height count.

signal collected

## How close the middle of the player's body has to get to it.
const REACH_DISTANCE: float = 1.0
const COLOR: Color = Color(0.35, 0.95, 1.0)

var is_collected: bool = false

var _spinner: Node3D


func _ready() -> void:
	_spinner = Node3D.new()
	add_child(_spinner)
	# A glowing cyan orb with two stacked "up" arrows inside a ring: reads as "jump, twice".
	var glow := StandardMaterial3D.new()
	glow.albedo_color = COLOR
	glow.emission_enabled = true
	glow.emission = COLOR
	glow.emission_energy_multiplier = 1.2
	glow.roughness = 0.3

	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(COLOR, 0.25)
	shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell.emission_enabled = true
	shell.emission = COLOR
	shell.emission_energy_multiplier = 0.4
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	sphere.material = shell
	orb.mesh = sphere
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spinner.add_child(orb)

	for i in 2:
		var arrow := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.42, 0.24, 0.12)
		prism.material = glow
		arrow.mesh = prism
		arrow.position.y = -0.1 + i * 0.26
		_spinner.add_child(arrow)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.58
	torus.material = glow
	ring.mesh = torus
	ring.rotation_degrees.x = 90.0
	_spinner.add_child(ring)

	var light := OmniLight3D.new()
	light.light_color = COLOR
	light.omni_range = 3.0
	light.light_energy = 0.6
	add_child(light)
	if not Engine.is_editor_hint():
		add_to_group("double_jump")


func _process(delta: float) -> void:
	if is_collected:
		return
	_spinner.rotate_y(delta * 2.0)
	_spinner.position.y = sin(Time.get_ticks_msec() * 0.004) * 0.12


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_collected:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	if player.screen_offset(global_position).length() < REACH_DISTANCE:
		collect()


func collect() -> void:
	if is_collected:
		return
	is_collected = true
	collected.emit()
	var tween := create_tween().set_parallel()
	tween.tween_property(_spinner, "scale", Vector3.ONE * 2.0, 0.3)
	tween.tween_property(_spinner, "position:y", 0.8, 0.3)
	tween.chain().tween_callback(func() -> void: visible = false)
