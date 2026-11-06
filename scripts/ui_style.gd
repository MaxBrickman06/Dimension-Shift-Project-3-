class_name UiStyle
extends RefCounted
## Shared look for the menus and the level editor.

const BG: Color = Color(0.08, 0.09, 0.14)
const CARD: Color = Color(0.13, 0.15, 0.22)
const CARD_HOVER: Color = Color(0.17, 0.2, 0.3)
const ACCENT: Color = Color(0.95, 0.55, 0.3)
const TEXT_DIM: Color = Color(0.7, 0.74, 0.85)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", _box(Color(0.22, 0.25, 0.35), 8))
	t.set_stylebox("hover", "Button", _box(Color(0.28, 0.32, 0.45), 8))
	# "pressed" is also how a toggled-on button looks (e.g. the editor's view buttons).
	t.set_stylebox("pressed", "Button", _box(Color(0.3, 0.36, 0.55), 8, ACCENT))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _box(Color(0.16, 0.17, 0.22), 8))
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_stylebox("panel", "PanelContainer", _box(CARD, 12))
	t.set_stylebox("normal", "LineEdit", _box(Color(0.16, 0.18, 0.25), 6, Color(0.3, 0.33, 0.45)))
	t.set_stylebox("focus", "LineEdit", _box(Color(0.1, 0.11, 0.16), 6, ACCENT))
	t.set_stylebox("normal", "TextEdit", _box(Color(0.16, 0.18, 0.25), 6, Color(0.3, 0.33, 0.45)))
	t.set_stylebox("focus", "TextEdit", _box(Color(0.1, 0.11, 0.16), 6, ACCENT))
	# Sliders: a dark track that fills with the accent color up to the handle.
	t.set_stylebox("slider", "HSlider", _track(Color(0.2, 0.22, 0.3)))
	t.set_stylebox("grabber_area", "HSlider", _track(ACCENT))
	t.set_stylebox("grabber_area_highlight", "HSlider", _track(ACCENT.lightened(0.15)))
	return t


static func _track(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


## A button styled as the main action (orange).
static func accent(button: Button) -> Button:
	button.add_theme_stylebox_override("normal", _box(ACCENT, 8))
	button.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.15), 8))
	button.add_theme_stylebox_override("pressed", _box(ACCENT.darkened(0.15), 8))
	button.add_theme_color_override("font_color", Color(0.1, 0.06, 0.03))
	button.add_theme_color_override("font_hover_color", Color(0.1, 0.06, 0.03))
	button.add_theme_color_override("font_pressed_color", Color(0.1, 0.06, 0.03))
	return button


static func _box(color: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	if border.a > 0.0:
		box.border_color = border
		box.set_border_width_all(2)
	return box


static func card_box(color: Color) -> StyleBoxFlat:
	var box := _box(color, 14)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box
