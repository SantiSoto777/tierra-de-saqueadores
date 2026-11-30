extends PointLight2D
## Luz de fuego que parpadea (antorchas, fogatas, forja).

@export var base_energy: float = 0.9
@export var amount: float = 0.22
@export var speed: float = 8.0

var _t: float = 0.0
var _base_scale: float = 1.0


func _ready() -> void:
	_t = randf() * 100.0
	_base_scale = texture_scale


func _process(delta: float) -> void:
	_t += delta * speed
	var wobble: float = sin(_t) * 0.5 + sin(_t * 2.31 + 1.7) * 0.3 + sin(_t * 5.7 + 0.4) * 0.2
	energy = base_energy * (1.0 + amount * wobble + randf_range(-0.04, 0.04))
	texture_scale = _base_scale * (1.0 + amount * 0.25 * wobble)
