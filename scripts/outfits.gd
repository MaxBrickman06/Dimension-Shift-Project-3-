class_name Outfits
## Hats, masks and outfits for the player (from the Character Customizer design doc). Bought in
## the Store (StoreMenu), worn and recoloured in the Locker (Character menu, hanger button), saved
## by Settings. Each item fits one slot ("hat", "mask" or "outfit"); one item per slot is worn at
## a time. A mask replaces the face (see Player.apply_outfits) and locks the face editor.
## Items are built from simple shapes, attached to the player's Visual node: the player faces -Z,
## the head is a sphere of radius 0.32 centred at y 1.27, the body a capsule of radius 0.33 from
## y 0 to 1.02. Hats sit with their rim at y 1.4 or above: the face is flat text in front of the
## head (up to y ~1.39) and would poke through a hat that comes lower.

const SLOTS: Array[String] = ["hat", "mask", "outfit"]

## In Store order. "price" is in coins (the game has 96; everything costs 82). "colors": the
## parts the player can recolour, as [label, default]. "letter": the cap also takes a letter.
const ITEMS: Dictionary = {
	"winter_hat": {"name": "Winter hat", "slot": "hat", "price": 5,
		"colors": [["Hat", Color(0.25, 0.5, 0.9)], ["Trim", Color(0.95, 0.95, 0.95)]]},
	"top_hat": {"name": "Top hat", "slot": "hat", "price": 8, "colors": [["Band", Color(0.8, 0.13, 0.15)]]},
	"viking_hat": {"name": "Viking helm", "slot": "hat", "price": 8, "colors": [["Trim", Color(0.65, 0.45, 0.2)]]},
	"cowboy_hat": {"name": "Cowboy hat", "slot": "hat", "price": 5, "colors": []},
	"ball_cap": {"name": "Ball cap", "slot": "hat", "price": 3, "colors": [["Cap", Color(0.85, 0.15, 0.15)]]},
	"letter_cap": {"name": "Letter cap", "slot": "hat", "price": 6, "colors": [["Cap", Color(0.2, 0.6, 0.35)]], "letter": true},
	"ninja_mask": {"name": "Ninja mask", "slot": "mask", "price": 6, "colors": [["Band", Color(0.8, 0.13, 0.15)]]},
	"domino_mask": {"name": "Domino mask", "slot": "mask", "price": 10, "colors": [["Mask", Color(0.08, 0.08, 0.1)]]},
	"carnival_mask": {"name": "Carnival mask", "slot": "mask", "price": 10, "colors": [["Mask", Color(0.9, 0.72, 0.25)]]},
	"tie": {"name": "Tie", "slot": "outfit", "price": 4, "colors": [["Tie", Color(0.8, 0.13, 0.15)]]},
	"bowtie": {"name": "Bow tie", "slot": "outfit", "price": 3, "colors": [["Bow", Color(0.8, 0.13, 0.15)]]},
	"suit": {"name": "Suit", "slot": "outfit", "price": 8,
		"colors": [["Jacket", Color(0.1, 0.1, 0.12)], ["Shirt", Color(0.95, 0.95, 0.95)], ["Tie", Color(0.8, 0.13, 0.15)]]},
	"hero_cape": {"name": "Cape", "slot": "outfit", "price": 6, "colors": [["Cape", Color(0.8, 0.13, 0.15)]]},
}

const BLACK := Color(0.08, 0.08, 0.1)
const WHITE := Color(0.95, 0.95, 0.95)
const DEFAULT_LETTER: String = "D"


## The default colours of item `id`.
static func default_colors(id: String) -> Array[Color]:
	var out: Array[Color] = []
	for entry: Array in ITEMS[id]["colors"]:
		out.append(entry[1])
	return out


## Item `id` as a node to add under the player's Visual node. `colors`: one per entry in its
## "colors" (defaults when empty); `skin`: the player's body colour, seen through mask holes;
## `letter`: the letter cap's letter.
static func build(id: String, colors: Array = [], skin: Color = Color(0.95, 0.45, 0.25), letter: String = DEFAULT_LETTER) -> Node3D:
	var c: Array = colors if colors.size() == ITEMS[id]["colors"].size() else default_colors(id)
	var root := Node3D.new()
	root.name = id
	match id:
		"winter_hat":
			_add(root, _dome(0.335), c[0], Vector3(0, 1.41, 0))
			_add(root, _cylinder(0.345, 0.345, 0.12), c[1], Vector3(0, 1.45, 0))
			_add(root, _sphere(0.09), c[1], Vector3(0, 1.77, 0))
		"top_hat":
			_add(root, _cylinder(0.42, 0.42, 0.03), BLACK, Vector3(0, 1.53, 0))
			_add(root, _cylinder(0.26, 0.27, 0.42), BLACK, Vector3(0, 1.75, 0))
			_add(root, _cylinder(0.275, 0.275, 0.07), c[0], Vector3(0, 1.585, 0))
		"viking_hat":
			_add(root, _dome(0.34), Color(0.6, 0.62, 0.66), Vector3(0, 1.4, 0))
			_add(root, _cylinder(0.345, 0.345, 0.07), c[0], Vector3(0, 1.42, 0))
			_add(root, _box(Vector3(0.05, 0.3, 0.05)), c[0], Vector3(0, 1.57, -0.24), Vector3(-40, 0, 0))
			for side in [-1.0, 1.0]:
				_add(root, _cylinder(0.0, 0.07, 0.34), Color(0.95, 0.9, 0.78),
					Vector3(0.33 * side, 1.62, 0), Vector3(0, 0, -50 * side))
		"cowboy_hat":
			var brown := Color(0.55, 0.36, 0.2)
			_add(root, _cylinder(0.56, 0.56, 0.03), brown, Vector3(0, 1.51, 0))
			_add(root, _cylinder(0.2, 0.26, 0.26), brown, Vector3(0, 1.65, 0))
			_add(root, _cylinder(0.265, 0.265, 0.05), Color(0.25, 0.15, 0.08), Vector3(0, 1.55, 0))
		"ball_cap", "letter_cap":
			_add(root, _dome(0.335), c[0], Vector3(0, 1.4, 0))
			_add(root, _box(Vector3(0.38, 0.03, 0.24)), c[0], Vector3(0, 1.42, -0.36), Vector3(-8, 0, 0))
			if id == "letter_cap":
				# A white badge on the front of the dome, 30 degrees up, with the letter on it.
				var out := Vector3(0, sin(deg_to_rad(30)), -cos(deg_to_rad(30)))
				_add(root, _cylinder(0.1, 0.1, 0.02), WHITE, Vector3(0, 1.4, 0) + out * 0.34, Vector3(-60, 0, 0))
				var label := Label3D.new()
				label.text = letter.substr(0, 1).to_upper()
				label.font_size = 64
				label.pixel_size = 0.0028
				label.modulate = c[0]
				label.outline_size = 0
				label.double_sided = false
				# Label3D shows its front along +Z: point that along `out`, upright on the dome.
				var up := Vector3(0, cos(deg_to_rad(30)), sin(deg_to_rad(30)))
				label.transform = Transform3D(Basis(up.cross(out), up, out), Vector3(0, 1.4, 0) + out * 0.352)
				root.add_child(label)
		"ninja_mask":
			_add(root, _sphere(0.335), BLACK, Vector3(0, 1.27, 0))
			_add(root, _box(Vector3(0.36, 0.09, 0.06)), skin, Vector3(0, 1.31, -0.3))  # Eye slit.
			_add(root, _cylinder(0.345, 0.345, 0.07), c[0], Vector3(0, 1.45, 0))
			for side in [-1.0, 1.0]:
				_add(root, _box(Vector3(0.05, 0.22, 0.02)), c[0], Vector3(0.05 * side, 1.35, 0.33), Vector3(-20, 0, 15 * side))
		"domino_mask":
			_add(root, _box(Vector3(0.46, 0.13, 0.05)), c[0], Vector3(0, 1.31, -0.3))
			for side in [-1.0, 1.0]:
				_add(root, _sphere(0.045), WHITE, Vector3(0.1 * side, 1.31, -0.33))
		"carnival_mask":
			_add(root, _box(Vector3(0.5, 0.2, 0.05)), c[0], Vector3(0, 1.33, -0.3))
			for side in [-1.0, 1.0]:
				_add(root, _sphere(0.06), BLACK, Vector3(0.11 * side, 1.33, -0.33))
			_add(root, _box(Vector3(0.05, 0.3, 0.02)), Color(0.55, 0.2, 0.65), Vector3(0.22, 1.52, -0.3), Vector3(0, 0, -25))
		"tie":
			_collar(root)
			_add(root, _box(Vector3(0.1, 0.08, 0.05)), c[0], Vector3(0, 0.92, -0.25))
			_add(root, _box(Vector3(0.12, 0.44, 0.03)), c[0], Vector3(0, 0.66, -0.33), Vector3(-10, 0, 0))
		"bowtie":
			for side in [-1.0, 1.0]:
				_add(root, _prism(Vector3(0.14, 0.13, 0.05)), c[0], Vector3(0.08 * side, 0.92, -0.25), Vector3(0, 0, 90 * side))
			_add(root, _box(Vector3(0.05, 0.06, 0.06)), c[0], Vector3(0, 0.92, -0.26))
		"suit":
			var jacket := CapsuleMesh.new()
			jacket.radius = 0.345
			jacket.height = 1.0
			_add(root, jacket, c[0], Vector3(0, 0.52, 0))
			_add(root, _box(Vector3(0.2, 0.4, 0.04)), c[1], Vector3(0, 0.74, -0.31), Vector3(-12, 0, 0))
			_add(root, _box(Vector3(0.06, 0.34, 0.03)), c[2], Vector3(0, 0.74, -0.335), Vector3(-12, 0, 0))
		"hero_cape":
			_add(root, _box(Vector3(0.62, 0.9, 0.03)), c[0], Vector3(0, 0.55, 0.37), Vector3(8, 0, 0))
			_add(root, _cylinder(0.24, 0.24, 0.06), c[0], Vector3(0, 0.95, 0.0))
	return root


## A picture of item `id` worn by a plain grey figure, drawn once: the head for hats and masks,
## the body for outfits. Used by the Store and the Locker.
static func icon(id: String, colors: Array = [], letter: String = DEFAULT_LETTER, size: Vector2i = Vector2i(120, 120)) -> Control:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = size
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	container.add_child(viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.82, 0.9)
	env.ambient_light_energy = 0.7
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 155, 0)
	viewport.add_child(sun)
	var skin := Color(0.72, 0.72, 0.76)
	var body := CapsuleMesh.new()
	body.radius = 0.33
	body.height = 1.02
	_add(viewport, body, skin, Vector3(0, 0.51, 0))
	_add(viewport, _sphere(0.32), skin, Vector3(0, 1.27, 0))
	viewport.add_child(build(id, colors, skin, letter))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var outfit: bool = ITEMS[id]["slot"] == "outfit"
	var focus := Vector3(0, 0.7 if outfit else 1.4, 0)
	camera.size = 1.5 if outfit else 1.0
	var eye := focus + Vector3(-1.2, 0.5, -3.0)  # In front and a little to the side.
	camera.transform = Transform3D(Basis.looking_at(focus - eye), eye)
	viewport.add_child(camera)
	return container


## White shirt-collar points either side of the neck, under a tie.
static func _collar(root: Node3D) -> void:
	for side in [-1.0, 1.0]:
		_add(root, _prism(Vector3(0.12, 0.1, 0.03)), WHITE, Vector3(0.07 * side, 0.94, -0.27), Vector3(0, 0, 180 + 35 * side))


static func _add(root: Node, mesh: PrimitiveMesh, color: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.rotation_degrees = rot_deg
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


## The top half of a sphere, flat side down at the node's origin.
static func _dome(radius: float) -> SphereMesh:
	var mesh := _sphere(radius)
	mesh.is_hemisphere = true
	mesh.height = radius
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _prism(size: Vector3) -> PrismMesh:
	var mesh := PrismMesh.new()
	mesh.size = size
	return mesh
