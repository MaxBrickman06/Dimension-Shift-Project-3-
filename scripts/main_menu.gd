extends Node3D
## The main menu: the game's name and buttons (Play, Character, Store, Settings, Quit) over a live
## background. Character opens the CharacterMenu (face and colour), Store the StoreMenu (hats and
## outfits bought with coins).
##
## The background is one of the levels, picked at random and never the same one twice in a row
## (the last one is remembered between launches too). It's built exactly as in play, so moving
## platforms move, and the camera sweeps slowly back and forth along the level's long side,
## like the Minecraft Bedrock Edition title screen.

## Seconds for one full sweep there and back.
const SWEEP_TIME: float = 44.0
const FOV: float = 55.0

## The file name of the level in the background, e.g. "level_07.json".
var background_file: String = ""
var settings_menu: SettingsMenu
var character_menu: CharacterMenu
var store_menu: StoreMenu

var _camera: Camera3D
var _time: float = 0.0
## The sweep: from `_sweep_from` to `_sweep_to` (points the camera looks at), seen from `_offset`.
var _sweep_from: Vector3
var _sweep_to: Vector3
var _offset: Vector3
var _buttons: VBoxContainer
var _caption: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	LevelBuilder.add_environment(self)
	background_file = pick_background(LevelData.list_files(), _settings().menu_level)
	_settings().set_menu_level(background_file)
	var data := LevelData.load_file(LevelData.path_for(background_file)) if background_file != "" else null
	var level := Node3D.new()
	level.name = "Level"
	add_child(level)
	if data != null:
		LevelBuilder.build(data, level, false, false)
		_plan_sweep(LevelBuilder.bounds(data))

	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.far = 2000.0
	add_child(_camera)
	_camera.make_current()
	_time = randf() * SWEEP_TIME  # Start somewhere along the sweep.
	_update_camera()

	_build_ui(data)


## A random level file for the background, avoiding `last` when there's another to choose.
static func pick_background(files: PackedStringArray, last: String) -> String:
	if files.is_empty():
		return ""
	var choices := Array(files).filter(func(f: String) -> bool: return f != last)
	if choices.is_empty():
		choices = Array(files)
	return choices[randi() % choices.size()]


func _process(delta: float) -> void:
	_time += delta
	_update_camera()


## Works out the sweep for a level with bounding box `box`: along its longer horizontal side,
## looking at it from the side at a slight downward angle, far enough back to see its depth.
func _plan_sweep(box: AABB) -> void:
	var center := box.get_center()
	var along_x := box.size.x >= box.size.z
	var along := Vector3.RIGHT if along_x else Vector3.FORWARD
	var length := box.size.x if along_x else box.size.z
	var depth := box.size.z if along_x else box.size.x
	var half := maxf(length * 0.5 - 4.0, 0.0)
	_sweep_from = center - along * half
	_sweep_to = center + along * half
	# Look from the south (or east) side, back far enough to take in the level's depth.
	var side := Vector3.BACK if along_x else Vector3.RIGHT
	var distance := clampf(depth * 0.5 + 10.0, 12.0, 50.0)
	# Only a little above the level and looking slightly up at a point above it, so the bright
	# sky fills the frame behind the platforms instead of the dark ground below the horizon.
	_offset = side * distance + Vector3.UP * clampf(box.size.y * 0.25 + 1.5, 1.5, 12.0)
	_sweep_from += Vector3.UP * 2.5
	_sweep_to += Vector3.UP * 2.5


func _update_camera() -> void:
	# Eases in and out at both ends, like a slow pan back and forth.
	var k := 0.5 - 0.5 * cos(TAU * _time / SWEEP_TIME)
	var look := _sweep_from.lerp(_sweep_to, k)
	# The view also turns a little toward where it's heading, which feels less mechanical.
	var heading := (_sweep_to - _sweep_from).normalized() * sin(TAU * _time / SWEEP_TIME) * 3.0
	_camera.global_position = look + _offset - Vector3.UP * 2.5
	_camera.look_at(look + heading, Vector3.UP)


# --- UI ----------------------------------------------------------------------------------------

func _build_ui(data: LevelData) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.theme = UiStyle.theme()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	# A soft darkening toward the middle, so the title and buttons read over any level.
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.04, 0.08, 0.38))
	gradient.set_color(1, Color(0.03, 0.04, 0.08, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	shade.texture = texture
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(column)

	var title := Label.new()
	title.text = "DIMENSION SHIFT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 86)
	title.add_theme_color_override("font_color", UiStyle.ACCENT)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	title.add_theme_constant_override("outline_size", 18)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("shadow_offset_y", 6)
	column.add_child(title)

	var tagline := Label.new()
	tagline.text = "Flatten the world to find a way through."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 22)
	tagline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tagline.add_theme_constant_override("outline_size", 6)
	column.add_child(tagline)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 12)
	_buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_buttons.custom_minimum_size = Vector2(320, 0)
	column.add_child(_buttons)
	var play := UiStyle.accent(_menu_button("Play"))
	play.pressed.connect(GameState.to_level_select)
	_menu_button("Character").pressed.connect(_open_character)
	_menu_button("Store").pressed.connect(func() -> void:
		_buttons.visible = false
		store_menu.open())
	_menu_button("Settings").pressed.connect(_open_settings)
	if not OS.has_feature("web"):
		_menu_button("Quit").pressed.connect(func() -> void: get_tree().quit())
	play.grab_focus.call_deferred()

	# Which level is in the background, bottom left.
	_caption = Label.new()
	if data != null:
		_caption.text = "Level %d  ·  %s" % [GameState.level_number(background_file), data.name]
	_caption.add_theme_font_size_override("font_size", 16)
	_caption.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_caption.add_theme_constant_override("outline_size", 5)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption.offset_left = 24
	_caption.offset_bottom = -18
	ui.add_child(_caption)

	settings_menu = SettingsMenu.new()
	ui.add_child(settings_menu)
	settings_menu.closed.connect(func() -> void:
		_buttons.visible = true
		(_buttons.get_child(3) as Button).grab_focus())

	character_menu = CharacterMenu.new()
	ui.add_child(character_menu)
	character_menu.closed.connect(func() -> void:
		_buttons.visible = true
		(_buttons.get_child(1) as Button).grab_focus())

	store_menu = StoreMenu.new()
	ui.add_child(store_menu)
	store_menu.closed.connect(func() -> void:
		_buttons.visible = true
		(_buttons.get_child(2) as Button).grab_focus())


func _menu_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 58)
	button.add_theme_font_size_override("font_size", 26)
	_buttons.add_child(button)
	return button


func _open_character() -> void:
	_buttons.visible = false
	character_menu.open()


func _open_settings() -> void:
	_buttons.visible = false
	settings_menu.open()


func _settings() -> Node:
	return get_node("/root/Settings")
