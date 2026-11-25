@tool
class_name Platform
extends Node3D
## An axis-aligned box the player can stand on, in both 3D and 2D.
##
## At runtime it builds three collision bodies (see Layers) so the dimension switch works
## automatically, and keeps them in sync if the size changes (the level editor resizes live).
## Keep platforms unrotated: the 2D collision and depth logic assume axis-aligned boxes.
##
## A platform with a non-zero `move_offset` is a moving platform: during play it slides from its
## start position to start + move_offset and back, taking `move_time` seconds each way and easing
## in and out at the ends. Its collision bodies are then AnimatableBody3Ds, so the physics engine
## carries a player standing on it (in 3D and in the flat 2D view). In the level editor and in
## thumbnails it stays put and shows a see-through "ghost" at the far end of its path instead.
##
## `surface` changes how the platform feels to stand on (see Player). Surfaces other than
## NORMAL have a fixed, recognizable look so players can read them at a glance.
##
## `material` is only how a normal platform looks (see shaders/platform_material.gdshader):
## GRASS (a grass layer over dirt, with tufts and flowers scattered on top automatically; `color`
## is the grass, `dirt_color` the dirt), METAL (a truss beam in `color`), BRICK (bricks in `color`
## with vines), or PLAIN (a flat colour, the original look).

## How far the 2D collision is stretched along the depth axis. Large enough to cover any level.
const FLAT_EXTENT: float = 1000.0

const NORMAL: String = "normal"
## Slippery: very little grip, so you keep sliding.
const ICE: String = "ice"
## Sticky: slow to walk on, and jumps from it are much lower.
const HONEY: String = "honey"
## Semi-solid: you can jump up through it from below (or walk through its sides); only its top
## is solid, and only once your feet are above it. See Player._update_one_way().
const ONE_WAY: String = "one_way"
## Every surface type, in the order the editor lists them.
const SURFACES: Array[String] = [NORMAL, ICE, HONEY, ONE_WAY]
const ONE_WAY_SHADER: Shader = preload("res://shaders/one_way.gdshader")
const PLAIN: String = "plain"
const GRASS: String = "grass"
const METAL: String = "metal"
const BRICK: String = "brick"
## Every material, in the order the editor lists them.
const MATERIALS: Array[String] = [GRASS, METAL, BRICK, PLAIN]
const MATERIAL_SHADER: Shader = preload("res://shaders/platform_material.gdshader")
const GRASS_COLOR: Color = Color(0.36, 0.72, 0.3)
const DIRT_COLOR: Color = Color(0.47, 0.29, 0.16)
const METAL_COLOR: Color = Color(0.78, 0.24, 0.2)
const BRICK_COLOR: Color = Color(0.66, 0.3, 0.22)
const FLOWER_COLORS: Array[Color] = [Color(0.72, 0.5, 0.95), Color(1.0, 0.95, 0.95), Color(1.0, 0.85, 0.25), Color(1.0, 0.55, 0.7)]
const ICE_COLOR: Color = Color(0.55, 0.8, 1.0)
const HONEY_COLOR: Color = Color(0.78, 0.42, 0.04)

@export var size: Vector3 = Vector3(4.0, 1.0, 4.0):
	set(value):
		size = value.max(Vector3(0.25, 0.25, 0.25))
		_rebuild_mesh()
		_rebuild_ghost()
		_update_shapes()

@export var color: Color = Color(0.55, 0.6, 0.7):
	set(value):
		color = value
		_rebuild_mesh()
		_rebuild_ghost()

## What the platform is made of: one of SURFACES.
@export var surface: String = NORMAL:
	set(value):
		surface = value if SURFACES.has(value) else NORMAL
		_rebuild_mesh()
		_rebuild_ghost()

## What a normal platform looks like: one of MATERIALS.
@export var material: String = PLAIN:
	set(value):
		material = value if MATERIALS.has(value) else PLAIN
		_rebuild_mesh()
		_rebuild_ghost()

## The dirt under the grass, for GRASS platforms (`color` is the grass).
@export var dirt_color: Color = DIRT_COLOR:
	set(value):
		dirt_color = value
		_rebuild_mesh()

## How far the platform travels from its start position (zero = it doesn't move).
@export var move_offset: Vector3 = Vector3.ZERO:
	set(value):
		move_offset = value
		_rebuild_ghost()

## Seconds to travel one way along move_offset.
@export var move_time: float = 3.0:
	set(value):
		move_time = maxf(value, 0.2)

## True while the level is being played (set by LevelBuilder before the platform is added).
## Moving platforms only move when this is on.
var animate: bool = false
## How far the platform moved in its latest physics step (zero for platforms that don't move).
var last_delta: Vector3 = Vector3.ZERO

var _start_position: Vector3
var _time: float = 0.0
var _mesh_instance: MeshInstance3D
var _ghost: MeshInstance3D
## Grass tufts and flowers on top of a GRASS platform.
var _decor: Node3D
var _solid_shape: BoxShape3D
var _flat_z_shape: BoxShape3D
var _flat_x_shape: BoxShape3D
## The collision bodies (3D, flat Z, flat X), so one-way platforms can be passed through.
var bodies: Array[PhysicsBody3D] = []


func _ready() -> void:
	_rebuild_mesh()
	_rebuild_ghost()
	_start_position = position
	set_physics_process(animate and is_moving())
	if Engine.is_editor_hint():
		return
	_solid_shape = _add_body("Solid", Layers.SOLID)
	_flat_z_shape = _add_body("FlatZ", Layers.FLAT_Z)
	_flat_x_shape = _add_body("FlatX", Layers.FLAT_X)
	_update_shapes()
	add_to_group("platforms")
	if surface == ONE_WAY:
		add_to_group("one_way")


func is_one_way() -> bool:
	return surface == ONE_WAY


func is_moving() -> bool:
	return move_offset.length_squared() > 0.0001


## Where the platform is `seconds` into its back-and-forth trip, relative to its start.
func offset_at(seconds: float) -> Vector3:
	var phase := fmod(seconds, move_time * 2.0) / move_time  # 0..2: there and back.
	var k := phase if phase <= 1.0 else 2.0 - phase
	return move_offset * (0.5 - 0.5 * cos(PI * k))  # Eases in and out at both ends.


func _physics_process(delta: float) -> void:
	_time += delta
	var before := global_position
	position = _start_position + offset_at(_time)
	last_delta = global_position - before


## The platform's box in world space.
func get_world_aabb() -> AABB:
	return AABB(global_position - size * 0.5, size)


func _add_body(body_name: String, layer: int) -> BoxShape3D:
	# Moving platforms use AnimatableBody3D so the physics engine knows their velocity and
	# carries whoever stands on them; sync_to_physics moves them in step with the physics frame.
	var body: PhysicsBody3D
	if animate and is_moving():
		var animatable := AnimatableBody3D.new()
		animatable.sync_to_physics = false
		body = animatable
	else:
		body = StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	bodies.append(body)
	return box


func _update_shapes() -> void:
	if _solid_shape == null:
		return
	_solid_shape.size = size
	_flat_z_shape.size = Vector3(size.x, size.y, FLAT_EXTENT)
	_flat_x_shape.size = Vector3(FLAT_EXTENT, size.y, size.z)


func _rebuild_mesh() -> void:
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _surface_material()
	_mesh_instance.mesh = mesh
	_rebuild_decor()


## The look actually used: surfaces other than NORMAL have their own, so material only counts
## on normal platforms.
func shown_material() -> String:
	return material if surface == NORMAL else PLAIN


## Random but repeatable for this platform: the same level always gets the same details.
func _detail_seed() -> int:
	return hash(Vector3i((position * 4.0).round())) ^ hash(Vector3i((size * 4.0).round()))


## Scatters grass tufts and flowers over the top of a GRASS platform.
func _rebuild_decor() -> void:
	if _decor != null:
		remove_child(_decor)  # Out of the tree now, so the new one can take its name.
		_decor.queue_free()
		_decor = null
	if shown_material() != GRASS:
		return
	_decor = Node3D.new()
	_decor.name = "GrassDecor"
	add_child(_decor)
	var rng := RandomNumberGenerator.new()
	rng.seed = _detail_seed()
	var area := size.x * size.z
	var top := size.y * 0.5
	var margin := 0.15
	var spot := func() -> Vector3:
		return Vector3(rng.randf_range(-size.x * 0.5 + margin, size.x * 0.5 - margin), top,
			rng.randf_range(-size.z * 0.5 + margin, size.z * 0.5 - margin))

	var tufts := _new_multimesh(_tuft_mesh(), mini(roundi(area * 0.7), 240), false)
	for i in tufts.instance_count:
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3))
		tufts.set_instance_transform(i, Transform3D(b, spot.call()))
	_add_multimesh(tufts, _flat_material(color.darkened(0.12), false))

	var flower_count := mini(roundi(area * 0.16), 60)
	var stems := _new_multimesh(_stem_mesh(), flower_count, false)
	var heads := _new_multimesh(_flower_mesh(), flower_count, true)
	for i in flower_count:
		var at: Vector3 = spot.call()
		var height := rng.randf_range(0.16, 0.3)
		stems.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1, height / 0.2, 1)), at))
		heads.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at + Vector3.UP * height))
		heads.set_instance_color(i, FLOWER_COLORS[rng.randi() % FLOWER_COLORS.size()])
	_add_multimesh(stems, _flat_material(color.darkened(0.25), false))
	_add_multimesh(heads, _flat_material(Color.WHITE, true))


func _new_multimesh(mesh: Mesh, count: int, colors: bool) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = colors
	multimesh.mesh = mesh
	multimesh.instance_count = count
	return multimesh


func _add_multimesh(multimesh: MultiMesh, mat: Material) -> void:
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decor.add_child(instance)


static func _flat_material(c: Color, use_vertex_color: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.vertex_color_use_as_albedo = use_vertex_color
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## A tuft: three thin blades leaning out from one spot.
static func _tuft_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade := PrismMesh.new()
	blade.size = Vector3(0.07, 0.22, 0.015)
	for k in 3:
		var b := Basis(Vector3.UP, k * TAU / 3.0) * Basis(Vector3.RIGHT, 0.3)
		tool.append_from(blade, 0, Transform3D(b, b * Vector3(0, 0.11, 0)))
	return tool.commit()


static func _stem_mesh() -> Mesh:
	var stem := CylinderMesh.new()
	stem.top_radius = 0.012
	stem.bottom_radius = 0.012
	stem.height = 0.2
	stem.radial_segments = 4
	stem.rings = 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(stem, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
	return tool.commit()


## A flower head: four round petals (they take the instance colour).
static func _flower_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var petal := SphereMesh.new()
	petal.radius = 0.04
	petal.height = 0.05
	petal.radial_segments = 6
	petal.rings = 3
	for k in 4:
		var offset := Basis(Vector3.UP, k * TAU / 4.0) * Vector3(0.045, 0, 0)
		tool.append_from(petal, 0, Transform3D(Basis.IDENTITY, offset))
	return tool.commit()


## The color the platform actually shows: its own, unless the surface has a fixed look.
func display_color() -> Color:
	match surface:
		ICE:
			return ICE_COLOR
		HONEY:
			return HONEY_COLOR
	return color


func _surface_material() -> Material:
	var look := shown_material()
	if look != PLAIN:
		var shaded := ShaderMaterial.new()
		shaded.shader = MATERIAL_SHADER
		shaded.set_shader_parameter("kind", [GRASS, METAL, BRICK].find(look) + 1)
		shaded.set_shader_parameter("base_color", color)
		shaded.set_shader_parameter("dirt_color", dirt_color)
		shaded.set_shader_parameter("box_size", size)
		shaded.set_shader_parameter("seed", float(_detail_seed() % 1000))
		return shaded
	if surface == ONE_WAY:
		# Diagonal stripes with gaps between them, like Minecraft's world border.
		var striped := ShaderMaterial.new()
		striped.shader = ONE_WAY_SHADER
		striped.set_shader_parameter("stripe_color", color)
		striped.set_shader_parameter("box_size", size)
		return striped
	var mat := StandardMaterial3D.new()
	mat.albedo_color = display_color()
	mat.roughness = 0.85
	match surface:
		ICE:
			# Glassy and shiny, with a cold blue glow so it reads as ice even in shadow.
			mat.roughness = 0.2
			mat.metallic_specular = 0.6
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.5
			mat.clearcoat_roughness = 0.1
			mat.emission_enabled = true
			mat.emission = Color(0.2, 0.45, 0.8)
			mat.emission_energy_multiplier = 0.12
		HONEY:
			# Thick, wet-looking amber with a warm glow, like light coming through honey.
			mat.roughness = 0.35
			mat.metallic_specular = 0.4
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.3
			mat.emission_enabled = true
			mat.emission = Color(0.6, 0.25, 0.0)
			mat.emission_energy_multiplier = 0.15
	return mat


## The see-through copy at the far end of a moving platform's path, with a line along the path.
## Only shown while not animating (the level editor and thumbnails).
func _rebuild_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if animate or not is_moving() or not is_inside_tree():
		return
	_ghost = MeshInstance3D.new()
	_ghost.name = "MoveGhost"
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(display_color(), 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	_ghost.mesh = box
	_ghost.position = move_offset
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var line := ImmediateMesh.new()
	var line_material := StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(1, 1, 1, 0.8)
	line_material.no_depth_test = true
	line.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
	line.surface_add_vertex(-move_offset)
	line.surface_add_vertex(Vector3.ZERO)
	line.surface_end()
	var line_instance := MeshInstance3D.new()
	line_instance.mesh = line
	_ghost.add_child(line_instance)
	add_child(_ghost)
