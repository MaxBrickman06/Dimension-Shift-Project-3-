class_name LevelData
extends RefCounted
## One level as plain data, saved as JSON.
##
## Built-in levels live in res://levels/. When the game runs from the Godot editor, the level
## editor saves straight back there (so edits become part of the project). In an exported build
## res:// is read-only, so edits are saved to user://levels/ and override the built-in copies.

const BUILTIN_DIR: String = "res://levels"
const USER_DIR: String = "user://levels"

var name: String = "Untitled"
var spawn_position: Vector3 = Vector3(0.0, 1.0, 0.0)
var spawn_yaw: float = 0.0
var goal_position: Vector3 = Vector3(0.0, 1.6, -8.0)
## Each: {"position": Vector3, "size": Vector3, "color": Color,
##        "move_offset": Vector3 (zero = doesn't move), "move_time": float (seconds one way),
##        "surface": String (one of Platform.SURFACES), "material": String (one of
##        Platform.MATERIALS; how a normal platform looks), "dirt_color": Color (grass only)}
var platforms: Array[Dictionary] = []
## Each: {"position": Vector3, "text": String}
var hints: Array[Dictionary] = []
## Each: {"position": Vector3 (center), "radius": float, "height": float, "color": Color}
var round_walls: Array[Dictionary] = []
## Where each collectable coin is.
var coins: Array[Vector3] = []
## Each: {"position": Vector3 (center of its box), "size": Vector3, "direction": String
##        (one of Spikes.DIRECTIONS)}. See Spikes.
var spikes: Array[Dictionary] = []
## Each: {"position": Vector3 (center), "size": Vector3}. See CameraLockField.
var camera_locks: Array[Dictionary] = []
## Each: {"position": Vector3 (center), "size": Vector3, "direction": String (one of
##        GravityField.DIRECTIONS: which way gravity pulls inside)}. See GravityField.
var gravity_fields: Array[Dictionary] = []
## The double jump power-up: a level has at most one, and doesn't need one.
var has_double_jump: bool = false
var double_jump_position: Vector3 = Vector3.ZERO


## A small starter level for "New level".
static func starter() -> LevelData:
	var data := LevelData.new()
	data.name = "New Level"
	data.platforms.append({"position": Vector3.ZERO, "size": Vector3(6, 1, 6), "color": Platform.GRASS_COLOR,
		"material": Platform.GRASS, "dirt_color": Platform.DIRT_COLOR})
	data.platforms.append({"position": Vector3(0, 0, -8), "size": Vector3(4, 1, 4), "color": Platform.GRASS_COLOR,
		"material": Platform.GRASS, "dirt_color": Platform.DIRT_COLOR})
	data.goal_position = Vector3(0, 1.6, -8)
	return data


static func load_file(path: String) -> LevelData:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Could not read level file %s" % path)
		return null
	var d: Dictionary = parsed
	var data := LevelData.new()
	data.name = str(d.get("name", "Untitled"))
	var spawn: Dictionary = d.get("spawn", {})
	data.spawn_position = _vec(spawn.get("position", [0, 1, 0]))
	data.spawn_yaw = deg_to_rad(float(spawn.get("yaw_degrees", 0.0)))
	data.goal_position = _vec(d.get("goal", [0, 1.6, -8]))
	for p: Dictionary in d.get("platforms", []):
		data.platforms.append({
			"position": _vec(p.get("position", [0, 0, 0])),
			"size": _vec(p.get("size", [4, 1, 4])),
			"color": Color.html(str(p.get("color", "#8c99b3"))),
			"move_offset": _vec(p.get("move", {}).get("offset", [0, 0, 0])),
			"move_time": float(p.get("move", {}).get("time", 3.0)),
			"surface": str(p.get("surface", Platform.NORMAL)),
			"material": str(p.get("material", Platform.PLAIN)),
			"dirt_color": Color.html(str(p.get("dirt_color", "#" + Platform.DIRT_COLOR.to_html(false)))),
		})
	for h: Dictionary in d.get("hints", []):
		data.hints.append({"position": _vec(h.get("position", [0, 2, 0])), "text": str(h.get("text", ""))})
	for c in d.get("coins", []):
		data.coins.append(_vec(c))
	for k: Dictionary in d.get("spikes", []):
		data.spikes.append({"position": _vec(k.get("position", [0, 0.75, 0])), "size": _vec(k.get("size", [2, 0.5, 2])),
			"direction": str(k.get("direction", Spikes.UP))})
	for f: Dictionary in d.get("camera_locks", []):
		data.camera_locks.append({"position": _vec(f.get("position", [0, 2, 0])), "size": _vec(f.get("size", [6, 4, 6]))})
	for g: Dictionary in d.get("gravity_fields", []):
		data.gravity_fields.append({"position": _vec(g.get("position", [0, 3, 0])), "size": _vec(g.get("size", [6, 6, 6])),
			"direction": str(g.get("direction", Spikes.UP))})
	if d.has("double_jump"):
		data.has_double_jump = true
		data.double_jump_position = _vec(d["double_jump"])
	for w: Dictionary in d.get("round_walls", []):
		data.round_walls.append({
			"position": _vec(w.get("position", [0, 3, 0])),
			"radius": float(w.get("radius", 2.5)),
			"height": float(w.get("height", 6.0)),
			"color": Color.html(str(w.get("color", "#9e94b8"))),
		})
	return data


func to_dict() -> Dictionary:
	var out_platforms: Array = []
	for p in platforms:
		var out_p := {
			"position": _arr(p["position"]),
			"size": _arr(p["size"]),
			"color": "#" + (p["color"] as Color).to_html(false),
		}
		# Optional keys are only written when used, so older levels keep their short format.
		var offset: Vector3 = p.get("move_offset", Vector3.ZERO)
		if p.get("surface", Platform.NORMAL) != Platform.NORMAL:
			out_p["surface"] = p["surface"]
		var look: String = p.get("material", Platform.PLAIN)
		if look != Platform.PLAIN:
			out_p["material"] = look
		if look == Platform.GRASS:
			out_p["dirt_color"] = "#" + (p.get("dirt_color", Platform.DIRT_COLOR) as Color).to_html(false)
		if offset.length_squared() > 0.0001:
			out_p["move"] = {"offset": _arr(offset), "time": snappedf(p.get("move_time", 3.0), 0.01)}
		out_platforms.append(out_p)
	var out_hints: Array = []
	for h in hints:
		out_hints.append({"position": _arr(h["position"]), "text": h["text"]})
	var out := {
		"name": name,
		"spawn": {"position": _arr(spawn_position), "yaw_degrees": snappedf(rad_to_deg(spawn_yaw), 0.01)},
		"goal": _arr(goal_position),
		"platforms": out_platforms,
		"hints": out_hints,
	}
	if not coins.is_empty():
		var out_coins: Array = []
		for c in coins:
			out_coins.append(_arr(c))
		out["coins"] = out_coins
	if not spikes.is_empty():
		var out_spikes: Array = []
		for k in spikes:
			out_spikes.append({"position": _arr(k["position"]), "size": _arr(k["size"]), "direction": k["direction"]})
		out["spikes"] = out_spikes
	if not camera_locks.is_empty():
		var out_locks: Array = []
		for f in camera_locks:
			out_locks.append({"position": _arr(f["position"]), "size": _arr(f["size"])})
		out["camera_locks"] = out_locks
	if not gravity_fields.is_empty():
		var out_fields: Array = []
		for g in gravity_fields:
			out_fields.append({"position": _arr(g["position"]), "size": _arr(g["size"]), "direction": g["direction"]})
		out["gravity_fields"] = out_fields
	if has_double_jump:
		out["double_jump"] = _arr(double_jump_position)
	# Only written when used, so levels without round walls keep their old, shorter format.
	if not round_walls.is_empty():
		var out_walls: Array = []
		for w in round_walls:
			out_walls.append({
				"position": _arr(w["position"]),
				"radius": snappedf(w["radius"], 0.001),
				"height": snappedf(w["height"], 0.001),
				"color": "#" + (w["color"] as Color).to_html(false),
			})
		out["round_walls"] = out_walls
	return out


func save_file(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict(), "\t", false))
	return OK


## Where saves go: the project folder when running from the Godot editor, user:// otherwise.
static func save_dir() -> String:
	return BUILTIN_DIR if OS.has_feature("editor") else USER_DIR


## File names (e.g. "level_01.json") of every level, in play order.
static func list_files() -> PackedStringArray:
	var names: Dictionary = {}
	for dir: String in [BUILTIN_DIR, USER_DIR]:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				names[f] = true
	var sorted := PackedStringArray(names.keys())
	sorted.sort()
	return sorted


## Full path to load a level from, preferring the saved copy that's actually in use.
static func path_for(file_name: String) -> String:
	var user_path := USER_DIR.path_join(file_name)
	var builtin_path := BUILTIN_DIR.path_join(file_name)
	if OS.has_feature("editor"):
		return builtin_path if FileAccess.file_exists(builtin_path) else user_path
	return user_path if FileAccess.file_exists(user_path) else builtin_path


## Deletes a level's file(s). In an exported build the built-in copy is packed into the game and
## can't be removed, so that returns ERR_UNAUTHORIZED (a saved override is still removed).
## A level that was never saved has no file, which counts as success.
static func delete_file(file_name: String) -> Error:
	var result := OK
	for dir: String in [BUILTIN_DIR, USER_DIR]:
		var path := dir.path_join(file_name)
		if not FileAccess.file_exists(path):
			continue
		if dir == BUILTIN_DIR and not OS.has_feature("editor"):
			result = ERR_UNAUTHORIZED
			continue
		var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if err != OK:
			result = err
	return result


static func next_file_name() -> String:
	var files := list_files()
	var n := files.size() + 1
	while files.has("level_%02d.json" % n):
		n += 1
	return "level_%02d.json" % n


static func _vec(v: Variant) -> Vector3:
	var a: Array = v
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
