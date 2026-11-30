extends Node2D
## Sombra eliptica bajo el dragon.


func _draw() -> void:
	draw_set_transform(Vector2(0, 40), 0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 190.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 130.0, Color(0, 0, 0, 0.2))
