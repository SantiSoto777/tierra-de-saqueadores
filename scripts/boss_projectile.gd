extends Area2D
## Proyectil del dragon.
##   kind "fire":   bola de fuego en linea recta; dano + quemadura.
##   kind "poison": escupitajo en parabola hasta `target`; al caer deja un
##                  charco de veneno (poison_puddle.gd).

var kind: String = "fire"
var velocity: Vector2 = Vector2.ZERO
var damage: int = 10
var target: Vector2 = Vector2.ZERO
var life: float = 2.4

var _start: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _flight: float = 0.9
var _visual: Node2D = null
var _hit: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = 14.0 if kind == "fire" else 10.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	_start = global_position
	_flight = clampf(_start.distance_to(target) / 420.0, 0.55, 1.2)
	var p := CPUParticles2D.new()
	p.amount = 18
	p.lifetime = 0.35
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 6.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	var ramp := Gradient.new()
	if kind == "fire":
		ramp.set_color(0, Color(1, 0.95, 0.55, 1))
		ramp.set_color(1, Color(0.8, 0.15, 0.02, 0))
	else:
		ramp.set_color(0, Color(0.75, 1, 0.35, 1))
		ramp.set_color(1, Color(0.4, 0.1, 0.6, 0))
	p.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	add_child(p)
	_visual = p
	var light := PointLight2D.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	light.texture = gt
	light.texture_scale = 2.0
	light.energy = 0.9
	light.color = Color(1, 0.55, 0.2) if kind == "fire" else Color(0.6, 1, 0.3)
	add_child(light)
	body_entered.connect(_on_body)
	area_entered.connect(_on_area)


func _physics_process(delta: float) -> void:
	_t += delta
	if kind == "fire":
		global_position += velocity * delta
		if _t >= life:
			queue_free()
		return
	# Parabola del escupitajo de veneno.
	var k: float = clampf(_t / _flight, 0.0, 1.0)
	var pos: Vector2 = _start.lerp(target, k)
	pos.y -= sin(k * PI) * 120.0
	global_position = pos
	if k >= 1.0:
		var puddle := Area2D.new()
		puddle.set_script(load("res://scripts/poison_puddle.gd") as Script)
		get_parent().add_child(puddle)
		puddle.global_position = target
		queue_free()


func _on_area(a: Area2D) -> void:
	if kind == "fire" and a.is_in_group("player_hitbox"):
		_hurt(a.get_parent())


func _on_body(b: Node) -> void:
	if kind == "fire" and b.is_in_group("player"):
		_hurt(b)


func _hurt(player: Node) -> void:
	if _hit or player == null or not player.has_method("take_damage"):
		return
	_hit = true
	player.call("take_damage", damage)
	if player.has_method("apply_status"):
		player.call("apply_status", "fire", 5.0, 3.0)
	queue_free()
