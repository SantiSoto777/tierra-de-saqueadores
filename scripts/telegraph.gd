extends Node2D
## Aviso de ataque en el suelo: un anillo que se rellena y desaparece.

var radius: float = 60.0
var color: Color = Color(1, 0.3, 0.2)
var duration: float = 0.8
var _t: float = 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= duration:
		queue_free()


func _draw() -> void:
	var k: float = clampf(_t / duration, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius * k, Color(color.r, color.g, color.b, 0.22))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(color.r, color.g, color.b, 0.85), 3.0)
