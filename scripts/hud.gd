class_name Hud
extends CanvasLayer
## On-screen text: current mode, controls, and short messages.

const COMPASS: Array[String] = ["North", "West", "South", "East"]

var _mode_label: Label
var _title_label: Label
var _help_label: Label
var _message_label: Label
var _banner_label: Label
var _message_tween: Tween


func _ready() -> void:
	_mode_label = _make_label(30)
	_mode_label.position = Vector2(24, 16)

	_title_label = _make_label(20)
	_title_label.position = Vector2(24, 58)
	_title_label.modulate = Color(1, 1, 1, 0.85)

	_help_label = _make_label(16)
	_help_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help_label.position = Vector2(24, -96)
	_help_label.text = "WASD move  ·  Space jump  ·  F / Right-click: switch 2D ⇄ 3D\n" \
		+ "Mouse: orbit camera (3D)  ·  Q / E: rotate the 2D view\n" \
		+ "R restart  ·  Esc pause  ·  F11 fullscreen"

	_message_label = _make_label(24)
	_message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.position.y = 90
	_message_label.modulate.a = 0.0

	_banner_label = _make_label(44)
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner_label.visible = false

	show_3d()


func show_level_title(text: String) -> void:
	_title_label.text = text


func show_3d() -> void:
	_mode_label.text = "3D"


func show_flat(view_turns: int) -> void:
	_mode_label.text = "2D  ·  facing %s" % COMPASS[posmod(view_turns, 4)]


func show_wrap() -> void:
	_mode_label.text = "2D  ·  round wall"


## Shows a short message that fades out.
func flash(text: String) -> void:
	_message_label.text = text
	_message_label.reset_size()
	_message_label.position.x = (get_viewport().get_visible_rect().size.x - _message_label.size.x) * 0.5
	if _message_tween != null:
		_message_tween.kill()
	_message_label.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(1.4)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.5)


## Shows (or with empty text, hides) a big centered message.
func banner(text: String) -> void:
	_banner_label.text = text
	_banner_label.visible = text != ""


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 8)
	add_child(label)
	return label
