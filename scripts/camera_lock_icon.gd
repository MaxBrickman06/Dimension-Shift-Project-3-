class_name CameraLockIcon
extends Control
## The red "camera locked" icon at the top of the screen: a camera with a padlock next to it,
## and a short caption saying which view it's locked to. Drawn in code, so it stays crisp at any
## size. Shown by Hud while the player is inside a CameraLockField.

const RED: Color = Color(1.0, 0.25, 0.22)
const DARK: Color = Color(0.25, 0.03, 0.03)
const ICON_SIZE: Vector2 = Vector2(96, 44)

## The caption under the icon, e.g. "Camera locked: 2D".
var caption: String = "Camera locked":
	set(value):
		caption = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 72)
	size = custom_minimum_size
	pivot_offset = size * 0.5


func _draw() -> void:
	var left := (size.x - ICON_SIZE.x) * 0.5
	var outline := Color(0, 0, 0, 0.6)

	# Camera: a body with a viewfinder bump on top and a big lens.
	var body := Rect2(left, 12, 58, 32)
	var bump := Rect2(left + 8, 5, 18, 9)
	_rounded(bump.grow(2), outline, 3)
	_rounded(body.grow(2), outline, 7)
	_rounded(bump, RED, 2)
	_rounded(body, RED, 6)
	var lens_center := body.get_center() + Vector2(2, 0)
	draw_circle(lens_center, 11, DARK)
	draw_circle(lens_center, 7.5, RED.lightened(0.15))
	draw_circle(lens_center + Vector2(-2.5, -2.5), 2.5, Color(1, 1, 1, 0.75))
	draw_circle(Vector2(body.position.x + 8, body.position.y + 7), 2.5, DARK)

	# Padlock: a shackle arc over a rounded body with a keyhole.
	var lock_body := Rect2(left + 66, 22, 28, 22)
	var shackle_center := Vector2(lock_body.get_center().x, lock_body.position.y)
	draw_arc(shackle_center, 9, PI, TAU, 16, outline, 8.0)
	draw_arc(shackle_center, 9, PI, TAU, 16, RED, 4.5)
	_rounded(lock_body.grow(2), outline, 5)
	_rounded(lock_body, RED, 4)
	var hole := lock_body.get_center() + Vector2(0, -2)
	draw_circle(hole, 3.5, DARK)
	draw_rect(Rect2(hole.x - 1.5, hole.y, 3, 7), DARK)

	# Caption.
	var font := get_theme_default_font()
	var font_size := 16
	var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := Vector2((size.x - text_size.x) * 0.5, 66)
	draw_string_outline(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.85))
	draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, RED.lightened(0.35))


func _rounded(rect: Rect2, color: Color, radius: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	draw_style_box(box, rect)
