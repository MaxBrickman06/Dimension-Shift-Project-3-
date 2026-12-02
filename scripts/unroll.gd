class_name Unroll
extends Node
## Unrolls a round wall into a flat 2D strip: the "flat round walls" view.
##
## Wrapped onto a round wall, the player runs around a circle and only the angle around the wall
## and the height matter (see WrapSpace). This view draws exactly that: the wall's curved surface
## is opened out into a flat rectangle facing the camera, and the rest of the world is stretched
## with it. A point at angle a around the wall and height y is drawn at
##     x = (a - anchor) * radius        (radius: the circle the player runs along)
##     y = y
## and its distance from the wall's axis becomes its depth, so everything lined up with the
## player around the wall lines up with them on screen, at true size along the player's circle.
## Things far out from the wall get narrower (they cover less angle), things behind the wall
## come round to the sides, and the far side of the wall is the left and right edges of the strip.
##
## How: every material in the level gets a copy whose vertex shader moves each vertex through
## that mapping (a "bend"), weighted by `amount` (0 = the real world, 1 = fully unrolled). In
## between, the surface is a circle of growing radius that keeps touching the wall at the anchor,
## so the wall visibly opens up into a plane rather than sliding. StandardMaterial3Ds are turned
## into the shader code Godot generates for them, so they look the same. The bend reads two
## global shader parameters, so one value change moves the whole world at once.
##
## Details:
## - The anchor is the camera's direction around the wall, so the camera always looks straight
##   at the unrolled plane; the player is drawn at (their angle - anchor) * radius, i.e. the
##   camera's smooth follow works as usual.
## - The back of the wall (half a turn from the anchor) is where the strip's two edges meet. Each
##   object's angles are measured from its own centre, so it never gets split there: it moves to
##   the other edge as a whole. Each pixel fades out (dithered) as it nears the back, and an
##   object fades briefly as its centre crosses, so the jump doesn't show. Measuring each corner on its own instead made platforms crossing the back lose
##   whole faces, popping in and out at the screen edges. Objects on the wall's axis (the wall
##   itself) are still measured point by point; their triangles that cross the back are dropped.
## - Things are culled by where they really are, so every converted mesh gets a wide cull margin.
## - Signs (Label3D) can't take a custom material, so they are moved instead.
## - Collision isn't touched: it already works by angle and height (WrapSpace).

## Global shader parameters, declared in project.godot ([shader_globals]).
const PARAM_AMOUNT: StringName = &"unroll_amount"
const PARAM_FRAME: StringName = &"unroll_frame"
## How long the wall takes to open out, and to close up again (about as long as the camera
## takes to swing back into 3D).
const OPEN_TIME: float = 0.7
const CLOSE_TIME: float = 0.5
## Extra room around every converted mesh before it counts as off screen (see the class notes).
const CULL_MARGIN: float = 400.0

## Declared at the top of every converted shader.
const HEADER: String = """
// --- Unroll (scripts/unroll.gd): bends the world flat around a round wall. ---
global uniform float unroll_amount;
global uniform vec4 unroll_frame;  // Wall axis x, wall axis z, anchor angle, radius.
varying float unroll_d;
varying vec2 unroll_sc;
varying float unroll_whole;  // 1: angles measured from the object's centre (see unroll_ref).
varying float unroll_edge;  // How far (in radians) the object's centre is from the back of the wall.

// Where an object's angles are measured from: its own centre `o`, so none of its triangles ever
// straddles the back of the wall (they'd be split across the strip); the whole object moves to
// the other edge at once instead, while faded out. Objects on the axis (the wall itself) can't
// do that and use the anchor, as single points.
void unroll_ref(vec3 o, out float ca, out float cd, out float whole) {
	vec2 rel = o.xz - unroll_frame.xy;
	if (length(rel) > unroll_frame.w * 0.5) {
		ca = atan(rel.x, rel.y);
		cd = mod(ca - unroll_frame.z + PI, TAU) - PI;
		whole = 1.0;
	} else {
		ca = unroll_frame.z;
		cd = 0.0;
		whole = 0.0;
	}
}

// `p` bent: its angle is measured from `ca` and offset by `cd` (see unroll_ref).
vec3 unroll_point(vec3 p, float ca, float cd, out float turn, out float d) {
	vec2 c = unroll_frame.xy;
	float a0 = unroll_frame.z;
	float rad = unroll_frame.w;
	vec2 rel = p.xz - c;
	float r = length(rel);
	d = (r > 0.0001 ? mod(atan(rel.x, rel.y) - ca + PI, TAU) - PI : 0.0) + cd;
	float t = clamp(unroll_amount, 0.0, 1.0);
	vec2 n = vec2(sin(a0), cos(a0));
	vec2 tg = vec2(cos(a0), -sin(a0));
	vec2 q;
	if (t > 0.999) {
		q = c + n * r + tg * (d * rad);
		turn = -d;
	} else {
		float rho = rad / (1.0 - t);
		float phi = d * (1.0 - t);
		q = c + n * (rad - rho) + (n * cos(phi) + tg * sin(phi)) * (rho + r - rad);
		turn = phi - d;
	}
	return vec3(q.x, p.y, q.y);
}

mat3 unroll_rotation(float a) {
	return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
}

// A 4x4 ordered-dither threshold for screen pixel `p`, for fading opaque surfaces by discarding.
float unroll_dither(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}
// --- End of unroll. ---
"""

## Appended to vertex() for shaders working in model space (the default).
const VERTEX_MODEL: String = """
	// Unroll (see the header).
	float unroll_dd = 0.0;
	float unroll_ca;
	float unroll_cd;
	float unroll_wh;
	unroll_ref(MODEL_MATRIX[3].xyz, unroll_ca, unroll_cd, unroll_wh);
	if (unroll_amount > 0.0) {
		vec3 unroll_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float unroll_turn;
		vec3 unroll_b = unroll_point(unroll_w, unroll_ca, unroll_cd, unroll_turn, unroll_dd);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(unroll_b, 1.0)).xyz;
		mat3 unroll_m = mat3(MODEL_MATRIX);
		mat3 unroll_mi = inverse(unroll_m);
		mat3 unroll_r = unroll_rotation(unroll_turn);
		NORMAL = normalize(transpose(unroll_m) * (unroll_r * (MODEL_NORMAL_MATRIX * NORMAL)));
		TANGENT = unroll_mi * (unroll_r * (unroll_m * TANGENT));
		BINORMAL = unroll_mi * (unroll_r * (unroll_m * BINORMAL));
	}
	unroll_d = unroll_dd;
	unroll_sc = vec2(sin(unroll_dd), cos(unroll_dd));
	unroll_whole = unroll_wh;
	unroll_edge = unroll_wh > 0.5 ? PI - abs(unroll_cd) : PI;
"""

## Appended to vertex() for shaders with render_mode world_vertex_coords.
const VERTEX_WORLD: String = """
	// Unroll (see the header).
	float unroll_dd = 0.0;
	float unroll_ca;
	float unroll_cd;
	float unroll_wh;
	unroll_ref(MODEL_MATRIX[3].xyz, unroll_ca, unroll_cd, unroll_wh);
	if (unroll_amount > 0.0) {
		float unroll_turn;
		VERTEX = unroll_point(VERTEX, unroll_ca, unroll_cd, unroll_turn, unroll_dd);
		mat3 unroll_r = unroll_rotation(unroll_turn);
		NORMAL = normalize(unroll_r * NORMAL);
		TANGENT = unroll_r * TANGENT;
		BINORMAL = unroll_r * BINORMAL;
	}
	unroll_d = unroll_dd;
	unroll_sc = vec2(sin(unroll_dd), cos(unroll_dd));
	unroll_whole = unroll_wh;
	unroll_edge = unroll_wh > 0.5 ? PI - abs(unroll_cd) : PI;
"""

## Appended to vertex() for billboards (they set MODELVIEW_MATRIX): only their position moves.
const VERTEX_BILLBOARD: String = """
	// Unroll (see the header): a billboard only moves, it keeps facing the camera.
	float unroll_dd = 0.0;
	if (unroll_amount > 0.0) {
		vec3 unroll_o = MODEL_MATRIX[3].xyz;
		float unroll_turn;
		vec3 unroll_b = unroll_point(unroll_o, unroll_frame.z, 0.0, unroll_turn, unroll_dd);
		MODELVIEW_MATRIX[3] = MODELVIEW_MATRIX[3] + vec4(mat3(VIEW_MATRIX) * (unroll_b - unroll_o), 0.0);
	}
	unroll_d = unroll_dd;
	unroll_sc = vec2(sin(unroll_dd), cos(unroll_dd));
	unroll_whole = 1.0;
	unroll_edge = PI;
"""

## Put at the start of fragment(). Fades things out near the back of the wall, where they jump
## from one edge of the strip to the other, by dithered discarding (so opaque materials can fade
## too). And for objects measured point by point (on the axis), drops the pixels of triangles
## that cross the back: their corners' angles (unroll_d) jump from +PI to -PI, so the straight-
## line blend between them no longer matches the angle of the point itself (from the blended
## sin / cos).
const FRAGMENT: String = """
	// Unroll (see the header).
	if (unroll_amount > 0.0) {
		if (unroll_whole < 0.5 && abs(atan(unroll_sc.x, unroll_sc.y) - unroll_d) > 0.5) {
			discard;
		}
		// Each pixel fades as it nears the back (and past it, for an object reaching round), and a
		// whole object fades quickly as its centre crosses, hiding its jump to the other edge.
		float unroll_fade = smoothstep(-0.05, 0.3, PI - abs(unroll_d)) * smoothstep(0.0, 0.12, unroll_edge);
		float unroll_keep = mix(1.0, unroll_fade, clamp(unroll_amount, 0.0, 1.0));
		if (unroll_keep < 1.0 && unroll_dither(FRAGCOORD.xy) >= unroll_keep) {
			discard;
		}
	}
"""

## 0 = the real world, 1 = fully unrolled.
var amount: float = 0.0:
	set(value):
		amount = value
		_push()
## The round wall being unrolled, or null.
var wall: RoundWall = null
## The circle the player runs along (distances around the wall are measured on it).
var radius: float = 1.0
## The direction around the wall (an angle, see RoundWall.angle_of) that faces the camera.
var anchor: float = 0.0
## Once the camera is orbiting `wall`, the anchor follows its yaw (see the class notes).
var rig: CameraRig

## Whether the level's materials have been converted yet.
var _prepared: bool = false
var _root: Node
## Original material -> its unrolling copy, and shader code -> converted Shader.
var _materials: Dictionary = {}
var _shaders: Dictionary = {}
## [StandardMaterial3D, its copy, the colour last copied] triples, kept in step while unrolled.
var _base_pairs: Array[Array] = []
## The level's signs (found once: none are added while playing), and each one's real position
## while it is moved (see the class notes).
var _signs: Array[Node] = []
var _sign_homes: Dictionary = {}
var _tween: Tween
var _rescan: float = 0.0


func _ready() -> void:
	_push()


func _exit_tree() -> void:
	if _tween != null:
		_tween.kill()
	_restore_signs()
	# Leave the shared parameters as they were for whatever is shown next (menus, the editor).
	RenderingServer.global_shader_parameter_set(PARAM_AMOUNT, 0.0)


## Converts every material under `root` (and from then on, anything added to it) so it can be
## unrolled. Safe to call more than once. Done when a level with a round wall loads, so the
## shaders compile up front rather than with a stutter on the first wrap.
func prepare(root: Node) -> void:
	_root = root
	if _prepared:
		return
	_prepared = true
	_signs = root.find_children("*", "Hint", true, false)
	_convert_tree(root)
	get_tree().node_added.connect(_on_node_added)


func is_prepared() -> bool:
	return _prepared


## Starts unrolling `round_wall` (the player runs at `circle_radius` from its axis) from where the
## camera is looking (`angle`). Returns when it's fully flat.
func open(round_wall: RoundWall, circle_radius: float, angle: float) -> void:
	wall = round_wall
	radius = circle_radius
	anchor = angle
	await _animate(1.0)


## Rolls the world back up. Returns when it's back to normal.
func close() -> void:
	await _animate(0.0)
	wall = null
	_restore_signs()


## Back to the real world at once (respawning).
func reset() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	amount = 0.0
	wall = null
	_restore_signs()


func _animate(to: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "amount", to, (OPEN_TIME if to > amount else CLOSE_TIME) * absf(to - amount))
	await _tween.finished


func _process(delta: float) -> void:
	if wall != null and rig != null and rig.wrap_wall == wall:
		anchor = rig.yaw
	_push()
	if amount <= 0.0 or wall == null:
		return
	_move_signs()
	# shortcut: only the colour is synced (the one thing scripts change at run time, e.g. fades);
	# sync the rest too if something starts animating metallic, roughness or emission.
	for pair in _base_pairs:
		var from := pair[0] as BaseMaterial3D
		if is_instance_valid(from) and from.albedo_color != pair[2]:
			pair[2] = from.albedo_color
			(pair[1] as ShaderMaterial).set_shader_parameter("albedo", from.albedo_color)
	# Materials swapped in at run time are picked up here. Only the player does that (its colour
	# and the red flash on spikes); new nodes are converted as they're added (_on_node_added).
	_rescan -= delta
	var player := get_tree().get_first_node_in_group("player")
	if _rescan <= 0.0 and player != null and _prepared:
		_rescan = 0.25
		_convert_tree(player)


## Sends the current state to the shaders.
func _push() -> void:
	if not is_inside_tree():
		return
	var center := wall.global_position if wall != null else Vector3.ZERO
	RenderingServer.global_shader_parameter_set(PARAM_AMOUNT, amount if wall != null else 0.0)
	RenderingServer.global_shader_parameter_set(PARAM_FRAME, Vector4(center.x, center.z, anchor, maxf(radius, 0.01)))


## Where `point` is drawn at the current amount (the same as the shader's unroll_point).
func bend(point: Vector3) -> Vector3:
	if wall == null or amount <= 0.0:
		return point
	return bend_point(point, wall.global_position, anchor, radius, amount)


static func bend_point(point: Vector3, center: Vector3, anchor_angle: float, circle_radius: float, t: float) -> Vector3:
	var rel := Vector2(point.x - center.x, point.z - center.z)
	var r := rel.length()
	var d := wrapf(atan2(rel.x, rel.y) - anchor_angle, -PI, PI) if r > 0.0001 else 0.0
	var n := Vector2(sin(anchor_angle), cos(anchor_angle))
	var tg := Vector2(cos(anchor_angle), -sin(anchor_angle))
	var c := Vector2(center.x, center.z)
	var q: Vector2
	t = clampf(t, 0.0, 1.0)
	if t > 0.999:
		q = c + n * r + tg * (d * circle_radius)
	else:
		var rho := circle_radius / (1.0 - t)
		var phi := d * (1.0 - t)
		q = c + n * (circle_radius - rho) + (n * cos(phi) + tg * sin(phi)) * (rho + r - circle_radius)
	return Vector3(q.x, point.y, q.y)


func _move_signs() -> void:
	for node in _signs:
		var sign_node := node as Node3D
		if not is_instance_valid(sign_node):
			continue
		if not _sign_homes.has(sign_node):
			_sign_homes[sign_node] = sign_node.global_position
		sign_node.global_position = bend(_sign_homes[sign_node])


func _restore_signs() -> void:
	for sign_node: Variant in _sign_homes:
		if is_instance_valid(sign_node):
			(sign_node as Node3D).global_position = _sign_homes[sign_node]
	_sign_homes.clear()


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D and _root != null and _root.is_ancestor_of(node):
		# Most nodes set up their meshes in _ready, which runs after this.
		_convert_node.call_deferred(node)


func _convert_tree(root: Node) -> void:
	if root is GeometryInstance3D:
		_convert_node(root)
	for child in root.get_children():
		_convert_tree(child)


## Gives `node` unrolling copies of its materials (and a wide cull margin).
func _convert_node(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if node is Label3D or node is SpriteBase3D:
		return  # These build their own materials; signs are moved instead (see _move_signs).
	var geometry := node as GeometryInstance3D
	if geometry == null:
		return
	geometry.extra_cull_margin = maxf(geometry.extra_cull_margin, CULL_MARGIN)
	if geometry.material_override != null:
		geometry.material_override = convert_material(geometry.material_override)
		return
	var mesh: Mesh = null
	if geometry is MeshInstance3D:
		mesh = (geometry as MeshInstance3D).mesh
	elif geometry is MultiMeshInstance3D and (geometry as MultiMeshInstance3D).multimesh != null:
		mesh = (geometry as MultiMeshInstance3D).multimesh.mesh
	if mesh == null:
		return
	if geometry is MeshInstance3D:
		var instance := geometry as MeshInstance3D
		for i in mesh.get_surface_count():
			var current := instance.get_surface_override_material(i)
			if current == null:
				current = mesh.surface_get_material(i)
			if current != null:
				var converted := convert_material(current)
				if converted != current:
					instance.set_surface_override_material(i, converted)
	elif mesh.get_surface_count() == 1:
		if mesh.surface_get_material(0) != null:
			geometry.material_override = convert_material(mesh.surface_get_material(0))
	else:
		# A MultiMesh with several surfaces: convert the mesh's own materials.
		for i in mesh.get_surface_count():
			var current := mesh.surface_get_material(i)
			if current != null:
				mesh.surface_set_material(i, convert_material(current))


## The unrolling copy of `material` (made once and shared). Returns `material` itself if it
## can't be converted (no shader code available, as in headless runs) or already is one.
func convert_material(material: Material) -> Material:
	if material == null or material.has_meta(&"unroll"):
		return material
	if _materials.has(material):
		return _materials[material]
	var converted: Material = material
	if material is ShaderMaterial:
		converted = _convert_shader_material(material as ShaderMaterial)
	elif material is BaseMaterial3D:
		converted = _convert_base_material(material as BaseMaterial3D)
	if converted != material:
		converted.set_meta(&"unroll", true)
		converted.render_priority = material.render_priority
		if material.next_pass != null:
			converted.next_pass = convert_material(material.next_pass)
	_materials[material] = converted
	return converted


func _convert_shader_material(material: ShaderMaterial) -> Material:
	if material.shader == null or material.shader.get_mode() != Shader.MODE_SPATIAL:
		return material
	var shader := _shader_for(material.shader.code)
	if shader == null:
		return material
	var out := ShaderMaterial.new()
	out.shader = shader
	for uniform in material.shader.get_shader_uniform_list():
		var uniform_name: String = uniform["name"]
		out.set_shader_parameter(uniform_name, material.get_shader_parameter(uniform_name))
	return out


func _convert_base_material(material: BaseMaterial3D) -> Material:
	if material.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or material.albedo_texture != null:
		return material  # Not used on level geometry; see base_material_code.
	var shader := _shader_for(base_material_code(material))
	if shader == null:
		return material
	var out := ShaderMaterial.new()
	out.shader = shader
	_sync_base(material, out)
	_base_pairs.append([material, out, material.albedo_color])
	return out


## Copies the values that can change while playing (colours fade, glows pulse).
static func _sync_base(from: BaseMaterial3D, to: ShaderMaterial) -> void:
	to.set_shader_parameter("albedo", from.albedo_color)
	to.set_shader_parameter("metallic", from.metallic)
	to.set_shader_parameter("roughness", from.roughness)
	to.set_shader_parameter("specular", from.metallic_specular)
	to.set_shader_parameter("emission", from.emission)
	to.set_shader_parameter("emission_energy", from.emission_energy_multiplier)


## Shader code that draws like `material` (a StandardMaterial3D), covering what the game's
## materials use: colour (with alpha and vertex colours), metallic, roughness, emission,
## unshaded, cull and depth modes. (Godot builds this code itself for the real material, but
## scripts can't read it back.) The bend is added by inject() like for any other shader.
static func base_material_code(material: BaseMaterial3D) -> String:
	var modes: Array[String] = ["blend_mix"]
	match material.depth_draw_mode:
		BaseMaterial3D.DEPTH_DRAW_ALWAYS:
			modes.append("depth_draw_always")
		BaseMaterial3D.DEPTH_DRAW_DISABLED:
			modes.append("depth_draw_never")
		_:
			modes.append("depth_draw_opaque")
	match material.cull_mode:
		BaseMaterial3D.CULL_FRONT:
			modes.append("cull_front")
		BaseMaterial3D.CULL_DISABLED:
			modes.append("cull_disabled")
		_:
			modes.append("cull_back")
	if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		modes.append("unshaded")
	if material.no_depth_test:
		modes.append("depth_test_disabled")
	var transparent := material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var lines: Array[String] = [
		"shader_type spatial;",
		"render_mode %s;" % ", ".join(modes),
		"uniform vec4 albedo : source_color;",
		"uniform float metallic;",
		"uniform float roughness;",
		"uniform float specular;",
		"uniform vec3 emission : source_color;",
		"uniform float emission_energy;",
		"void fragment() {",
		"	vec4 color = albedo%s;" % (" * COLOR" if material.vertex_color_use_as_albedo else ""),
		"	ALBEDO = color.rgb;",
	]
	if transparent:
		lines.append("	ALPHA = color.a;")
	if material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		lines.append("	METALLIC = metallic;")
		lines.append("	ROUGHNESS = roughness;")
		lines.append("	SPECULAR = specular;")
	if material.emission_enabled:
		lines.append("	EMISSION = emission * emission_energy;")
	lines.append("}")
	return "\n".join(lines) + "\n"


## The converted Shader for `code`, or null if it can't be converted.
func _shader_for(code: String) -> Shader:
	if _shaders.has(code):
		return _shaders[code]
	var converted := inject(code)
	var shader: Shader = null
	if converted != "":
		shader = Shader.new()
		shader.code = converted
	_shaders[code] = shader
	return shader


## `code` (a spatial shader) with the unroll bend added, or "" if it can't be.
static func inject(code: String) -> String:
	if code.strip_edges() == "" or not code.contains("shader_type spatial") or code.contains("unroll_point"):
		return ""
	if code.contains("skip_vertex_transform"):
		return ""  # Vertices arrive in view space; nothing in the game does this.
	# The header goes after "shader_type ...;" and "render_mode ...;".
	var header_at := _statement_end(code, "shader_type")
	var mode_at := _statement_end(code, "render_mode")
	if mode_at > header_at:
		header_at = mode_at
	if header_at < 0:
		return ""
	var vertex_code := VERTEX_MODEL
	var body := _function_body(code, "vertex")
	if code.contains("world_vertex_coords"):
		vertex_code = VERTEX_WORLD
	elif body.x >= 0 and code.substr(body.x, body.y - body.x).contains("MODELVIEW_MATRIX ="):
		vertex_code = VERTEX_BILLBOARD
	# Work from the end of the code backwards, so earlier positions stay valid.
	var out := code
	var fragment := _function_body(out, "fragment")
	var vertex := _function_body(out, "vertex")
	var edits: Array[Array] = []  # [position, text]
	if vertex.x >= 0:
		edits.append([vertex.y, vertex_code])
	else:
		edits.append([out.length(), "\nvoid vertex() {" + vertex_code + "}\n"])
	if fragment.x >= 0:
		edits.append([fragment.x, FRAGMENT])
	else:
		edits.append([out.length(), "\nvoid fragment() {" + FRAGMENT + "}\n"])
	edits.append([header_at, "\n" + HEADER])
	edits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for edit in edits:
		out = out.insert(edit[0], edit[1])
	return out


## Position just after the ";" that ends the statement starting with `keyword`, or -1.
static func _statement_end(code: String, keyword: String) -> int:
	var regex := RegEx.create_from_string("(?m)^\\s*" + keyword + "\\b[^;]*;")
	var found := regex.search(code)
	return found.get_end() if found != null else -1


## The inside of `void name() { ... }`: (just after "{", position of the matching "}"), or (-1, -1).
static func _function_body(code: String, function_name: String) -> Vector2i:
	var regex := RegEx.create_from_string("void\\s+" + function_name + "\\s*\\(\\s*\\)\\s*\\{")
	var found := regex.search(code)
	if found == null:
		return Vector2i(-1, -1)
	var depth := 1
	var i := found.get_end()
	while i < code.length():
		var ch := code[i]
		if ch == "/" and i + 1 < code.length() and code[i + 1] == "/":
			var line_end := code.find("\n", i)
			i = code.length() if line_end < 0 else line_end
			continue
		if ch == "/" and i + 1 < code.length() and code[i + 1] == "*":
			var block_end := code.find("*/", i + 2)
			i = code.length() if block_end < 0 else block_end + 2
			continue
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return Vector2i(found.get_end(), i)
		i += 1
	return Vector2i(-1, -1)
