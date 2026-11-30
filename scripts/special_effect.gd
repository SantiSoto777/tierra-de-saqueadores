extends Node2D
## Efecto visual del ataque especial: anillo expansivo, destellos y partículas.
## Todas sus propiedades se pueden editar en el Inspector.

@export var effect_color: Color = Color(0.35, 0.85, 1.0, 1.0)
@export var max_radius: float = 70.0
@export var duration: float = 0.42
@export var ray_count: int = 10

@onready var particles: CPUParticles2D = $Particles

var _progress: float = 0.0


func _ready() -> void:
	if particles != null:
		particles.color = effect_color
		particles.emitting = true
	var tween := create_tween()
	tween.tween_property(self, "_progress", 1.0, duration).set_ease(Tween.EASE_OUT)
	tween.tween_callback(queue_free)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var p: float = clampf(_progress, 0.0, 1.0)
	var alpha: float = 1.0 - p
	var radius: float = max_radius * (0.22 + 0.78 * p)
	var color := Color(effect_color.r, effect_color.g, effect_color.b, alpha)

	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color, 3.0)
	draw_arc(Vector2.ZERO, radius * 0.58, 0.0, TAU, 32, Color(1, 1, 1, alpha * 0.7), 2.0)

	var rays: int = maxi(ray_count, 0)
	for i in range(rays):
		var angle: float = TAU * float(i) / float(rays) + p * 0.7
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(direction * radius * 0.55, direction * radius * 1.15, color, 2.0)
