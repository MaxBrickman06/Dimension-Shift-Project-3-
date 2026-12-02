class_name Outfits
## Hats, outfits and masks for the player, bought with coins in the Store (StoreMenu) and saved
## by Settings. Each item fits one slot ("hat", "outfit" or "mask") and one item per slot is worn
## at a time, so a hat, an outfit and a mask can all be on together. A mask replaces the face
## (see Player.apply_outfits) and locks the Character menu's face editor while it's on.
## Items are built from simple shapes, attached to the player's Visual node: the player faces -Z,
## the head is a sphere of radius 0.32 centred at y 1.27, the body a capsule of radius 0.33 from
## y 0 to 1.02.

## In Store order. "price" is in coins (the game has 96 to find; everything costs 94).
const ITEMS: Dictionary = {
	"tie": {"name": "Tie", "slot": "outfit", "price": 4},
	"bowtie": {"name": "Bow tie", "slot": "outfit", "price": 4},
	"winter_hat": {"name": "Winter hat", "slot": "hat", "price": 6},
	"ball_cap": {"name": "Ball cap", "slot": "hat", "price": 6},
	"domino_mask": {"name": "Domino mask", "slot": "mask", "price": 6},
	"top_hat": {"name": "Top hat", "slot": "hat", "price": 8},
	"cowboy_hat": {"name": "Cowboy hat", "slot": "hat", "price": 8},
	"ninja_mask": {"name": "Ninja mask", "slot": "mask", "price": 10},
	"viking_hat": {"name": "Viking helmet", "slot": "hat", "price": 12},
	"carnival_mask": {"name": "Carnival mask", "slot": "mask", "price": 12},
	"hero_cape": {"name": "Hero cape", "slot": "outfit", "price": 18},
}

const BLACK := Color(0.08, 0.08, 0.1)
const RED := Color(0.8, 0.13, 0.15)


## The item `id` as a node to add under the player's Visual node.
static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	match id:
		"top_hat":
			_add(root, _cylinder(0.42, 0.42, 0.03), BLACK, Vector3(0, 1.53, 0))
			_add(root, _cylinder(0.26, 0.27, 0.42), BLACK, Vector3(0, 1.75, 0))
			_add(root, _cylinder(0.275, 0.275, 0.07), RED, Vector3(0, 1.585, 0))
		"cowboy_hat":
			var brown := Color(0.55, 0.36, 0.2)
			_add(root, _cylinder(0.56, 0.56, 0.03), brown, Vector3(0, 1.51, 0))
			_add(root, _cylinder(0.2, 0.26, 0.26), brown, Vector3(0, 1.65, 0))
			_add(root, _cylinder(0.265, 0.265, 0.05), Color(0.25, 0.15, 0.08), Vector3(0, 1.55, 0))
		"winter_hat":
			_add(root, _dome(0.335), RED, Vector3(0, 1.33, 0))
			_add(root, _cylinder(0.345, 0.345, 0.12), Color(0.95, 0.95, 0.95), Vector3(0, 1.39, 0))
			_add(root, _sphere(0.09), Color(0.95, 0.95, 0.95), Vector3(0, 1.69, 0))
		"viking_hat":
			_add(root, _dome(0.34), Color(0.6, 0.62, 0.66), Vector3(0, 1.32, 0))
			_add(root, _cylinder(0.345, 0.345, 0.06), Color(0.45, 0.3, 0.15), Vector3(0, 1.34, 0))
			for side in [-1.0, 1.0]:
				_add(root, _cylinder(0.0, 0.07, 0.34), Color(0.95, 0.9, 0.78),
					Vector3(0.33 * side, 1.55, 0), Vector3(0, 0, -50 * side))
		"ball_cap":
			var blue := Color(0.15, 0.35, 0.7)
			_add(root, _dome(0.335), blue, Vector3(0, 1.3, 0))
			_add(root, _box(Vector3(0.38, 0.03, 0.24)), blue, Vector3(0, 1.32, -0.36), Vector3(-8, 0, 0))
		"tie":
			_add(root, _box(Vector3(0.1, 0.08, 0.05)), RED, Vector3(0, 0.92, -0.25))
			_add(root, _box(Vector3(0.12, 0.44, 0.03)), RED, Vector3(0, 0.66, -0.33), Vector3(-10, 0, 0))
		"bowtie":
			var blue := Color(0.2, 0.3, 0.75)
			for side in [-1.0, 1.0]:
				_add(root, _prism(Vector3(0.14, 0.13, 0.05)), blue, Vector3(0.08 * side, 0.92, -0.25), Vector3(0, 0, 90 * side))
			_add(root, _box(Vector3(0.05, 0.06, 0.06)), blue, Vector3(0, 0.92, -0.26))
		"hero_cape":
			_add(root, _box(Vector3(0.62, 0.9, 0.03)), RED, Vector3(0, 0.55, 0.37), Vector3(8, 0, 0))
			_add(root, _cylinder(0.24, 0.24, 0.06), RED, Vector3(0, 0.95, 0.0))
		"domino_mask":
			_add(root, _box(Vector3(0.46, 0.13, 0.05)), BLACK, Vector3(0, 1.31, -0.3))
			for side in [-1.0, 1.0]:
				_add(root, _sphere(0.045), Color(0.95, 0.95, 0.95), Vector3(0.1 * side, 1.31, -0.33))
		"carnival_mask":
			var gold := Color(0.9, 0.72, 0.25)
			_add(root, _box(Vector3(0.5, 0.2, 0.05)), gold, Vector3(0, 1.33, -0.3))
			for side in [-1.0, 1.0]:
				_add(root, _sphere(0.06), BLACK, Vector3(0.11 * side, 1.33, -0.33))
			_add(root, _box(Vector3(0.05, 0.3, 0.02)), Color(0.55, 0.2, 0.65), Vector3(0.22, 1.52, -0.3), Vector3(0, 0, -25))
		"ninja_mask":
			_add(root, _cylinder(0.33, 0.33, 0.07), RED, Vector3(0, 1.45, 0))
			_add(root, _cylinder(0.325, 0.325, 0.13), BLACK, Vector3(0, 1.08, 0))
			for side in [-1.0, 1.0]:
				_add(root, _box(Vector3(0.05, 0.22, 0.02)), RED, Vector3(0.05 * side, 1.35, 0.33), Vector3(-20, 0, 15 * side))
	return root


static func _add(root: Node3D, mesh: PrimitiveMesh, color: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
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
