class_name Hud
extends CanvasLayer
## On-screen text: current mode, controls, and short messages.

const COMPASS: Array[String] = ["North", "West", "South", "East"]

var _mode_label: Label
var _title_label: Label
var _help_label: Label
var _message_label: Label
var _banner_label: Label
var _coin_label: Label
var _double_jump_label: Label
var _message_tween: Tween
## The compass strip at the top center.
var compass: Compass
var _lock_icon: CameraLockIcon
var _lock_tween: Tween


func _ready() -> void:
	_mode_label = _make_label(30)
	_mode_label.position = Vector2(24, 16)

	_title_label = _make_label(20)
	_title_label.position = Vector2(24, 58)
	_title_label.modulate = Color(1, 1, 1, 0.85)

	_help_label = _make_label(16)
	# Anchored controls are placed with offsets (from their anchor), not `position`, which is
	# measured from the screen's top-left and would put these off-screen.
	_help_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help_label.offset_left = 24
	_help_label.offset_bottom = -20
	_update_help()
	_game_input().bindings_changed.connect(_update_help)

	compass = Compass.new()
	compass.name = "Compass"
	add_child(compass)
	compass.visible = _settings().show_compass
	_settings().compass_changed.connect(_on_compass_changed)

	# The camera-lock icon sits just under the compass, centered.
	_lock_icon = CameraLockIcon.new()
	_lock_icon.name = "CameraLockIcon"
	add_child(_lock_icon)
	_lock_icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lock_icon.offset_left = -_lock_icon.size.x * 0.5
	_lock_icon.offset_right = _lock_icon.size.x * 0.5
	_lock_icon.visible = false
	_layout_top()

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
	# A dark panel behind the banner so it stays readable over signs and bright scenery.
	var banner_box := StyleBoxFlat.new()
	banner_box.bg_color = Color(0.05, 0.06, 0.1, 0.78)
	banner_box.set_corner_radius_all(16)
	banner_box.content_margin_left = 36
	banner_box.content_margin_right = 36
	banner_box.content_margin_top = 18
	banner_box.content_margin_bottom = 22
	_banner_label.add_theme_stylebox_override("normal", banner_box)

	_coin_label = _make_label(26)
	_coin_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coin_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_coin_label.offset_right = -24
	_coin_label.offset_top = 16
	_coin_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_coin_label.visible = false

	_double_jump_label = _make_label(20)
	_double_jump_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_double_jump_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_double_jump_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_double_jump_label.offset_right = -24
	_double_jump_label.offset_top = 52
	_double_jump_label.text = "Double jump"
	_double_jump_label.add_theme_color_override("font_color", DoubleJumpPickup.COLOR)
	_double_jump_label.visible = false

	show_3d()


func show_level_title(text: String) -> void:
	_title_label.text = text


func show_3d() -> void:
	_mode_label.text = "3D"


func show_flat(view_turns: int) -> void:
	_mode_label.text = "2D  ·  facing %s" % COMPASS[posmod(view_turns, 4)]


## Shows the coin counter as "Coins  collected / total" (hidden in levels without coins).
func show_coins(collected: int, total: int) -> void:
	_coin_label.visible = total > 0
	_coin_label.text = "Coins  %d / %d" % [collected, total]


## Shows or hides the red camera-locked icon. `flat`: which view it's locked to.
func show_camera_lock(on: bool, flat: bool = false) -> void:
	_lock_icon.caption = "Camera locked: %s" % ("2D" if flat else "3D")
	if on == _lock_icon.visible:
		return
	_lock_icon.visible = on
	if _lock_tween != null:
		_lock_tween.kill()
	if on:
		# A quick pop so the change catches the eye.
		_lock_icon.scale = Vector2.ONE * 1.4
		_lock_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_lock_tween.tween_property(_lock_icon, "scale", Vector2.ONE, 0.25)


func is_camera_lock_shown() -> bool:
	return _lock_icon.visible


func _on_compass_changed(on: bool) -> void:
	compass.visible = on
	_layout_top()


## The controls reminder at the bottom left, using the current key bindings.
func _update_help() -> void:
	var keys: PackedStringArray = [_first_key("move_forward"), _first_key("move_left"), _first_key("move_back"), _first_key("move_right")]
	var single := Array(keys).all(func(k: String) -> bool: return k.length() == 1)
	var move := "".join(keys) if single else " ".join(keys)  # "WASD", or "Up Left Down Right".
	_help_label.text = "%s move  ·  %s jump  ·  %s: switch 2D ⇄ 3D\n" % [move, _game_input().binding_text("jump", 1), _game_input().binding_text("switch_dimension")] \
		+ "Mouse: orbit camera (3D)  ·  %s / %s: rotate the 2D view\n" % [_game_input().binding_text("rotate_left", 1), _game_input().binding_text("rotate_right", 1)] \
		+ "%s restart  ·  Esc pause  ·  %s fullscreen" % [_game_input().binding_text("restart", 1), _game_input().binding_text("toggle_fullscreen", 1)]


## The autoloads, looked up by path: this script can be compiled before autoloads exist (when a
## test script references Hud), so their global names aren't available yet.
func _game_input() -> Node:
	return get_node("/root/GameInput")


func _settings() -> Node:
	return get_node("/root/Settings")


func _first_key(action: StringName) -> String:
	return _game_input().binding_text(action, 1)


## Puts the lock icon under the compass, or at the very top when the compass is hidden.
func _layout_top() -> void:
	_lock_icon.offset_top = 62 if compass.visible else 8
	_lock_icon.offset_bottom = _lock_icon.offset_top + _lock_icon.size.y
	_lock_icon.pivot_offset = _lock_icon.size * 0.5


## Shows or hides the "Double jump" badge under the coin counter.
func show_double_jump(on: bool) -> void:
	_double_jump_label.visible = on


## 2D with gravity pulling into the screen (see Player.is_top_down()).
func show_top_down() -> void:
	_mode_label.text = "2D  ·  top-down"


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
