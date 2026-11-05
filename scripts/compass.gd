class_name Compass
extends Control
## A compass strip at the top center of the screen, like the one in Fortnite: the direction the
## camera faces is under the marker in the middle, and the strip scrolls as the view turns.
## Cardinal directions are labeled (N in the accent color), with 8 plain tick marks between each
## pair (one every 10 degrees). Ticks and letters fade out toward the ends of the strip.
##
## It reads the heading straight from the active camera, so it's right in 3D, in 2D, during the
## flatten animations and while the view orbits a round wall. North is -Z, east is +X (the same
## directions the level editor's compass letters use).

const STRIP_SIZE: Vector2 = Vector2(560, 46)
## How many degrees of heading fit across the whole strip.
const VISIBLE_DEGREES: float = 180.0
const TICK_STEP: int = 10
const LETTERS: Dictionary = {0: "N", 90: "E", 180: "S", 270: "W"}
const NORTH_COLOR: Color = Color(1.0, 0.45, 0.35)

## Heading in degrees, clockwise from north (0 = north, 90 = east).
var heading: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = STRIP_SIZE
	size = STRIP_SIZE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -STRIP_SIZE.x * 0.5
	offset_right = STRIP_SIZE.x * 0.5
	offset_top = 12
	offset_bottom = 12 + STRIP_SIZE.y


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		heading = heading_of(camera.global_basis)
	queue_redraw()


## The compass heading (degrees clockwise from north) that a camera with this basis looks along.
static func heading_of(basis: Basis) -> float:
	var forward := -basis.z
	return fposmod(rad_to_deg(atan2(forward.x, -forward.z)), 360.0)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var mid := w * 0.5
	var px_per_degree := w / VISIBLE_DEGREES

	# Background: a dark bar that fades smoothly out toward both ends (per-vertex colors).
	var bg := Color(0.05, 0.06, 0.1, 0.55)
	var stops: Array[float] = [0.0, 0.18, 0.5, 0.82, 1.0]
	var alphas: Array[float] = [0.0, 1.0, 1.0, 1.0, 0.0]
	for i in stops.size() - 1:
		var x0 := w * stops[i]
		var x1 := w * stops[i + 1]
		var c0 := Color(bg, bg.a * alphas[i])
		var c1 := Color(bg, bg.a * alphas[i + 1])
		draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(x0, h)]),
			PackedColorArray([c0, c1, c1, c0]))

	var font := get_theme_default_font()
	var half_span := VISIBLE_DEGREES * 0.5
	var first := floori((heading - half_span) / TICK_STEP) * TICK_STEP
	var degree := first
	while degree <= heading + half_span:
		var x := mid + (degree - heading) * px_per_degree
		var alpha := clampf(1.0 - absf(x - mid) / mid, 0.0, 1.0)
		alpha = smoothstep(0.0, 0.35, alpha)
		var wrapped := posmod(degree, 360)
		if LETTERS.has(wrapped):
			var letter: String = LETTERS[wrapped]
			var color := NORTH_COLOR if wrapped == 0 else Color.WHITE
			var font_size := 22
			var text_size := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			var pos := Vector2(x - text_size.x * 0.5, h * 0.5 + text_size.y * 0.32)
			draw_string_outline(font, pos, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.8 * alpha))
			draw_string(font, pos, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))
		else:
			draw_line(Vector2(x, h * 0.32), Vector2(x, h * 0.68), Color(1, 1, 1, 0.75 * alpha), 2.0)
		degree += TICK_STEP

	# The marker: a small downward triangle at the top and a line at the bottom, both centered.
	var marker := Color(1.0, 0.85, 0.35)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 7, 0), Vector2(mid + 7, 0), Vector2(mid, 8)]), marker)
	draw_line(Vector2(mid, h - 6), Vector2(mid, h), marker, 3.0)
