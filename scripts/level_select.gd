extends Control
## Level select (Play on the main menu leads here): a card per level showing its number, name and a live
## thumbnail, with Play and Edit buttons, plus a card for making a new level.

const COLUMNS: int = 3

var _fullscreen_button: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UiStyle.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = UiStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	var back := Button.new()
	back.text = "←  Menu"
	back.tooltip_text = "Back to the main menu (Esc)"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(110, 46)
	back.pressed.connect(GameState.to_main_menu)
	header.add_child(back)
	var title := Label.new()
	title.text = "LEVELS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", UiStyle.ACCENT)
	header.add_child(title)
	var new_level := Button.new()
	new_level.text = "+  New level"
	new_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	new_level.custom_minimum_size = Vector2(170, 46)
	new_level.pressed.connect(func() -> void:
		GameState.edit(LevelData.next_file_name(), LevelData.starter()))
	header.add_child(new_level)

	var subtitle := Label.new()
	subtitle.text = "Pick a level to play or edit, or make a new one."
	subtitle.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	column.add_child(spacer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 22)
	scroll.add_child(grid)

	var files := LevelData.list_files()
	for i in files.size():
		var data := LevelData.load_file(LevelData.path_for(files[i]))
		if data != null:
			grid.add_child(_level_card(i + 1, files[i], data))

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 10)
	column.add_child(footer)
	_fullscreen_button = Button.new()
	_fullscreen_button.tooltip_text = "Toggle fullscreen (F11 or Alt+Enter, works anywhere)"
	_fullscreen_button.pressed.connect(Settings.toggle_fullscreen)
	Settings.fullscreen_changed.connect(_on_fullscreen_changed)
	_on_fullscreen_changed(Settings.is_fullscreen())
	footer.add_child(_fullscreen_button)
	if not OS.has_feature("web"):
		var quit := Button.new()
		quit.text = "Quit"
		quit.pressed.connect(func() -> void: get_tree().quit())
		footer.add_child(quit)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameState.to_main_menu()
		get_viewport().set_input_as_handled()


func _on_fullscreen_changed(on: bool) -> void:
	_fullscreen_button.text = "Windowed" if on else "Fullscreen"


func _level_card(number: int, file_name: String, data: LevelData) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card_box(UiStyle.CARD))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var thumb := LevelThumbnail.new(data, Vector2i(352, 198))
	box.add_child(thumb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)

	var badge := Label.new()
	badge.text = str(number)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(44, 44)
	badge.add_theme_font_size_override("font_size", 26)
	badge.add_theme_color_override("font_color", Color(0.1, 0.06, 0.03))
	var badge_style := UiStyle.card_box(UiStyle.ACCENT)
	badge_style.set_corner_radius_all(22)
	badge_style.content_margin_left = 0
	badge_style.content_margin_right = 0
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 0
	badge.add_theme_stylebox_override("normal", badge_style)
	header.add_child(badge)

	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	header.add_child(names)
	var level_label := Label.new()
	level_label.text = "LEVEL %d" % number
	level_label.add_theme_font_size_override("font_size", 13)
	level_label.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	names.add_child(level_label)
	var name_label := Label.new()
	name_label.text = data.name
	name_label.add_theme_font_size_override("font_size", 22)
	names.add_child(name_label)

	# Progress: a checkmark once cleared, this level's coins found, and the best clear time.
	var best: Variant = Settings.best_times.get(file_name)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	if best != null:
		var check := TextureRect.new()
		check.texture = load("res://icons/check.svg")
		check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		check.custom_minimum_size = Vector2(34, 34)
		check.tooltip_text = "Cleared"
		header.add_child(check)
	var stats := Label.new()
	var coins := "Coins %d / %d" % [Settings.coins_found_in(file_name), data.coins.size()]
	stats.text = "%s   ·   Best %s" % [coins, Settings.format_time(best)] if best != null else "%s   ·   Not cleared yet" % coins
	stats.add_theme_font_size_override("font_size", 15)
	stats.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35) if best != null else UiStyle.TEXT_DIM)
	box.add_child(stats)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	var play := UiStyle.accent(Button.new())
	play.text = "Play"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(GameState.play.bind(file_name))
	buttons.add_child(play)
	var edit := Button.new()
	edit.text = "Edit"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.pressed.connect(GameState.edit.bind(file_name, null))
	buttons.add_child(edit)
	return card

