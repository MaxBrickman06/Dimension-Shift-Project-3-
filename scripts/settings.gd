extends Node
## Autoload for player settings that persist between sessions: fullscreen, music and sound
## effect volume, whether the compass is shown, and how round walls look in 2D. (Key bindings are saved by GameInput, in the
## same file.) F11 or Alt+Enter toggles fullscreen from any screen, including while paused.
##
## Volumes are applied to two audio buses, "Music" and "SFX", created here if the project
## doesn't define them. Anything that plays music or sound effects should use those buses.
##
## When the game runs inside the Godot editor's Game tab ("Embed Game on Next Play"), it is a
## panel inside the editor rather than its own window, and the engine refuses any window mode
## other than windowed. In that case fullscreen is skipped and a short notice explains how to
## get a real window instead. The saved choice is left alone, so it still applies next time the
## game runs in its own window or as an exported build.

signal fullscreen_changed(on: bool)
signal compass_changed(on: bool)
## The player's look (face text, how it's turned, body colour) changed in the Character menu.
signal character_changed

## The face is at most this many characters.
const FACE_MAX: int = 3
const DEFAULT_FACE: String = "XD"
const DEFAULT_FACE_TURNS: int = 1
const DEFAULT_PLAYER_COLOR: Color = Color(0.95, 0.45, 0.25)

const MUSIC_BUS: String = "Music"
const SFX_BUS: String = "SFX"

const PATH: String = "user://settings.cfg"
const EMBEDDED_NOTICE: String = "Fullscreen isn't available while the game runs inside the Godot editor's Game tab.\n" \
	+ "Turn off \"Embed Game on Next Play\" in the Game tab's window menu, then run again."

var fullscreen: bool = false
## 0..1, applied to the Music and SFX buses.
var music_volume: float = 0.8
var sfx_volume: float = 0.8
## Whether the compass strip is shown at the top of the screen.
var show_compass: bool = true
## On a round wall, whether the view unrolls the wall into a flat strip (see Unroll) rather
## than curving around it with an orbiting camera. Takes effect the next time you wrap.
var flat_round_walls: bool = true
## The player's look, set in the Character menu: the text on the face (up to FACE_MAX
## characters), how many quarter turns clockwise it's rotated (0-3), and the body colour.
var face: String = DEFAULT_FACE
var face_turns: int = DEFAULT_FACE_TURNS
var player_color: Color = DEFAULT_PLAYER_COLOR
## The Store and Locker (see Outfits): every coin found so far, as "level_file#index" (each coin
## counts once, the first time it's collected, so replaying a level can't farm coins), how many
## coins have been spent, the items bought, the items worn (one per slot), each item's colours
## (item id -> its colours, for the ones the player changed) and the letter cap's letter.
var found_coins: PackedStringArray = []
var coins_spent: int = 0
var owned: PackedStringArray = []
var equipped: PackedStringArray = []
var item_colors: Dictionary = {}
## Level progress: each cleared level's file -> its best clear time in seconds (cleared = listed).
var best_times: Dictionary = {}
var cap_letter: String = Outfits.DEFAULT_LETTER
## The level last shown behind the main menu, so the next one is different.
var menu_level: String = ""
## Tests set this to behave as if embedded in the editor's Game tab.
var simulate_embedded: bool = false

var _notice: Label
var _notice_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		fullscreen = bool(config.get_value("display", "fullscreen", false))
		show_compass = bool(config.get_value("display", "compass", true))
		flat_round_walls = bool(config.get_value("display", "flat_round_walls", true))
		music_volume = clampf(float(config.get_value("audio", "music", 0.8)), 0.0, 1.0)
		sfx_volume = clampf(float(config.get_value("audio", "sfx", 0.8)), 0.0, 1.0)
		menu_level = str(config.get_value("menu", "last_level", ""))
		face = clean_face(str(config.get_value("character", "face", DEFAULT_FACE)))
		face_turns = posmod(int(config.get_value("character", "face_turns", DEFAULT_FACE_TURNS)), 4)
		var saved_color: Variant = config.get_value("character", "color", DEFAULT_PLAYER_COLOR)
		player_color = saved_color if saved_color is Color else DEFAULT_PLAYER_COLOR
		found_coins = PackedStringArray(config.get_value("store", "found_coins", PackedStringArray()))
		coins_spent = maxi(int(config.get_value("store", "spent", 0)), 0)
		owned = _known_items(config.get_value("store", "owned", PackedStringArray()))
		equipped = _known_items(config.get_value("store", "equipped", PackedStringArray()))
		var saved_colors: Variant = config.get_value("store", "colors", {})
		if saved_colors is Dictionary:
			for id: Variant in saved_colors:
				var list: Variant = saved_colors[id]
				if Outfits.ITEMS.has(str(id)) and list is Array and list.size() == Outfits.ITEMS[str(id)]["colors"].size() \
						and list.all(func(c: Variant) -> bool: return c is Color):
					item_colors[str(id)] = list
		cap_letter = _clean_letter(str(config.get_value("store", "letter", Outfits.DEFAULT_LETTER)))
		var saved_times: Variant = config.get_value("progress", "best_times", {})
		if saved_times is Dictionary:
			for file: Variant in saved_times:
				var t: Variant = saved_times[file]
				if (t is float or t is int) and t > 0.0:
					best_times[str(file)] = float(t)
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_apply_volume(MUSIC_BUS, music_volume)
	_apply_volume(SFX_BUS, sfx_volume)
	_build_notice()
	_apply()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()  # So Alt+Enter doesn't also count as Enter.


## False while the game is embedded in the editor's Game tab, where only windowed mode works.
func can_fullscreen() -> bool:
	return not (Engine.is_embedded_in_editor() or simulate_embedded)


func toggle_fullscreen() -> void:
	if not can_fullscreen():
		show_notice(EMBEDDED_NOTICE)
		return
	set_fullscreen(not is_fullscreen())


## True if the window is fullscreen right now (the OS can change it behind our back).
func is_fullscreen() -> bool:
	if not _has_window():
		return fullscreen
	if not can_fullscreen():
		return false
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply()
	_store("display", "fullscreen", on)
	fullscreen_changed.emit(on)


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_volume(MUSIC_BUS, music_volume)
	_store("audio", "music", music_volume)


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_volume(SFX_BUS, sfx_volume)
	_store("audio", "sfx", sfx_volume)


func set_flat_round_walls(on: bool) -> void:
	flat_round_walls = on
	_store("display", "flat_round_walls", on)


func set_show_compass(on: bool) -> void:
	show_compass = on
	_store("display", "compass", on)
	compass_changed.emit(on)


## Trims the face text to at most FACE_MAX characters, on one line.
static func clean_face(text: String) -> String:
	return text.replace("\n", " ").strip_edges().left(FACE_MAX)


func set_face(text: String) -> void:
	face = clean_face(text)
	_store("character", "face", face)
	character_changed.emit()


## Turns the face a quarter turn clockwise.
func rotate_face() -> void:
	face_turns = (face_turns + 1) % 4
	_store("character", "face_turns", face_turns)
	character_changed.emit()


func set_player_color(c: Color) -> void:
	player_color = Color(c, 1.0)
	_store("character", "color", player_color)
	character_changed.emit()


## Puts the face, its turn and the colour back to how the game starts out.
func reset_character() -> void:
	face = DEFAULT_FACE
	face_turns = DEFAULT_FACE_TURNS
	player_color = DEFAULT_PLAYER_COLOR
	_store("character", "face", face)
	_store("character", "face_turns", face_turns)
	_store("character", "color", player_color)
	character_changed.emit()


## Coins found and not spent.
func coin_balance() -> int:
	return found_coins.size() - coins_spent


## Records clearing level `file` in `seconds`. True if that's a new best (or the first clear).
func record_clear(file: String, seconds: float) -> bool:
	if best_times.has(file) and best_times[file] <= seconds:
		return false
	best_times[file] = seconds
	_store("progress", "best_times", best_times)
	return true


## How many of level `file`'s coins have been found.
func coins_found_in(file: String) -> int:
	var prefix := file + "#"
	var n := 0
	for id in found_coins:
		if id.begins_with(prefix):
			n += 1
	return n


## A clear time as m:ss.cc.
static func format_time(seconds: float) -> String:
	var total := int(seconds * 100.0)
	return "%d:%02d.%02d" % [total / 6000, (total / 100) % 60, total % 100]


## Counts coin `id` ("level_file#index") as found, unless it already was.
func find_coin(id: String) -> void:
	if found_coins.has(id):
		return
	found_coins.append(id)
	_store("store", "found_coins", found_coins)


## Buys item `id` (put it on in the Locker). False if it's already owned or there aren't
## enough coins.
func buy(id: String) -> bool:
	var price: int = Outfits.ITEMS[id]["price"]
	if owned.has(id) or coin_balance() < price:
		return false
	coins_spent += price
	owned.append(id)
	_store("store", "spent", coins_spent)
	_store("store", "owned", owned)
	character_changed.emit()
	return true


## What's worn in `slot` ("hat", "mask" or "outfit"), or "" for nothing.
func worn(slot: String) -> String:
	for id in equipped:
		if Outfits.ITEMS[id]["slot"] == slot:
			return id
	return ""


## Wears owned item `id` in `slot` instead of what was there; "" takes it off.
func wear(slot: String, id: String) -> void:
	if id != "" and (not owned.has(id) or Outfits.ITEMS[id]["slot"] != slot):
		return
	var kept := PackedStringArray()
	for other in equipped:
		if Outfits.ITEMS[other]["slot"] != slot:
			kept.append(other)
	if id != "":
		kept.append(id)
	equipped = kept
	_store("store", "equipped", equipped)
	character_changed.emit()


## Item `id`'s colours: the player's, or its defaults.
func colors_for(id: String) -> Array:
	return item_colors.get(id, Outfits.default_colors(id))


func set_item_color(id: String, index: int, color: Color) -> void:
	var list := colors_for(id).duplicate()
	list[index] = color
	item_colors[id] = list
	_store("store", "colors", item_colors)
	character_changed.emit()


func set_cap_letter(text: String) -> void:
	cap_letter = _clean_letter(text)
	_store("store", "letter", cap_letter)
	character_changed.emit()


## One letter or digit, upper case (the default if there's none).
static func _clean_letter(text: String) -> String:
	var t := text.strip_edges().substr(0, 1).to_upper()
	return t if t != "" else Outfits.DEFAULT_LETTER


## Item ids from the settings file, minus any the game doesn't know (the file can be edited).
static func _known_items(saved: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if saved is PackedStringArray or saved is Array:
		for id in saved:
			if Outfits.ITEMS.has(str(id)) and not out.has(str(id)):
				out.append(str(id))
	return out


func set_menu_level(file_name: String) -> void:
	menu_level = file_name
	_store("menu", "last_level", file_name)


## Saves one value, keeping everything else in the file (other settings, key bindings).
func _store(section: String, key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(PATH)
	config.set_value(section, key, value)
	config.save(PATH)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")


func _apply_volume(bus_name: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(index, value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))


## Shows a short message at the bottom of the screen that fades out (works on every screen).
func show_notice(text: String) -> void:
	_notice.text = text
	if _notice_tween != null:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(4.0)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.6)


func _apply() -> void:
	if not _has_window() or not can_fullscreen():
		return
	# Borderless fullscreen at the desktop resolution: instant to switch and alt-tab friendly.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _has_window() -> bool:
	return DisplayServer.get_name() != "headless"


func _build_notice() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100  # Above the HUD, menus and pause screen.
	add_child(layer)
	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.add_theme_color_override("font_color", Color.WHITE)
	_notice.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_notice.add_theme_constant_override("outline_size", 6)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.09, 0.14, 0.92)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(12)
	_notice.add_theme_stylebox_override("normal", box)
	_notice.anchor_left = 0.15
	_notice.anchor_right = 0.85
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.offset_top = -150
	_notice.offset_bottom = -70
	_notice.modulate.a = 0.0
	layer.add_child(_notice)
