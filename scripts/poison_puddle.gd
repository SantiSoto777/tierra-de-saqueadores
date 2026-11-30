extends Area2D
## Charco de veneno: mientras estes dentro te envenena. Dura unos segundos.

@export var radius: float = 62.0
@export var duration: float = 6.0

var _t: float = 0.0
var _player: Node = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	z_index = -1
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	var bub := CPUParticles2D.new()
	bub.amount = 14
	bub.lifetime = 1.2
	bub.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bub.emission_sphere_radius = radius * 0.7
	bub.gravity = Vector2(0, -20)
	bub.initial_velocity_max = 8.0
	bub.scale_amount_min = 2.0
	bub.scale_amount_max = 4.0
	bub.color = Color(0.65, 1, 0.3, 0.8)
	add_child(bub)
	body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player = b)
	body_exited.connect(func(b: Node2D) -> void:
		if b == _player:
			_player = null)
	scale = Vector2(0.2, 0.2)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE, 0.25)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _player != null and is_instance_valid(_player) and _player.has_method("apply_status"):
		_player.call("apply_status", "poison", 6.0, 2.5)
	if _t >= duration:
		set_process(false)
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.6)
		t.tween_callback(queue_free)


func _draw() -> void:
	var pulse: float = 0.85 + 0.15 * sin(_t * 5.0)
	draw_circle(Vector2.ZERO, radius, Color(0.3, 0.75, 0.1, 0.38 * pulse))
	draw_circle(Vector2.ZERO, radius * 0.6, Color(0.55, 0.95, 0.2, 0.32 * pulse))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(0.2, 0.5, 0.05, 0.7), 3.0)
