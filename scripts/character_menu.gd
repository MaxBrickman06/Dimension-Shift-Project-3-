class_name CharacterMenu
extends Control
## The Character screen, opened from the main menu (the button above Settings).
##
## Left: a live preview of the player, turning gently from side to side. Right: the face (a text
## box of up to 3 characters, written on the front of the head) with a button that turns it a
## quarter turn clockwise, like the face customiser in Landfall's Content Warning; and the body
## colour (a row of ready-made colours, plus a picker for any other). Everything is saved as soon
## as it changes (in user://settings.cfg, by Settings), and used the next time a level starts.
##
## The hanger button opens the Locker in place of those controls: a slot each for a hat, a mask
## and an outfit, showing what's worn. Pick a slot to choose from the items you own for it (bought
## in the Store) or none, and to recolour what's worn there.

signal closed

const PANEL_SIZE: Vector2 = Vector2(860, 520)
const SWATCHES: Array[Color] = [
	Color(0.95, 0.45, 0.25), Color(0.9, 0.2, 0.2), Color(0.98, 0.8, 0.2), Color(0.35, 0.75, 0.35),
	Color(0.25, 0.55, 0.95), Color(0.6, 0.4, 0.9), Color(0.95, 0.55, 0.75), Color(0.95, 0.95, 0.95),
	Color(0.2, 0.2, 0.24),
]

var face_edit: LineEdit
var _mask_note: Label
var rotate_button: Button
var color_button: ColorPickerButton

var _preview: Player
var _title_label: Label
var _controls: Control
var _locker: VBoxContainer
var _hanger: Button
var _slot: String = "hat"
## What the Locker's chooser and colour pickers were built for, so recolouring (which refreshes
## everything) doesn't rebuild a picker while it's open.
var _locker_key: String = ""
var _preview_viewport: SubViewport
var _time: float = 0.0


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.08, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.card_box(Color(0.09, 0.1, 0.15)))
	panel.custom_minimum_size = PANEL_SIZE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -PANEL_SIZE.x * 0.5
	panel.offset_right = PANEL_SIZE.x * 0.5
	panel.offset_top = -PANEL_SIZE.y * 0.5
	panel.offset_bottom = PANEL_SIZE.y * 0.5
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_title_label = Label.new()
	_title_label.text = "Character"
	_title_label.add_theme_font_size_override("font_size", 34)
	_title_label.add_theme_color_override("font_color", UiStyle.ACCENT)
	header.add_child(_title_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_hanger = Button.new()
	_hanger.icon = load("res://icons/hanger.svg")
	_hanger.expand_icon = true
	_hanger.custom_minimum_size = Vector2(150, 44)
	_hanger.pressed.connect(func() -> void: _show_locker(not _locker.visible))
	header.add_child(_hanger)
	var between := Control.new()
	between.custom_minimum_size = Vector2(10, 0)
	header.add_child(between)
	var back := UiStyle.accent(Button.new())
	back.text = "Back"
	back.custom_minimum_size = Vector2(110, 0)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	header.add_child(back)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	body.add_child(_build_preview())
	_controls = _build_controls()
	body.add_child(_controls)
	_locker = VBoxContainer.new()
	_locker.add_theme_constant_override("separation", 10)
	_locker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_locker)

	_settings().character_changed.connect(_refresh)
	visible = false


func open() -> void:
	_show_locker(false)
	visible = true
	face_edit.grab_focus.call_deferred()


## Swaps the face and colour controls for the Locker (or back).
func _show_locker(on: bool) -> void:
	_locker.visible = on
	_controls.visible = not on
	_title_label.text = "Locker" if on else "Character"
	_hanger.text = "Face & colour" if on else "Locker"
	_locker_key = ""
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _preview == null:
		return
	# Turn gently from side to side so the body reads as 3D but the face stays in view.
	_time += delta
	_preview.rotation.y = sin(_time * 0.8) * 0.6


## The live preview: the real player model in its own little world, lit like a level.
func _build_preview() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.card_box(Color(0.15, 0.2, 0.32)))
	frame.custom_minimum_size = Vector2(340, 0)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(container)
	_preview_viewport = SubViewport.new()
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true
	_preview_viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(_preview_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_preview_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 155, 0)  # From in front, where the camera is.
	_preview_viewport.add_child(sun)

	# The real player scene, so the preview always matches the game. It isn't simulated.
	_preview = (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	_preview.process_mode = Node.PROCESS_MODE_DISABLED
	# Not the player that pickups and the goal look for (its _ready joins that group).
	_preview.ready.connect(func() -> void: _preview.remove_from_group("player"), CONNECT_ONE_SHOT)
	_preview_viewport.add_child(_preview)

	var camera := Camera3D.new()
	camera.fov = 30.0
	var eye := Vector3(0, 1.0, -4.2)  # In front: the player faces -Z.
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.85, 0) - eye), eye)
	camera.current = true
	_preview_viewport.add_child(camera)
	return frame


func _build_controls() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	box.add_child(_heading("Face"))
	var face_row := HBoxContainer.new()
	face_row.add_theme_constant_override("separation", 10)
	box.add_child(face_row)
	face_edit = LineEdit.new()
	face_edit.max_length = _settings().FACE_MAX
	face_edit.placeholder_text = "e.g. :)"
	face_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	face_edit.custom_minimum_size = Vector2(180, 52)
	face_edit.add_theme_font_size_override("font_size", 30)
	face_edit.text_changed.connect(func(text: String) -> void: _settings().set_face(text))
	face_row.add_child(face_edit)
	rotate_button = Button.new()
	rotate_button.text = "↻"
	rotate_button.tooltip_text = "Turn the face a quarter turn clockwise"
	rotate_button.custom_minimum_size = Vector2(56, 52)
	rotate_button.add_theme_font_size_override("font_size", 30)
	rotate_button.pressed.connect(func() -> void: _settings().rotate_face())
	face_row.add_child(rotate_button)
	box.add_child(_note("Up to %d characters, written on the front of the head. ↻ turns them a quarter turn: try :) or XD turned once." % _settings().FACE_MAX))
	_mask_note = _note("You're wearing a mask: take it off in the Locker to make a face.")
	_mask_note.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	box.add_child(_mask_note)

	box.add_child(_heading("Color"))
	var swatches := GridContainer.new()
	swatches.columns = 9
	swatches.add_theme_constant_override("h_separation", 6)
	box.add_child(swatches)
	for c in SWATCHES:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(38, 38)
		swatch.tooltip_text = "Use this colour"
		for state: String in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = c if state != "hover" else c.lightened(0.15)
			style.set_corner_radius_all(8)
			style.border_color = Color(1, 1, 1, 0.6) if state == "hover" else Color(0, 0, 0, 0.3)
			style.set_border_width_all(2)
			swatch.add_theme_stylebox_override(state, style)
		swatch.pressed.connect(func() -> void: _settings().set_player_color(c))
		swatches.add_child(swatch)
	var picker_row := HBoxContainer.new()
	picker_row.add_theme_constant_override("separation", 10)
	box.add_child(picker_row)
	var any_label := Label.new()
	any_label.text = "Any colour:"
	any_label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	picker_row.add_child(any_label)
	color_button = ColorPickerButton.new()
	color_button.edit_alpha = false
	color_button.custom_minimum_size = Vector2(120, 38)
	color_button.color_changed.connect(func(c: Color) -> void: _settings().set_player_color(c))
	picker_row.add_child(color_button)

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	var reset := Button.new()
	reset.text = "Reset to default"
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(func() -> void: _settings().reset_character())
	box.add_child(reset)
	return box


## Shows the saved look in the controls and the preview.
func _refresh() -> void:
	var settings := _settings()
	var masked := Array(settings.equipped).any(func(id: String) -> bool: return Outfits.ITEMS[id]["slot"] == "mask")
	face_edit.editable = not masked
	rotate_button.disabled = masked
	_mask_note.visible = masked
	if face_edit.text != settings.face:
		var caret := face_edit.caret_column
		face_edit.text = settings.face
		face_edit.caret_column = mini(caret, face_edit.text.length())
	color_button.color = settings.player_color
	if _preview != null:
		_preview.apply_look(settings.face, settings.face_turns, settings.player_color)
		_preview.apply_outfits(settings.equipped, settings.item_colors, settings.cap_letter)
	if _locker.visible:
		_refresh_locker()


## The Locker: three slot boxes (what's worn, or None), then for the picked slot the items you
## own for it, and colour pickers (and the letter) for what's worn there.
func _refresh_locker() -> void:
	var settings := _settings()
	var worn: String = settings.worn(_slot)
	var key := "%s|%s|%s" % [_slot, worn, ",".join(settings.owned)]
	var rebuild := key != _locker_key
	_locker_key = key
	if rebuild:
		for child in _locker.get_children():
			child.queue_free()
	else:
		# Only the slot pictures change (colours): swap them in place.
		var slots := _locker.get_child(0)
		for i in Outfits.SLOTS.size():
			var box := slots.get_child(i).get_child(0)
			box.get_child(0).queue_free()
			var picture := _slot_picture(Outfits.SLOTS[i])
			box.add_child(picture)
			box.move_child(picture, 0)
		return

	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 10)
	_locker.add_child(slots)
	for slot in Outfits.SLOTS:
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = slot == _slot
		button.custom_minimum_size = Vector2(118, 132)
		button.pressed.connect(func() -> void:
			_slot = slot
			_refresh())
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(_slot_picture(slot))
		var label := Label.new()
		label.text = slot.capitalize()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)
		button.add_child(box)
		slots.add_child(button)

	_locker.add_child(_heading("Wear a %s" % _slot))
	var choices := HFlowContainer.new()
	choices.add_theme_constant_override("h_separation", 6)
	choices.add_theme_constant_override("v_separation", 6)
	_locker.add_child(choices)
	var options: Array[String] = [""]
	for id in settings.owned:
		if Outfits.ITEMS[id]["slot"] == _slot:
			options.append(id)
	for id in options:
		var choice := Button.new()
		choice.text = "None" if id == "" else Outfits.ITEMS[id]["name"]
		choice.toggle_mode = true
		choice.button_pressed = id == worn
		choice.pressed.connect(func() -> void: _settings().wear(_slot, id))
		choices.add_child(choice)
	if options.size() == 1:
		_locker.add_child(_note("You don't own any yet: buy them in the Store (main menu)."))

	if worn != "":
		var colors: Array = Outfits.ITEMS[worn]["colors"]
		if not colors.is_empty() or Outfits.ITEMS[worn].has("letter"):
			_locker.add_child(_heading("Customize"))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 10)
		_locker.add_child(row)
		for i in colors.size():
			var label := Label.new()
			label.text = colors[i][0] + ":"
			label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
			row.add_child(label)
			var picker := ColorPickerButton.new()
			picker.edit_alpha = false
			picker.custom_minimum_size = Vector2(70, 34)
			picker.color = settings.colors_for(worn)[i]
			picker.color_changed.connect(func(c: Color) -> void: _settings().set_item_color(worn, i, c))
			row.add_child(picker)
		if Outfits.ITEMS[worn].has("letter"):
			var label := Label.new()
			label.text = "Letter:"
			label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
			row.add_child(label)
			var letter := LineEdit.new()
			letter.text = settings.cap_letter
			letter.max_length = 1
			letter.custom_minimum_size = Vector2(50, 34)
			letter.alignment = HORIZONTAL_ALIGNMENT_CENTER
			letter.text_changed.connect(func(t: String) -> void:
				if t != "":
					_settings().set_cap_letter(t))
			row.add_child(letter)


## What's worn in `slot`, as a picture, or "None".
func _slot_picture(slot: String) -> Control:
	var settings := _settings()
	var id: String = settings.worn(slot)
	if id == "":
		var none := Label.new()
		none.text = "None"
		none.custom_minimum_size = Vector2(92, 92)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		none.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		return none
	var picture := Outfits.icon(id, settings.colors_for(id), settings.cap_letter, Vector2i(92, 92))
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return picture


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(380, 0)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	return label


func _settings() -> Node:
	return get_node("/root/Settings")
