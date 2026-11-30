extends Node2D
## Dibuja un circulo de piedras y dos lenos cruzados bajo el fuego de la hoguera.


func _draw() -> void:
	for i in range(8):
		var a: float = TAU * i / 8.0
		var p := Vector2(cos(a) * 16.0, sin(a) * 7.0 + 2.0)
		draw_circle(p, 4.0, Color(0.32, 0.3, 0.3))
		draw_circle(p + Vector2(-1, -1), 2.5, Color(0.5, 0.48, 0.46))
	draw_line(Vector2(-12, 4), Vector2(12, -2), Color(0.35, 0.2, 0.1), 5.0)
	draw_line(Vector2(-12, -2), Vector2(12, 4), Color(0.45, 0.27, 0.13), 5.0)
	draw_circle(Vector2(0, 1), 5.0, Color(1, 0.55, 0.15, 0.9))
