class_name Hint
extends Label3D
## A tutorial sign that fades in only when the player is actually near it (real 3D distance),
## so signs at different depths don't pile up on screen in 2D. With no player around
## (the level editor), it's always shown.

@export var show_radius: float = 7.0
@export var fade_speed: float = 4.0


func _ready() -> void:
	if get_tree().get_first_node_in_group("player") != null:
		modulate.a = 0.0
		outline_modulate.a = 0.0


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var target := 1.0
	if player != null and player.global_position.distance_to(global_position) > show_radius:
		target = 0.0
	modulate.a = move_toward(modulate.a, target, fade_speed * delta)
	outline_modulate.a = modulate.a
