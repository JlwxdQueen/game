extends Control

var hit_remaining := 0.0


func _draw() -> void:
	var center := get_local_mouse_position()
	var color := Color("ffe5a0") if hit_remaining > 0 else Color("f7f6df")
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + direction * 5, center + direction * 11, Color(0, 0, 0, 0.8), 4, true)
		draw_line(center + direction * 5, center + direction * 11, color, 2, true)
	draw_circle(center, 1.5, color)
	if hit_remaining > 0:
		for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_line(center + direction * 6, center + direction * 10, color, 2, true)
